import Foundation

/// The system's wallpaper store. It keeps one entry per Space, buried in nested binary property lists, and has no public API.
enum Wallpaper {
    static let store = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
    typealias Node = [String: Any]

    static func current(in url: URL = store) -> String? { read(url).flatMap(current) }
    static func current(_ s: Node) -> String? {
        let displays = (s["Displays"] as? Node ?? [:]).sorted { $0.key < $1.key }.map(\.value)
        for case let n as Node in displays + [s["AllSpacesAndDisplays"] as Any] { if let d = desktop(n), let p = path(d) { return p } }
        return nil
    }
    static func read(_ url: URL) -> Node? { (try? Data(contentsOf: url)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? Node }

    private static func desktop(_ n: Node) -> Node? { ((n["Default"] as? Node ?? n)["Desktop"] as? Node).flatMap { $0["Content"] == nil ? nil : $0 } }
    /// The image file a Desktop entry shows.
    static func path(_ desktop: Node) -> String? {
        for c in (desktop["Content"] as? Node)?["Choices"] as? [Node] ?? [] {
            let raw = c["Configuration"], conf = raw as? Node ?? (raw as? Data).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? Node
            if let s = (conf?["url"] as? Node)?["relative"] as? String, let u = URL(string: s) { return u.path }
        }
        return nil
    }

    /// Gives every Space and display the Desktop content that was set last. The lock screen part is not touched.
    /// Returns how many entries changed.
    static func sync(_ s: inout Node) -> Int {
        var found: [Node] = []
        walk(&s) { found.append($0); return nil }
        guard let newest = found.max(by: { ($0["LastSet"] as? Date ?? .distantPast) < ($1["LastSet"] as? Date ?? .distantPast) }), let wanted = path(newest) else { return 0 }
        var n = 0
        walk(&s) { d in guard path(d) != wanted else { return nil }; n += 1; var d = d; d["Content"] = newest["Content"]; return d }
        return n
    }
    /// Visits the Desktop entry of every Space and display. A returned value replaces it.
    private static func walk(_ s: inout Node, _ visit: (Node) -> Node?) {
        func one(_ n: Node) -> Node {
            guard let d = desktop(n), let new = visit(d) else { return n }
            var n = n
            if var inner = n["Default"] as? Node { inner["Desktop"] = new; n["Default"] = inner } else { n["Desktop"] = new }
            return n
        }
        func each(_ v: Any?) -> Node? { (v as? Node)?.mapValues { ($0 as? Node).map(one) ?? $0 } }
        if let spaces = s["Spaces"] as? Node {
            s["Spaces"] = spaces.mapValues { v -> Any in
                guard var n = v as? Node else { return v }
                n = one(n); if let d = each(n["Displays"]) { n["Displays"] = d }
                return n
            }
        }
        if let d = each(s["Displays"]) { s["Displays"] = d }
    }

    /// Waits until the store has caught up with a wallpaper that was just set, then copies it to every Space.
    static func syncEverySpace(to file: String, in store: URL = store, wait: TimeInterval = 6) throws -> Int {
        let end = Date.now.addingTimeInterval(wait)
        var s = read(store) ?? [:]
        func recorded() -> Bool { var here = false; walk(&s) { if path($0) == file { here = true }; return nil }; return here }
        while !recorded() {
            // Without the new picture in the store, a sync would spread an old one.
            if Date.now > end { throw CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: "macOS did not record the new wallpaper"]) }
            Thread.sleep(forTimeInterval: 0.15); s = read(store) ?? [:]
        }
        let n = sync(&s); guard n > 0 else { return 0 }
        let stamp = DateFormatter(); stamp.locale = Locale(identifier: "en_US_POSIX"); stamp.dateFormat = "yyyyMMdd-HHmmss"
        try FileManager.default.copyItem(atPath: store.path, toPath: store.path + ".bak-" + stamp.string(from: .now))
        try PropertyListSerialization.data(fromPropertyList: s, format: .binary, options: 0).write(to: store, options: .atomic)
        return n
    }
}
