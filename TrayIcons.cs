namespace StarTooth;

/// <summary>
/// The application mark, shared by the tray, the taskbar and the dialogs. The artwork lives in
/// <c>Resources/StarTooth.ico</c>, generated from <c>Resources/StarTooth.svg</c> by
/// <c>tools/make-icons.py</c> on the shared slohmaier.com icon frame, and is embedded so the
/// multi-size frames stay available at runtime instead of being scaled down from one handle.
/// </summary>
internal static class TrayIcons
{
    private const string ResourceName = "StarTooth.Resources.StarTooth.ico";

    private static Icon? _star;
    private static Icon? _tray;

    /// <summary>The 32 px mark for window titles, the taskbar and message boxes.</summary>
    internal static Icon Star => _star ??= Load(SystemInformation.IconSize);

    /// <summary>The mark at the shell's tray slot, so the shell never has to shrink a 32 px frame.</summary>
    internal static Icon Tray => _tray ??= Load(SystemInformation.SmallIconSize);

    /// <summary>Renders the artwork at the requested size; used by the command-line probes.</summary>
    internal static Bitmap Render(int size) => Load(new Size(size, size)).ToBitmap();

    private static Icon Load(Size size)
    {
        using Stream stream = typeof(TrayIcons).Assembly.GetManifestResourceStream(ResourceName)
            ?? throw new InvalidOperationException($"Embedded icon '{ResourceName}' is missing.");
        using var icon = new Icon(stream, size);

        // Icon(Stream) holds on to the stream, which is disposed here; clone to detach it.
        return (Icon)icon.Clone();
    }
}
