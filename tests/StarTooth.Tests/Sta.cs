namespace StarTooth.Tests;

/// <summary>WinForms controls must be created on a single-threaded apartment.</summary>
internal static class Sta
{
    internal static T Run<T>(Func<T> action)
    {
        T result = default!;
        Exception? failure = null;

        var thread = new Thread(() =>
        {
            try
            {
                result = action();
            }
            catch (Exception ex)
            {
                failure = ex;
            }
        });

        thread.SetApartmentState(ApartmentState.STA);
        thread.Start();
        thread.Join();

        if (failure is not null)
            throw new AggregateException(failure);

        return result;
    }
}
