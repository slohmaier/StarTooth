using System.Text.Json;
using System.Text.Json.Serialization;

namespace StarTooth;

internal enum ThemeMode
{
    System,
    Light,
    Dark,
}

/// <summary>
/// User preferences, stored next to the favourites. Autostart is deliberately absent: it lives in
/// the registry, and keeping a second copy here would let the two drift apart.
/// </summary>
internal sealed class Settings
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() },
    };

    /// <summary>Null when the profile directory is not writable; changes then last for the session.</summary>
    [JsonIgnore]
    private readonly string? _path;

    /// <summary>Parameterless for the serializer; it never touches the disk.</summary>
    public Settings()
    {
        _path = null;
    }

    internal Settings(string? path)
    {
        _path = path;
    }

    /// <summary>Culture name, or empty to follow the Windows display language.</summary>
    public string Language { get; set; } = string.Empty;

    public ThemeMode Theme { get; set; } = ThemeMode.System;

    internal static string DefaultDirectory() => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StarTooth");

    private static string? DefaultPath()
    {
        try
        {
            string directory = DefaultDirectory();
            Directory.CreateDirectory(directory);
            return Path.Combine(directory, "settings.json");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    internal static Settings Load() => Load(DefaultPath());

    internal static Settings Load(string? path)
    {
        if (path is null)
            return new Settings((string?)null);

        try
        {
            if (!File.Exists(path))
                return new Settings(path);
            return JsonSerializer.Deserialize<Settings>(File.ReadAllText(path), JsonOptions)
                   ?? new Settings(path);
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException)
        {
            // Unreadable settings fall back to the defaults rather than blocking startup.
            return new Settings(path);
        }
    }

    internal void Save()
    {
        if (_path is null)
            return;

        try
        {
            File.WriteAllText(_path, JsonSerializer.Serialize(this, JsonOptions));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
        }
    }
}
