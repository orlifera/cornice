using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using Cornice.Core;
using Kit;

namespace Cornice;

/// The pills of one display, without the window around them.
sealed class BarView : Canvas
{
    readonly Rectangle glass = new() { IsHitTestVisible = false }; readonly GeometryGroup shape = new() { FillRule = FillRule.Nonzero };
    readonly Dictionary<string, (Pad Pill, string Drawn, double Wide)> pills = new(); readonly Action<Widget, BarView> open; Look? drawn;
    public Dictionary<string, (double X, double Width)> At { get; private set; } = new();
    public BarView(Action<Widget, BarView> open) { this.open = open; glass.Clip = shape; Children.Add(glass); UseLayoutRounding = true; }

    public void Update(Look look, double width, Brush? behind)
    {
        bool change = drawn != look || Width != width || !ReferenceEquals(glass.Fill, behind); drawn = look; Width = width; Height = Layout.Height; glass.Width = width; glass.Height = Layout.Height; glass.Fill = behind; glass.Visibility = look.Glass ? Visibility.Visible : Visibility.Collapsed;
        foreach (var w in Widgets.All)
        {
            var says = Program.Store.State.Hidden.Contains(w.Id) ? null : w.Says();
            if (says == null) { if (pills.Remove(w.Id, out var gone)) { Children.Remove(gone.Pill); change = true; } continue; }
            var key = $"{look.GetHashCode()} {says}"; if (pills.TryGetValue(w.Id, out var p) && p.Drawn == key) continue;
            var pill = p.Pill ?? Make(w); if (pill.Visibility != Visibility.Visible) { pill.Visibility = Visibility.Visible; change = true; } // hidden ones have no size
            pill.Fill(w.Face(look), w.Parts ? new Thickness(4, 0, 4, 0) : new Thickness(11, 0, 11, 0), look.Pill, look.Wash(1), look.Rim);
            AutomationProperties.SetName(pill, says.Length == 0 || w.Parts ? w.Name : $"{w.Name}: {says}"); pill.ToolTip = w.Parts ? null : w.Id == "title" ? says : w.Name;
            pill.Width = double.NaN; pill.Measure(new Size(double.PositiveInfinity, Layout.Pill)); double wide = Math.Ceiling(pill.DesiredSize.Width) + (w.Shrinks ? 1 : 0); /* sizes are rounded, also down, and a title a hair too wide would end in dots */ pills[w.Id] = (pill, key, wide); change |= p.Pill == null || p.Wide != wide; pill.Width = At.TryGetValue(w.Id, out var a) ? a.Width : wide;
        }
        if (change) Arrange(width);
    }
    Pad Make(Widget w)
    {
        var p = new Pad(w.Id, Layout.Pill, !w.Parts && (w.Click ?? (object?)w.Card) != null); if (!w.Parts) p.Click += (_, _) => { if (w.Card != null) open(w, this); else { Bars.CloseCard(); w.Click?.Invoke(); } };
        SetTop(p, (Layout.Height - Layout.Pill) / 2); Children.Add(p); return p;
    }
    void Arrange(double width)
    {
        At = Layout.Place(Widgets.All.Where(w => pills.ContainsKey(w.Id)).Select(w => new Layout.Item(w.Id, pills[w.Id].Wide, w.Right, w.Rank, w.Shrinks)), width); shape.Children.Clear();
        foreach (var (id, p) in pills)
        {
            if (!At.TryGetValue(id, out var a)) { p.Pill.Visibility = Visibility.Collapsed; continue; }
            p.Pill.Visibility = Visibility.Visible; p.Pill.Width = a.Width; SetLeft(p.Pill, a.X); shape.Children.Add(new RectangleGeometry(new Rect(a.X, (Layout.Height - Layout.Pill) / 2, a.Width, Layout.Pill), Layout.Pill / 2, Layout.Pill / 2));
        }
    }
}

