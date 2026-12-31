import Foundation
import Observation

@MainActor @Observable final class WeatherModel {
    static let shared = WeatherModel()
    private(set) var weather: Weather?
    private(set) var place: Place?
    @ObservationIgnored private var found: Place?
    @ObservationIgnored private var work: Task<Void, Never>?

    func start() {
        refresh(); every(900) { [weak self] in self?.refresh() }
        // Another network can mean another place.
        onWake { [weak self] in self?.refresh(moved: true) }; NetworkModel.shared.onChange.append { [weak self] in self?.refresh(moved: true) }
        var last = store.state.place; store.onChange.append { [weak self] in if store.state.place != last { last = store.state.place; self?.refresh() } }
    }
    #if DEBUG
    func sample() { work?.cancel(); place = Place(lat: 35, lon: 135.8, name: "Kyoto"); weather = Weather(symbol: "cloud.sun.fill", summary: "Partly cloudy", temperature: 9, feels: 7, humidity: 62, wind: 13, gusts: 24, direction: "NE", uv: 1.4, uvMax: 2.1, sunrise: "7:01 AM", sunset: "4:52 PM") }
    #endif
    func refresh(moved: Bool = false) {
        guard !sampling else { return }
        work?.cancel()
        work = Task {
            for wait in [2.0, 30, 120, 0] { // tries again soon after a failure, for example while the network comes back
                if moved || wait > 2 { try? await Task.sleep(for: .seconds(2)) }
                if Task.isCancelled { return }
                do { try await load(moved: moved); return } catch { if wait > 0 { try? await Task.sleep(for: .seconds(wait)) } }
            }
        }
    }
    private func load(moved: Bool) async throws {
        var at = store.state.place ?? (moved ? nil : found)
        if at == nil { at = try JSONDecoder().decode(NetworkPlace.self, from: await Self.get(URL(string: "https://ipinfo.io/json")!)).place; found = at }
        guard let at else { throw URLError(.cannotParseResponse) }
        let w = try Weather.parse(await Self.get(Weather.url(at)))
        if !Task.isCancelled { weather = w; place = at }
    }
    private static func get(_ u: URL) async throws -> Data {
        let (d, r) = try await URLSession.shared.data(for: URLRequest(url: u, timeoutInterval: 10))
        guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }
}

/// Open pull requests of the organisation in the settings. `gh` holds the login, so no token passes through here.
@MainActor @Observable final class GitHubModel {
    static let shared = GitHubModel()
    private(set) var open: Int?
    @ObservationIgnored fileprivate static let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first(where: FileManager.default.isExecutableFile)

    func start() {
        refresh(); every(300) { [weak self] in self?.refresh() }; onWake { [weak self] in self?.refresh() }
        var last = store.state.githubOrg; store.onChange.append { [weak self] in if store.state.githubOrg != last { last = store.state.githubOrg; self?.open = nil; self?.refresh() } }
    }
    #if DEBUG
    func sample() { store.update { $0.githubOrg = "example" }; open = 4 }
    #endif
    func refresh() {
        guard !sampling else { return }
        let org = store.state.githubOrg; guard GitHub.valid(org), let gh = Self.gh else { return }
        Task {
            let out = await run(gh, ["api", GitHub.query(org), "--jq", ".total_count"])
            if org == store.state.githubOrg, let n = out.flatMap({ Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }) { open = n } // offline: keep the last number
        }
    }
}

/// Your repositories whose default branch fails its checks, asked through `gh` like the pull requests.
@MainActor @Observable final class ChecksModel {
    static let shared = ChecksModel()
    private(set) var failing: [GitHub.Failing] = []

    func start() { refresh(); every(300) { [weak self] in self?.refresh() }; onWake { [weak self] in self?.refresh() } }
    #if DEBUG
    func sample() { failing = [] }
    #endif
    func refresh() {
        guard !sampling, let gh = GitHubModel.gh else { return }
        Task { if let out = await run(gh, ["api", "graphql", "-f", "query=" + GitHub.checks]), let f = GitHub.failing(Data(out.utf8)), !sampling { failing = f } } // offline: keep the last answer
    }
}
