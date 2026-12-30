using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using Cornice.Core;
using Kit;
using Windows.Devices.Radios;

namespace Cornice;

/// One pill. `Says` is what it shows, in words, for screen readers; null hides the pill. It is drawn again when that changes.
sealed record Widget(string Id, string Name, string Icon, bool Right, Func<string?> Says, Func<Look, UIElement> Face)
{
    /// Who leaves first when the screen is too narrow. 0 always stays.
    public int Rank { get; init; }
    public bool Shrinks { get; init; }
    /// The face has several buttons of its own.
    public bool Parts { get; init; }
    public Action? Click { get; init; }
    /// The card under the pill, what it depends on, and what to do while it is open.
    public Func<Look, UIElement>? Card { get; init; }
    public Func<string> CardSays { get; init; } = () => "";
    public Action? Opened { get; init; }
}

static class Widgets
{
    /// In the order they appear, left to right.
    public static readonly IReadOnlyList<Widget> All = [
        new("desktops", "Desktops", "desktops", false, () => string.Join("|", Spaces.All.Select(d => $"{d.Title}{(d.Active ? "*" : "")} {string.Join(",", d.Programs.Select(p => p.Key))}")), DesktopsFace) { Parts = true },
        new("title", "Window title", "window", false, () => Front.Title, TitleFace) { Rank = 4, Shrinks = true },
        new("weather", "Weather", "wind", false, () => Online.Weather is { } w ? $"{w.Direction} {w.Wind} km/h" : null, l => Draw.Label("wind", $"{Online.Weather!.Direction} {Online.Weather.Wind} km/h", l.Icon, l)) { Rank = 5, Card = WeatherCard, CardSays = () => $"{Online.Weather}{Online.Place}" },
        new("github", "Open pull requests", "branch", false, () => Program.Store.State.GithubOrg.Length > 0 ? Online.Requests?.ToString() : null, l => Draw.Label("branch", $"{Online.Requests}", Online.Requests > 0 ? l.Accent : l.Icon, l)) { Rank = 6, Click = () => { var o = Program.Store.State.GithubOrg; if (GitHub.Valid(o)) Open.Target($"https://github.com/orgs/{o}/pulls"); } },
        new("stats", "System", "cpu", true, () => $"memory {Stats.Memory?.Text ?? "unknown"}, processor {(Stats.Cpu is { } c ? $"{c}%" : "unknown")}", StatsFace) { Rank = 1, Click = () => Open.Target(System.IO.Path.Combine(Environment.SystemDirectory, "Taskmgr.exe")) },
        new("date", "Date", "calendar", true, () => Clock.Date(Sample.Time), l => Draw.Label("calendar", Clock.Date(Sample.Time), l.Icon, l)) { Rank = 2, Click = () => Native.Press(0x5B, 0x4E) }, // Win+N: the calendar of Windows
        new("time", "Time", "clock", true, Now, l => Draw.Label("clock", Now(), l.Icon, l)),
        new("network", "Network", "wifi", true, () => $"{NetworkFace().Text}{(Net.Now.Kind == Net.Kind.Wired ? ", by cable" : "")}", l => { var (icon, text) = NetworkFace(); return Draw.Label(icon, text, icon == "wifi-off" ? l.Critical : l.Icon, l); }) { Rank = 3, Card = NetworkCard, CardSays = () => Net.Now.ToString(), Opened = Net.Read },
        new("battery", "Battery", "battery", true, () => Stats.Battery is { } b ? $"{b.Percent}%{(b.Plugged ? ", plugged in" : "")}" : null, l => Ui.Line(6, BatteryIcon(l), Draw.Text($"{Stats.Battery!.Percent}%", l.Text))) { Card = BatteryCard, CardSays = () => $"{Stats.Battery}", Opened = Stats.ReadBattery },
        new("controls", "Controls", "controls", true, () => "", l => Draw.Icon("controls", l.Icon)) { Card = ControlsCard, CardSays = () => $"{Controls.Wifi}{Controls.Bluetooth}{Controls.Awake}{Controls.Volume}{Controls.Brightness}", Opened = Controls.Read },
    ];
    static string Now() => Clock.Time(Sample.Time, Sample.On ? "h:mm tt" : System.Globalization.CultureInfo.CurrentCulture.DateTimeFormat.ShortTimePattern);

