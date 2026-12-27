import AppKit

/// The right-click menu of every pill.
@MainActor enum BarMenu {
    private final class Item: NSMenuItem {
        private let go: () -> Void
        init(_ title: String, on: Bool = false, _ go: @escaping () -> Void) { self.go = go; super.init(title: title, action: #selector(run), keyEquivalent: ""); target = self; state = on ? .on : .off }
        required init(coder: NSCoder) { fatalError("not used") }
        @objc private func run() { go() }
    }
    static func make() -> NSMenu {
        let m = NSMenu(), themes = NSMenu()
        for n in ["auto", Palette.tavolozza] + Palette.names { themes.addItem(Item(themeTitle(n), on: store.state.theme == n) { store.update { $0.theme = n } }) }
        let t = NSMenuItem(title: "Theme", action: nil, keyEquivalent: ""); t.submenu = themes; m.addItem(t)
        m.addItem(Item("Settings…") { SettingsWindow.show() }); m.addItem(.separator()); m.addItem(Item("Quit Cornice") { NSApp.terminate(nil) })
        return m
    }
}
func themeTitle(_ n: String) -> String { n == "auto" ? "Follow the wallpaper" : n == Palette.tavolozza ? "Follow Tavolozza" : n.replacingOccurrences(of: "-", with: " ").capitalized }
