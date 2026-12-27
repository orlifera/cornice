import Foundation

struct Ansi: Equatable { var red, green, yellow, blue, magenta, cyan: UInt32 }

/// One colour theme. `terminal` holds the colder variant for everything drawn inside the terminal.
struct Palette: Equatable {
    var name: String
    var pill, text, subtext, muted, separator, icon, highlight, onHighlight, accent, warning, critical: UInt32
    var opacity: Double
    var ansi: Ansi

    static let fallback = "catppuccin"
    static let names = ["catppuccin", "horatii", "tago-bay", "red-fuji", "great-wave"]
    static func named(_ n: String) -> Palette? { all[n]?.bar }
    /// The palette as the terminal sees it.
    var terminal: Palette { Self.all[name]?.terminal ?? self }

    /// Wallpaper file name fragments, checked in order. Every fragment of a rule must appear.
    private static let rules: [(String, [String])] = [
        ("horatii", ["horati"]), ("tago-bay", ["tago"]), ("tago-bay", ["ejiri"]), ("red-fuji", ["red", "fuji"]),
        ("red-fuji", ["gaifu"]), ("great-wave", ["wave"]), ("great-wave", ["kanagawa"])]
    static func matching(wallpaper path: String?) -> String? {
        guard let file = path.map({ ($0 as NSString).lastPathComponent.lowercased() }), !file.isEmpty else { return nil }
        return rules.first { $0.1.allSatisfy(file.contains) }?.0
    }
    /// The theme to show for a setting ("auto" or a name) and the current wallpaper.
    /// "tavolozza" takes the colours that app made from the wallpaper. Without them it is the same as "auto".
    static func resolve(_ setting: String, wallpaper: String?, tavolozza: @autoclosure () -> Data? = nil) -> Palette {
        if setting == Self.tavolozza, let p = tavolozza().flatMap(Palette.init(tavolozza:)) { return p }
        let name = setting == "auto" || setting == Self.tavolozza ? matching(wallpaper: wallpaper) ?? fallback : setting
        return named(name) ?? named(fallback)!
    }

    static let tavolozza = "tavolozza"