    static UIElement DesktopsFace(Look l)
    {
        var all = Ui.Line(2); void Part(string id, string name, UIElement e, double inset, Action a, Brush? back = null, double least = 24)
        {
            var p = new Pad(id, 24) { MinWidth = least, ToolTip = name, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(all.Children.Count == 0 ? 0 : 2, 0, 0, 0) }; AutomationProperties.SetName(p, name);
            p.Fill(e, new Thickness(inset, 0, inset, 0), back, l.Wash(1), back == null ? null : l.Edge); p.Click += (_, _) => { Bars.CloseCard(); a(); }; all.Children.Add(p);
        }
        Part("start", "Start", Draw.Icon("", l.Text, 16, Icons.Start), 5, () => Native.Press(0x5B));
        foreach (var d in Spaces.All)
        {
            var face = Ui.Line(4, [Draw.Text($"{d.Number}", d.Active ? l.OnHighlight : l.Soft), .. d.Icons(Spaces.All.Count).Select(Programs.Icon).OfType<ImageSource>().Select(i => { var m = new Image { Source = i, Width = 16, Height = 16, Opacity = d.Active ? 1 : 0.75 }; RenderOptions.SetBitmapScalingMode(m, BitmapScalingMode.HighQuality); return m; })]);
            face.HorizontalAlignment = HorizontalAlignment.Center;
            Part($"desktop-{d.Number}", d.Title + (d.Active ? ", the one you are on" : "") + (d.Programs.Count > 0 ? ": " + string.Join(", ", d.Programs.Select(p => p.Name)) : ""), face, 8, () => Spaces.Go(d.Id), d.Active ? l.Highlight : null, 26);
        }
        Part("task-view", "Task View", Draw.Icon("plus", l.Soft, 15), 5, () => Native.Press(0x5B, 0x09));
        return all;
    }
    static UIElement TitleFace(Look l)
    {
        var t = Draw.Text(Front.Title!, l.Text); var g = new DockPanel { LastChildFill = true, MaxWidth = 320 }; // a dock, so that a long title is cut and not the pill
        FrameworkElement i = Front.Program is { } p && Programs.Icon(p) is { } icon ? new Image { Source = icon, Width = 16, Height = 16, VerticalAlignment = VerticalAlignment.Center } : Draw.Icon("window", l.Icon); i.Margin = new Thickness(0, 0, 6, 0); RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.HighQuality);
        DockPanel.SetDock(i, Dock.Left); g.Children.Add(i); g.Children.Add(t); return g;
    }
    static UIElement StatsFace(Look l)
    {
        var cpu = Draw.Label("cpu", Stats.Cpu is { } c ? $"{c}%" : "–", l.Of(Reading.Of(Stats.Cpu ?? 0, 75, 90)), l);
        return Stats.Memory is { } m ? Ui.Line(14, Draw.Label("memory", m.Text, l.Of(Reading.Of(m.Percent, 75, 90)), l), cpu) : cpu;
    }
    static (string Icon, string Text) NetworkFace() => Net.Now switch { { Kind: Net.Kind.None } => ("wifi-off", "No network"), { Kind: Net.Kind.Wifi } n => ("wifi", n.Name ?? n.Address), var n => ("wired", n.Name ?? n.Address) };
    static FrameworkElement BatteryIcon(Look l)
    {
        var b = Stats.Battery!; double w = Math.Max(1, 11.0 * b.Percent / 100); var tint = b.Plugged ? l.Accent : b.Low ? l.Critical : l.Icon;
        return Draw.Icon("battery", tint, 20, b.Plugged ? "M11.8 8.6 l-4.4 4.2 h2.9 l-1.1 2.7 l4.4 -4.2 h-2.9 z" : FormattableString.Invariant($"M5 9.7 h{w:0.0} v4.6 h-{w:0.0} z"));
    }

    // Cards

    static UIElement Heading(string s, Look l) { var t = Draw.Text(s, l.Text, 14, strong: true); t.TextWrapping = TextWrapping.Wrap; return t; }
    static Border Rule(Look l) => new() { Height = 1, Background = l.Wash(0.14) };
    static UIElement Row(string name, string value, Look l)
    {
        var p = new DockPanel(); var v = Draw.Text(value, l.Text); DockPanel.SetDock(v, Dock.Right); p.Children.Add(v); var n = Draw.Text(name, l.Soft); n.FontWeight = FontWeights.Normal; p.Children.Add(n); return p;
    }
    static UIElement WeatherCard(Look l)
    {
        var w = Online.Weather!; var moon = Weather.Moon(Sample.Time); var words = Ui.Column(1, Heading($"{w.Temperature}°C · {w.Summary}", l)); if (Online.Place?.Name is { } n) { var t = Draw.Text(n, l.Soft, 12); t.FontWeight = FontWeights.Normal; words.Children.Add(t); }
        words.MaxWidth = 185; return Ui.Column(8, Ui.Line(10, Draw.Icon(w.Icon, l.Icon, 32), words), Rule(l), Row("Feels like", $"{w.Feels}°C", l), Row("Humidity", $"{w.Humidity}%", l), Row("UV index", w.UvText, l), Row("Gusts", $"{w.Gusts} km/h", l), Row("Sunrise", w.Sunrise, l), Row("Sunset", w.Sunset, l), Row("Moon", $"{moon.Name} {moon.Percent}%", l));
    }
    static UIElement NetworkCard(Look l) => Ui.Column(8, Heading(Net.Now.Kind == Net.Kind.Wifi ? "Wi-Fi" : "Network", l), Rule(l), Row("Address", Net.Now.Address, l), Row("Router", Net.Now.Router, l), Row("DNS", Net.Now.Dns, l));
    static UIElement BatteryCard(Look l) { var b = Stats.Battery!; return Ui.Column(8, Heading("Battery", l), Rule(l), Row("Charge", $"{b.Percent}%", l), b.Plugged ? Row("Power", "Plugged in", l) : Row("Time remaining", b.Remaining, l)); }

    static UIElement ControlsCard(Look l)
    {
        var tiles = new List<UIElement>(); void Tile(string id, string name, string icon, bool on, Action<bool> set)
        {
            var p = new Pad(id, 38) { HorizontalAlignment = HorizontalAlignment.Stretch, HorizontalContentAlignment = HorizontalAlignment.Stretch }; AutomationProperties.SetName(p, $"{name}, {(on ? "on" : "off")}"); var ink = on ? l.OnHighlight : l.Text;
            var face = Ui.Line(7, Draw.Icon(icon, ink, 18), Draw.Text(name, ink, 12.5)); face.HorizontalAlignment = HorizontalAlignment.Left; p.Fill(face, new Thickness(11, 0, 6, 0), on ? l.Highlight : l.Wash(0.09), on ? l.OnHighlight : l.Wash(1), on ? l.Edge : null); p.Click += (_, _) => { set(!on); Bars.Refresh(); }; tiles.Add(p);
        }
        if (Controls.Wifi is { } w) Tile("wifi", "Wi-Fi", w ? "wifi" : "wifi-off", w, on => Controls.Switch(RadioKind.WiFi, on));
        if (Controls.Bluetooth is { } b) Tile("bluetooth", "Bluetooth", "bluetooth", b, on => Controls.Switch(RadioKind.Bluetooth, on));
        Tile("dark", "Dark mode", "moon", l.Dark, Controls.SetDark); Tile("caffeine", "Caffeine", "cup", Controls.Awake, Controls.KeepAwake);
        var grid = new System.Windows.Controls.Primitives.UniformGrid { Columns = 2, Margin = new Thickness(-4) }; foreach (FrameworkElement t in tiles) { t.Margin = new Thickness(4); grid.Children.Add(t); }
        var all = Ui.Column(12, grid); void Add(UIElement e) { ((FrameworkElement)e).Margin = new Thickness(0, 12, 0, 0); all.Children.Add(e); }
        if (Controls.Brightness is { } light) Add(Level("Brightness", "sun", light, l, Controls.SetBrightness));
        if (Controls.Volume is { } v) Add(Level("Volume", v == 0 ? "mute" : "sound", v, l, Controls.SetVolume));
        return all;
    }
    static UIElement Level(string name, string icon, double value, Look l, Action<double> set)
    {
        var s = new Slider { Minimum = 0, Maximum = 1, Value = value, IsMoveToPointEnabled = true, LargeChange = 0.1, SmallChange = 0.02, VerticalAlignment = VerticalAlignment.Center }; AutomationProperties.SetName(s, name); AutomationProperties.SetAutomationId(s, name.ToLowerInvariant());
        foreach (var k in new[] { "SliderTrackValueFill", "SliderTrackValueFillPointerOver", "SliderTrackValueFillPressed", "SliderThumbBackground", "SliderThumbBackgroundPointerOver", "SliderThumbBackgroundPressed" }) s.Resources[k] = l.Accent;
        s.ValueChanged += (_, e) => set(e.NewValue); var p = new DockPanel(); var i = Draw.Icon(icon, l.Icon, 19); i.Margin = new Thickness(0, 0, 10, 0); DockPanel.SetDock(i, Dock.Left); p.Children.Add(i); p.Children.Add(s); return p;
    }
}
