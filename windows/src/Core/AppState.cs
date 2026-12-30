namespace Cornice.Core;

public sealed record Place(double Lat, double Lon, string? Name = null)
{
    /// From the three fields in the settings. Null when they are not a place.
    public static Place? Parse(string lat, string lon, string name) =>
        Number(lat) is { } a && Number(lon) is { } o && Math.Abs(a) <= 90 && Math.Abs(o) <= 180 ? new(a, o, string.IsNullOrWhiteSpace(name) ? null : name.Trim()) : null;
    static double? Number(string s) => double.TryParse(s.Trim().Replace(',', '.'), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out var v) && double.IsFinite(v) ? v : null;
}

/// The settings. Everything personal lives here, in the user's own data folder, never in the source.
public sealed record AppState
{
    public string Theme { get; init; } = "auto";
    public List<string> Hidden { get; init; } = [];
    public string GithubOrg { get; init; } = "";
    /// Where to read the weather for. Null finds it from the network address.
    public Place? Place { get; init; }

    public AppState Show(string widget, bool on) { var l = Hidden.Where(h => h != widget).ToList(); if (!on) l.Add(widget); return this with { Hidden = l }; }
}
