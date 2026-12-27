import Foundation

struct Place: Codable, Equatable { var lat: Double, lon: Double, name: String? }

/// The settings. Everything personal lives here, in the user's own data folder, never in the source.
struct AppState: Codable, Equatable {
    var theme = "auto"
    var hidden: [String] = []
    var githubOrg = ""
    /// Where to read the weather for. Nil finds it from the network address.
    var place: Place?

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), new = AppState()
        theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? new.theme
        hidden = try c.decodeIfPresent([String].self, forKey: .hidden) ?? new.hidden
        githubOrg = try c.decodeIfPresent(String.self, forKey: .githubOrg) ?? new.githubOrg
        place = try c.decodeIfPresent(Place.self, forKey: .place)
    }
}
