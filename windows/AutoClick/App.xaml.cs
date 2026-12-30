using System.Windows;
using Forms = System.Windows.Forms;

namespace AutoClick;

public partial class App : Application
{
    [STAThread]
    static void Main()
    {
        // A second launch only brings the first one's window forward.
        using var show = new EventWaitHandle(false, EventResetMode.AutoReset, "AutoClick.ShowWindow", out var isFirst);
        if (!isFirst)
        {
            show.Set();
            return;
        }
        var app = new App();
        app.InitializeComponent();
        app.Startup += (_, _) => app.Begin(show);
        app.Run();
    }

    void Begin(EventWaitHandle show)
    {
        var model = new AppModel();
        var notice = new NoticeWindow();
        notice.Show(); // Invisible, but already drawn when the first message comes.
        model.Notified += notice.Show;

        var window = new MainWindow(model);
        window.Present();
        ThreadPool.RegisterWaitForSingleObject(show, (_, _) => Dispatcher.BeginInvoke(window.Present), null, -1, false);

        // Closing the window keeps the app and its shortcut alive in the tray.
        var toggle = new Forms.ToolStripMenuItem("เริ่มคลิก", null, (_, _) => model.Toggle());
        var menu = new Forms.ContextMenuStrip();
        menu.Items.Add(toggle);
        menu.Items.Add("แสดงหน้าต่าง", null, (_, _) => window.Present());
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add("ออกจาก AutoClick", null, (_, _) => Shutdown());
        using var icon = GetResourceStream(new Uri("AutoClick.ico", UriKind.Relative)).Stream;
        var tray = new Forms.NotifyIcon { Icon = new System.Drawing.Icon(icon), Text = "AutoClick", ContextMenuStrip = menu, Visible = true };
        tray.MouseClick += (_, e) => { if (e.Button == Forms.MouseButtons.Left) window.Present(); };
        model.Changed += () => toggle.Text = model.IsRunning ? "หยุด" : "เริ่มคลิก";
        Exit += (_, _) =>
        {
            model.Stop();
            tray.Dispose();
        };
    }
}
