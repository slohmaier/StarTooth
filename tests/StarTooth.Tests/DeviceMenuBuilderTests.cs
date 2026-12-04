using StarTooth.Bluetooth;
using StarTooth.Resources;
using Xunit;

namespace StarTooth.Tests;

public sealed class DeviceMenuBuilderTests
{
    private static readonly Func<BluetoothEntry, bool> NothingStarred = _ => false;
    private static readonly Func<BluetoothEntry, DeviceActivity> NoActivity = _ => DeviceActivity.None;

    [Fact]
    public void RadioOffReplacesTheEmptyMessageAndOffersSettings()
    {
        List<ToolStripItem> items = Sta.Run(() => DeviceMenuBuilder.Build(
            [], BluetoothState.RadioOff, NothingStarred, NoActivity, _ => { }, () => { }));

        Assert.Equal(2, items.Count);
        Assert.Equal(Strings.MenuRadioOff, items[0].Text);
        Assert.False(items[0].Enabled);
        Assert.Equal(Strings.MenuOpenBluetoothSettings, items[1].Text);
        Assert.True(items[1].Enabled);
    }

    [Fact]
    public void ReadyWithoutDevicesKeepsThePlainMessage()
    {
        List<ToolStripItem> items = Sta.Run(() => DeviceMenuBuilder.Build(
            [], BluetoothState.Ready, NothingStarred, NoActivity, _ => { }, () => { }));

        Assert.Single(items);
        Assert.Equal(Strings.MenuNoDevices, items[0].Text);
        Assert.False(items[0].Enabled);
    }

    [Fact]
    public void FavouritesComeFirstWithAHeadingForTheRest()
    {
        var starred = Device(1, "Headset", connected: true);
        var other = Device(2, "Keyboard", connected: false);

        List<ToolStripItem> items = Sta.Run(() => DeviceMenuBuilder.Build(
            [starred, other],
            BluetoothState.Ready,
            d => d.Address == starred.Address,
            NoActivity,
            _ => { },
            () => { }));

        Assert.Equal(4, items.Count);
        Assert.Contains("Headset", items[0].Text);
        Assert.IsType<ToolStripSeparator>(items[1]);
        Assert.Equal(Strings.MenuOtherDevices, items[2].Text);
        Assert.False(items[2].Enabled);
        Assert.Contains("Keyboard", items[3].Text);
    }

    [Fact]
    public void WithoutAStarTheListStaysFlat()
    {
        List<ToolStripItem> items = Sta.Run(() => DeviceMenuBuilder.Build(
            [Device(1, "A", true), Device(2, "B", false)],
            BluetoothState.Ready,
            NothingStarred,
            NoActivity,
            _ => { },
            () => { }));

        Assert.Equal(2, items.Count);
        Assert.All(items, item => Assert.True(item.Enabled));
    }

    [Fact]
    public void ConnectedDevicesAreBoldAndBusyOnesAreNot()
    {
        List<ToolStripItem> plain = Sta.Run(() => DeviceMenuBuilder.Build(
            [Device(1, "Headset", connected: true)],
            BluetoothState.Ready,
            NothingStarred,
            NoActivity,
            _ => { },
            () => { }));

        List<ToolStripItem> busy = Sta.Run(() => DeviceMenuBuilder.Build(
            [Device(1, "Headset", connected: true)],
            BluetoothState.Ready,
            NothingStarred,
            _ => DeviceActivity.Connecting,
            _ => { },
            () => { }));

        Assert.True(plain[0].Font!.Bold);
        Assert.True(busy[0].Font is null || !busy[0].Font.Bold);
    }

    [Fact]
    public void ActivatingAnEntryReportsTheDevice()
    {
        var device = Device(7, "Headset", connected: false);
        BluetoothEntry? activated = null;

        Sta.Run(() =>
        {
            List<ToolStripItem> items = DeviceMenuBuilder.Build(
                [device], BluetoothState.Ready, NothingStarred, NoActivity, d => activated = d, () => { });
            ((ToolStripMenuItem)items[0]).PerformClick();
            return true;
        });

        Assert.Same(device, activated);
    }

    private static BluetoothEntry Device(ulong address, string name, bool connected) => new()
    {
        Address = address,
        Name = name,
        IsConnected = connected,
        Kind = DeviceKind.Classic,
    };
}
