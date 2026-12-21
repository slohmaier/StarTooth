namespace StarTooth;

internal static class Program
{
    /// <summary>
    /// Without an explicit AppUserModelID Windows treats the notifications as belonging to an
    /// anonymous host, which costs the app name in the toast and the entry in the action centre.
    /// </summary>
    private const string AppUserModelId = "slohmaier.StarTooth";

    [STAThread]
    private static int Main(string[] args)
    {
        Settings settings = Settings.Load();
        AppSetup.ApplyLanguage(settings);

        // An explicit --lang wins over the stored preference, so both translations can be
        // inspected without changing the user's settings.
        ApplyLanguageOverride(args);

#if DEBUG
        // Spike entry points. Debug builds only; the shipped binary is not a diagnostic tool.
        if (args.Length > 0 && args[0] == "--list")
            return Spike.List();
        if (args.Length > 1 && args[0] == "--connect")
            return Spike.SetConnected(args[1], connect: true);
        if (args.Length > 1 && args[0] == "--disconnect")
            return Spike.SetConnected(args[1], connect: false);
        if (args.Length > 1 && args[0] == "--render-icon")
            return Spike.RenderIcon(args[1]);
#endif

        ApplicationConfiguration.Initialize();

        // Covers the standard controls; ToolStrip is left to ThemedMenuRenderer.
        AppSetup.ApplyColorMode(settings);

#if DEBUG
        if (args.Length > 1 && args[0] == "--render-dialog")
            return Spike.RenderDialog(args[1]);
        if (args.Length > 1 && args[0] == "--render-menu")
            return Spike.RenderMenu(args[1]);
        if (args.Length > 1 && args[0] == "--render-settings")
            return Spike.RenderSettings(args[1], settings);
#endif

        // A second launch is almost always the autostart copy plus a Start Menu click. It asks
        // the running instance to open its menu and exits, so there is never a second tray icon.
        using SingleInstance? instance = SingleInstance.Acquire();
        if (instance is null)
            return 0;

        NativeMethods.SetCurrentProcessExplicitAppUserModelID(AppUserModelId);

        using var context = new TrayApplicationContext(settings);
        instance.MenuRequested += context.RequestMenu;
        instance.Listen();
        Application.Run(context);
        return 0;
    }

    /// <summary>Honours "--lang &lt;culture&gt;" anywhere in the arguments.</summary>
    private static void ApplyLanguageOverride(string[] args)
    {
        int index = Array.IndexOf(args, "--lang");
        if (index >= 0 && index + 1 < args.Length)
            AppSetup.TrySetCulture(args[index + 1]);
    }
}
