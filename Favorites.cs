using System.Text.Json;

namespace StarTooth;

/// <summary>
/// The starred devices, persisted as a flat list of device keys in %APPDATA%\StarTooth.
/// Deliberately tolerant: a corrupt or missing file just means "no favourites yet".
/// </summary>
internal sealed class Favorites
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    /// <summary>Null when the profile directory is not writable; stars then last for the session.</summary>
    private readonly string? _path;
    private readonly HashSet<string> _keys;

    internal Favorites() : this(DefaultDirectory())
    {
    }

    internal Favorites(string directory)
    {
        _path = ResolveFilePath(directory);
        _keys = _path is null ? [] : Load(_path);
    }

    internal bool IsEmpty => _keys.Count == 0;

    internal bool Contains(string key) => _keys.Contains(key);

    internal void SetFavorite(string key, bool isFavorite)
    {
        bool changed = isFavorite ? _keys.Add(key) : _keys.Remove(key);
        if (changed)
            Save();
    }

    internal static string DefaultDirectory() => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StarTooth");

    /// <summary>
    /// A read-only or redirected profile must not stop the app from starting, so a failure here
    /// degrades to "no persistence" instead of throwing.
    /// </summary>
    private static string? ResolveFilePath(string directory)
    {
        try
        {
            Directory.CreateDirectory(directory);
            return Path.Combine(directory, "favorites.json");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    private static HashSet<string> Load(string path)
    {
        try
        {
            if (!File.Exists(path))
                return [];
            var keys = JsonSerializer.Deserialize<List<string>>(File.ReadAllText(path));
            return keys is null ? [] : new HashSet<string>(keys);
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException)
        {
            return [];
        }
    }

    private void Save()
    {
        if (_path is null)
            return;

        try
        {
            File.WriteAllText(_path, JsonSerializer.Serialize(_keys.ToList(), JsonOptions));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            // Losing a star is not worth interrupting the user with a dialog.
        }
    }
}
