using System.Runtime.InteropServices;
using StarTooth.Native;
using StarTooth.Resources;
using static StarTooth.Native.BluetoothApis;

namespace StarTooth.Bluetooth;

/// <summary>
/// Enumeration and connect/disconnect for paired Classic Bluetooth devices (headsets, keyboards,
/// mice, controllers). BLE devices are handled separately in <see cref="LowEnergyBluetooth"/>.
/// </summary>
internal static class ClassicBluetooth
{
    /// <summary>Every local Bluetooth radio. Caller must dispose the returned handles.</summary>
    internal static List<IntPtr> OpenRadios()
    {
        var radios = new List<IntPtr>();
        var findParams = new BLUETOOTH_FIND_RADIO_PARAMS
        {
            dwSize = (uint)Marshal.SizeOf<BLUETOOTH_FIND_RADIO_PARAMS>(),
        };

        IntPtr hFind = BluetoothFindFirstRadio(ref findParams, out IntPtr hRadio);
        if (hFind == IntPtr.Zero)
            return radios;

        try
        {
            radios.Add(hRadio);
            while (BluetoothFindNextRadio(hFind, out hRadio))
                radios.Add(hRadio);
        }
        finally
        {
            BluetoothFindRadioClose(hFind);
        }

        return radios;
    }

    /// <summary>True when at least one local Bluetooth radio is present and enabled.</summary>
    internal static bool HasRadio
    {
        get
        {
            List<IntPtr> radios = OpenRadios();
            try
            {
                return radios.Count > 0;
            }
            finally
            {
                foreach (IntPtr hRadio in radios)
                    CloseHandle(hRadio);
            }
        }
    }

    /// <summary>All remembered (paired) devices across all radios.</summary>
    internal static List<BluetoothEntry> ListPaired()
    {
        var entries = new List<BluetoothEntry>();

        foreach (IntPtr hRadio in OpenRadios())
        {
            try
            {
                foreach (var info in EnumerateDevices(hRadio))
                {
                    entries.Add(new BluetoothEntry
                    {
                        Address = info.Address,
                        Name = string.IsNullOrWhiteSpace(info.szName)
                            ? FormatAddress(info.Address)
                            : info.szName,
                        IsConnected = info.fConnected,
                        ClassOfDevice = info.ulClassofDevice,
                        Kind = DeviceKind.Classic,
                    });
                }
            }
            finally
            {
                CloseHandle(hRadio);
            }
        }

        return entries;
    }

    private static IEnumerable<BLUETOOTH_DEVICE_INFO> EnumerateDevices(IntPtr hRadio)
    {
        var searchParams = new BLUETOOTH_DEVICE_SEARCH_PARAMS
        {
            dwSize = (uint)Marshal.SizeOf<BLUETOOTH_DEVICE_SEARCH_PARAMS>(),
            fReturnAuthenticated = true,
            fReturnRemembered = true,
            fReturnUnknown = false,
            fReturnConnected = true,
            fIssueInquiry = false,
            cTimeoutMultiplier = 0,
            hRadio = hRadio,
        };

        var info = BLUETOOTH_DEVICE_INFO.Create();
        IntPtr hFind = BluetoothFindFirstDevice(ref searchParams, ref info);
        if (hFind == IntPtr.Zero)
            yield break;

        try
        {
            do
            {
                yield return info;
                info = BLUETOOTH_DEVICE_INFO.Create();
            }
            while (BluetoothFindNextDevice(hFind, ref info));
        }
        finally
        {
            BluetoothFindDeviceClose(hFind);
        }
    }

