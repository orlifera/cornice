import SwiftUI

/// The Apple menu, the Spaces with their apps, and a way to Mission Control.
@MainActor enum SpacesWidget {
    static let info = WidgetInfo(id: "spaces", name: "Spaces", symbol: "squares.below.rectangle", parts: true, face: { AnyView(Face()) })
    private struct Face: View {
        var body: some View {
            let m = SpacesModel.shared, spaces = m.spaces
            Themed { look in
                HStack(spacing: 2) {
                    Part("Apple menu", { Keys.appleMenu() }) { Image(systemName: "apple.logo").font(.system(size: 15)).frame(width: 26) }
                    ForEach(spaces) { s in
                        Part(s.number.map { "Desktop \($0)" } ?? s.apps.first?.name ?? "Full screen", { m.go(s) }) {
                            HStack(spacing: 4) {
                                if let n = s.number { Text("\(n)") }
                                ForEach(Space.icons(s, of: spaces.count)) { a in if let i = m.icon(a) { Image(nsImage: i).resizable().frame(width: 17, height: 17).opacity(s.active ? 1 : 0.75) } }
                            }
                            .padding(.horizontal, 7).frame(minWidth: 24).frame(height: 22)
                            .foregroundStyle(s.active ? look.onHighlight : .secondary)
                            .background { if s.active { Capsule().fill(look.highlight) } }
                        }.accessibilityAddTraits(s.active ? .isSelected : [])
                    }
                    Part("Mission Control", { m.missionControl() }) { Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(width: 24) }
                }
                .animation(.easeOut(duration: 0.18), value: spaces)
            }
        }
    }
    private struct Part<C: View>: View {
        let name: String, action: () -> Void, content: C
        @State private var hover = false
        init(_ name: String, _ action: @escaping () -> Void, @ViewBuilder content: () -> C) { self.name = name; self.action = action; self.content = content() }
        var body: some View {
            Button { Bars.shared.closePopup(); action() } label: { content.frame(height: 24).background(Capsule().fill(.primary.opacity(hover ? 0.1 : 0))).contentShape(Rectangle()) }
                .buttonStyle(.plain).onHover { hover = $0 }.accessibilityLabel(name).help(name)
        }
    }
}
