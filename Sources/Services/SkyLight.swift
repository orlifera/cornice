import AppKit

// The window server's private interface. macOS has no public one for Spaces.
@_silgen_name("SLSMainConnectionID") private func SLSMainConnectionID() -> Int32
@_silgen_name("SLSCopyManagedDisplaySpaces") private func SLSCopyManagedDisplaySpaces(_ c: Int32) -> Unmanaged<CFArray>?
@_silgen_name("SLSCopySpacesForWindows") private func SLSCopySpacesForWindows(_ c: Int32, _ mask: Int32, _ windows: CFArray) -> Unmanaged<CFArray>?
@_silgen_name("SLSSetAppearanceThemeLegacy") private func SLSSetAppearanceThemeLegacy(_ dark: Bool)
@_silgen_name("CGSSpaceCreate") private func CGSSpaceCreate(_ c: Int32, _ options: Int32, _ attributes: CFDictionary?) -> UInt64
@_silgen_name("CGSSpaceSetAbsoluteLevel") private func CGSSpaceSetAbsoluteLevel(_ c: Int32, _ space: UInt64, _ level: Int32)
@_silgen_name("CGSShowSpaces") private func CGSShowSpaces(_ c: Int32, _ spaces: CFArray)
@_silgen_name("CGSAddWindowsToSpaces") private func CGSAddWindowsToSpaces(_ c: Int32, _ windows: CFArray, _ spaces: CFArray)
@_silgen_name("CGSIsSymbolicHotKeyEnabled") private func CGSIsSymbolicHotKeyEnabled(_ key: Int32) -> Bool
@_silgen_name("CGSSetSymbolicHotKeyEnabled") private func CGSSetSymbolicHotKeyEnabled(_ key: Int32, _ on: Bool) -> Int32

enum SkyLight {
    static func spaces() -> [Space] {
        let c = SLSMainConnectionID()
        guard let raw = SLSCopyManagedDisplaySpaces(c)?.takeRetainedValue() as? [[String: Any]] else { return [] }
        func id(_ s: Any?) -> UInt64? { ((s as? [String: Any])?["id64"] as? NSNumber)?.uint64Value }
        let displays = raw.map { d in (current: id(d["Current Space"]) ?? 0, spaces: (d["Spaces"] as? [[String: Any]] ?? []).compactMap { s in id(s).map { (id: $0, full: (s["type"] as? NSNumber)?.intValue == 4) } }) }
        var apps: [UInt64: [Space.App]] = [:]
        let me = ProcessInfo.processInfo.processIdentifier
        for w in CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [] {
            guard w[kCGWindowLayer as String] as? Int == 0, let pid = w[kCGWindowOwnerPID as String] as? Int32, pid != me, (w[kCGWindowAlpha as String] as? Double ?? 0) > 0,
                  let n = w[kCGWindowNumber as String] as? Int, let b = w[kCGWindowBounds as String] as? [String: Any], (b["Width"] as? Double ?? 0) > 60, (b["Height"] as? Double ?? 0) > 60,
                  // A window on several Spaces belongs to none of them.
                  let on = SLSCopySpacesForWindows(c, 7, [n] as CFArray)?.takeRetainedValue() as? [NSNumber], on.count == 1 else { continue }
            apps[on[0].uint64Value, default: []].append(Space.App(id: pid, name: w[kCGWindowOwnerName as String] as? String ?? ""))
        }
        return Space.list(displays: displays, apps: apps)
    }
    /// A Space of our own, always shown. Windows in it stand still while macOS slides from one desktop to the next.
    /// Level 0 keeps them behind normal windows and the menu bar; a lower one puts them behind the wallpaper.
    private static let fixed: UInt64 = {
        let c = SLSMainConnectionID(), s = CGSSpaceCreate(c, 1, nil); guard s != 0 else { return 0 }
        CGSSpaceSetAbsoluteLevel(c, s, 0); CGSShowSpaces(c, [NSNumber(value: s)] as CFArray); return s
    }()
    @MainActor static func pin(_ w: NSWindow) { if fixed != 0 { CGSAddWindowsToSpaces(SLSMainConnectionID(), [w.windowNumber] as CFArray, [NSNumber(value: fixed)] as CFArray) } }
    /// Whether a display shows a full screen app.
    static func fullScreen(_ display: CGDirectDisplayID) -> Bool {
        guard let raw = SLSCopyManagedDisplaySpaces(SLSMainConnectionID())?.takeRetainedValue() as? [[String: Any]] else { return false }
        let id = CGDisplayCreateUUIDFromDisplayID(display).flatMap { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String? }
        // Without separate Spaces per display there is one entry for all of them.
        let mine = raw.first { $0["Display Identifier"] as? String == id } ?? raw.first
        return ((mine?["Current Space"] as? [String: Any])?["type"] as? NSNumber)?.intValue == 4
    }
    /// Turns on "Switch to Desktop N" for as long as it takes to use it, if the user has it off.
    @MainActor static func withDesktopShortcut(_ n: Int, _ press: () -> Void) {
        let key = Int32(117 + n), on = CGSIsSymbolicHotKeyEnabled(key)
        if !on { _ = CGSSetSymbolicHotKeyEnabled(key, true) }
        press()
        if !on { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { _ = CGSSetSymbolicHotKeyEnabled(key, false) } }
    }
    static func setDark(_ on: Bool) { SLSSetAppearanceThemeLegacy(on) }
}
