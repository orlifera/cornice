import AppKit

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var stop: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ n: Notification) {
        if customData == nil, let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { NSApp.terminate(nil); return }
        #if DEBUG
        if let p = ProcessInfo.processInfo.environment["CORNICE_SNAPSHOT"], customData != nil { Snapshot.take(to: p); return }
        #endif
        NSApp.mainMenu = Self.mainMenu()
        signal(SIGTERM, SIG_IGN); stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stop?.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }; stop?.resume()
        ThemeService.shared.start(); SpacesModel.shared.start(); Minute.shared.start(); SystemStats.shared.start(); NetworkModel.shared.start()
        WeatherModel.shared.start(); GitHubModel.shared.start(); ChecksModel.shared.start(); ClaudeModel.shared.start(); Bars.shared.start()
        if customData == nil { Keys.ask() }
        #if DEBUG
        DebugDriver.start()
        #endif
    }
    /// The bar has no menu bar icon, so opening the app again shows the settings.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { SettingsWindow.show(); return false }
    func applicationWillTerminate(_ n: Notification) { Controls.shared.setAwake(false) }

    /// Never on screen, but it is what makes ⌘C, ⌘V and ⌘W work in the settings.
    private static func mainMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let m = NSMenu(title: title); for (t, a, k) in items { m.addItem(withTitle: t, action: a, keyEquivalent: k) }
            let i = NSMenuItem(title: title, action: nil, keyEquivalent: ""); i.submenu = m; main.addItem(i)
        }
        add("Cornice", [("Quit Cornice", #selector(NSApplication.terminate), "q")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut), "x"), ("Copy", #selector(NSText.copy), "c"), ("Paste", #selector(NSText.paste), "v"), ("Select All", #selector(NSText.selectAll), "a")])
        add("Window", [("Close", #selector(NSWindow.performClose), "w")])
        return main
    }
}