    /// <summary>
    /// Brings the link up or tears it down by toggling every installed service on the device.
    /// Enabling a service that is already enabled does nothing, so connecting disables all
    /// services first and enables them again. The service calls only request the change; the
    /// link itself comes up asynchronously, so connecting waits for <c>fConnected</c> before it
    /// reports success.
    /// </summary>
    internal static void SetConnected(ulong address, bool connect)
    {
        var errors = new List<string>();
        bool found = false;
        bool toggled = false;

        foreach (IntPtr hRadio in OpenRadios())
        {
            try
            {
                var info = BLUETOOTH_DEVICE_INFO.Create();
                info.Address = address;

                if (BluetoothGetDeviceInfo(hRadio, ref info) != ERROR_SUCCESS)
                    continue;

                Guid[] services = GetInstalledServices(hRadio, ref info);
                if (services.Length == 0)
                    continue;

                found = true;

                if (connect)
                {
                    if (info.fConnected)
                        return;

                    foreach (Guid service in services)
                        toggled |= SetServiceState(hRadio, ref info, service, BLUETOOTH_SERVICE_DISABLE, errors);
                    foreach (Guid service in services)
                        toggled |= SetServiceState(hRadio, ref info, service, BLUETOOTH_SERVICE_ENABLE, errors);

                    if (WaitForConnection(hRadio, address, ToggleTimeout))
                        return;

                    if (services.Contains(SerialPortService) &&
                        SerialPortWake.TryWake(address, () => IsConnected(hRadio, address), SerialPortTimeout))
                        return;
                }
                else
                {
                    foreach (Guid service in services)
                        toggled |= SetServiceState(hRadio, ref info, service, BLUETOOTH_SERVICE_DISABLE, errors);
                }
            }
            finally
            {
                CloseHandle(hRadio);
            }
        }

        if (!found)
            throw new InvalidOperationException(Strings.ErrorNoServices);
        if (connect && toggled)
            throw new InvalidOperationException(Strings.ErrorConnectionNotEstablished);
        if (!toggled)
            throw new InvalidOperationException(string.Join(Environment.NewLine, errors));
    }

    private static readonly Guid SerialPortService = new("00001101-0000-1000-8000-00805F9B34FB");
    private static readonly TimeSpan ToggleTimeout = TimeSpan.FromSeconds(6);
    private static readonly TimeSpan SerialPortTimeout = TimeSpan.FromSeconds(4);

    private static bool SetServiceState(
        IntPtr hRadio, ref BLUETOOTH_DEVICE_INFO info, Guid service, uint flags, List<string> errors)
    {
        Guid guid = service;
        uint result = BluetoothSetServiceState(hRadio, ref info, ref guid, flags);
        if (result == ERROR_SUCCESS || result == E_INVALIDARG)
            return result == ERROR_SUCCESS;
        errors.Add($"{guid}: {new System.ComponentModel.Win32Exception((int)result).Message}");
        return false;
    }

    /// <summary>
    /// Polls the device until Windows reports the link as up or the timeout expires. A plain
    /// service enable can return success while the device never answers (off, out of range, or
    /// busy with another host), so the reported state is the only reliable result.
    /// </summary>
    private static bool WaitForConnection(IntPtr hRadio, ulong address, TimeSpan timeout)
    {
        DateTime deadline = DateTime.UtcNow + timeout;
        while (true)
        {
            if (IsConnected(hRadio, address))
                return true;
            if (DateTime.UtcNow >= deadline)
                return false;
            Thread.Sleep(250);
        }
    }

    private static bool IsConnected(IntPtr hRadio, ulong address)
    {
        var info = BLUETOOTH_DEVICE_INFO.Create();
        info.Address = address;
        return BluetoothGetDeviceInfo(hRadio, ref info) == ERROR_SUCCESS && info.fConnected;
    }

    private static Guid[] GetInstalledServices(IntPtr hRadio, ref BLUETOOTH_DEVICE_INFO info)
    {
        uint count = 0;
        uint result = BluetoothEnumerateInstalledServices(hRadio, ref info, ref count, null);

        // With a null buffer the API reports the count and returns ERROR_MORE_DATA-ish codes;
        // treat "no services" and hard failures alike as nothing to do on this radio.
        if (count == 0)
            return [];

        var services = new Guid[count];
        result = BluetoothEnumerateInstalledServices(hRadio, ref info, ref count, services);
        if (result != ERROR_SUCCESS)
            return [];

        return services[..(int)count];
    }

    internal static string FormatAddress(ulong address)
    {
        byte[] bytes = BitConverter.GetBytes(address);
        return string.Join(":", bytes.Take(6).Reverse().Select(b => b.ToString("X2")));
    }
}
