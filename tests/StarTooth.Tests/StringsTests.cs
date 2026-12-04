using System.Globalization;
using System.Resources;
using StarTooth.Resources;
using Xunit;

namespace StarTooth.Tests;

public sealed class StringsTests
{
    private static readonly ResourceManager Manager =
        new("StarTooth.Resources.Strings", typeof(Strings).Assembly);

    [Fact]
    public void EnglishAndGermanHaveTheSameKeys()
    {
        Assert.Equal(Keys("en"), Keys(string.Empty));
    }

    [Fact]
    public void EveryStringIsTranslatedInBothLanguages()
    {
        foreach (string key in Keys(string.Empty))
        {
            Assert.False(string.IsNullOrWhiteSpace(Manager.GetString(key, CultureInfo.GetCultureInfo("en"))));
            Assert.False(string.IsNullOrWhiteSpace(Manager.GetString(key, CultureInfo.GetCultureInfo("de"))));
        }
    }

    [Fact]
    public void AccessorsResolveTheirResource()
    {
        // A key typo in Strings.cs shows up as the raw key coming back.
        Assert.DoesNotContain('.', Strings.MenuExit);
        Assert.DoesNotContain('.', Strings.TrayIdle);
        Assert.DoesNotContain('.', Strings.MenuRadioOff);
        Assert.DoesNotContain('.', Strings.MenuOpenBluetoothSettings);
    }

    private static HashSet<string> Keys(string culture)
    {
        ResourceSet? set = Manager.GetResourceSet(CultureInfo.GetCultureInfo(culture), true, true);
        Assert.NotNull(set);

        var keys = new HashSet<string>(StringComparer.Ordinal);
        foreach (System.Collections.DictionaryEntry entry in set!)
            keys.Add((string)entry.Key);

        return keys;
    }
}
