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
