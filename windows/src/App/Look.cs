using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using Cornice.Core;
using Kit;

namespace Cornice;

/// The palette on glass. Text follows light and dark; icons and the active desktop take the theme's colours.
sealed record Look(Palette Palette, bool Dark, bool Glass)
{
    public static Look Now => new(ThemeService.Palette, Theme.Dark, Theme.Glass);
    static readonly Dictionary<Color, SolidColorBrush> made = new();
    public static SolidColorBrush Brush(Color c) { if (!made.TryGetValue(c, out var b)) { if (made.Count > 500) made.Clear(); made[c] = b = new SolidColorBrush(c); b.Freeze(); } return b; }
    public static Color Rgb(uint c, double alpha = 1) => Color.FromArgb((byte)Math.Round(alpha * 255), (byte)(c >> 16), (byte)(c >> 8), (byte)c);
    Brush Readable(uint c) => Brush(Rgb(Dark ? c : Core.Rgb.Dark(c)));
    public Brush Icon => Readable(Palette.Icon); public Brush Accent => Readable(Palette.Accent); public Brush Critical => Readable(Palette.Critical);
    public Brush Highlight => Brush(Rgb(Palette.Highlight)); public Brush OnHighlight => Brush(Rgb(Palette.OnHighlight));
    /// Around the highlight: some are pale, and would be lost on light glass.
    public Brush? Edge => Dark ? null : Brush(Rgb(Ink, 0.3));
    public Brush Of(Level l) => l switch { Level.Warning => Readable(Palette.Warning), Level.Critical => Critical, _ => Icon };
    uint Ink => Dark ? 0xffffffu : 0x16181fu;
    public Brush Text => Brush(Rgb(Ink)); public Brush Soft => Brush(Rgb(Ink, Dark ? 0.72 : 0.68)); public Brush Wash(double a) => Brush(Rgb(Ink, a));
    /// Some of the theme's dark tone in the glass, because light text is hard to read over a light wallpaper.
    public Brush Pill => Brush(Dark ? Rgb(Palette.Pill, Glass ? 0.66 : 1) : Rgb(0xffffff, Glass ? 0.74 : 1));
    public Brush Card => Brush(Dark ? Rgb(Palette.Pill, Glass ? 0.62 : 1) : Rgb(0xffffff, Glass ? 0.5 : 1));
    public Brush Rim => Brush(Dark ? Rgb(0xffffff, 0.2) : Rgb(0x000000, 0.1));
}

static class Draw
{
    static readonly Dictionary<string, Geometry> shapes = new();
    static Geometry Shape(string path) { if (!shapes.TryGetValue(path, out var g)) { g = Geometry.Parse(path); g.Freeze(); shapes[path] = g; } return g; }
    /// A symbol from `Icons`, or a filled shape.
    public static FrameworkElement Icon(string name, Brush brush, double size = 17, string? filled = null)
    {
        var c = new Canvas { Width = 24, Height = 24 };
        if (Icons.All.TryGetValue(name, out var path)) c.Children.Add(new Path { Data = Shape(path), Stroke = brush, StrokeThickness = 1.8, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round });
        if (filled != null) c.Children.Add(new Path { Data = Shape(filled), Fill = brush });
        return new Viewbox { Width = size, Height = size, Child = c, VerticalAlignment = VerticalAlignment.Center, IsHitTestVisible = false };
    }
    public static TextBlock Text(string s, Brush brush, double size = 13, bool strong = false) => new()
    {
        Text = s, Foreground = brush, FontSize = size, FontFamily = Ui.Font, FontWeight = strong ? FontWeights.SemiBold : FontWeights.Medium, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis,
    };
    /// A symbol and a word: what most pills are made of.
    public static FrameworkElement Label(string icon, string? text, Brush tint, Look look) => text == null ? Icon(icon, tint) : Ui.Line(6, Icon(icon, tint), Whole(Text(text, look.Text)));
    static TextBlock Whole(TextBlock t) { t.TextTrimming = TextTrimming.None; return t; }
}

/// A button without a look of its own: a rounded shape that gets lighter under the pointer. It never takes the keyboard.
sealed class Pad : Button
{
    static readonly ControlTemplate bare = Bare();
    static ControlTemplate Bare() { var t = new ControlTemplate(typeof(Pad)) { VisualTree = new FrameworkElementFactory(typeof(ContentPresenter)) }; t.Seal(); return t; }
    readonly Border skin, wash; readonly Border slot = new(); readonly ScaleTransform scale = new(1, 1);
    public Pad(string id, double height, bool lively = true)
    {
        Template = bare; Focusable = false; Height = height; Padding = new Thickness(0); MinWidth = 0; MinHeight = 0; Margin = new Thickness(0); AutomationProperties.SetAutomationId(this, id);
        skin = new Border { CornerRadius = new CornerRadius(height / 2) }; wash = new Border { CornerRadius = new CornerRadius(height / 2), Opacity = 0, IsHitTestVisible = false };
        slot.RenderTransform = scale; slot.RenderTransformOrigin = new Point(0.5, 0.5);
        var g = new Grid { Background = Brushes.Transparent }; g.Children.Add(skin); g.Children.Add(wash); g.Children.Add(slot); Content = g; if (!lively) return;
        MouseEnter += (_, _) => Fade(wash, OpacityProperty, 0.09, 160); MouseLeave += (_, _) => Fade(wash, OpacityProperty, 0, 160);
        PreviewMouseLeftButtonDown += (_, _) => { Fade(wash, OpacityProperty, 0.18, 70); Squeeze(0.95, 70); }; PreviewMouseLeftButtonUp += (_, _) => { Fade(wash, OpacityProperty, IsMouseOver ? 0.09 : 0, 200); Squeeze(1, 200); };
        MouseLeave += (_, _) => Squeeze(1, 200);
    }
    void Squeeze(double to, int ms) { if (Theme.Still) return; Fade(scale, ScaleTransform.ScaleXProperty, to, ms); Fade(scale, ScaleTransform.ScaleYProperty, to, ms); }
    static void Fade(IAnimatable e, DependencyProperty p, double to, int ms) => e.BeginAnimation(p, new DoubleAnimation(to, TimeSpan.FromMilliseconds(Theme.Still ? 0 : ms)) { EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut } });
    public void Fill(UIElement content, Thickness inset, Brush? back, Brush wash, Brush? rim = null)
    {
        slot.Child = content; slot.Padding = inset; skin.Background = back; skin.BorderBrush = rim; skin.BorderThickness = new Thickness(rim == null ? 0 : 1); this.wash.Background = wash;
        // A new inside doesn't tell the parts around it before the next layout, and until then they would answer with their old size.
        for (DependencyObject? x = slot; x is UIElement u; x = x == this ? null : VisualTreeHelper.GetParent(x)) u.InvalidateMeasure();
    }
}
