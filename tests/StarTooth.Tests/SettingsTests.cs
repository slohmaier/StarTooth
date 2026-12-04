using Xunit;

namespace StarTooth.Tests;

public sealed class SettingsTests
{
    [Fact]
    public void MissingFileGivesDefaults()
    {
        using var dir = new TempDirectory();

        Settings settings = Settings.Load(Path.Combine(dir.Path, "settings.json"));

        Assert.Equal(string.Empty, settings.Language);
        Assert.Equal(ThemeMode.System, settings.Theme);
    }

    [Fact]
    public void ValuesRoundTrip()
    {
        using var dir = new TempDirectory();
        string path = Path.Combine(dir.Path, "settings.json");

        var settings = Settings.Load(path);
        settings.Language = "de";
        settings.Theme = ThemeMode.Dark;
        settings.Save();

        Settings reloaded = Settings.Load(path);
        Assert.Equal("de", reloaded.Language);
        Assert.Equal(ThemeMode.Dark, reloaded.Theme);
    }

    [Fact]
    public void CorruptFileGivesDefaults()
    {
        using var dir = new TempDirectory();
        string path = Path.Combine(dir.Path, "settings.json");
        File.WriteAllText(path, "}}}");

        Settings settings = Settings.Load(path);

        Assert.Equal(ThemeMode.System, settings.Theme);
    }

    [Fact]
    public void UnknownThemeNameGivesDefaultsWithoutThrowing()
    {
        using var dir = new TempDirectory();
        string path = Path.Combine(dir.Path, "settings.json");
        File.WriteAllText(path, """{"Language":"en","Theme":"Neon"}""");

        Settings settings = Settings.Load(path);

        Assert.Equal(ThemeMode.System, settings.Theme);
    }

    [Fact]
    public void SavingWithoutAPathIsSilent()
    {
        var settings = new Settings((string?)null);
        settings.Language = "de";

        settings.Save();
    }
}
