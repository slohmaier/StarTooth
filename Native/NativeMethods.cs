using System.Runtime.InteropServices;

namespace StarTooth;

internal static partial class NativeMethods
{
    /// <summary>
    /// Attributes our notifications to this app instead of an anonymous host process.
    /// Errors are ignored: worst case the toast is unattributed, which is the old behaviour.
    /// </summary>
    [LibraryImport("shell32.dll")]
    internal static partial int SetCurrentProcessExplicitAppUserModelID(
        [MarshalAs(UnmanagedType.LPWStr)] string appId);
}
