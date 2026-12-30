// Drives the real AutoClick.exe with real keyboard and mouse input. Meant for CI: it takes over the desktop.
// Usage: SmokeTest <AutoClick.exe> <screenshot folder>
using System.Diagnostics;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

static class Program
{
    static readonly string SettingsPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "AutoClick", "settings.json");
    static string exe = "", shots = "";
    static int clicks, failures;
    static bool ctrlClicks;
    static Form target = null!;

    [DllImport("user32")] static extern void keybd_event(byte key, byte scan, uint flags, nint extra);
    [DllImport("user32")] static extern void mouse_event(uint flags, int x, int y, uint data, nint extra);
    [DllImport("user32")] static extern bool SetForegroundWindow(nint hwnd);
    [DllImport("user32")] static extern nint GetForegroundWindow();
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetWindowText(nint hwnd, char[] text, int max);

    [STAThread]
    static int Main(string[] args)
    {
        (exe, shots) = (Path.GetFullPath(args[0]), Path.GetFullPath(args[1]));
        Directory.CreateDirectory(shots);
        ApplicationConfiguration.Initialize();

        // The window that gets clicked. It counts what actually arrives.
        target = new Form { Text = "Click target", StartPosition = FormStartPosition.Manual, Bounds = new(20, 420, 300, 260), TopMost = true };
        target.MouseDown += (_, _) => { clicks++; ctrlClicks |= Control.ModifierKeys != Keys.None; };
        target.Show();

        using (var app = Launch("""{"Speed":3,"CustomCps":20}""")) { Shot("1-custom-speed"); app.Kill(); app.WaitForExit(); }

        using (var app = Launch("""{"Speed":1}"""))
        {
            Focus(target);
            Shortcut();
            Shot("2-started");
            Check("10 per second reaches the window", Rate(2), 9, 11);
            Check("first clicks are plain, not Ctrl+click", ctrlClicks ? 1 : 0, 0, 0);
            Shortcut();
            Check("shortcut stops it", Rate(1), 0, 0);
            Shot("3-stopped");

            Shortcut();
            Pump(0.5);
            using var other = Process.Start("charmap.exe");
            WaitForForeground("Character Map");
            Shot("4-switched-away");
            Aim(target);
            Check("switching to another app stops it", Rate(1), 0, 0);
            Focus(target);
            Check("coming back does not restart it", Rate(1), 0, 0);
            other.Kill();
            app.Kill();
            app.WaitForExit();
        }

        foreach (var (cps, low, high) in new[] { (100, 95, 105), (200, 190, 210) })
        {
            using var app = Launch($$"""{"Speed":3,"CustomCps":{{cps}}}""");
            Focus(target);
            Shortcut();
            Check($"{cps} per second", Rate(2), low, high);
            Shortcut();
            Check("stopped", Rate(0.5), 0, 0);
            app.Kill();
            app.WaitForExit();
        }

        using (var app = Launch("""{"Speed":1,"OnlyTargets":true,"Targets":[{"Path":"C:\\Windows\\System32\\charmap.exe","Name":"Character Map"}]}"""))
        {
            Shot("5-selected-apps");
            Focus(target);
            Shortcut();
            Check("not a selected app: no clicks", Rate(1), 0, 0);
            app.Kill();
            app.WaitForExit();
        }

        var self = Environment.ProcessPath!.Replace("\\", "\\\\");
        using (var app = Launch($$"""{"Speed":1,"OnlyTargets":true,"Targets":[{"Path":"{{self}}","Name":"Click target"}]}"""))
        {
            Focus(target);
            Shortcut();
            Check("selected app: clicks", Rate(2), 9, 11);
            Shortcut();
            app.Kill();
            app.WaitForExit();
        }

        Console.WriteLine(failures == 0 ? "All passed" : $"{failures} failed");
        return failures == 0 ? 0 : 1;
    }

    static Process Launch(string settings)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(SettingsPath)!);
        File.WriteAllText(SettingsPath, settings);
        var app = Process.Start(exe);
        var clock = Stopwatch.StartNew();
        while (app.MainWindowHandle == 0 && clock.Elapsed.TotalSeconds < 30)
        {
            if (app.HasExited) throw new Exception($"AutoClick exited with code {app.ExitCode}");
            Pump(0.1);
            app.Refresh();
        }
        Console.WriteLine($"-- started in {clock.ElapsedMilliseconds} ms with {settings}");
        Pump(1.5);
        return app;
    }

    static void Check(string name, double value, double low, double high)
    {
        var ok = value >= low && value <= high;
        if (!ok) failures++;
        Console.WriteLine($"{(ok ? "ok  " : "FAIL")} {name}: {value:0.0} (expected {low} to {high})");
    }

    /// <summary>Clicks per second that arrive at the target.</summary>
    static double Rate(double seconds)
    {
        Pump(0.2);
        clicks = 0;
        var clock = Stopwatch.StartNew();
        Pump(seconds);
        return clicks / clock.Elapsed.TotalSeconds;
    }

    static void Pump(double seconds)
    {
        var clock = Stopwatch.StartNew();
        while (clock.Elapsed.TotalSeconds < seconds) { Application.DoEvents(); Thread.Sleep(1); }
    }

    static void Aim(Form form) => Cursor.Position = new(form.Left + form.Width / 2, form.Top + form.Height / 2);

    /// <summary>A real click brings the window forward, as a user would.</summary>
    static void Focus(Form form)
    {
        Aim(form);
        mouse_event(2, 0, 0, 0, 0);
        mouse_event(4, 0, 0, 0, 0);
        Pump(0.5);
        SetForegroundWindow(form.Handle);
        Pump(0.3);
        if (GetForegroundWindow() != form.Handle) throw new Exception("Could not focus the target window");
        ctrlClicks = false;
    }

    static void WaitForForeground(string title)
    {
        var clock = Stopwatch.StartNew();
        var text = new char[256];
        while (new string(text, 0, GetWindowText(GetForegroundWindow(), text, text.Length)) != title)
        {
            if (clock.Elapsed.TotalSeconds > 10) throw new Exception($"{title} did not come to the front");
            Pump(0.02);
        }
        Pump(0.3);
    }

    /// <summary>Ctrl+Alt+C, held for 150 ms like a person would.</summary>
    static void Shortcut()
    {
        byte[] keys = [0x11, 0x12, (byte)'C'];
        foreach (var key in keys) keybd_event(key, 0, 0, 0);
        Pump(0.15);
        foreach (var key in keys.Reverse()) keybd_event(key, 0, 2, 0);
        Pump(0.1);
    }

    static void Shot(string name)
    {
        var area = Screen.PrimaryScreen!.Bounds;
        using var image = new Bitmap(area.Width, area.Height);
        using (var graphics = Graphics.FromImage(image)) graphics.CopyFromScreen(area.Location, Point.Empty, area.Size);
        image.Save(Path.Combine(shots, name + ".png"), ImageFormat.Png);
    }
}
