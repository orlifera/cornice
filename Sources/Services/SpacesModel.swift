import AppKit
import ApplicationServices
import Observation

@MainActor @Observable final class SpacesModel {
    static let shared = SpacesModel()
    private(set) var spaces: [Space] = []
    @ObservationIgnored private var icons: [Int32: NSImage] = [:]

    func start() {
        read()
        let c = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            c.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { SpacesModel.shared.read() } }
        }
        every(2) { [weak self] in self?.read() } // windows that open, close or move between Spaces are not announced
    }
    #if DEBUG
    func sample() {
        func app(_ n: Int32, _ path: String) -> Space.App { icons[-n] = NSWorkspace.shared.icon(forFile: "/System/Applications/" + path); return Space.App(id: -n, name: path) }
        spaces = [Space(id: 1, number: 1, active: true, apps: [app(1, "Calendar.app"), app(2, "Notes.app")]), Space(id: 2, number: 2, active: false, apps: [app(3, "Music.app")]), Space(id: 3, number: 3, active: false, apps: [])]
    }
    #endif
    func read() {
        guard !sampling else { return }
        let s = SkyLight.spaces(); guard s != spaces else { return }
        let alive = Set(s.flatMap(\.apps).map(\.id)); icons = icons.filter { alive.contains($0.key) }; spaces = s
    }
    func icon(_ app: Space.App) -> NSImage? {
        if let i = icons[app.id] { return i }
        let i = NSRunningApplication(processIdentifier: app.id)?.icon; icons[app.id] = i; return i
    }
    /// Uses macOS's own "Switch to Desktop N" shortcuts. They end at desktop 10.
    func go(_ s: Space) {
        guard !s.active else { return }
        if let n = s.number { let keys: [CGKeyCode] = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]; if n <= keys.count { SkyLight.withDesktopShortcut(n) { Keys.press(keys[n - 1], .maskControl) } } }
        else if let a = s.apps.first { NSRunningApplication(processIdentifier: a.id)?.activate() }
    }
    func missionControl() { openTarget("/System/Applications/Mission Control.app") }
}

/// Key presses and menus of other apps. Both need Accessibility access.
@MainActor enum Keys {
    static var allowed: Bool { sampling || AXIsProcessTrusted() }
    /// Shows the system's request when access is missing.
    @discardableResult static func ask() -> Bool { AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) }
    static func press(_ key: CGKeyCode, _ flags: CGEventFlags) {
        guard ask() else { return }
        for down in [true, false] { let e = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: key, keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap) }
    }
    /// Opens the Apple menu of the app in front, as if it was clicked in the menu bar.
    static func appleMenu() {
        guard ask(), let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        DispatchQueue.global(qos: .userInteractive).async { // the press returns only when the menu closes
            let app = AXUIElementCreateApplication(pid); var bar: CFTypeRef?, items: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &bar) == .success, let bar,
                  AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXVisibleChildrenAttribute as CFString, &items) == .success, let first = (items as? [AXUIElement])?.first else { return }
            AXUIElementPerformAction(first, kAXCancelAction as CFString); usleep(150_000); AXUIElementPerformAction(first, kAXPressAction as CFString)
        }
    }
}
