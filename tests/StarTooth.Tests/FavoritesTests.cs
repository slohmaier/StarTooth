using Xunit;

namespace StarTooth.Tests;

public sealed class FavoritesTests
{
    [Fact]
    public void StarsSurviveARestart()
    {
        using var dir = new TempDirectory();
        var first = new Favorites(dir.Path);
        first.SetFavorite("Classic:001122334455", true);

        var second = new Favorites(dir.Path);
        Assert.True(second.Contains("Classic:001122334455"));
        Assert.False(second.IsEmpty);
    }

    [Fact]
    public void RemovingAStarIsPersisted()
    {
        using var dir = new TempDirectory();
        var favorites = new Favorites(dir.Path);
        favorites.SetFavorite("LE:001122334455", true);
        favorites.SetFavorite("LE:001122334455", false);

        Assert.False(new Favorites(dir.Path).Contains("LE:001122334455"));
    }

    [Fact]
    public void CorruptFileMeansNoFavorites()
    {
        using var dir = new TempDirectory();
        File.WriteAllText(Path.Combine(dir.Path, "favorites.json"), "{ not json");

        var favorites = new Favorites(dir.Path);

        Assert.True(favorites.IsEmpty);
        Assert.False(favorites.Contains("Classic:001122334455"));
    }

    [Fact]
    public void AnUnusableDirectoryDegradesInsteadOfThrowing()
    {
        using var dir = new TempDirectory();

        // A file where the directory is expected makes CreateDirectory fail.
        string blocked = Path.Combine(dir.Path, "blocked");
        File.WriteAllText(blocked, "not a directory");

        var favorites = new Favorites(blocked);
        favorites.SetFavorite("Classic:001122334455", true);

        Assert.True(favorites.Contains("Classic:001122334455"));
        Assert.False(new Favorites(blocked).Contains("Classic:001122334455"));
    }
}
