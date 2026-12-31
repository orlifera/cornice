import SwiftUI

/// One widget: a face for the pill, and a click or a popup.
struct WidgetInfo: Identifiable {
    var id, name, symbol: String
    var right = false
    /// The face has several buttons of its own.
    var parts = false
    /// Whether there is anything to show right now.
    var shown: @MainActor () -> Bool = { true }
    var click: (@MainActor () -> Void)?
    var opened: (@MainActor () -> Void)?
    var popup: (@MainActor () -> AnyView)?
    var face: @MainActor () -> AnyView
}

/// In the order they appear, left to right.
@MainActor enum Widgets {
    static let all: [WidgetInfo] = [SpacesWidget.info, WeatherWidget.info, GitHubWidget.info, ChecksWidget.info, ClaudeWidget.info, StatsWidget.info, ClockWidgets.date, ClockWidgets.time, WifiWidget.info, BatteryWidget.info, ControlWidget.info]
}

// MARK: Pieces

struct PillLabel: View {
    let symbol: String, text: String?, tint: Color
    init(_ symbol: String, _ text: String?, _ tint: Color) { self.symbol = symbol; self.text = text; self.tint = tint }
    var body: some View { HStack(spacing: 6) { Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(tint).accessibilityHidden(true); if let text { Text(text) } } }
}
struct Row: View {
    let label: String, value: String
    init(_ l: String, _ v: String) { label = l; value = v }
    var body: some View { HStack { Text(label).foregroundStyle(.secondary); Spacer(); Text(value).fontWeight(.medium).monospacedDigit().textSelection(.enabled) }.lineLimit(1).accessibilityElement(children: .combine) }
}
struct Heading: View { let text: String; init(_ t: String) { text = t }; var body: some View { Text(text).font(.system(size: 14, weight: .semibold)).accessibilityAddTraits(.isHeader) } }
