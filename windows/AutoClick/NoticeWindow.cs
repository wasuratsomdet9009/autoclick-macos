using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace AutoClick;

/// <param name="Glyph">A Segoe icon font character.</param>
sealed record Notice(string Glyph, string Title, string Detail);

/// <summary>A small pill at the top of the screen. Clicks pass through it and it never takes focus.</summary>
sealed class NoticeWindow : Window
{
    readonly TextBlock glyph = new() { FontFamily = new("Segoe Fluent Icons, Segoe MDL2 Assets"), FontSize = 20, VerticalAlignment = VerticalAlignment.Center, Margin = new(0, 0, 14, 0) };
    readonly TextBlock title = new() { FontSize = 14, FontWeight = FontWeights.SemiBold };
    readonly TextBlock detail = new() { FontSize = 13, Opacity = 0.85 };
    readonly DispatcherTimer hide = new() { Interval = TimeSpan.FromSeconds(1.8) };

    public NoticeWindow()
    {
        ThemeMode = ThemeMode.None;
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        Foreground = Brushes.White;
        FontFamily = new("Segoe UI Variable Text, Segoe UI, Leelawadee UI");
        SizeToContent = SizeToContent.WidthAndHeight;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        ShowActivated = false;
        Topmost = true;
        Opacity = 0;
        Title = "AutoClick notice";
        Content = new Border
        {
            CornerRadius = new(28),
            Padding = new(20, 10, 26, 10),
            Background = new SolidColorBrush(Color.FromArgb(0xE0, 0x1C, 0x1C, 0x1E)),
            BorderThickness = new(1),
            BorderBrush = new LinearGradientBrush(Color.FromArgb(0x80, 255, 255, 255), Color.FromArgb(0x20, 255, 255, 255), 90),
            Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { glyph, new StackPanel { Children = { title, detail } } } },
        };
        hide.Tick += (_, _) =>
        {
            hide.Stop();
            BeginAnimation(OpacityProperty, new DoubleAnimation(0, TimeSpan.FromMilliseconds(250)));
        };
        SourceInitialized += (_, _) =>
        {
            const int exStyle = -20;
            const nint transparent = 0x20, toolWindow = 0x80, noActivate = 0x08000000;
            var hwnd = new WindowInteropHelper(this).Handle;
            Native.SetWindowLong(hwnd, exStyle, Native.GetWindowLong(hwnd, exStyle) | transparent | toolWindow | noActivate);
        };
    }

    public void Show(Notice notice)
    {
        glyph.Text = notice.Glyph;
        title.Text = notice.Title;
        detail.Text = notice.Detail;
        UpdateLayout();

        var area = System.Windows.Forms.Screen.FromPoint(System.Windows.Forms.Cursor.Position).WorkingArea;
        var width = (int)(ActualWidth * VisualTreeHelper.GetDpi(this).DpiScaleX);
        const uint noSize = 1, noActivate = 0x10;
        const nint topmost = -1;
        Native.SetWindowPos(new WindowInteropHelper(this).Handle, topmost, area.Left + (area.Width - width) / 2, area.Top + 16, 0, 0, noSize | noActivate);

        // No fade-in: it has to appear the moment the shortcut is pressed.
        BeginAnimation(OpacityProperty, null);
        Opacity = 1;
        hide.Stop();
        hide.Start();
    }
}
