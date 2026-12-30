using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace AutoClick;

/// <summary>A row of equal choices on a plain track, with a glass thumb that slides to the selected one.</summary>
public sealed class Segments : Border
{
    readonly Grid grid = new();
    readonly TranslateTransform offset = new();
    readonly Border thumb;
    readonly List<RadioButton> buttons = [];
    int index;

    public event Action<int>? Selected;

    public Segments()
    {
        SetResourceReference(BackgroundProperty, "ControlFillColorDefaultBrush");
        Padding = new(3);
        thumb = new Border
        {
            HorizontalAlignment = HorizontalAlignment.Left,
            RenderTransform = offset,
            BorderThickness = new(1),
            BorderBrush = new LinearGradientBrush(Color.FromArgb(0x90, 255, 255, 255), Color.FromArgb(0x18, 255, 255, 255), 90),
        };
        thumb.SetResourceReference(Border.BackgroundProperty, "AccentFillColorDefaultBrush");
        grid.Children.Add(thumb);
        Child = grid;
        SizeChanged += (_, _) => Place(animate: false);
    }

    /// <summary>Titles separated by "|".</summary>
    public string Titles
    {
        set
        {
            foreach (var title in value.Split('|'))
            {
                var at = buttons.Count;
                var button = new RadioButton { Content = title, Style = (Style)Application.Current.FindResource("SegmentStyle") };
                button.Click += (_, _) => Selected?.Invoke(at);
                Grid.SetColumn(button, at);
                grid.ColumnDefinitions.Add(new());
                grid.Children.Add(button);
                buttons.Add(button);
            }
        }
    }

    public IReadOnlyList<RadioButton> Buttons => buttons;

    public int Index
    {
        set
        {
            var moved = index != value;
            index = value;
            for (var i = 0; i < buttons.Count; i++) buttons[i].IsChecked = i == value;
            if (moved) Place(animate: SystemParameters.ClientAreaAnimation);
        }
    }

    void Place(bool animate)
    {
        if (grid.ActualWidth == 0) return;
        CornerRadius = new(ActualHeight / 2);
        thumb.CornerRadius = new(grid.ActualHeight / 2);
        Grid.SetColumnSpan(thumb, buttons.Count);
        thumb.Width = grid.ActualWidth / buttons.Count;
        var x = thumb.Width * index;
        offset.BeginAnimation(TranslateTransform.XProperty, animate
            ? new DoubleAnimation(x, TimeSpan.FromMilliseconds(260)) { EasingFunction = new CubicEase() }
            : null);
        if (!animate) offset.X = x;
    }
}
