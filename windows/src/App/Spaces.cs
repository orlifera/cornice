using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Cornice.Core;
using Kit;
using Microsoft.Win32;

namespace Cornice;

/// The virtual desktops. The list and the current one are in the registry, and which window is where comes from the one
/// documented interface. Switching presses the shortcut of Windows itself, because the interfaces behind it change with updates.
static class Spaces
{
    const string Place = @"Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops";
    public static List<Core.Desktop> All = [];
    static Guid? target;

    [ComImport, Guid("a5cd92ff-29be-454c-8d04-d82879fb3f1b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IVirtualDesktopManager { [PreserveSig] int IsWindowOnCurrentVirtualDesktop(IntPtr h, out bool on); [PreserveSig] int GetWindowDesktopId(IntPtr h, out Guid id); }
    [ComImport, Guid("aa509086-5ca9-4c25-8f95-589d3c07b48a")] class VirtualDesktopManager { }
    static IVirtualDesktopManager? manager;

    public static void Start()
    {
        new Thread(() =>
        {
            while (true)
            {
                using var k = Registry.CurrentUser.OpenSubKey(Place); // names and values, of this key and those in it
                if (k == null || Native.RegNotifyChangeKeyValue(k.Handle, true, 5, IntPtr.Zero, false) != 0) { Thread.Sleep(5000); continue; }
                Open.OnScreen(() => { Read(); Bars.DesktopChanged(); }); Thread.Sleep(50);
            }
        }) { IsBackground = true, Name = "desktops" }.Start();
    }
    static (byte[]? Ids, byte[]? Current) Registered()
    {
        using var k = Registry.CurrentUser.OpenSubKey(Place); var ids = k?.GetValue("VirtualDesktopIDs") as byte[]; var now = k?.GetValue("CurrentVirtualDesktop") as byte[];
        if (now == null) { using var s = Registry.CurrentUser.OpenSubKey($@"Software\Microsoft\Windows\CurrentVersion\Explorer\SessionInfo\{System.Diagnostics.Process.GetCurrentProcess().SessionId}\VirtualDesktops"); now = s?.GetValue("CurrentVirtualDesktop") as byte[]; } // where Windows 10 has it
        return (ids, now);
    }
    static string? NameOf(Guid id) { using var k = Registry.CurrentUser.OpenSubKey($@"{Place}\Desktops\{id:B}"); return k?.GetValue("Name") as string; }

    public static void Read()
    {
        if (Sample.On) return; var (ids, now) = Registered(); var current = now is { Length: 16 } ? new Guid(now) : Guid.Empty; var windows = new List<(Guid, Core.Program)>(); var seen = new HashSet<IntPtr>();
        Native.EnumWindows((h, _) =>
        {
            if (!Windows.IsProgram(h)) return true;
            Native.DwmGetWindowAttribute(h, Native.DWMWA_CLOAKED, out int cloak, 4); if ((cloak & ~2) != 0 || DesktopOf(h) is not { } id) return true; // 2: hidden by Windows, as on another desktop
            if (cloak != 0 && (id == current || ids is not { Length: > 16 })) return true; // an app that Windows has put to sleep
            if (Programs.Of(h) is { } p) { windows.Add((id, p)); seen.Add(h); }
            return true;
        }, IntPtr.Zero);
        Programs.Keep(seen); All = Core.Desktop.List(ids, now, NameOf, windows);
    }
    static Guid? DesktopOf(IntPtr h)
    {
        for (int i = 0; i < 2; i++)
        {
            try { int r = (manager ??= (IVirtualDesktopManager)new VirtualDesktopManager()).GetWindowDesktopId(h, out var id); if (r == 0) return id == Guid.Empty ? null : id; if ((uint)r is not (0x800706BA or 0x800706BE or 0x80010108)) return null; }
            catch (Exception e) when (e is COMException or InvalidCastException) { }
            manager = null; // Explorer has started again: ask for a new one
        }
        return null;
    }

    /// Goes there one desktop at a time, and looks each time whether Windows has followed.
    public static async void Go(Guid to)
    {
        if (target != null) { target = to; return; }
        target = to;
        try
        {
            for (int i = 0; i < 40; i++)
            {
                var (ids, now) = Registered(); if (Core.Desktop.Steps(Core.Desktop.List(ids, now, _ => null, []), target.Value) is not { } n || n == 0) return;
                Native.Press(0x11, 0x5B, (ushort)(n > 0 ? 0x27 : 0x25)); // Ctrl+Win+arrow
                bool moved = false; for (int k = 0; k < 40 && !moved; k++) { await Task.Delay(25); moved = !(Registered().Current ?? []).AsSpan().SequenceEqual(now); }
                if (!moved) { Host.Log("Windows did not switch desktops"); return; }
            }
        }
        finally { target = null; }
    }
    public static void ExplorerStarted() => manager = null;
}

/// The window in use.
static class Front
{
    public static string? Title; public static Core.Program? Program;
    static IntPtr window, hook; static readonly Native.WinEventProc switched = (_, _, _, _, _, _, _) => Changed(), changed = (_, _, h, o, c, _, _) => { if (h == window && o == Native.OBJID_WINDOW && c == 0) Changed(); };

    public static void Start() => Native.SetWinEventHook(Native.EVENT_SYSTEM_FOREGROUND, Native.EVENT_SYSTEM_FOREGROUND, 0, switched, 0, 0, Native.WINEVENT_OUTOFCONTEXT);
    static void Changed() { Read(); Bars.CheckCovered(); Bars.Refresh(); }
    public static void Read()
    {
        if (Sample.On) return; var h = Native.GetForegroundWindow();
        if (h != window && h != IntPtr.Zero && Native.ProcessId(h) != Environment.ProcessId)
        {
            var c = Native.ClassName(h);
            if (c is "Progman" or "WorkerW") Follow(IntPtr.Zero); else if (Windows.IsProgram(h)) Follow(h); // the Start menu and the like leave the title as it is
        }
        if (window == IntPtr.Zero || !Native.IsWindowVisible(window) || Native.IsIconic(window) || Native.IsCloaked(window)) { Title = null; Program = null; return; }
        Title = Native.Title(window).Trim() is { Length: > 0 } t ? t : null; Program = Programs.Of(window);
    }
    /// Hears from that one window when its title or place changes.
    static void Follow(IntPtr h)
    {
        if (hook != IntPtr.Zero) Native.UnhookWinEvent(hook); hook = IntPtr.Zero; window = h; if (h == IntPtr.Zero) return;
        uint thread = Native.GetWindowThreadProcessId(h, out uint pid); hook = Native.SetWinEventHook(Native.EVENT_OBJECT_LOCATIONCHANGE, Native.EVENT_OBJECT_NAMECHANGE, 0, changed, pid, thread, Native.WINEVENT_OUTOFCONTEXT);
    }
}

static class Windows
{
    static readonly HashSet<string> shell = ["Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd", "Windows.UI.Core.CoreWindow", "XamlExplorerHostIslandWindow", "TopLevelWindowForOverflowXamlIsland", "MultitaskingViewFrame", "ForegroundStaging"];
    static bool Real(IntPtr h, out long ex)
    {
        ex = 0; if (!Native.IsWindowVisible(h) || Native.IsIconic(h) || Native.ProcessId(h) == Environment.ProcessId) return false;
        ex = (long)Native.GetWindowLongPtr(h, Native.GWL_EXSTYLE); return !shell.Contains(Native.ClassName(h));
    }
    /// A window that the taskbar would show.
    public static bool IsProgram(IntPtr h)
    {
        if (!Native.IsWindowVisible(h) || Native.ProcessId(h) == Environment.ProcessId) return false; long ex = (long)Native.GetWindowLongPtr(h, Native.GWL_EXSTYLE);
        if ((ex & Native.WS_EX_APPWINDOW) == 0 && ((ex & Native.WS_EX_TOOLWINDOW) != 0 || Native.GetWindow(h, Native.GW_OWNER) != IntPtr.Zero)) return false;
        return !shell.Contains(Native.ClassName(h)) && Native.Title(h).Length > 0;
    }
    /// Whether a full screen program has a display to itself: the window in front there covers all of it.
    public static bool FullScreen(Display d)
    {
        bool covered = false;
        Native.EnumWindows((h, _) =>
        {
            if (!Real(h, out var ex) || (ex & (Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE | Native.WS_EX_TRANSPARENT)) != 0 || Native.IsCloaked(h) || Native.MonitorFromWindow(h, Native.MONITOR_DEFAULTTONULL) != d.Handle) return true;
            Native.GetWindowRect(h, out var r); if (r.Width < 60 || r.Height < 60) return true;
            covered = r.Left <= d.Bounds.Left && r.Top <= d.Bounds.Top && r.Right >= d.Bounds.Right && r.Bottom >= d.Bounds.Bottom; return false;
        }, IntPtr.Zero);
        return covered;
    }
}

/// Which program a window belongs to, and what it looks like.
static class Programs
{
    static readonly Dictionary<IntPtr, (uint Pid, Core.Program? Program)> known = new();
    static readonly Dictionary<string, ImageSource?> icons = new(); static readonly Dictionary<string, string> names = new();
    const string Apps = @"shell:AppsFolder\";

    public static Core.Program? Of(IntPtr h)
    {
        uint pid = Native.ProcessId(h); if (known.TryGetValue(h, out var k) && k.Pid == pid) return k.Program;
        var p = Find(h, pid); known[h] = (pid, p); return p;
    }
    static Core.Program? Find(IntPtr h, uint pid)
    {
        var path = Native.ProgramOf(pid); bool frame = path != null && Path.GetFileName(path).Equals("ApplicationFrameHost.exe", StringComparison.OrdinalIgnoreCase);
        // Apps from the Store: the window belongs to a program of Windows, or their file has no icon.
        if ((frame ? Native.AppIdOfWindow(h) : Native.AppIdOf(pid)) is { Length: > 0 } id) return new(Apps + id, frame || path == null ? Native.Title(h) : NameOf(path));
        return path == null ? null : new(path, NameOf(path));
    }
    static string NameOf(string path)
    {
        if (names.TryGetValue(path, out var n)) return n; string? d = null; try { d = System.Diagnostics.FileVersionInfo.GetVersionInfo(path).FileDescription; } catch (IOException) { }
        return names[path] = string.IsNullOrWhiteSpace(d) ? Path.GetFileNameWithoutExtension(path) : d.Trim();
    }
    /// Forgets windows that are gone, except the one in use.
    public static void Keep(HashSet<IntPtr> alive) { foreach (var h in known.Keys.Where(h => !alive.Contains(h) && !Native.IsWindow(h)).ToList()) known.Remove(h); }

    public static ImageSource? Icon(Core.Program p)
    {
        if (icons.TryGetValue(p.Key, out var i)) return i; var b = Native.IconBitmap(p.Key, 48);
        if (b != IntPtr.Zero) try
        {
            // The colours come already multiplied by how solid they are, and WPF has to be told.
            var raw = new FormatConvertedBitmap(Imaging.CreateBitmapSourceFromHBitmap(b, IntPtr.Zero, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions()), PixelFormats.Bgra32, null, 0);
            int row = raw.PixelWidth * 4; var bytes = new byte[row * raw.PixelHeight]; raw.CopyPixels(bytes, row, 0); i = BitmapSource.Create(raw.PixelWidth, raw.PixelHeight, 96, 96, PixelFormats.Pbgra32, null, bytes, row); i.Freeze();
        }
        catch (Exception e) when (e is COMException or ArgumentException or NotSupportedException) { i = null; }
        finally { Native.DeleteObject(b); }
        return icons[p.Key] = i;
    }
}
