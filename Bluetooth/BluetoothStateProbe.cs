namespace StarTooth.Bluetooth;

/// <summary>Why the device list may be empty, so the menu can say something truthful.</summary>
internal enum BluetoothState
{
    /// <summary>Could not be determined; treat like "ready but nothing paired".</summary>
    Unknown,
    Ready,
    RadioOff,
    NoAdapter,
}

/// <summary>
/// Answers "is Bluetooth on" without showing a consent prompt. The Classic radio handles are the
/// authoritative answer when they exist; the WinRT radio list fills in the "adapter present but
/// switched off" case, and any failure there simply means "unknown".
/// </summary>
internal static class BluetoothStateProbe
{
    internal static async Task<BluetoothState> CheckAsync()
    {
        if (ClassicBluetooth.HasRadio)
            return BluetoothState.Ready;

        try
        {
            IReadOnlyList<Windows.Devices.Radios.Radio> radios =
                await Windows.Devices.Radios.Radio.GetRadiosAsync();

            var bluetooth = radios
                .Where(r => r.Kind == Windows.Devices.Radios.RadioKind.Bluetooth)
                .ToList();

            if (bluetooth.Count == 0)
                return BluetoothState.NoAdapter;

            return bluetooth.Any(r => r.State == Windows.Devices.Radios.RadioState.On)
                ? BluetoothState.Ready
                : BluetoothState.RadioOff;
        }
        catch (Exception)
        {
            // Radio access is refused for some accounts and unavailable on some builds. Saying
            // nothing is better than claiming the adapter is missing.
            return BluetoothState.Unknown;
        }
    }
}
