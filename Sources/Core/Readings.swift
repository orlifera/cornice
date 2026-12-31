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

    /// The state of the checks on the default branch of your own repositories, the 50 pushed to most recently.
    static let checks = "query { viewer { repositories(first: 50, ownerAffiliations: OWNER, isFork: false, isArchived: false, orderBy: {field: PUSHED_AT, direction: DESC}) { nodes { nameWithOwner url defaultBranchRef { target { ... on Commit { statusCheckRollup { state } } } } } } } }"
    struct Failing: Equatable, Identifiable { var name: String, url: String; var id: String { name } }
    /// The repositories whose default branch fails its checks. Nil when the answer is not what GitHub gives.
    static func failing(_ d: Data) -> [Failing]? {
        guard let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let nodes = (((o["data"] as? [String: Any])?["viewer"] as? [String: Any])?["repositories"] as? [String: Any])?["nodes"] as? [[String: Any]] else { return nil }
        return nodes.compactMap { n in
            let state = (((n["defaultBranchRef"] as? [String: Any])?["target"] as? [String: Any])?["statusCheckRollup"] as? [String: Any])?["state"] as? String
            // The address is opened on a click, so it has to be GitHub's.
            guard state == "FAILURE" || state == "ERROR", let name = n["nameWithOwner"] as? String, let url = n["url"] as? String, url.hasPrefix("https://github.com/") else { return nil }
            return Failing(name: name, url: url)
        }
    }
}
