import SwiftUI

/// Red when a default branch of yours fails its checks. Not there otherwise.
@MainActor enum ChecksWidget {
    static let info = WidgetInfo(id: "checks", name: "Failing checks", symbol: "exclamationmark.triangle", shown: { !ChecksModel.shared.failing.isEmpty }, popup: { AnyView(Card()) }, face: { AnyView(Face()) })
    private struct Face: View { var body: some View { let n = ChecksModel.shared.failing.count; Themed { PillLabel("exclamationmark.triangle.fill", "\(n)", $0.critical) }.accessibilityElement().accessibilityLabel("\(n) failing checks") } }
    private struct Card: View {
        var body: some View {
            Heading("Failing checks")
            ForEach(ChecksModel.shared.failing) { r in
                Button { openTarget(r.url + "/actions"); Bars.shared.closePopup() } label: {
                    Themed { look in HStack(spacing: 8) { Image(systemName: "xmark.circle.fill").foregroundStyle(look.critical).accessibilityHidden(true); Text(r.name).lineLimit(1).truncationMode(.middle); Spacer(minLength: 0) }.contentShape(Rectangle()) }
                }.buttonStyle(.plain).help("Open its checks on GitHub")
            }
        }
    }
}

/// Claude Code sessions: how many ask, work and wait, with the list in the popup.
@MainActor enum ClaudeWidget {
    static let info = WidgetInfo(id: "claude", name: "Claude Code sessions", symbol: "sparkle", shown: { !ClaudeModel.shared.sessions.isEmpty }, popup: { AnyView(Card()) }, face: { AnyView(Face()) })
    fileprivate static func symbol(_ s: ClaudeSession.State) -> String { switch s { case .asking: "hand.raised.fill"; case .working: "bolt.fill"; case .idle: "checkmark" } }
    fileprivate static func colour(_ s: ClaudeSession.State, _ l: Look) -> Color { switch s { case .asking: l.critical; case .working: l.accent; case .idle: l.icon } }
    private struct Face: View {
        var body: some View {
            let all = ClaudeModel.shared.sessions
            Themed { look in
                HStack(spacing: 8) {
                    ForEach(ClaudeSession.State.allCases.filter { Claude.count(all, $0) > 0 }, id: \.self) { s in
                        HStack(spacing: 4) { Image(systemName: ClaudeWidget.symbol(s)).font(.system(size: 12, weight: .semibold)).foregroundStyle(ClaudeWidget.colour(s, look)); Text("\(Claude.count(all, s))") }
                    }
                }
            }.accessibilityElement().accessibilityLabel(Claude.summary(all))
        }
    }
    private struct Card: View {
        var body: some View {
            let m = ClaudeModel.shared
            Heading("Claude Code")
            ForEach(m.sessions) { s in
                Button { m.show(s); Bars.shared.closePopup() } label: {
                    Themed { look in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: ClaudeWidget.symbol(s.state)).font(.system(size: 12, weight: .semibold)).foregroundStyle(ClaudeWidget.colour(s.state, look)).frame(width: 14).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack { Text(s.name).fontWeight(.medium); Spacer(minLength: 4); Text(Claude.ago(s.since, now: m.now)).foregroundStyle(.secondary).monospacedDigit() }
                                Text(s.first.map { "\(Claude.says(s.state)) · \($0)" } ?? Claude.says(s.state)).font(.system(size: 12)).foregroundStyle(.secondary)
                            }.lineLimit(1)
                        }.contentShape(Rectangle())
                    }
                }.buttonStyle(.plain).accessibilityElement(children: .combine).help("Bring its window forward")
            }
        }
    }
}
