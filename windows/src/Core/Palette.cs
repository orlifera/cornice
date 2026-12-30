using System.Globalization;
using System.Text.Json;

namespace Cornice.Core;

public sealed record Ansi(uint Red, uint Green, uint Yellow, uint Blue, uint Magenta, uint Cyan);

/// One colour theme. `Terminal` is the colder variant for everything drawn inside the terminal.
public sealed record Palette(string Name, Ansi Ansi, uint Pill, uint Text, uint Subtext, uint Muted, uint Separator, uint Icon, uint Highlight, uint OnHighlight, uint Accent, uint Warning, uint Critical)
{
    public const string Fallback = "catppuccin", Tavolozza = "tavolozza";
    public static IReadOnlyList<string> Names { get; } = ["catppuccin", "horatii", "tago-bay", "red-fuji", "great-wave"];
    public static Palette? Named(string name) => all.FirstOrDefault(p => p[0].Name == name)?[0];
    public Palette Terminal => all.FirstOrDefault(p => p[0].Name == Name)?[1] ?? this;
    public static string Title(string setting) => setting switch
    {
        "auto" => "Follow the wallpaper", Tavolozza => "Follow Tavolozza", _ => string.Join(' ', setting.Split('-').Select(w => w.Length == 0 ? w : char.ToUpperInvariant(w[0]) + w[1..])),
    };

    /// Wallpaper file name fragments, checked in order. Every fragment of a rule must appear.
    static readonly (string Theme, string[] Parts)[] rules = [
        ("horatii", ["horati"]), ("tago-bay", ["tago"]), ("tago-bay", ["ejiri"]), ("red-fuji", ["red", "fuji"]),
        ("red-fuji", ["gaifu"]), ("great-wave", ["wave"]), ("great-wave", ["kanagawa"])];
    public static string? Matching(string? wallpaper)
    {
        var file = wallpaper?.Split('\\', '/')[^1].ToLowerInvariant(); if (string.IsNullOrEmpty(file)) return null;
        return rules.FirstOrDefault(r => r.Parts.All(file.Contains)).Theme;
    }
    /// The palette for a setting ("auto" or a name) and the current wallpaper. "tavolozza" takes the colours which
    /// that app made from the wallpaper. Without them it is the same as "auto".
    public static Palette Resolve(string setting, string? wallpaper, string? tavolozza = null)
    {
        if (setting == Tavolozza && tavolozza != null && FromTavolozza(tavolozza) is { } p) return p;
        var name = setting is "auto" or Tavolozza ? Matching(wallpaper) ?? Fallback : setting;
        return Named(name) ?? Named(Fallback)!;
    }
    /// Reads Tavolozza's palette file: https://github.com/orlifera/tavolozza/blob/main/docs/palette-file.md
    /// Null if anything is missing, or if the file is of a newer kind.
    public static Palette? FromTavolozza(string json)
    {
        try
        {
            using var d = JsonDocument.Parse(json); var r = d.RootElement;
            if (r.GetProperty("version").GetInt32() != 1) return null;
            var k = r.GetProperty("dark"); uint C(string key) => Rgb.Parse(k.GetProperty(key).GetString());
            var a = k.GetProperty("ansi").EnumerateArray().Select(e => Rgb.Parse(e.GetString())).ToArray(); if (a.Length != 16) return null;
            return new(Tavolozza, new(a[1], a[2], a[3], a[4], a[5], a[6]), C("background"), C("text"), C("subtext"), C("muted"), C("border"), C("accent"), C("accent"), C("onAccent"), a[6], a[3], a[1]);
        }
        catch (Exception e) when (e is JsonException or KeyNotFoundException or InvalidOperationException or FormatException) { return null; }
    }

