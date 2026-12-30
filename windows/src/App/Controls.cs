using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using Kit;
using Microsoft.Win32;
using Windows.Devices.Radios;

namespace Cornice;

/// What the controls card shows. Null is for what this PC doesn't have, and the card leaves it out.
static class Controls
{
    public static bool? Wifi, Bluetooth; public static double? Volume, Brightness; public static bool Awake { get; private set; }
    static bool reading; static DateTime touched;

    public static async void Read()
    {
        if (Sample.On) return; Volume = Audio.Get(); if (reading) return; reading = true;
        try
        {
            var (light, radios) = await Task.Run(async () => (Screen.Get(), await Radios()));
            if ((DateTime.UtcNow - touched).TotalSeconds > 1.5) Brightness = light; // not while the slider moves
            bool? On(RadioKind k) => radios.FirstOrDefault(r => r.Kind == k) is { } r ? r.State == RadioState.On : null; Wifi = On(RadioKind.WiFi); Bluetooth = On(RadioKind.Bluetooth);
        }
        catch (Exception e) { Host.Log($"could not read the controls: {e.Message}"); }
        finally { reading = false; }
        Bars.Refresh();
    }
    static async Task<IReadOnlyList<Radio>> Radios() { try { return await Radio.GetRadiosAsync(); } catch (Exception) { return []; } }
    public static async void Switch(RadioKind kind, bool on)
    {
        try
        {
            if (await Radio.RequestAccessAsync() != RadioAccessStatus.Allowed) { Host.Log($"Windows does not let Cornice switch {kind}"); Open.Target(kind == RadioKind.WiFi ? "ms-settings:network-wifi" : "ms-settings:bluetooth"); return; }
            foreach (var r in await Radios()) if (r.Kind == kind) await r.SetStateAsync(on ? RadioState.On : RadioState.Off);
        }
        catch (Exception e) { Host.Log($"could not switch {kind}: {e.Message}"); }
        Read(); Net.Read();
    }
    public static void SetVolume(double v) { Volume = v; Audio.Set(v); }
    static double? wanted; static bool sending;
    public static async void SetBrightness(double v)
    {
        Brightness = v; touched = DateTime.UtcNow; wanted = v; if (sending) return; sending = true; // the screen is slower than the slider: only the last value counts
        while (wanted is { } next) { wanted = null; await Task.Run(() => Screen.Set(next)); }
        sending = false;
    }
    public static void KeepAwake(bool on) { Awake = on; Native.SetThreadExecutionState(on ? 0x80000003 : 0x80000000); }
    public static void SetDark(bool on)
    {
        using (var k = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize")) { int light = on ? 0 : 1; k.SetValue("AppsUseLightTheme", light); k.SetValue("SystemUsesLightTheme", light); }
        Task.Run(Native.ColoursChanged); Bars.Refresh();
    }
}

/// The brightness of a built-in screen, from 0 to 1, through WMI. Null when there is none.
static class Screen
{
    static dynamic? Service()
    {
        var t = Type.GetTypeFromProgID("WbemScripting.SWbemLocator"); if (t == null) return null;
        dynamic l = Activator.CreateInstance(t)!; return l.ConnectServer(".", @"root\wmi");
    }
    public static double? Get()
    {
        try { foreach (dynamic m in Service()!.ExecQuery("SELECT CurrentBrightness FROM WmiMonitorBrightness WHERE Active = TRUE")) return Convert.ToDouble(m.CurrentBrightness) / 100; } catch (Exception) { }
        return null;
    }
    public static void Set(double v)
    {
        try { foreach (dynamic m in Service()!.ExecQuery("SELECT * FROM WmiMonitorBrightnessMethods WHERE Active = TRUE")) m.WmiSetBrightness(1, (byte)Math.Round(Math.Clamp(v, 0, 1) * 100)); } catch (Exception e) { Host.Log($"could not set the brightness: {e.Message}"); }
    }
}

/// The volume of the current output, from 0 to 1, through Core Audio. Null when there is no output. Muted counts as 0.
static class Audio
{
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator { [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IntPtr all); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice? device); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int context, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object? o); }
    [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioEndpointVolume
    {
        [PreserveSig] int RegisterControlChangeNotify(IntPtr n); [PreserveSig] int UnregisterControlChangeNotify(IntPtr n); [PreserveSig] int GetChannelCount(out uint n);
        [PreserveSig] int SetMasterVolumeLevel(float db, ref Guid who); [PreserveSig] int SetMasterVolumeLevelScalar(float v, ref Guid who); [PreserveSig] int GetMasterVolumeLevel(out float db); [PreserveSig] int GetMasterVolumeLevelScalar(out float v);
        [PreserveSig] int SetChannelVolumeLevel(uint c, float db, ref Guid who); [PreserveSig] int SetChannelVolumeLevelScalar(uint c, float v, ref Guid who); [PreserveSig] int GetChannelVolumeLevel(uint c, out float db); [PreserveSig] int GetChannelVolumeLevelScalar(uint c, out float v);
        [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool on, ref Guid who); [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool on);
    }
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator { }

    static T? With<T>(Func<IAudioEndpointVolume, T?> f)
    {
        object? all = null, volume = null; IMMDevice? device = null;
        try
        {
            all = new MMDeviceEnumerator(); if (((IMMDeviceEnumerator)all).GetDefaultAudioEndpoint(0, 1, out device) != 0 || device == null) return default;
            var iid = typeof(IAudioEndpointVolume).GUID; return device.Activate(ref iid, 23, IntPtr.Zero, out volume) == 0 && volume is IAudioEndpointVolume v ? f(v) : default;
        }
        catch (Exception e) when (e is COMException or InvalidCastException) { return default; }
        finally { foreach (var o in new[] { volume, device, all }) if (o != null) Marshal.ReleaseComObject(o); }
    }
    public static double? Get() => With<double?>(v => v.GetMasterVolumeLevelScalar(out var x) != 0 ? null : v.GetMute(out var mute) == 0 && mute ? 0 : Math.Round(x, 2));
    public static void Set(double to) => With<double?>(v => { var me = Guid.Empty; v.SetMasterVolumeLevelScalar((float)Math.Clamp(to, 0, 1), ref me); v.SetMute(to <= 0, ref me); return null; });
}
