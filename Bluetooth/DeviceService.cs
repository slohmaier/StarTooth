namespace StarTooth.Bluetooth;

/// <summary>
/// Merges the Classic and LE device lists and caches the result. The menu always renders from the
/// cache so that opening it is instant; refreshes happen in the background.
/// </summary>
internal sealed class DeviceService
{
    private List<BluetoothEntry> _cache = [];
    private BluetoothState _state = BluetoothState.Unknown;
    private int _refreshing;

    /// <summary>Raised on a background thread once a refresh has produced a different list.</summary>
    internal event Action? Updated;

    internal IReadOnlyList<BluetoothEntry> Devices => _cache;

    /// <summary>Why the list is empty, if it is.</summary>
    internal BluetoothState State => _state;

    internal async Task RefreshAsync()
    {
        // The timer, the Refresh entry and the post-attempt refresh can overlap; one poll at a
        // time is enough and keeps the radio from being queried twice in a row.
        if (Interlocked.Exchange(ref _refreshing, 1) == 1)
            return;

        try
        {
            List<BluetoothEntry> classic;
            try
            {
                classic = await Task.Run(ClassicBluetooth.ListPaired);
            }
            catch (Exception)
            {
                // A failing half must not blank the other half; the previous list stays visible.
                classic = [.. _cache.Where(d => d.Kind == DeviceKind.Classic)];
            }

            List<BluetoothEntry> lowEnergy;
            try
            {
                lowEnergy = await LowEnergyBluetooth.ListPairedAsync();
            }
            catch (Exception)
            {
                lowEnergy = [.. _cache.Where(d => d.Kind == DeviceKind.LowEnergy)];
            }

            // A dual-mode device shows up in both lists. Classic wins: its connect path is the one
            // Windows itself uses for such devices.
            var byAddress = new Dictionary<ulong, BluetoothEntry>();
            foreach (var entry in lowEnergy)
                byAddress[entry.Address] = entry;
            foreach (var entry in classic)
                byAddress[entry.Address] = entry;

            List<BluetoothEntry> merged = byAddress.Values
                .OrderBy(d => d.Name, StringComparer.CurrentCultureIgnoreCase)
                .ToList();

            // Only ask the radios when the list is empty; that keeps the common case cheap.
            BluetoothState state = merged.Count > 0
                ? BluetoothState.Ready
                : await BluetoothStateProbe.CheckAsync();

            bool changed = state != _state || !SameDevices(_cache, merged);
            _cache = merged;
            _state = state;

            if (changed)
                Updated?.Invoke();
        }
        finally
        {
            Interlocked.Exchange(ref _refreshing, 0);
        }
    }

    private static bool SameDevices(List<BluetoothEntry> left, List<BluetoothEntry> right)
    {
        if (left.Count != right.Count)
            return false;

        for (int i = 0; i < left.Count; i++)
        {
            if (left[i].Address != right[i].Address ||
                left[i].Kind != right[i].Kind ||
                left[i].IsConnected != right[i].IsConnected ||
                left[i].Name != right[i].Name)
            {
                return false;
            }
        }

        return true;
    }

    internal static async Task SetConnectedAsync(BluetoothEntry device, bool connect)
    {
        if (device.Kind == DeviceKind.LowEnergy)
            await LowEnergyBluetooth.SetConnectedAsync(device.Address, connect);
        else
            await Task.Run(() => ClassicBluetooth.SetConnected(device.Address, connect));
    }
}