    private static let all: [String: (bar: Palette, terminal: Palette)] = [
        "catppuccin": pair(Palette(name: "catppuccin", pill: 0x24273a, text: 0xcad3f5, subtext: 0xa5adcb, muted: 0x8087a2, separator: 0x494d64, icon: 0x91d7e3, highlight: 0xb7bdf8, onHighlight: 0x181926, accent: 0x8bd5ca, warning: 0xc6a0f6, critical: 0xf5bde6, opacity: 0.45,
            ansi: Ansi(red: 0xed8796, green: 0xa6da95, yellow: 0xeed49f, blue: 0x8aadf4, magenta: 0xc6a0f6, cyan: 0x8bd5ca))) { $0.warning = 0xd9e2a2; $0.ansi.yellow = 0xd9e2a2 },
        "horatii": pair(Palette(name: "horatii", pill: 0x2a2521, text: 0xe8dcc4, subtext: 0xb8a98c, muted: 0x8a7d69, separator: 0x5a4d40, icon: 0xb3382c, highlight: 0xb3382c, onHighlight: 0xf3e9d6, accent: 0xd8b46a, warning: 0xe0913f, critical: 0xff4d3d, opacity: 0.32,
            ansi: Ansi(red: 0xc9463a, green: 0x9a9a5c, yellow: 0xd1a24a, blue: 0x8fa9c2, magenta: 0xb07a8a, cyan: 0x8fb8b0))) {
            $0.cool(pill: 0x1b1d2a, text: 0xdcdfe8, subtext: 0xb0b4c2, muted: 0x7f8496, separator: 0x474b60, icon: 0xd06d7c, highlight: 0xd06d7c, accent: 0x8fa9d8, warning: 0xb9c27a, critical: 0xe0687a,
                    Ansi(red: 0xd06d7c, green: 0x8aa892, yellow: 0xb9c27a, blue: 0x8fa9d8, magenta: 0xa892c0, cyan: 0x8fb8c4)) },
        "tago-bay": pair(Palette(name: "tago-bay", pill: 0x1f2a36, text: 0xeadfc7, subtext: 0xc4b79c, muted: 0x8c968f, separator: 0x495b5f, icon: 0x86b0aa, highlight: 0xd7b580, onHighlight: 0x1f2a36, accent: 0x8fc1b8, warning: 0xd9a85c, critical: 0xc96a5a, opacity: 0.72,
            ansi: Ansi(red: 0xc96a5a, green: 0x7fa27a, yellow: 0xd7b580, blue: 0x5f88a8, magenta: 0xa58aa0, cyan: 0x86b0aa))) {
            $0.cool(pill: 0x18252f, text: 0xdfe8ea, subtext: 0xb2c0c2, muted: 0x83959a, separator: 0x456070, icon: 0x86b0aa, highlight: 0x9fc9c2, accent: 0x8fc1b8, warning: 0xb8c384, critical: 0xd0778a,
                    Ansi(red: 0xd0778a, green: 0x7fa898, yellow: 0xb8c384, blue: 0x6f9ac0, magenta: 0x9d8fb8, cyan: 0x86b0aa)) },
        "red-fuji": pair(Palette(name: "red-fuji", pill: 0x1c2b45, text: 0xf0ecd5, subtext: 0xc9d3d6, muted: 0x8ea0b8, separator: 0x3d5a86, icon: 0x9dc4e8, highlight: 0xb0432e, onHighlight: 0xf6f1e0, accent: 0x7fb08f, warning: 0xd9944a, critical: 0xe0523c, opacity: 0.5,
            ansi: Ansi(red: 0xb0432e, green: 0x7fb08f, yellow: 0xe0b060, blue: 0x5f8fd0, magenta: 0xb58ab8, cyan: 0x9dc4e8))) {
            $0.cool(pill: 0x15203a, text: 0xdde8f2, subtext: 0xb3c2d0, muted: 0x7e8fa3, separator: 0x3a557d, icon: 0x9dc4e8, highlight: 0xd3e2f0, accent: 0x74b0a0, warning: 0xbcc47f, critical: 0xd4707c,
                    Ansi(red: 0xd4707c, green: 0x74b0a0, yellow: 0xbcc47f, blue: 0x5f8fd0, magenta: 0xa48cc4, cyan: 0x8fc2e8)) },
        "great-wave": pair(Palette(name: "great-wave", pill: 0x1b2748, text: 0xf2ecdc, subtext: 0xc9c6b5, muted: 0x8a9ab0, separator: 0x3a4a6c, icon: 0x9cc3dd, highlight: 0xf2ecdc, onHighlight: 0x1b234a, accent: 0x6fb1c9, warning: 0xd4b07a, critical: 0xd96b5c, opacity: 0.74,
            ansi: Ansi(red: 0xd96b5c, green: 0x8fb59a, yellow: 0xd4b07a, blue: 0x5f86c9, magenta: 0xa293c4, cyan: 0x6fb1c9))) {
            $0.cool(pill: 0x151f40, text: 0xe4ecf5, subtext: 0xb6c4d4, muted: 0x7d90a8, separator: 0x3e4f78, icon: 0x9cc3dd, highlight: 0xdce9f5, accent: 0x6fb1c9, warning: 0xbdc98a, critical: 0xd9687a,
                    Ansi(red: 0xd9687a, green: 0x7fb3a4, yellow: 0xbdc98a, blue: 0x6b91d4, magenta: 0xa293c4, cyan: 0x6fb1c9)) }]
    private static func pair(_ p: Palette, _ cool: (inout Palette) -> Void) -> (bar: Palette, terminal: Palette) { var t = p; cool(&t); return (p, t) }
    private mutating func cool(pill: UInt32, text: UInt32, subtext: UInt32, muted: UInt32, separator: UInt32, icon: UInt32, highlight: UInt32, accent: UInt32, warning: UInt32, critical: UInt32, _ ansi: Ansi) {
        self.pill = pill; self.text = text; self.subtext = subtext; self.muted = muted; self.separator = separator; self.icon = icon
        self.highlight = highlight; self.accent = accent; self.warning = warning; self.critical = critical; self.ansi = ansi
    }
}

