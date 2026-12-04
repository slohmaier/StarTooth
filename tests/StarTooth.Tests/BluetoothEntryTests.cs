using StarTooth.Bluetooth;
using Xunit;

namespace StarTooth.Tests;

public sealed class BluetoothEntryTests
{
    [Fact]
    public void AddressIsPrintedMostSignificantFirst()
    {
        Assert.Equal("00:11:22:33:44:55", ClassicBluetooth.FormatAddress(0x001122334455));
        Assert.Equal("AA:BB:CC:DD:EE:FF", ClassicBluetooth.FormatAddress(0xAABBCCDDEEFF));
    }

    [Fact]
    public void KeySeparatesTheTwoDeviceKinds()
    {
        var classic = new BluetoothEntry
        {
            Address = 0x001122334455,
            Name = "Headset",
            IsConnected = false,
            Kind = DeviceKind.Classic,
        };
        var lowEnergy = new BluetoothEntry
        {
            Address = 0x001122334455,
            Name = "Headset",
            IsConnected = false,
            Kind = DeviceKind.LowEnergy,
        };

        Assert.NotEqual(classic.Key, lowEnergy.Key);
        Assert.Equal("Classic:001122334455", classic.Key);
    }
}