/// The bar of one display: a see-through window that keeps its place free and never becomes the active one.
sealed class Bar
{
    readonly Window window; readonly IntPtr handle; readonly BarView view; Native.RECT at; bool covered, closing, placing; Look? look; Brush? behind;
    public Display Display { get; private set; }
    public Bar(Display d)
    {
        Display = d; view = new(Bars.Toggle);
        window = new Window { Title = "Cornice bar", WindowStyle = WindowStyle.None, ResizeMode = ResizeMode.NoResize, AllowsTransparency = true, Background = Brushes.Transparent, ShowInTaskbar = false, ShowActivated = false, Topmost = true, Focusable = false, Left = -32000, Top = -32000, Width = 400, Height = Layout.Height, Content = view, FontFamily = Ui.Font, WindowStartupLocation = WindowStartupLocation.Manual };
        window.MouseRightButtonUp += (_, _) => Menu(); window.Closing += (_, _) => { if (!closing) Host.Quit(); }; // closed from outside: the whole app goes
        handle = new WindowInteropHelper(window).EnsureHandle(); Native.SetWindowLongPtr(handle, Native.GWL_EXSTYLE, (IntPtr)((long)Native.GetWindowLongPtr(handle, Native.GWL_EXSTYLE) | Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE));
        HwndSource.FromHwnd(handle)!.AddHook(Hear); Place(); window.Show(); Place();
    }
    IntPtr Hear(IntPtr h, int message, IntPtr w, IntPtr l, ref bool handled)
    {
        if (message == AppBar.Message) { if ((int)w == AppBar.PositionChanged) Later(); else if ((int)w == AppBar.FullScreen) window.Dispatcher.BeginInvoke(Bars.CheckCovered); }
        else if (message == Native.WM_MOUSEACTIVATE) { handled = true; return 3; } // take the click, leave the active window alone
        else if (message == Native.WM_ACTIVATE) AppBar.Activated(h);
        else if (message == Native.WM_WINDOWPOSCHANGED) AppBar.WindowMoved(h);
        else if (message == Native.WM_DPICHANGED) Later();
        return IntPtr.Zero;
    }
    /// Once Windows has finished what it is doing.
    void Later() { if (placing) return; placing = true; window.Dispatcher.BeginInvoke(DispatcherPriority.Background, () => { placing = false; if (!closing) Place(); }); }
    public void Place()
    {
        var now = Display.All().FirstOrDefault(x => x.Id == Display.Id); if (now == null) return; Display = now;
        at = AppBar.Place(handle, now.Bounds, (int)Math.Round(Layout.Height * now.Scale));
        Native.SetWindowPos(handle, Native.HWND_TOPMOST, at.Left, at.Top, at.Width, at.Height, Native.SWP_NOACTIVATE | Native.SWP_NOOWNERZORDER); Update(true);
    }
    public void Update(bool glass)
    {
        var l = Look.Now; if (glass || behind == null || l != look) behind = l.Glass ? Wallpaper.Strip(Display, at) : Brushes.Transparent; look = l; view.Update(l, at.Width / Display.Scale, behind);
    }
    public void Cover(bool on)
    {
        if (on == covered) return; covered = on; if (on) { Bars.CloseCard(); window.Hide(); } else { window.Show(); Native.SetWindowPos(handle, Native.HWND_TOPMOST, at.Left, at.Top, at.Width, at.Height, Native.SWP_NOACTIVATE | Native.SWP_NOOWNERZORDER); }
    }
    /// Where a pill is on the screen, in real pixels.
    public Native.RECT? Pill(BarView v, string id)
    {
        if (v != view || !view.At.TryGetValue(id, out var p)) return null; double s = Display.Scale, y = (Layout.Height - Layout.Pill) / 2;
        return new() { Left = at.Left + (int)(p.X * s), Top = at.Top + (int)(y * s), Right = at.Left + (int)((p.X + p.Width) * s), Bottom = at.Top + (int)((y + Layout.Pill) * s) };
    }
    void Menu()
    {
        Bars.CloseCard(); var m = new ContextMenu { Placement = System.Windows.Controls.Primitives.PlacementMode.MousePoint }; var before = Native.GetForegroundWindow();
        MenuItem Item(string s, Action a, bool on = false) { var i = new MenuItem { Header = s, IsChecked = on }; i.Click += (_, _) => a(); return i; }
        var themes = new MenuItem { Header = "Theme" }; foreach (var n in new[] { "auto", Palette.Tavolozza }.Concat(Palette.Names)) themes.Items.Add(Item(Palette.Title(n), () => Program.Store.Update(s => s with { Theme = n }), Program.Store.State.Theme == n));
        m.Items.Add(themes); m.Items.Add(Item("Settings…", SettingsWindow.Show)); m.Items.Add(new Separator()); m.Items.Add(Item("Quit Cornice", Host.Quit));
        m.Closed += (_, _) => { if (Native.GetForegroundWindow() == handle) Native.SetForegroundWindow(before); }; // the window from before goes on
        Native.SetForegroundWindow(handle); m.IsOpen = true; // in front, so that a click elsewhere closes it
    }
    public void Close() { closing = true; AppBar.Release(handle); window.Close(); }
}

