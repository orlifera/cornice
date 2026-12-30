using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Threading;
using Cornice.Core;
using Kit;

namespace Cornice;

/// The glass card under a pill. Closes on Escape, a click elsewhere, or when the pointer leaves it.
sealed class Card
{
    public const double Width = 264;
    public readonly Widget Widget; public readonly BarView View; public event Action<Card>? Closed;
    readonly Bar bar; readonly Window window; readonly Border box = new() { Padding = new Thickness(16, 14, 16, 16) }; readonly DispatcherTimer watch; readonly DateTime opened = DateTime.UtcNow;
    readonly IntPtr handle; Native.RECT at; bool entered, closed; DateTime? outside; Look? look; string drawn = "";

    public Card(Widget w, BarView view, Bar bar)
    {
        Widget = w; View = view; this.bar = bar;
        window = new Window { Title = $"Cornice {w.Name}", WindowStyle = WindowStyle.None, ResizeMode = ResizeMode.NoResize, ShowInTaskbar = false, Topmost = true, SizeToContent = SizeToContent.Height, Width = Width, WindowStartupLocation = WindowStartupLocation.Manual, Left = -32000, Top = -32000, Content = box, FontFamily = Ui.Font };
        window.PreviewKeyDown += (_, e) => { if (e.Key == Key.Escape) Close(); }; window.Closed += (_, _) => Close();
        window.Deactivated += (_, _) => { if (Host.Env("KEEP") == null && (DateTime.UtcNow - opened).TotalMilliseconds > 500) Close(); };
        window.SizeChanged += (_, _) => Place(); window.DpiChanged += (_, _) => window.Dispatcher.BeginInvoke(Place);
        handle = new WindowInteropHelper(window).EnsureHandle(); Native.SetWindowLongPtr(handle, Native.GWL_EXSTYLE, (IntPtr)((long)Native.GetWindowLongPtr(handle, Native.GWL_EXSTYLE) | Native.WS_EX_TOOLWINDOW));
        Update(); Place(); window.Show(); Theme.Dress(window); Place(); window.Activate(); Native.SetForegroundWindow(handle);
        int beats = 0; watch = new() { Interval = TimeSpan.FromMilliseconds(250) }; watch.Tick += (_, _) => { Follow(); if (++beats % 4 == 0 && !closed && Mouse.LeftButton == MouseButtonState.Released) Widget.Opened?.Invoke(); }; watch.Start(); // the keyboard changes the volume too
    }
    public static Border Content(Widget w, Look l) => new() { Child = w.Card!(l) };
    public void Update()
    {
        if (closed || Mouse.LeftButton == MouseButtonState.Pressed && window.IsMouseOver && drawn.Length > 0) return; // not under a finger that drags a slider
        if (Widget.Says() == null) { window.Dispatcher.BeginInvoke(Close); return; }
        var l = Look.Now; var key = $"{l.GetHashCode()} {Widget.CardSays()}"; if (key == drawn) return; if (look != null && look != l) Theme.Dress(window);
        drawn = key; look = l; box.Background = l.Card; box.Child = Content(Widget, l);
    }
    void Place()
    {
        if (closed || bar.Pill(View, Widget.Id) is not { } pill) return; var d = bar.Display; Native.GetWindowRect(handle, out var r); double s = d.Scale;
        double x = Layout.Card((pill.Left - d.Bounds.Left) / s, pill.Width / s, Width, d.Bounds.Width / s);
        Native.SetWindowPos(handle, Native.HWND_TOPMOST, d.Bounds.Left + (int)(x * s), pill.Bottom + (int)(12 * s), 0, 0, Native.SWP_NOSIZE | Native.SWP_NOACTIVATE); Native.GetWindowRect(handle, out at);
    }
    void Follow()
    {
        if (closed || Host.Env("KEEP") != null || Mouse.LeftButton == MouseButtonState.Pressed || bar.Pill(View, Widget.Id) is not { } p) return; // dragging a slider past the edge is fine
        // The pill, the card and the way between them count as inside.
        Native.GetCursorPos(out var m); int e = (int)(8 * bar.Display.Scale);
        if (m.X >= Math.Min(at.Left, p.Left) - e && m.X < Math.Max(at.Right, p.Right) + e && m.Y >= p.Top - e && m.Y < at.Bottom + e) { entered = true; outside = null; }
        else if (entered) { if (outside is { } o) { if ((DateTime.UtcNow - o).TotalMilliseconds > 400) Close(); } else outside = DateTime.UtcNow; }
    }
    public void Close() { if (closed) return; closed = true; watch?.Stop(); window.Close(); Closed?.Invoke(this); }
}