extension Palette {
    /// Reads Tavolozza's palette file: https://github.com/orlifera/tavolozza/blob/main/docs/palette-file.md
    /// Nil if anything is missing, or if the file is of a newer kind.
    init?(tavolozza d: Data) {
        struct File: Decodable { struct Look: Decodable { var background, border, muted, subtext, text, accent, onAccent: String; var ansi: [String] }; var version: Int, dark: Look }
        guard let f = try? JSONDecoder().decode(File.self, from: d), f.version == 1, f.dark.ansi.count == 16 else { return nil }
        func c(_ s: String) -> UInt32? { s.count == 7 && s.hasPrefix("#") ? UInt32(s.dropFirst(), radix: 16) : nil }
        let k = f.dark, a = k.ansi.compactMap(c)
        guard a.count == 16, let pill = c(k.background), let text = c(k.text), let sub = c(k.subtext), let muted = c(k.muted), let border = c(k.border), let accent = c(k.accent), let on = c(k.onAccent) else { return nil }
        self.init(name: Self.tavolozza, pill: pill, text: text, subtext: sub, muted: muted, separator: border, icon: accent, highlight: accent, onHighlight: on, accent: a[6], warning: a[3], critical: a[1], opacity: 0.55,
                  ansi: Ansi(red: a[1], green: a[2], yellow: a[3], blue: a[4], magenta: a[5], cyan: a[6]))
    }
}

enum RGB {
    static func parts(_ c: UInt32) -> (Double, Double, Double) { (Double(c >> 16 & 255), Double(c >> 8 & 255), Double(c & 255)) }
    static func make(_ r: Double, _ g: Double, _ b: Double) -> UInt32 { UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b) }
    static func hex(_ c: UInt32) -> String { String(format: "#%06x", c & 0xffffff) }
    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        let x = parts(a), y = parts(b); return make((x.0 + (y.0 - x.0) * t).rounded(.down), (x.1 + (y.1 - x.1) * t).rounded(.down), (x.2 + (y.2 - x.2) * t).rounded(.down))
    }
    static func lift(_ c: UInt32, _ amount: Double) -> UInt32 { mix(c, 0xffffff, amount) }
    static func hsl(_ c: UInt32) -> (h: Double, s: Double, l: Double) {
        let p = parts(c), r = p.0 / 255, g = p.1 / 255, b = p.2 / 255, hi = max(r, g, b), lo = min(r, g, b), l = (hi + lo) / 2
        if hi == lo { return (0, 0, l) }
        let d = hi - lo, s = l > 0.5 ? d / (2 - hi - lo) : d / (hi + lo)
        let h = hi == r ? (g - b) / d + (g < b ? 6 : 0) : hi == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h / 6, s, l)
    }
    static func from(h: Double, s: Double, l: Double) -> UInt32 {
        func byte(_ v: Double) -> Double { (v * 255 + 0.5).rounded(.down) }
        if s == 0 { return make(byte(l), byte(l), byte(l)) }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q
        func hue(_ x: Double) -> Double {
            let t = x < 0 ? x + 1 : x > 1 ? x - 1 : x
            if t < 1 / 6.0 { return p + (q - p) * 6 * t }
            if t < 0.5 { return q }
            if t < 2 / 3.0 { return p + (q - p) * (2 / 3.0 - t) * 6 }
            return p
        }
        return make(byte(hue(h + 1 / 3.0)), byte(hue(h)), byte(hue(h - 1 / 3.0)))
    }
    /// The same hue, dark enough to read on light glass.
    static func dark(_ c: UInt32, max limit: Double = 0.34) -> UInt32 { let v = hsl(c); return v.l <= limit ? c : from(h: v.h, s: v.s, l: limit) }
}
