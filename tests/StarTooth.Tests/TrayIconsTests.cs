using Xunit;

namespace StarTooth.Tests;

public sealed class TrayIconsTests
{
    [Theory]
    [InlineData(16)]
    [InlineData(24)]
    [InlineData(32)]
    [InlineData(48)]
    [InlineData(128)]
    public void TheEmbeddedIconProvidesTheFrameTheShellAsksFor(int size)
    {
        using Bitmap bitmap = TrayIcons.Render(size);

        Assert.Equal(size, bitmap.Width);
        Assert.Equal(size, bitmap.Height);
    }

    [Fact]
    public void TheWindowIconMatchesTheShellIconSize()
    {
        using Icon icon = TrayIcons.Star;

        Assert.Equal(SystemInformation.IconSize.Width, icon.Width);
    }
}