/// All the bars, one per display, and the one card that can be open.
static class Bars
{
    static readonly List<Bar> all = []; static Card? card; static bool started, waiting;

    public static void Start()
    {
        started = true; Build(); void Soon() => Open.OnScreen(async () => { if (waiting) return; waiting = true; await System.Threading.Tasks.Task.Delay(400); waiting = false; Build(); });
        Microsoft.Win32.SystemEvents.DisplaySettingsChanged += (_, _) => Soon(); Messages.On("TaskbarCreated", () => { AppBar.Forget(); Spaces.ExplorerStarted(); Soon(); });
        Beat.Jobs.Add(6, () => { if (!all.Select(b => (b.Display.Id, b.Display.Bounds.Width, b.Display.Bounds.Height, b.Display.Scale)).OrderBy(x => x.Id).SequenceEqual(Display.All().Select(d => (d.Id, d.Bounds.Width, d.Bounds.Height, d.Scale)).OrderBy(x => x.Id))) Build(); });
        Application.Current.Exit += (_, _) => Stop(); AppDomain.CurrentDomain.ProcessExit += (_, _) => AppBar.ReleaseAll();
    }
    static void Build()
    {
        if (!started) return; CloseCard(); var displays = Display.All();
        foreach (var b in all.Where(b => displays.All(d => d.Id != b.Display.Id)).ToList()) { b.Close(); all.Remove(b); }
        foreach (var d in displays) if (all.FirstOrDefault(b => b.Display.Id == d.Id) is { } b) b.Place(); else all.Add(new Bar(d));
        CheckCovered();
    }
    static void Stop() { started = false; CloseCard(); all.ForEach(b => b.Close()); all.Clear(); AppBar.ReleaseAll(); Controls.KeepAwake(false); }
    /// Draws again what has changed. Cheap when nothing has.
    public static void Refresh(bool glass = false) { if (!started) return; foreach (var b in all) b.Update(glass); card?.Update(); }
    public static void CheckCovered() { foreach (var b in all) b.Cover(Windows.FullScreen(b.Display)); }
    /// Another desktop can have another wallpaper.
    public static void DesktopChanged() { ThemeService.Check(); CheckCovered(); }

    public static void Toggle(Widget w, BarView view)
    {
        bool same = card?.Widget == w && card.View == view; CloseCard(); if (same || all.FirstOrDefault(b => b.Pill(view, w.Id) != null) is not { } bar) return;
        w.Opened?.Invoke(); card = new Card(w, view, bar); card.Closed += c => { if (card == c) card = null; };
    }
    public static void CloseCard() { var c = card; card = null; c?.Close(); }
}
