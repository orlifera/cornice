import SwiftUI

/// The palette on glass. Text follows the system; icons and the active Space take the theme's colours.
@MainActor struct Look {
    let palette: Palette, scheme: ColorScheme
    static func color(_ c: UInt32) -> Color { let p = RGB.parts(c); return Color(red: p.0 / 255, green: p.1 / 255, blue: p.2 / 255) }
    private func readable(_ c: UInt32) -> Color { Self.color(scheme == .dark ? c : RGB.dark(c)) }
    var icon: Color { readable(palette.icon) }
    var accent: Color { readable(palette.accent) }
    var warning: Color { readable(palette.warning) }
    var critical: Color { readable(palette.critical) }
    var highlight: Color { Self.color(palette.highlight) }
    var onHighlight: Color { Self.color(palette.onHighlight) }
    func of(_ l: Level) -> Color { switch l { case .normal: icon; case .warning: warning; case .critical: critical } }
}
/// Hands the current colours to its content and redraws it when they change.
struct Themed<C: View>: View {
    @ViewBuilder let content: (Look) -> C
    @Environment(\.colorScheme) private var scheme
    var body: some View { content(Look(palette: ThemeService.shared.palette, scheme: scheme)) }
}
/// Some of the theme's dark tone in the glass, because light text is hard to read over a light wallpaper.
struct Shade: View {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    var body: some View { RoundedRectangle(cornerRadius: radius, style: .circular).fill(Look.color(ThemeService.shared.palette.pill).opacity(scheme == .dark ? 0.48 : 0)) }
}
