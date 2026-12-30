import SwiftUI

/// The wind, with the rest of the weather in the popup.
@MainActor enum WeatherWidget {
    static let info = WidgetInfo(id: "weather", name: "Weather", symbol: "wind", shown: { WeatherModel.shared.weather != nil }, popup: { AnyView(Card()) }, face: { AnyView(Face()) })
    private struct Face: View { var body: some View { if let w = WeatherModel.shared.weather { Themed { PillLabel("wind", "\(w.direction) \(w.wind) km/h", $0.icon) } } } }
    private struct Card: View {
        var body: some View {
            if let w = WeatherModel.shared.weather {
                let moon = Weather.moon(clock)
                Themed { look in
                    HStack(spacing: 10) {
                        Image(systemName: w.symbol).font(.system(size: 24)).foregroundStyle(look.icon).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) { Heading("\(w.temperature)°C · \(w.summary)"); if let n = WeatherModel.shared.place?.name { Text(n).font(.system(size: 12)).foregroundStyle(.secondary) } }
                    }
                }
                Divider()
                Row("Feels like", "\(w.feels)°C"); Row("Humidity", "\(w.humidity)%")
                Row("UV index", String(format: "%.1f", w.uv) + (w.uvMax.map { String(format: " (max %.1f)", $0) } ?? ""))
                Row("Gusts", "\(w.gusts) km/h"); Row("Sunrise", w.sunrise); Row("Sunset", w.sunset); Row("Moon", "\(moon.name) \(moon.percent)%")
            }
        }
    }
}

/// Open pull requests of one organisation.
@MainActor enum GitHubWidget {
    static let info = WidgetInfo(id: "github", name: "Open pull requests", symbol: "arrow.triangle.branch", shown: { GitHubModel.shared.open != nil && !store.state.githubOrg.isEmpty },
                                 click: { let o = store.state.githubOrg; if GitHub.valid(o) { openTarget("https://github.com/orgs/\(o)/pulls") } }, face: { AnyView(Face()) })
    private struct Face: View { var body: some View { if let n = GitHubModel.shared.open { Themed { PillLabel("arrow.triangle.branch", "\(n)", n > 0 ? $0.accent : $0.icon) } } } }
}
