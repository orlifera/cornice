#if DEBUG
import AppKit
import SwiftUI

/// Draws the bar, a popup or the settings with made-up readings, without showing anything, for the tests of the screens.
/// CORNICE_SCREEN is "bar", "settings" or the id of a widget with a popup. The glass itself is drawn by macOS on the
/// screen, so a plain colour stands in for it. Not part of release builds.
@MainActor enum Snapshot {
    static func take(to path: String) {
        DebugDriver.sample(); ThemeService.shared.sample()
        let screen = ProcessInfo.processInfo.environment["CORNICE_SCREEN"] ?? "bar"
        if screen == "settings" { let w = SettingsWindow.make(); w.setContentSize(CGSize(width: 460, height: 1010)); Shot.save(w, to: path); return }
        if screen == "bar" { draw(bar.frame(width: 1440, height: BarController.height), path); return }
        guard let p = Widgets.all.first(where: { $0.id == screen })?.popup else { print("no popup for \(screen)"); exit(1) }
        draw(PopupController.card(p()).background(Shade(radius: 0)), path)
    }
    private static var bar: some View {
        let on = Widgets.all.filter { !store.state.hidden.contains($0.id) }
        func pills(_ right: Bool) -> some View { ForEach(on.filter { $0.right == right }) { PillView(info: $0, click: {}, resized: { _ in }).fixedSize(horizontal: true, vertical: false).frame(height: BarController.pill) } }
        return HStack(spacing: BarController.gap) { pills(false); Spacer(); pills(true) }.padding(.horizontal, BarController.margin)
    }
    private static func draw(_ view: some View, _ path: String) {
        let v = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor))), w = NSWindow(contentRect: CGRect(origin: .zero, size: v.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = v; Shot.save(w, to: path, fit: true)
    }
}
#endif
