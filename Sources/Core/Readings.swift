import Foundation

/// How worrying a reading is.
enum Level { case normal, warning, critical
    static func of(_ v: Int, warning: Int, critical: Int) -> Level { v >= critical ? .critical : v >= warning ? .warning : .normal }
}

extension Date {
    /// When the clock shows its next minute.
    var nextMinute: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 + 60) }
}

struct Battery: Equatable {
    var percent: Int, plugged: Bool, minutes: Int? = nil
    var symbol: String { plugged ? "battery.100percent.bolt" : percent > 80 ? "battery.100percent" : percent > 60 ? "battery.75percent" : percent > 40 ? "battery.50percent" : percent > 20 ? "battery.25percent" : "battery.0percent" }
    var low: Bool { !plugged && percent < 30 }
    var remaining: String { minutes.map { String(format: "%d:%02d h", $0 / 60, $0 % 60) } ?? "No estimate" }
}

/// One Space. Full screen Spaces have no number.
struct Space: Equatable, Identifiable {
    struct App: Equatable, Identifiable { var id: Int32, name: String }
    var id: UInt64, number: Int?, active: Bool, apps: [App]

    /// Numbers the desktops the way macOS does (its Control + number shortcuts skip full screen Spaces).
    static func list(displays: [(current: UInt64, spaces: [(id: UInt64, full: Bool)])], apps: [UInt64: [App]]) -> [Space] {
        var n = 0
        return displays.flatMap { d in d.spaces.map { s in
            if !s.full { n += 1 }
            var seen = Set<String>()
            return Space(id: s.id, number: s.full ? nil : n, active: s.id == d.current, apps: (apps[s.id] ?? []).sorted { ($0.name, $0.id) < ($1.name, $1.id) }.filter { seen.insert($0.name).inserted })
        } }
    }
    /// With many Spaces only the active one shows its apps, so the pill stays clear of the notch.
    static func icons(_ s: Space, of count: Int) -> [App] { s.active || count <= 5 || s.number == nil ? Array(s.apps.prefix(4)) : [] }
}

enum GitHub {
    /// Letters, digits and single hyphens, as GitHub allows.
    static func valid(_ org: String) -> Bool { org.range(of: "^[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}$", options: .regularExpression) != nil }
    static func query(_ org: String) -> String { "search/issues?q=org:\(org)+is:pr+is:open&per_page=1" }
}
