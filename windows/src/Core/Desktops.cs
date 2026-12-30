namespace Cornice.Core;

/// A program with a window on a desktop. Key finds its icon.
public sealed record Program(string Key, string Name);

/// One virtual desktop.
public sealed record Desktop(Guid Id, int Number, string? Name, bool Active, IReadOnlyList<Program> Programs)
{
    public string Title => string.IsNullOrWhiteSpace(Name) ? $"Desktop {Number}" : Name;

    /// From the values VirtualDesktopIDs and CurrentVirtualDesktop, where Windows keeps sixteen bytes for each.
    /// Until there is a second desktop they can be missing.
    public static List<Desktop> List(byte[]? ids, byte[]? current, Func<Guid, string?> name, IEnumerable<(Guid Desktop, Program Program)> windows)
    {
        var all = new List<Guid>(); for (int i = 0; ids != null && i + 16 <= ids.Length; i += 16) all.Add(new Guid(ids.AsSpan(i, 16)));
        var now = current is { Length: 16 } ? new Guid(current) : Guid.Empty; if (all.Count == 0) all.Add(now);
        var programs = windows.ToLookup(w => w.Desktop, w => w.Program);
        return all.Select((id, i) => new Desktop(id, i + 1, name(id), id == now || all.Count == 1,
            (all.Count == 1 ? windows.Select(w => w.Program) : programs[id]).DistinctBy(p => p.Key).OrderBy(p => p.Name, StringComparer.OrdinalIgnoreCase).ThenBy(p => p.Key).ToList())).ToList();
    }
    /// With many desktops only the active one shows its programs, to leave room for the other pills.
    public IEnumerable<Program> Icons(int count) => Active || count <= 5 ? Programs.Take(4) : [];
    /// How many desktops to go to the right (or, below zero, to the left) to reach one. Null when it isn't there.
    public static int? Steps(IReadOnlyList<Desktop> all, Guid to)
    {
        int a = -1, b = -1; for (int i = 0; i < all.Count; i++) { if (all[i].Active) a = i; if (all[i].Id == to) b = i; }
        return a < 0 || b < 0 ? null : b - a;
    }
}

/// Where the pills go. The Mac app has the width of a big screen; here everything has to fit on a small one too.
public static class Layout
{
    public const double Height = 40, Pill = 30, Gap = 6, Margin = 12, Least = 90;
    /// Rank 0 always stays. When there is no room, the highest rank goes first. A pill that shrinks may get as narrow as `Least`.
    public sealed record Item(string Id, double Width, bool Right, int Rank = 0, bool Shrinks = false);

    public static Dictionary<string, (double X, double Width)> Place(IEnumerable<Item> items, double width)
    {
        var all = items.Where(i => i.Width > 0).ToList(); double Free() => width - 2 * Margin - all.Sum(i => i.Width) - Gap * Math.Max(0, all.Count - 1);
        while (Free() < 0)
        {
            int k = all.FindIndex(i => i.Shrinks && i.Width + Free() >= Math.Min(Least, i.Width));
            if (k >= 0) { all[k] = all[k] with { Width = all[k].Width + Free() }; break; }
            if (all.Where(i => i.Rank > 0).MaxBy(i => i.Rank) is not { } last) break;
            all.Remove(last);
        }
        var at = new Dictionary<string, (double, double)>(); double x = Margin;
        foreach (var i in all.Where(i => !i.Right)) { at[i.Id] = (x, i.Width); x += i.Width + Gap; }
        x = width - Margin; foreach (var i in all.Where(i => i.Right).Reverse()) { x -= i.Width; at[i.Id] = (x, i.Width); x -= Gap; }
        return at;
    }
    /// The left edge of a card under a pill, inside the screen.
    public static double Card(double pill, double pillWidth, double card, double width) => Math.Max(Margin, Math.Min(pill + pillWidth / 2 - card / 2, width - Margin - card));
}
