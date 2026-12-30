using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Threading.Tasks;
using System.Windows;
using Cornice.Core;
using Kit;
using Connectivity = Windows.Networking.Connectivity;

namespace Cornice;

static class Open
{
    /// Only a web page, a page of Windows Settings, or a program by its full path: Windows looks for a bare name in the current folder too.
    public static void Target(string t)
    {
        if (!t.StartsWith("https://") && !t.StartsWith("ms-settings:") && !(Path.IsPathFullyQualified(t) && File.Exists(t))) { Host.Log($"not opened: {t}"); return; }
        try { Process.Start(new ProcessStartInfo(t) { UseShellExecute = true })?.Dispose(); } catch (Exception e) { Host.Log($"could not open {t}: {e.Message}"); }
    }
    /// Runs on the interface thread, now or a little later.
    public static void OnScreen(Action a) => Application.Current?.Dispatcher.BeginInvoke(a);
}

static class Stats
{
    public static int? Cpu; public static (int Percent, string Text)? Memory; public static Battery? Battery;
    static (ulong, ulong, ulong)? last;
    public static void ReadCpu() { if (Sample.On || !Native.GetSystemTimes(out var i, out var k, out var u)) return; Cpu = Reading.Cpu(last, (i, k, u)) ?? Cpu; last = (i, k, u); }
    public static void ReadMemory()
    {
        var m = new Native.MEMORYSTATUSEX { Length = (uint)System.Runtime.InteropServices.Marshal.SizeOf<Native.MEMORYSTATUSEX>() };
        if (!Sample.On && Native.GlobalMemoryStatusEx(ref m)) Memory = ((int)m.Load, Reading.Gigabytes(m.Total - m.Free));
    }
    public static void ReadBattery() { if (!Sample.On && Native.GetSystemPowerStatus(out var s)) Battery = Core.Battery.From(s.Ac, s.Flag, s.Percent, s.Seconds); }
}

static class Net
{
    public enum Kind { None, Wifi, Wired }
    public sealed record State(Kind Kind, string? Name = null, string Address = "none", string Router = "none", string Dns = "none");
    public static State Now = new(Kind.None); static bool reading, again;
    public static event Action? Changed;

    public static void Start() { NetworkChange.NetworkAddressChanged += (_, _) => Open.OnScreen(() => { Read(); Changed?.Invoke(); }); }
    public static async void Read()
    {
        if (Sample.On) return; if (reading) { again = true; return; }
        reading = true;
        try { do { again = false; Now = await Task.Run(Look); } while (again); Bars.Refresh(); } catch (Exception e) { Host.Log($"could not read the network: {e.Message}"); } finally { reading = false; }
    }
    static State Look()
    {
        string? id = null, name = null;
        // The name of the profile. The name of the Wi-Fi network itself would need permission to know the location.
        try { if (Connectivity.NetworkInformation.GetInternetConnectionProfile() is { } p) { name = p.ProfileName; id = p.NetworkAdapter?.NetworkAdapterId.ToString("B"); } } catch (Exception) { }
        var up = NetworkInterface.GetAllNetworkInterfaces().Where(n => n.OperationalStatus == OperationalStatus.Up && n.NetworkInterfaceType != NetworkInterfaceType.Loopback && Address(n) != null).ToList();
        var mine = up.FirstOrDefault(n => n.Id.Equals(id, StringComparison.OrdinalIgnoreCase)); if (mine == null) { name = null; mine = up.FirstOrDefault(n => Router(n) != null); }
        if (mine == null) return new(Kind.None);
        return new(mine.NetworkInterfaceType == NetworkInterfaceType.Wireless80211 ? Kind.Wifi : Kind.Wired, name, Address(mine)!, Router(mine) ?? "none",
            mine.GetIPProperties().DnsAddresses.OrderBy(a => a.AddressFamily == AddressFamily.InterNetwork ? 0 : 1).FirstOrDefault()?.ToString() ?? "none");
    }
    static string? Address(NetworkInterface n) => n.GetIPProperties().UnicastAddresses.FirstOrDefault(a => a.Address.AddressFamily == AddressFamily.InterNetwork)?.Address.ToString();
    static string? Router(NetworkInterface n) => n.GetIPProperties().GatewayAddresses.Select(g => g.Address).FirstOrDefault(a => a.AddressFamily == AddressFamily.InterNetwork && a.ToString() != "0.0.0.0")?.ToString();
}

