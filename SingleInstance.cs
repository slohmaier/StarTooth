using System.Runtime.InteropServices;

namespace StarTooth;

/// <summary>
/// Keeps StarTooth to one tray instance per session. A later launch signals the running instance
/// through a named event and exits; the running instance raises <see cref="MenuRequested"/>.
/// </summary>
internal sealed class SingleInstance : IDisposable
{
    private const string MutexName = @"Local\StarTooth.SingleInstance";
    private const string SignalName = @"Local\StarTooth.ShowMenu";
    private const uint AsfwAny = 0xFFFFFFFF;

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool AllowSetForegroundWindow(uint processId);

    private readonly Mutex _mutex;
    private readonly EventWaitHandle _signal;
    private readonly ManualResetEvent _stop = new(false);
    private Thread? _listener;
    private bool _disposed;

    internal event Action? MenuRequested;

    private SingleInstance(Mutex mutex, EventWaitHandle signal)
    {
        _mutex = mutex;
        _signal = signal;
    }

    /// <summary>
    /// Returns the instance that owns the session, or null if another instance was already
    /// running. In the latter case the running instance is asked to open its menu.
    /// </summary>
    internal static SingleInstance? Acquire()
    {
        var mutex = new Mutex(true, MutexName, out bool createdNew);
        var signal = new EventWaitHandle(false, EventResetMode.AutoReset, SignalName);

        if (!createdNew)
        {
            // The launching process has the foreground rights; pass them on so the running
            // instance can bring its menu to the front.
            AllowSetForegroundWindow(AsfwAny);
            signal.Set();
            signal.Dispose();
            mutex.Dispose();
            return null;
        }

        return new SingleInstance(mutex, signal);
    }

    internal void Listen()
    {
        _listener = new Thread(WaitForRequests)
        {
            IsBackground = true,
            Name = "StarTooth single instance",
        };
        _listener.Start();
    }

    private void WaitForRequests()
    {
        WaitHandle[] handles = [_signal, _stop];
        while (true)
        {
            int index;
            try
            {
                index = WaitHandle.WaitAny(handles);
            }
            catch (ObjectDisposedException)
            {
                return;
            }

            if (index != 0)
                return;

            MenuRequested?.Invoke();
        }
    }

    public void Dispose()
    {
        if (_disposed)
            return;
        _disposed = true;

        _stop.Set();
        _listener?.Join(TimeSpan.FromSeconds(2));
        _signal.Dispose();
        _stop.Dispose();

        try
        {
            _mutex.ReleaseMutex();
        }
        catch (ApplicationException)
        {
            // The mutex was already released; nothing left to do.
        }
        _mutex.Dispose();
    }
}
