using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Kit;

namespace Cornice;

/// The user's wallpaper: its name picks the theme, and a blurred piece of it is the glass of the pills. Windows has no
/// glass for a window that is never the active one.
static class Wallpaper
{
    enum Position { Center, Tile, Stretch, Fit, Fill, Span }
    [ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IDesktopWallpaper
    {
        void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string? monitor, [MarshalAs(UnmanagedType.LPWStr)] string file);
        [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string? monitor);
        [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint i);
        uint GetMonitorDevicePathCount();
        Native.RECT GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitor);
        void SetBackgroundColor(uint c);
        uint GetBackgroundColor();
        void SetPosition(Position p);
        Position GetPosition();
    }
    [ComImport, Guid("C2CF3110-460E-4fc1-B9D0-8A1C0C9CC4BD")] class DesktopWallpaper { }
    static T With<T>(Func<IDesktopWallpaper, T> f, T otherwise)
    {
        object? o = null; try { o = new DesktopWallpaper(); return f((IDesktopWallpaper)o); } catch (Exception e) when (e is COMException or InvalidCastException or ArgumentException or FileNotFoundException) { return otherwise; } finally { if (o != null) Marshal.ReleaseComObject(o); }
    }
    /// The file of the first display, for the name of the theme.
    public static string? Path => With(w => { for (uint i = 0; i < w.GetMonitorDevicePathCount(); i++) if (w.GetWallpaper(w.GetMonitorDevicePathAt(i)) is { Length: > 0 } f) return f; return null; }, null);
    public static void Set(string file) { var w = new DesktopWallpaper(); try { ((IDesktopWallpaper)w).SetWallpaper(null, file); } finally { Marshal.ReleaseComObject(w); } }

    static (string? File, Position Position, Color Color) Of(Native.RECT display) => With(w =>
    {
        uint c = w.GetBackgroundColor(); var color = Color.FromRgb((byte)c, (byte)(c >> 8), (byte)(c >> 16)); string? file = null;
        for (uint i = 0; i < w.GetMonitorDevicePathCount(); i++)
        {
            var id = w.GetMonitorDevicePathAt(i); Native.RECT r; try { r = w.GetMonitorRECT(id); } catch (COMException) { continue; } // a display that is no longer connected
            if (r.Left == display.Left && r.Top == display.Top) file = w.GetWallpaper(id);
        }
        return (string.IsNullOrEmpty(file) ? null : file, w.GetPosition(), color);
    }, (null, Position.Fill, Color.FromRgb(40, 44, 52)));

    const int Shrink = 12; // each point of the small picture stands for 12 pixels of the screen; stretched back, that is the blur
    static readonly Dictionary<string, (string Key, ImageBrush Brush)> made = new();

    /// The strip of the wallpaper behind a bar.
    public static Brush Strip(Display d, Native.RECT bar)
    {
        var (file, position, color) = Of(d.Bounds); DateTime stamp = default; try { if (file != null) stamp = File.GetLastWriteTimeUtc(file); } catch (IOException) { }
        var key = $"{file}|{stamp.Ticks}|{position}|{color}|{d.Bounds.Left},{d.Bounds.Top},{d.Bounds.Right},{d.Bounds.Bottom}|{bar.Top},{bar.Bottom}"; if (made.TryGetValue(d.Id, out var old) && old.Key == key) return old.Brush;
        var visual = new DrawingVisual(); RenderOptions.SetBitmapScalingMode(visual, BitmapScalingMode.HighQuality);
        double w = d.Bounds.Width, h = d.Bounds.Height, tall = bar.Height;
        using (var c = visual.RenderOpen())
        {
            c.PushTransform(new MatrixTransform(1.0 / Shrink, 0, 0, 1.0 / Shrink, 0, -(bar.Top - d.Bounds.Top) / (double)Shrink));
            c.DrawRectangle(new SolidColorBrush(color), null, new Rect(0, 0, w, h)); var r = new Rect(0, 0, w, h);
            if (position == Position.Span) { var v = System.Windows.Forms.SystemInformation.VirtualScreen; r = new Rect(v.Left - d.Bounds.Left, v.Top - d.Bounds.Top, v.Width, v.Height); }
            if (Picture(file, position, r) is { } b) c.DrawRectangle(b, null, r);
        }
        var small = new RenderTargetBitmap((int)Math.Ceiling(w / Shrink), Math.Max(2, (int)Math.Ceiling(tall / Shrink)), 96, 96, PixelFormats.Pbgra32); small.Render(visual); small.Freeze();
        var brush = new ImageBrush(small) { Stretch = Stretch.Fill }; brush.Freeze(); made[d.Id] = (key, brush); return brush;
    }
    static ImageBrush? Picture(string? file, Position position, Rect r)
    {
        if (file == null || !File.Exists(file)) return null;
        try
        {
            bool real = position is Position.Center or Position.Tile; var i = new BitmapImage(); i.BeginInit(); i.UriSource = new Uri(file); i.CacheOption = BitmapCacheOption.OnLoad; i.CreateOptions = BitmapCreateOptions.IgnoreImageCache;
            if (!real) i.DecodePixelWidth = Math.Max(64, (int)(r.Width / Shrink) * 2); i.EndInit(); i.Freeze();
            var b = new ImageBrush(i) { Stretch = position switch { Position.Stretch => Stretch.Fill, Position.Fit => Stretch.Uniform, Position.Center or Position.Tile => Stretch.None, _ => Stretch.UniformToFill } };
            if (position == Position.Tile) { b.TileMode = TileMode.Tile; b.ViewportUnits = BrushMappingMode.Absolute; b.Viewport = new Rect(0, 0, i.PixelWidth, i.PixelHeight); }
            b.Freeze(); return b;
        }
        catch (Exception e) when (e is IOException or NotSupportedException or FileFormatException or COMException or UnauthorizedAccessException or ArgumentException or OverflowException) { Host.Log($"could not read the wallpaper: {e.Message}"); return null; }
    }
}
