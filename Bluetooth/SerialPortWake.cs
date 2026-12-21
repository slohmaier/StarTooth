using System.Globalization;
using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace StarTooth.Bluetooth;

/// <summary>
/// Wakes a serial-port (SPP) device by opening the outgoing COM port Windows created for it.
/// Enabling the SPP service only installs the port; the RFCOMM link is brought up when the port
/// is opened, which is what a screen reader normally does. The handle is closed again so the
/// screen reader can take the port over.
/// </summary>
internal static class SerialPortWake
{
    private const string SppServicePrefix = "{00001101-0000-1000-8000-00805F9B34FB}";
    private const string BthEnumPath = @"SYSTEM\CurrentControlSet\Enum\BTHENUM";
    private const uint GenericRead = 0x80000000;
    private const uint GenericWrite = 0x40000000;
    private const uint OpenExisting = 3;
    private static readonly IntPtr InvalidHandleValue = new(-1);

    [DllImport("kernel32.dll", EntryPoint = "CreateFileW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr CreateFile(
        string fileName, uint desiredAccess, uint shareMode, IntPtr securityAttributes,
        uint creationDisposition, uint flagsAndAttributes, IntPtr templateFile);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr handle);

    /// <summary>
    /// Opens the device's outgoing COM port and waits until the caller sees the link up, then
    /// closes the port again. Returns false if no port exists, the port is held by another
    /// application, or the link did not come up before the timeout.
    /// </summary>
    internal static bool TryWake(ulong address, Func<bool> isConnected, TimeSpan timeout)
    {
        string? port = FindOutgoingPort(address);
        if (port is null)
            return false;

        IntPtr handle = CreateFile(
            @"\\.\" + port, GenericRead | GenericWrite, 0, IntPtr.Zero, OpenExisting, 0, IntPtr.Zero);
        if (handle == InvalidHandleValue)
            return false;

        try
        {
            DateTime deadline = DateTime.UtcNow + timeout;
            while (true)
            {
                if (isConnected())
                    return true;
                if (DateTime.UtcNow >= deadline)
                    return false;
                Thread.Sleep(200);
            }
        }
        finally
        {
            CloseHandle(handle);
        }
    }

    private static string? FindOutgoingPort(ulong address)
    {
        string addressHex = address.ToString("X12", CultureInfo.InvariantCulture);

        using RegistryKey? bthEnum = Registry.LocalMachine.OpenSubKey(BthEnumPath);
        if (bthEnum is null)
            return null;

        foreach (string serviceKeyName in bthEnum.GetSubKeyNames())
        {
            if (!serviceKeyName.StartsWith(SppServicePrefix, StringComparison.OrdinalIgnoreCase))
                continue;

            using RegistryKey? serviceKey = bthEnum.OpenSubKey(serviceKeyName);
            if (serviceKey is null)
                continue;

            foreach (string instanceName in serviceKey.GetSubKeyNames())
            {
                if (!instanceName.Contains(addressHex, StringComparison.OrdinalIgnoreCase))
                    continue;

                using RegistryKey? parameters = serviceKey.OpenSubKey(instanceName + @"\Device Parameters");
                if (parameters?.GetValue("PortName") is string port && !string.IsNullOrWhiteSpace(port))
                    return port;
            }
        }

        return null;
    }
}
