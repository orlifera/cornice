#if DEBUG
import AppKit

/// Lets a script drive a Debug build that runs with CORNICE_DATA. Not part of release builds.
@MainActor enum DebugDriver {
    static func start() {
        guard let customData else { return }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("app.cornice.debug"), object: nil, queue: .main) { n in
            let words = (n.object as? String ?? "").split(separator: " ").map(String.init)
            MainActor.assumeIsolated { try? handle(words).write(toFile: customData + "/debug.txt", atomically: true, encoding: .utf8) }
        }
    }
    /// Made-up readings everywhere, instead of this Mac's.
    static func sample() {
        sampling = true; SpacesModel.shared.sample(); NetworkModel.shared.sample(); WeatherModel.shared.sample(); GitHubModel.shared.sample(); SystemStats.shared.sample(); Controls.shared.sample(); ChecksModel.shared.sample(); ClaudeModel.shared.sample()
    }
    private static func handle(_ w: [String]) -> String {
        switch w.first {
        case "popup": Bars.shared.open(w[1])
        case "close": Bars.shared.closePopup()
        case "settings": SettingsWindow.show()
        case "sample": sample()
        case "raise": Bars.shared.raise()
        case "theme": store.update { $0.theme = w[1] }
        default: break
        }
        let s = SystemStats.shared, x = WeatherModel.shared.weather
        return """
        theme \(ThemeService.shared.palette.name)
        spaces \(SpacesModel.shared.spaces.map { "\($0.number ?? 0)\($0.active ? "*" : "") \($0.apps.map(\.name))" })
        weather \(x.map { "\($0.direction) \($0.wind) km/h \($0.summary)" } ?? "-")
        github \(GitHubModel.shared.open ?? -1)
        checks \(ChecksModel.shared.failing.map(\.name))
        claude \(ClaudeSession.State.allCases.map { Claude.count(ClaudeModel.shared.sessions, $0) })
        temperature \(s.temperature ?? -1) memory \(s.memory?.gigabytes ?? -1) (\(s.memory?.percent ?? -1)%) cpu \(s.cpu ?? -1) battery \(String(describing: s.battery))
        wifi \(NetworkModel.shared.wifi) \(NetworkModel.shared.details)
        pills \(Bars.shared.frames)
        """
    }
}
#endif
