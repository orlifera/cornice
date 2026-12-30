using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using Kit;

namespace Cornice;

/// Asks Windows to keep a strip at the top of a display free, as it does for the taskbar, and gives it back.
static class AppBar
{
    const uint New = 0, Remove = 1, Query = 2, Set = 3, Activate = 6, Moved = 9, Top = 1;
    public const int PositionChanged = 1, FullScreen = 2;
    public static readonly int Message = (int)Native.RegisterWindowMessage("app.cornice.appbar");
    static readonly Dictionary<IntPtr, Native.RECT> all = new();

    static Native.APPBARDATA Data(IntPtr h, Native.RECT r = default) => new() { cbSize = Marshal.SizeOf<Native.APPBARDATA>(), hWnd = h, uCallbackMessage = (uint)Message, uEdge = Top, rc = r };
    static void Tell(uint message, IntPtr h) { if (!all.ContainsKey(h)) return; var d = Data(h); Native.SHAppBarMessage(message, ref d); }
    public static void Activated(IntPtr h) => Tell(Activate, h);
    public static void WindowMoved(IntPtr h) => Tell(Moved, h);

    /// Reserves the strip and returns where it is: lower than the edge when a taskbar or another bar is there already.
    public static Native.RECT Place(IntPtr h, Native.RECT display, int height)
    {
        if (!all.ContainsKey(h)) { var n = Data(h); if (Native.SHAppBarMessage(New, ref n) == IntPtr.Zero) Host.Log("Windows did not take the bar"); all[h] = default; }
        var r = display; r.Bottom = r.Top + height; var d = Data(h, r); Native.SHAppBarMessage(Query, ref d); d.rc.Bottom = d.rc.Top + height;
        if (Same(d.rc, all[h])) return d.rc; // asking again would make every other bar move again, and so on
        Native.SHAppBarMessage(Set, ref d); all[h] = d.rc; return d.rc;
    }
    static bool Same(Native.RECT a, Native.RECT b) => (a.Left, a.Top, a.Right, a.Bottom) == (b.Left, b.Top, b.Right, b.Bottom);
    public static void Release(IntPtr h) { if (!all.ContainsKey(h)) return; Tell(Remove, h); all.Remove(h); }
    public static void ReleaseAll() { foreach (var h in all.Keys.ToList()) Release(h); }
    /// After Explorer has started again it knows of no bars.
    public static void Forget() => all.Clear();
}
