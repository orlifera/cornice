import AppKit

// The window server's private interface. macOS has no public one for Spaces.
@_silgen_name("SLSMainConnectionID") private func SLSMainConnectionID() -> Int32
@_silgen_name("SLSCopyManagedDisplaySpaces") private func SLSCopyManagedDisplaySpaces(_ c: Int32) -> Unmanaged<CFArray>?
@_silgen_name("SLSCopySpacesForWindows") private func SLSCopySpacesForWindows(_ c: Int32, _ mask: Int32, _ windows: CFArray) -> Unmanaged<CFArray>?
@_silgen_name("SLSSetAppearanceThemeLegacy") private func SLSSetAppearanceThemeLegacy(_ dark: Bool)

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
    static func setDark(_ on: Bool) { SLSSetAppearanceThemeLegacy(on) }
}
