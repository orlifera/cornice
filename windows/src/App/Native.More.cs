using System;
using System.Runtime.InteropServices;
using System.Text;

namespace Kit;

public static partial class Native
{
    // The space at the edge of a display
    [StructLayout(LayoutKind.Sequential)] public struct APPBARDATA { public int cbSize; public IntPtr hWnd; public uint uCallbackMessage, uEdge; public RECT rc; public IntPtr lParam; }
    [DllImport("shell32.dll")] public static extern IntPtr SHAppBarMessage(uint message, ref APPBARDATA data);
    public const int WM_ACTIVATE = 0x0006, WM_MOUSEACTIVATE = 0x0021, WM_WINDOWPOSCHANGED = 0x0047, WM_DPICHANGED = 0x02E0;
    public const uint EVENT_OBJECT_NAMECHANGE = 0x800C;

    // Keys
    [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort Key, Scan; public uint Flags, Time; public IntPtr Extra; }
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint Type; public KEYBDINPUT Key; public ulong Rest; } // as large as the largest member of the union
    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
    /// Presses keys together, in this order. False when Windows did not let them through.
    public static bool Press(params ushort[] keys)
    {
        var all = new INPUT[keys.Length * 2];
        for (int i = 0; i < keys.Length; i++)
        {
            uint extended = keys[i] is >= 0x21 and <= 0x2E or 0x5B ? 1u : 0;
            all[i] = new() { Type = 1, Key = new() { Key = keys[i], Flags = extended } }; all[^(i + 1)] = new() { Type = 1, Key = new() { Key = keys[i], Flags = extended | 2 } };
        }
        return SendInput((uint)all.Length, all, Marshal.SizeOf<INPUT>()) == all.Length;
    }

    // Readings
    [DllImport("kernel32.dll", SetLastError = true)] public static extern bool GetSystemTimes(out ulong idle, out ulong kernel, out ulong user);
    [StructLayout(LayoutKind.Sequential)] public struct MEMORYSTATUSEX { public uint Length, Load; public ulong Total, Free, TotalPage, FreePage, TotalVirtual, FreeVirtual, FreeExtended; }
    [DllImport("kernel32.dll", SetLastError = true)] public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX m);
    [StructLayout(LayoutKind.Sequential)] public struct SYSTEM_POWER_STATUS { public byte Ac, Flag, Percent, Saver; public int Seconds, FullSeconds; }
    [DllImport("kernel32.dll")] public static extern bool GetSystemPowerStatus(out SYSTEM_POWER_STATUS s);
    [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);

    // The registry says when it changes
    [DllImport("advapi32.dll")] public static extern int RegNotifyChangeKeyValue(Microsoft.Win32.SafeHandles.SafeRegistryHandle key, bool subtree, uint filter, IntPtr e, bool asynchronous);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, string l, uint flags, uint timeout, out IntPtr result);
    /// Tells every program that light or dark has changed.
    public static void ColoursChanged() => SendMessageTimeout(HWND_BROADCAST, WM_SETTINGCHANGE, IntPtr.Zero, "ImmersiveColorSet", 2, 200, out _);

    // Which program, and its icon
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetApplicationUserModelId(IntPtr process, ref uint length, StringBuilder id);
    [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore { int GetCount(); void GetAt(int i, out PROPERTYKEY k); void GetValue(ref PROPERTYKEY k, out PROPVARIANT v); }
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct PROPERTYKEY { public Guid Format; public int Id; }
    [StructLayout(LayoutKind.Sequential)] struct PROPVARIANT { public ushort Type, A, B, C; public IntPtr Value, Rest; }
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PROPVARIANT v);
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IPropertyStore? store);
    /// The name Windows knows a packaged app by, such as "Microsoft.WindowsCalculator_8wekyb3d8bbwe!App".
    public static string? AppIdOf(uint pid)
    {
        var h = OpenProcess(0x1000, false, pid); if (h == IntPtr.Zero) return null;
        try { uint n = 512; var b = new StringBuilder(512); return GetApplicationUserModelId(h, ref n, b) == 0 ? b.ToString() : null; } finally { CloseHandle(h); }
    }
    public static string? AppIdOfWindow(IntPtr window)
    {
        var iid = typeof(IPropertyStore).GUID; if (SHGetPropertyStoreForWindow(window, ref iid, out var s) != 0 || s == null) return null;
        try { var k = new PROPERTYKEY { Format = new("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Id = 5 }; s.GetValue(ref k, out var v); try { return v.Type == 31 ? Marshal.PtrToStringUni(v.Value) : null; } finally { PropVariantClear(ref v); } }
        catch (COMException) { return null; }
        finally { Marshal.ReleaseComObject(s); }
    }
    [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItemImageFactory { [PreserveSig] int GetImage(long size, int flags, out IntPtr bitmap); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SHCreateItemFromParsingName(string name, IntPtr context, ref Guid iid, out IShellItemImageFactory? item);
    [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr o);
    /// The icon of a file or of "shell:AppsFolder\<app id>", as a bitmap for DeleteObject. Zero when there is none.
    public static IntPtr IconBitmap(string name, int size)
    {
        var iid = typeof(IShellItemImageFactory).GUID; if (SHCreateItemFromParsingName(name, IntPtr.Zero, ref iid, out var f) != 0 || f == null) return IntPtr.Zero;
        try { return f.GetImage((long)size << 32 | (uint)size, 4 /* only the icon */, out var b) == 0 ? b : IntPtr.Zero; } finally { Marshal.ReleaseComObject(f); }
    }

    // For the theme command
    [DllImport("kernel32.dll")] public static extern bool AttachConsole(int pid);
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int which);
}