/// The palette in use. Follows the wallpaper or Tavolozza, or stays on the one picked in the settings.
static class ThemeService
{
    public static Palette Palette { get; private set; } = Palette.Named(Palette.Fallback)!;
    /// Where Tavolozza keeps its palette. It posts `app.tavolozza.palette` after each change.
    static string Tavolozza => Environment.GetEnvironmentVariable("CORNICE_TAVOLOZZA") is { Length: > 0 } f ? f : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Tavolozza", "palette.json");
    static string? written;

    public static Palette Current(string setting, string? wallpaper)
    {
        string? file = null; if (setting == Palette.Tavolozza) try { file = File.ReadAllText(Tavolozza); } catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        return Palette.Resolve(setting, wallpaper, file);
    }
    public static void Start()
    {
        Messages.On("app.tavolozza.palette", Check); Messages.On(ThemeCommand.Message, () => { Program.Store.Reload(); Check(); }); Program.Store.Changed += Check;
        Microsoft.Win32.SystemEvents.UserPreferenceChanged += (_, _) => Open.OnScreen(Check); // the wallpaper, or light and dark
    }
    public static void Check()
    {
        Palette = Current(Program.Store.State.Theme, Sample.On ? null : Wallpaper.Path); if (!Sample.On) Export();
        Bars.Refresh(glass: true);
    }
    /// A colour scheme named Cornice for Windows Terminal, in a folder of our own that Terminal looks into.
    static void Export()
    {
        var text = TerminalScheme.Json(Palette); if (text == written) return; written = text;
        try
        {
            var local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData); string folder;
            if (Host.CustomData is { } d) folder = Path.Combine(d, "Terminal"); // a copy for tests leaves the real one alone
            else if (Directory.Exists(Path.Combine(local, "Microsoft", "Windows Terminal")) || Directory.Exists(Path.Combine(local, "Packages", "Microsoft.WindowsTerminal_8wekyb3d8bbwe"))) folder = Path.Combine(local, "Microsoft", "Windows Terminal", "Fragments", "Cornice");
            else return;
            Directory.CreateDirectory(folder); File.WriteAllText(Path.Combine(folder, "cornice.json"), text);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Host.Log($"could not write the colours for Windows Terminal: {e.Message}"); }
    }
}

/// Made-up readings, for the pictures.
static class Sample
{
    public static bool On { get; private set; }
    public static DateTime Time => On ? new(2026, 5, 13, 10, 12, 0) : DateTime.Now;
    public static void Fill()
    {
        On = true; Stats.Cpu = 23; Stats.Memory = (78, "9.8G"); Stats.Battery = new(64, false, 312); Net.Now = new(Net.Kind.Wifi, "Studio", "10.0.0.12", "10.0.0.1", "10.0.0.1");
        var windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows); Core.Program P(string f, string n) => new(Path.Combine(windows, f), n);
        Spaces.All = [new(Guid.NewGuid(), 1, null, true, [P("explorer.exe", "Explorer"), P("system32\\notepad.exe", "Notepad")]), new(Guid.NewGuid(), 2, null, false, [P("regedit.exe", "Registry Editor")]), new(Guid.NewGuid(), 3, null, false, [])];
        Front.Title = "Sketches for the frieze - Notepad"; Front.Program = P("system32\\notepad.exe", "Notepad");
        Online.Place = new(35, 135.8, "Kyoto"); Online.Weather = new("cloud-sun", "Partly cloudy", 9, 7, 62, 13, 24, "NE", 1.4, 2.1, "7:01 AM", "4:52 PM"); Online.Requests = 4;
        Controls.Wifi = true; Controls.Bluetooth = true; Controls.Volume = 0.55; Controls.Brightness = 0.8;
    }
}
