using System;
using System.Windows.Threading;
using Cornice.Core;
using Kit;
using Microsoft.Win32;

namespace Cornice;

/// The one timer of the app. It wakes at every even second of the clock on the wall, and works out the next wait each
/// time, so sleep, a locked screen or a new time can delay it but never stop it.
static class Beat
{
    static readonly DispatcherTimer timer = new(DispatcherPriority.Normal);
    public static readonly Jobs Jobs = new(e => Host.Log($"unhandled in a job: {e}"));

    public static void Start()
    {
        timer.Tick += (_, _) => Tick(false);
        SystemEvents.PowerModeChanged += (_, e) => { if (e.Mode == PowerModes.Resume) Now("woke up"); };
        SystemEvents.SessionSwitch += (_, e) => { if (e.Reason is SessionSwitchReason.SessionUnlock or SessionSwitchReason.ConsoleConnect or SessionSwitchReason.RemoteConnect) Now("back at the PC"); };
        SystemEvents.TimeChanged += (_, _) => Now("the clock was set");
        Tick(true);
    }
    /// Reads everything again.
    static void Now(string why) => timer.Dispatcher.BeginInvoke(() => { Host.Log(why); TimeZoneInfo.ClearCachedData(); System.Globalization.CultureInfo.CurrentCulture.ClearCachedData(); Tick(true); });
    static void Tick(bool everything)
    {
        timer.Stop();
        try { Jobs.Run(Environment.TickCount64, everything); Bars.Refresh(); }
        finally { timer.Interval = Clock.Wait(DateTime.Now); timer.Start(); }
    }
}
