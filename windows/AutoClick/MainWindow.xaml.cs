using System.Diagnostics;
using System.Globalization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;

namespace AutoClick;

partial class MainWindow : Window
{
    readonly AppModel model;
    bool refreshing;

    public MainWindow(AppModel model)
    {
        this.model = model;
        InitializeComponent();

        SpeedPicker.Selected += i => model.Update(s => s.Speed = (Speed)i);
        ButtonPicker.Selected += i => model.Update(s => s.Button = (ClickButton)i);
        DoublePicker.Selected += i => model.Update(s => s.IsDouble = i == 1);
        TargetPicker.Selected += i => model.Update(s => s.OnlyTargets = i == 1);

        // Log scale: slow rates get as much slider travel as fast ones.
        CustomSlider.Minimum = Math.Log10(AppModel.MinCps);
        CustomSlider.Maximum = Math.Log10(AppModel.MaxCps);
        CustomSlider.ValueChanged += (_, e) =>
        {
            if (refreshing) return;
            var value = Math.Pow(10, e.NewValue);
            model.Update(s => s.CustomCps = Math.Round(value, value >= 10 ? 0 : value >= 1 ? 1 : 2));
        };
        CustomBox.LostKeyboardFocus += (_, _) => CommitCustom();
        CustomBox.KeyDown += (_, e) => { if (e.Key == Key.Enter) CommitCustom(); };

        ShortcutButton.Click += (_, _) => { if (model.IsRecording) model.EndRecording(); else model.BeginRecording(); };
        PreviewKeyDown += RecordKey;
        Deactivated += (_, _) => model.EndRecording();
        AddButton.Click += (_, _) => ShowAddMenu();
        StartButton.Click += (_, _) => model.Toggle();

        Closing += (_, e) =>
        {
            e.Cancel = true;
            Hide();
        };
        model.Changed += Refresh;
        Refresh();
    }

    public void Present()
    {
        Show();
        WindowState = WindowState.Normal;
        Activate();
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        var source = (HwndSource)PresentationSource.FromVisual(this);
        // Our own clicks never press anything in this window.
        source.AddHook((nint _, int message, nint _, nint _, ref bool handled) =>
        {
            if (message is >= 0x0201 and <= 0x0209 && Native.GetMessageExtraInfo() == ClickEngine.Tag) handled = true;
            return 0;
        });
    }

