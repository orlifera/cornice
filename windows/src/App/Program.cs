using System;
using System.Linq;
using System.Windows.Controls;
using Cornice.Core;
using Kit;

namespace Cornice;

static class Program
{
    public static Store<AppState> Store { get; private set; } = null!;

    [STAThread]
    static int Main(string[] args)
    {
        // The paths for tests, before Host.Run moves to another folder.
        foreach (var k in new[] { "CORNICE_SNAPSHOT", "CORNICE_TAVOLOZZA", "CORNICE_GH" }) if (Environment.GetEnvironmentVariable(k) is { Length: > 0 } v) Environment.SetEnvironmentVariable(k, System.IO.Path.GetFullPath(v));
        return args.FirstOrDefault() == "theme" ? ThemeCommand.Run(args[1..]) : Host.Run("Cornice", Start, SettingsWindow.Show);
    }

    static void Start()
    {
        Store = new(Host.DataFolder) { Problem = m => Host.Log("could not save: " + m) };
        if (Host.Env("SNAPSHOT") is { } path) { Picture(Host.Env("SCREEN") ?? "bar", path); return; }
        Spaces.Read(); Front.Read(); ThemeService.Check();
        // Everything that repeats, on the one timer. Seconds.
        var j = Beat.Jobs; j.Add(2, TimeZoneInfo.ClearCachedData); j.Add(20, System.Globalization.CultureInfo.CurrentCulture.ClearCachedData); j.Add(2, Stats.ReadCpu); j.Add(4, Stats.ReadMemory); j.Add(60, Stats.ReadBattery); j.Add(2, Spaces.Read); j.Add(2, Front.Read); j.Add(2, Bars.CheckCovered);
        j.Add(30, Net.Read); j.Add(20, ThemeService.Check); j.Add(900, () => Online.ReadWeather(false)); j.Add(300, Online.ReadRequests);
        ThemeService.Start(); Spaces.Start(); Front.Start(); Net.Start(); Online.Start(); Bars.Start(); Beat.Start();
        Messages.Watch((nint _, int m, nint w, nint _, ref bool _) => { if (m == Native.WM_POWERBROADCAST && w == 10) { Stats.ReadBattery(); Bars.Refresh(); } return 0; }); // the charger went in or out
    }
    /// Draws the bar, a card or the settings with made-up readings, then the app ends.
    static void Picture(string screen, string path)
    {
        Sample.Fill(); ThemeService.Check(); var look = Look.Now with { Glass = false };
        if (screen == "settings") { Shot.Save(SettingsWindow.Content(), 480, path); return; }
        if (screen == "bar")
        {
            double w = double.TryParse(Host.Env("WIDTH"), out var x) ? x : 1440; var v = new BarView((_, _) => { }); v.Update(look, w, null); 
            // A window can't be wider than the screen, so a wide bar is drawn smaller.
            if (w > 960) Shot.Save(new Viewbox { Width = 960, Child = v }, 1000, path); else Shot.Save(v, w + 40, path); return;
        }
        Shot.Save(new Border { Background = look.Card, Padding = new(16, 14, 16, 16), Child = Card.Content(Widgets.All.First(w => w.Id == screen), look) }, Card.Width + 40, path);
    }
}
