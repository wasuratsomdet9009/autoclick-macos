using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace AutoClick;

public enum ClickButton { Left, Right, Middle }

/// <summary>Sends mouse clicks at the pointer at a fixed rate. Call Start and Stop from one thread.</summary>
sealed class ClickEngine
{
    /// <summary>Marks our own clicks so the app can ignore them on its own window.</summary>
    public const int Tag = 0x41434C4B;

    readonly ManualResetEvent stop = new(false);
    readonly EventWaitHandle timer;
    Thread? thread;
    int count;

    public ClickEngine()
    {
        // High resolution timers are not affected by the 15.6 ms system tick, also while in the background.
        const uint highResolution = 2, allAccess = 0x1F0003;
        timer = new EventWaitHandle(false, EventResetMode.AutoReset)
        {
            SafeWaitHandle = new SafeWaitHandle(Native.CreateWaitableTimerExW(0, 0, highResolution, allAccess), true),
        };
    }

    public int Count => Volatile.Read(ref count);
    public void ResetCount() => Volatile.Write(ref count, 0);

    public void Start(double cps, ClickButton button, bool isDouble)
    {
        Stop();
        stop.Reset();
        thread = new Thread(() => Run(1 / cps, button, isDouble)) { IsBackground = true, Priority = ThreadPriority.Highest };
        thread.Start();
    }

    /// <summary>When this returns the last press has been released and no more clicks will follow.</summary>
    public void Stop()
    {
        if (thread is null) return;
        stop.Set();
        thread.Join();
        thread = null;
    }

    void Run(double interval, ClickButton button, bool isDouble)
    {
        // Keys of the shortcut that are still held would turn the first clicks into Ctrl+click.
        var limit = Now + 1;
        while (ModifierHeld() && Now < limit)
            if (stop.WaitOne(5)) return;

        var (down, up) = Flags(button);
        // Up to 35 ms (two frames at 60 fps) so games that check the button once per frame see the press.
        // A double click has three waits: press, gap, press.
        var hold = Math.Min(interval * 0.4 / (isDouble ? 3 : 1), 0.035);
        var next = Now;
        while (true)
        {
            Send(down);
            var stopped = Wait(Now + hold);
            Send(up);
            if (isDouble && !stopped)
            {
                if (Wait(Now + hold)) return;
                Send(down);
                stopped = Wait(Now + hold);
                Send(up);
            }
            Interlocked.Increment(ref count);
            if (stopped) return;

            // Keep the average rate after a late wake-up, but drop anything older than a quarter second.
            next = Math.Max(next + interval, Now - 0.25);
            if (Wait(next)) return;
        }
    }

    static double Now => Stopwatch.GetTimestamp() / (double)Stopwatch.Frequency;

    /// <summary>Returns true when a stop was requested.</summary>
    bool Wait(double deadline)
    {
        var ticks = (long)((deadline - Now) * 10_000_000);
        if (ticks <= 0) return stop.WaitOne(0);
        Native.SetWaitableTimer(timer.SafeWaitHandle.DangerousGetHandle(), -ticks, 0, 0, 0, false);
        return WaitHandle.WaitAny([stop, timer]) == 0;
    }

    static bool ModifierHeld()
    {
        foreach (var key in (ReadOnlySpan<int>)[0x10, 0x11, 0x12, 0x5B, 0x5C]) // Shift, Ctrl, Alt, both Win keys
            if (Native.GetAsyncKeyState(key) < 0) return true;
        return false;
    }

    static (uint Down, uint Up) Flags(ClickButton button)
    {
        // SendInput speaks of physical buttons; follow the "swap mouse buttons" setting.
        if (Native.GetSystemMetrics(23) != 0)
            button = button switch { ClickButton.Left => ClickButton.Right, ClickButton.Right => ClickButton.Left, _ => button };
        return button switch
        {
            ClickButton.Left => (0x0002, 0x0004),
            ClickButton.Right => (0x0008, 0x0010),
            _ => (0x0020, 0x0040),
        };
    }

    static void Send(uint flags)
    {
        Native.Input[] input = [new() { Type = 0, Mouse = new() { Flags = flags, ExtraInfo = Tag } }];
        Native.SendInput(1, input, Marshal.SizeOf<Native.Input>());
    }
}