    static Palette New(string name, Ansi ansi, uint pill, uint text, uint subtext, uint muted, uint separator, uint icon, uint highlight, uint onHighlight, uint accent, uint warning, uint critical) =>
        new(name, ansi, pill, text, subtext, muted, separator, icon, highlight, onHighlight, accent, warning, critical);
    /// For the bar, then for the terminal.
    static readonly Palette[][] all = [
        [New("catppuccin", new(0xed8796, 0xa6da95, 0xeed49f, 0x8aadf4, 0xc6a0f6, 0x8bd5ca), 0x24273a, 0xcad3f5, 0xa5adcb, 0x8087a2, 0x494d64, 0x91d7e3, 0xb7bdf8, 0x181926, 0x8bd5ca, 0xc6a0f6, 0xf5bde6),
         New("catppuccin", new(0xed8796, 0xa6da95, 0xd9e2a2, 0x8aadf4, 0xc6a0f6, 0x8bd5ca), 0x24273a, 0xcad3f5, 0xa5adcb, 0x8087a2, 0x494d64, 0x91d7e3, 0xb7bdf8, 0x181926, 0x8bd5ca, 0xd9e2a2, 0xf5bde6)],
        [New("horatii", new(0xc9463a, 0x9a9a5c, 0xd1a24a, 0x8fa9c2, 0xb07a8a, 0x8fb8b0), 0x2a2521, 0xe8dcc4, 0xb8a98c, 0x8a7d69, 0x5a4d40, 0xb3382c, 0xb3382c, 0xf3e9d6, 0xd8b46a, 0xe0913f, 0xff4d3d),
         New("horatii", new(0xd06d7c, 0x8aa892, 0xb9c27a, 0x8fa9d8, 0xa892c0, 0x8fb8c4), 0x1b1d2a, 0xdcdfe8, 0xb0b4c2, 0x7f8496, 0x474b60, 0xd06d7c, 0xd06d7c, 0xf3e9d6, 0x8fa9d8, 0xb9c27a, 0xe0687a)],
        [New("tago-bay", new(0xc96a5a, 0x7fa27a, 0xd7b580, 0x5f88a8, 0xa58aa0, 0x86b0aa), 0x1f2a36, 0xeadfc7, 0xc4b79c, 0x8c968f, 0x495b5f, 0x86b0aa, 0xd7b580, 0x1f2a36, 0x8fc1b8, 0xd9a85c, 0xc96a5a),
         New("tago-bay", new(0xd0778a, 0x7fa898, 0xb8c384, 0x6f9ac0, 0x9d8fb8, 0x86b0aa), 0x18252f, 0xdfe8ea, 0xb2c0c2, 0x83959a, 0x456070, 0x86b0aa, 0x9fc9c2, 0x1f2a36, 0x8fc1b8, 0xb8c384, 0xd0778a)],
        [New("red-fuji", new(0xb0432e, 0x7fb08f, 0xe0b060, 0x5f8fd0, 0xb58ab8, 0x9dc4e8), 0x1c2b45, 0xf0ecd5, 0xc9d3d6, 0x8ea0b8, 0x3d5a86, 0x9dc4e8, 0xb0432e, 0xf6f1e0, 0x7fb08f, 0xd9944a, 0xe0523c),
         New("red-fuji", new(0xd4707c, 0x74b0a0, 0xbcc47f, 0x5f8fd0, 0xa48cc4, 0x8fc2e8), 0x15203a, 0xdde8f2, 0xb3c2d0, 0x7e8fa3, 0x3a557d, 0x9dc4e8, 0xd3e2f0, 0xf6f1e0, 0x74b0a0, 0xbcc47f, 0xd4707c)],
        [New("great-wave", new(0xd96b5c, 0x8fb59a, 0xd4b07a, 0x5f86c9, 0xa293c4, 0x6fb1c9), 0x1b2748, 0xf2ecdc, 0xc9c6b5, 0x8a9ab0, 0x3a4a6c, 0x9cc3dd, 0xf2ecdc, 0x1b234a, 0x6fb1c9, 0xd4b07a, 0xd96b5c),
         New("great-wave", new(0xd9687a, 0x7fb3a4, 0xbdc98a, 0x6b91d4, 0xa293c4, 0x6fb1c9), 0x151f40, 0xe4ecf5, 0xb6c4d4, 0x7d90a8, 0x3e4f78, 0x9cc3dd, 0xdce9f5, 0x1b234a, 0x6fb1c9, 0xbdc98a, 0xd9687a)],    ];
}

