using System.Globalization;
using System.Text.RegularExpressions;

namespace Cornice.Core;

/// How worrying a reading is.
public enum Level { Normal, Warning, Critical }

public sealed record Battery(int Percent, bool Plugged, int? Minutes = null)
{
    public bool Low => !Plugged && Percent < 30;
    public string Remaining => Minutes is { } m ? $"{m / 60}:{m % 60:00} h" : "No estimate";
    /// From GetSystemPowerStatus. Null on a PC without a battery, or when Windows does not know.
    public static Battery? From(byte ac, byte flag, byte percent, int seconds) =>
        flag == 255 || (flag & 128) != 0 || percent > 100 ? null : new(percent, ac == 1, ac != 1 && seconds > 0 ? seconds / 60 : null);
}

public static class Reading
{
    public static Level Of(int v, int warning, int critical) => v >= critical ? Level.Critical : v >= warning ? Level.Warning : Level.Normal;
    /// The share of time the processor was busy between two readings of GetSystemTimes. Kernel time includes idle time.
    public static int? Cpu((ulong Idle, ulong Kernel, ulong User)? before, (ulong Idle, ulong Kernel, ulong User) now)
    {
        if (before is not { } b || now.Idle < b.Idle || now.Kernel < b.Kernel || now.User < b.User) return null;
        ulong all = now.Kernel - b.Kernel + (now.User - b.User), idle = now.Idle - b.Idle;
        return all == 0 ? null : (int)Math.Clamp(100 * (1 - (double)idle / all), 0, 100);
    }
    public static string Gigabytes(ulong bytes) => (bytes / 1073741824.0).ToString("0.0", CultureInfo.InvariantCulture) + "G";
}

public static class Clock
{
    /// How long to wait for the next even second. Every whole minute is one, so the clock changes on time.
    /// Counted from the clock on the wall each time: after sleep, or when the time is set, the next wait is right again.
    public static TimeSpan Wait(DateTime now) => TimeSpan.FromTicks(Period - now.Ticks % Period) + TimeSpan.FromMilliseconds(15);
    const long Period = 2 * TimeSpan.TicksPerSecond;
    /// With the twelve or twenty-four hours of the user's region.
    public static string Time(DateTime t, string regionPattern) => t.ToString(regionPattern.Contains('H') ? "HH:mm" : "h:mm tt", CultureInfo.InvariantCulture);
    public static string Date(DateTime t) => t.ToString("dd MMM ddd", CultureInfo.InvariantCulture);
}

/// Work that repeats, all of it run by one timer.
public sealed class Jobs(Action<Exception> problem)
{
    sealed class Job { public long Period, Last = long.MinValue / 2; public required Action Work; }
    readonly List<Job> all = [];
    /// 0 is every time.
    public void Add(double seconds, Action work) => all.Add(new() { Period = (long)(seconds * 1000), Work = work });
    /// `now` counts milliseconds and never goes back. One that fails does not stop the others, nor its own next turn.
    public void Run(long now, bool everything = false)
    {
        foreach (var j in all.ToArray())
        {
            if (!everything && now - j.Last < j.Period - 500) continue; // the timer is never exactly on time
            j.Last = now; try { j.Work(); } catch (Exception e) { problem(e); }
        }
    }
}

public static partial class GitHub
{
    /// Letters, digits and single hyphens, as GitHub allows.
    public static bool Valid(string org) => Name().IsMatch(org);
    [GeneratedRegex(@"^[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}\z")] private static partial Regex Name();
    public static string Query(string org) => $"search/issues?q=org:{org}+is:pr+is:open&per_page=1";
}
