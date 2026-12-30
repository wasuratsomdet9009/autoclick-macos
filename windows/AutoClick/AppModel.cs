using System.Windows.Interop;
using System.Windows.Threading;

namespace AutoClick;

/// <summary>State and rules. The window redraws itself on <see cref="Changed"/>.</summary>
sealed class AppModel
{
    public const double MinCps = 0.1, MaxCps = 200;
    const int HotKeyMessage = 0x0312;

    readonly ClickEngine engine = new();
    readonly HwndSource messages = new(new HwndSourceParameters("AutoClick messages") { ParentWindow = -3 });
    readonly Native.WinEventProc foregroundProc;
    readonly DispatcherTimer countTimer = new() { Interval = TimeSpan.FromMilliseconds(100) };
    readonly TargetApp self = Native.AppAt(Environment.ProcessPath!);
    TargetApp? foreground = Native.AppOf(Native.GetForegroundWindow());
    /// <summary>The app being clicked in. Leaving it stops clicking.</summary>
    TargetApp? clickingIn;

    public event Action? Changed;
    public event Action<Notice>? Notified;

    public Settings Settings { get; } = Settings.Load();
    public bool IsRunning { get; private set; }
    public bool IsRecording { get; private set; }
    public int ClickCount { get; private set; }
    public string? ShortcutError { get; private set; }

    /// <summary>Started from our own window or outside the selected apps: clicking begins at the next app that qualifies.</summary>
    public bool IsWaiting => IsRunning && clickingIn is null;
    bool IsAllowed => !Settings.OnlyTargets || Settings.Targets.Any(t => t.IsSameApp(foreground));

    public double Cps => CpsFor(Settings.Speed);
    public double CpsFor(Speed speed) => speed switch { Speed.Low => 2, Speed.Medium => 10, Speed.Max => 100, _ => Settings.CustomCps };

    public AppModel()
    {
        messages.AddHook((nint _, int message, nint _, nint _, ref bool _) =>
        {
            if (message == HotKeyMessage) Toggle();
            return 0;
        });
        foregroundProc = (_, _, hwnd, _, _, _, _) =>
        {
            if (Native.AppOf(hwnd) is not { } app) return;
            foreground = app;
            ForegroundOrTargetsChanged();
        };
        const uint foregroundEvent = 3;
        Native.SetWinEventHook(foregroundEvent, foregroundEvent, 0, foregroundProc, 0, 0, 0);
        countTimer.Tick += (_, _) => { ClickCount = engine.Count; Changed?.Invoke(); };
        UpdateHotKey();
    }

    /// <summary>Changes settings, saves them and applies them at once.</summary>
    public void Update(Action<Settings> change)
    {
        change(Settings);
        Settings.CustomCps = Math.Clamp(Settings.CustomCps, MinCps, MaxCps);
        Settings.Save();
        Apply();
        ForegroundOrTargetsChanged();
        Changed?.Invoke();
    }

    public void Toggle() { if (IsRunning) Stop(); else Start(); }

    void Start()
    {
        engine.ResetCount();
        ClickCount = 0;
        IsRunning = true;
        BeginIfPossible();
        if (IsWaiting)
            Notify("\uE916", "พร้อมแล้ว", Settings.OnlyTargets ? "จะเริ่มเมื่อสลับไปแอปที่เลือก" : "จะเริ่มเมื่อสลับไปแอปอื่น");
        countTimer.Start();
        Changed?.Invoke();
    }

    /// <param name="movedTo">The app the user switched to, when that is why clicking stops.</param>
    public void Stop(TargetApp? movedTo = null)
    {
        if (!IsRunning) return;
        engine.Stop();
        countTimer.Stop();
        ClickCount = engine.Count;
        IsRunning = false;
        clickingIn = null;
        UpdateHotKey();
        var total = $"คลิกไป {ClickCount:N0} ครั้ง";
        if (movedTo is null) Notify("\uE71A", "หยุดแล้ว", total);
        else Notify("\uE71A", "หยุดอัตโนมัติ", $"ย้ายไป {movedTo.Name} · {total}");
        Changed?.Invoke();
    }

    void BeginIfPossible()
    {
        if (!IsAllowed || foreground is null || foreground.IsSameApp(self)) return;
        clickingIn = foreground;
        Apply();
        Notify("\uE962", "เริ่มคลิกแล้ว", $"{Cps:0.##} ครั้ง/วินาที · กด {Settings.Shortcut.Display} เพื่อหยุด");
        Changed?.Invoke();
    }

    /// <summary>Restarts the engine with the current settings.</summary>
    void Apply()
    {
        if (clickingIn is not null) engine.Start(Cps, Settings.Button, Settings.IsDouble);
    }

    void ForegroundOrTargetsChanged()
    {
        if (IsWaiting) BeginIfPossible();
        else if (IsRunning && (!clickingIn!.IsSameApp(foreground) || !IsAllowed)) Stop(foreground);
        UpdateHotKey();
    }

    void Notify(string glyph, string title, string detail) => Notified?.Invoke(new Notice(glyph, title, detail));

    // Shortcut

    public void BeginRecording()
    {
        Stop();
        ShortcutError = null;
        IsRecording = true;
        UpdateHotKey();
        Changed?.Invoke();
    }

    public void EndRecording()
    {
        if (!IsRecording) return;
        IsRecording = false;
        UpdateHotKey();
        Changed?.Invoke();
    }

    public void Record(Shortcut? shortcut)
    {
        if (shortcut is null)
        {
            ShortcutError = "ต้องมี Ctrl, Alt หรือ Win ร่วมด้วย";
            Changed?.Invoke();
            return;
        }
        ShortcutError = null;
        if (Register(shortcut)) Update(s => s.Shortcut = shortcut);
        else ShortcutError = InUse(shortcut);
        EndRecording();
    }

    static string InUse(Shortcut shortcut) => $"ใช้ {shortcut.Display} ไม่ได้ ลองปุ่มอื่น";

    /// <summary>
    /// Outside the selected apps the shortcut is released, so other apps receive the key themselves.
    /// While running it stays registered everywhere, so clicking can always be stopped.
    /// </summary>
    void UpdateHotKey()
    {
        Native.UnregisterHotKey(messages.Handle, 1);
        var wanted = !IsRecording && (IsAllowed || IsRunning || self.IsSameApp(foreground));
        if (wanted && !Register(Settings.Shortcut)) ShortcutError = InUse(Settings.Shortcut);
    }

    bool Register(Shortcut shortcut)
    {
        const uint noRepeat = 0x4000;
        Native.UnregisterHotKey(messages.Handle, 1);
        return Native.RegisterHotKey(messages.Handle, 1, shortcut.Modifiers | noRepeat, shortcut.Key);
    }
}