public static class Rgb
{
    public static uint Parse(string? s) => s is { Length: 7 } && s[0] == '#' && uint.TryParse(s.AsSpan(1), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out var v) ? v : throw new FormatException("not a colour: " + s);
    public static string Hex(uint c) => $"#{c & 0xffffff:x6}";
    public static (double R, double G, double B) Parts(uint c) => (c >> 16 & 255, c >> 8 & 255, c & 255);
    static uint Make(double r, double g, double b) => (uint)r << 16 | (uint)g << 8 | (uint)b;
    public static uint Mix(uint a, uint b, double t)
    {
        var (x, y) = (Parts(a), Parts(b)); return Make(Math.Floor(x.R + (y.R - x.R) * t), Math.Floor(x.G + (y.G - x.G) * t), Math.Floor(x.B + (y.B - x.B) * t));
    }
    public static uint Lift(uint c, double amount) => Mix(c, 0xffffff, amount);
    public static (double H, double S, double L) Hsl(uint c)
    {
        var p = Parts(c); double r = p.R / 255, g = p.G / 255, b = p.B / 255, hi = Math.Max(r, Math.Max(g, b)), lo = Math.Min(r, Math.Min(g, b)), l = (hi + lo) / 2;
        if (hi == lo) return (0, 0, l);
        double d = hi - lo, s = l > 0.5 ? d / (2 - hi - lo) : d / (hi + lo), h = hi == r ? (g - b) / d + (g < b ? 6 : 0) : hi == g ? (b - r) / d + 2 : (r - g) / d + 4;
        return (h / 6, s, l);
    }
    public static uint From(double h, double s, double l)
    {
        static double Byte(double v) => Math.Floor(v * 255 + 0.5);
        if (s == 0) return Make(Byte(l), Byte(l), Byte(l));
        double q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
        double Hue(double x)
        {
            double t = x < 0 ? x + 1 : x > 1 ? x - 1 : x;
            return t < 1 / 6.0 ? p + (q - p) * 6 * t : t < 0.5 ? q : t < 2 / 3.0 ? p + (q - p) * (2 / 3.0 - t) * 6 : p;
        }
        return Make(Byte(Hue(h + 1 / 3.0)), Byte(Hue(h)), Byte(Hue(h - 1 / 3.0)));
    }
    /// The same hue, dark enough to read on light glass.
    public static uint Dark(uint c, double limit = 0.34) { var v = Hsl(c); return v.L <= limit ? c : From(v.H, v.S, limit); }
}

/// The palette as a colour scheme for Windows Terminal, which reads it from a folder of Cornice's own.
public static class TerminalScheme
{
    public static string Json(Palette palette)
    {
        var t = palette.Terminal; var a = t.Ansi; var l = new Dictionary<string, string> { ["name"] = "Cornice" };
        void Add(string k, uint c) => l[k] = Rgb.Hex(c);
        Add("background", t.Pill); Add("foreground", t.Text); Add("cursorColor", t.Accent); Add("selectionBackground", t.Separator);
        Add("black", t.Separator); Add("white", t.Subtext); Add("brightBlack", t.Muted); Add("brightWhite", t.Text);
        foreach (var (k, c) in new[] { ("red", a.Red), ("green", a.Green), ("yellow", a.Yellow), ("blue", a.Blue), ("purple", a.Magenta), ("cyan", a.Cyan) }) { Add(k, c); Add("bright" + char.ToUpperInvariant(k[0]) + k[1..], Rgb.Lift(c, 0.15)); }
        return JsonSerializer.Serialize(new { schemes = new[] { l } }, new JsonSerializerOptions { WriteIndented = true });
    }
}