    protected override void OnContentRendered(EventArgs e)
    {
        base.OnContentRendered(e);
        // Windows 11 22H2 and later: blur what is behind the window instead of the plain theme backdrop.
        if (!OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22621)) return;
        const int systemBackdrop = 38, acrylic = 3;
        Native.DwmSetWindowAttribute(new WindowInteropHelper(this).Handle, systemBackdrop, acrylic, sizeof(int));
    }

    void Refresh()
    {
        refreshing = true;
        var settings = model.Settings;
        Readout.Text = model.IsRunning ? model.ClickCount.ToString("N0") : model.Cps.ToString("0.##");
        Caption.Text = model.IsWaiting ? "พร้อมแล้ว · จะเริ่มเมื่อสลับไปแอปที่จะคลิก"
            : model.IsRunning ? $"คลิกแล้ว · {model.Cps:0.##} ครั้ง/วินาที" : "ครั้งต่อวินาที";

        SpeedPicker.Index = (int)settings.Speed;
        foreach (var speed in Enum.GetValues<Speed>())
        {
            var button = SpeedPicker.Buttons[(int)speed];
            AutomationProperties.SetName(button, $"ความเร็ว{button.Content} {model.CpsFor(speed):0.##} ครั้งต่อวินาที");
        }
        ButtonPicker.Index = (int)settings.Button;
        DoublePicker.Index = settings.IsDouble ? 1 : 0;
        TargetPicker.Index = settings.OnlyTargets ? 1 : 0;

        CustomPanel.Visibility = Shown(settings.Speed == Speed.Custom);
        CustomSlider.Value = Math.Log10(settings.CustomCps);
        if (!CustomBox.IsKeyboardFocused) CustomBox.Text = settings.CustomCps.ToString("0.##", CultureInfo.InvariantCulture);
        var interval = 1 / settings.CustomCps;
        IntervalText.Text = $"ห่างกัน {(interval >= 1 ? $"{interval:0.##} วินาที" : $"{interval * 1000:0.#} ms")} · ตั้งได้ 0.1 ถึง 200";

        ShortcutButton.Content = model.IsRecording ? "กดปุ่มที่ต้องการ…" : settings.Shortcut.Display;
        ShortcutErrorText.Text = model.ShortcutError;
        ShortcutErrorText.Visibility = Shown(model.ShortcutError is not null);

        TargetPanel.Visibility = Shown(settings.OnlyTargets);
        NoTargets.Visibility = Shown(settings.Targets.Count == 0);
        if (TargetList.Children.Count != settings.Targets.Count) FillTargets();

        StartText.Text = model.IsRunning ? "หยุด" : "เริ่มคลิก";
        StartShortcut.Text = settings.Shortcut.Display;
        if (model.IsRunning)
        {
            StartButton.Background = new SolidColorBrush(Color.FromRgb(0xC4, 0x2B, 0x1C));
            StartButton.Foreground = Brushes.White;
        }
        else
        {
            StartButton.ClearValue(BackgroundProperty);
            StartButton.ClearValue(ForegroundProperty);
        }
        refreshing = false;
    }

    static Visibility Shown(bool visible) => visible ? Visibility.Visible : Visibility.Collapsed;

    void CommitCustom()
    {
        if (double.TryParse(CustomBox.Text.Replace(',', '.'), CultureInfo.InvariantCulture, out var cps))
            model.Update(s => s.CustomCps = cps);
        CustomBox.Text = model.Settings.CustomCps.ToString("0.##", CultureInfo.InvariantCulture);
    }

    void RecordKey(object sender, KeyEventArgs e)
    {
        if (!model.IsRecording) return;
        e.Handled = true;
        var key = e.Key switch { Key.System => e.SystemKey, Key.ImeProcessed => e.ImeProcessedKey, _ => e.Key };
        if (key is Key.LeftCtrl or Key.RightCtrl or Key.LeftAlt or Key.RightAlt or Key.LeftShift or Key.RightShift or Key.LWin or Key.RWin) return;
        if (key == Key.Escape && Keyboard.Modifiers == ModifierKeys.None) model.EndRecording();
        else model.Record(Shortcut.From(key, Keyboard.Modifiers));
    }

    // Selected apps

    void FillTargets()
    {
        TargetList.Children.Clear();
        foreach (var app in model.Settings.Targets)
        {
            var remove = new Button { Content = "ลบ" };
            AutomationProperties.SetName(remove, $"ลบ {app.Name}");
            remove.Click += (_, _) => model.Update(s => s.Targets.Remove(app));
            DockPanel.SetDock(remove, Dock.Right);
            TargetList.Children.Add(new DockPanel
            {
                Margin = new(0, 0, 4, 6),
                Children = { remove, new TextBlock { Text = app.Name, ToolTip = app.Path, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center } },
            });
        }
    }

    void Add(TargetApp app)
    {
        if (!model.Settings.Targets.Any(t => t.IsSameApp(app))) model.Update(s => s.Targets.Add(app));
    }

    void ShowAddMenu()
    {
        var menu = new ContextMenu { PlacementTarget = AddButton };
        var open = Process.GetProcesses()
            .Where(p => p.MainWindowHandle != 0 && p.Id != Environment.ProcessId)
            .Select(p => Native.AppOf(p.MainWindowHandle))
            .OfType<TargetApp>()
            .Where(a => !a.Path.StartsWith("pid:") && !model.Settings.Targets.Any(t => t.IsSameApp(a)))
            .DistinctBy(a => a.Path.ToLowerInvariant())
            .OrderBy(a => a.Name, StringComparer.CurrentCultureIgnoreCase);
        foreach (var app in open)
        {
            var item = new MenuItem { Header = new TextBlock { Text = app.Name } };
            item.Click += (_, _) => Add(app);
            menu.Items.Add(item);
        }
        menu.Items.Add(new Separator());
        var browse = new MenuItem { Header = "เลือกจากเครื่อง…" };
        browse.Click += (_, _) =>
        {
            var dialog = new Microsoft.Win32.OpenFileDialog { Filter = "แอป (*.exe)|*.exe", Multiselect = true };
            if (dialog.ShowDialog(this) != true) return;
            foreach (var path in dialog.FileNames) Add(Native.AppAt(path));
        };
        menu.Items.Add(browse);
        menu.IsOpen = true;
    }
}
