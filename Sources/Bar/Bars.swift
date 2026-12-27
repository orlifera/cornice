import AppKit
import SwiftUI

/// All the bars, one per display, and the one popup that can be open.
@MainActor final class Bars {
    static let shared = Bars()
    private var bars: [CGDirectDisplayID: BarController] = [:]
    private var popup: PopupController?, hidden: [String] = []

    func start() {
        hidden = store.state.hidden; rebuild()
        store.onChange.append { [weak self] in guard let self, store.state.hidden != self.hidden else { return }; self.hidden = store.state.hidden; self.closePopup(); self.bars.values.forEach { $0.destroy() }; self.bars = [:]; self.rebuild() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Bars.shared.closePopup(); Bars.shared.bars.values.forEach { $0.layout() } } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Bars.shared.closePopup(); Bars.shared.rebuild() } }
    }
    private func rebuild() {
        let screens = NSScreen.screens
        for (id, b) in bars where !screens.contains(where: { $0.id == id }) { b.destroy(); bars[id] = nil }
        for s in screens { if let b = bars[s.id] { b.layout() } else { bars[s.id] = BarController(display: s.id) } }
    }
    func toggle(_ info: WidgetInfo, from pill: PillController) {
        let same = popup?.id == info.id && popup?.pill === pill; closePopup()
        if !same, let content = info.popup { info.opened?(); popup = PopupController(id: info.id, name: info.name, pill: pill, content: content()) }
    }
    func closePopup() { popup?.close(); popup = nil }
    #if DEBUG
    /// In front of other windows, for pictures.
    func raise() { bars.values.flatMap(\.pills).forEach { $0.panel.level = .popUpMenu } }
    func open(_ id: String) { if let p = bars.values.first?.pills.first(where: { $0.info.id == id }) { toggle(p.info, from: p) } }
    var frames: String { bars.values.flatMap(\.pills).map { "\($0.info.id) \(Int($0.panel.frame.minX))+\(Int($0.width))" }.joined(separator: ", ") }
    #endif
    func moved(_ p: PillController) { if popup?.pill === p { popup?.place() } }
}

/// The pills of one display.
@MainActor final class BarController {
    static let height: CGFloat = 40, pill: CGFloat = 30, gap: CGFloat = 6, margin: CGFloat = 12
    let display: CGDirectDisplayID
    private(set) var pills: [PillController] = []
    /// A full screen app has the display to itself.
    private(set) var covered = false
    init(display: CGDirectDisplayID) {
        self.display = display
        pills = Widgets.all.filter { !store.state.hidden.contains($0.id) }.map { PillController(info: $0, bar: self) }
        layout()
    }
    func destroy() { pills.forEach { $0.panel.orderOut(nil) }; pills = [] }
    var screen: NSScreen? { NSScreen.screens.first { $0.id == display } }
    func layout() {
        guard let f = screen?.frame else { return }
        covered = SkyLight.fullScreen(display)
        let y = f.maxY - (Self.height + Self.pill) / 2
        var x = f.minX + Self.margin
        for p in pills where !p.info.right { p.show(at: CGPoint(x: x, y: y)); if p.width > 0 { x += p.width + Self.gap } }
        x = f.maxX - Self.margin
        for p in pills.reversed() where p.info.right { p.show(at: CGPoint(x: x - p.width, y: y)); if p.width > 0 { x -= p.width + Self.gap } }
    }
}

/// One widget on one display: a panel as wide as its content.
@MainActor final class PillController {
    let info: WidgetInfo
    /// Below normal windows, like the desktop's own furniture.
    let panel = GlassPanel(level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.backstopMenu))))
    private(set) var width: CGFloat = 0
    private(set) weak var bar: BarController?
    init(info: WidgetInfo, bar: BarController) {
        self.info = info; self.bar = bar; panel.menuOnClick = true
        panel.radius = BarController.pill / 2; panel.setAccessibilityLabel(info.name); panel.alphaValue = 0
        panel.host(PillView(info: info, click: { [weak self] in self?.click() }, resized: { [weak self] in self?.resized($0) }))
    }
    private func click() { if let c = info.click { Bars.shared.closePopup(); c() } else { Bars.shared.toggle(info, from: self) } }
    private func resized(_ w: CGFloat) { let w = w.rounded(.up); if w != width { width = w; afterLayout { [weak self] in self?.bar?.layout() } } }
    /// A widget with nothing to say stays in place without being seen, so that it keeps updating.
    func show(at p: CGPoint) {
        panel.setFrame(CGRect(x: p.x, y: p.y, width: max(1, width), height: BarController.pill), display: true)
        let on = width > 0 && bar?.covered == false
        panel.alphaValue = on ? 1 : 0; panel.ignoresMouseEvents = !on
        if !panel.isVisible { panel.orderFrontRegardless(); SkyLight.pin(panel) }
        Bars.shared.moved(self)
    }
}

struct PillView: View {
    let info: WidgetInfo, click: () -> Void, resized: (CGFloat) -> Void
    @State private var hover = false
    @State private var pressed = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let on = info.shown()
        Group {
            if info.parts { content(on).accessibilityElement(children: .contain) }
            else { content(on).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityAction(.default, click) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Capsule().fill(.primary.opacity(pressed ? 0.16 : hover ? 0.08 : 0)))
        .background(Shade(radius: BarController.pill / 2))
        .contentShape(Capsule())
        .onHover { hover = $0 }.onTapGesture(perform: press)
        .animation(.easeOut(duration: 0.16), value: hover)
        .help(info.name)
    }
    private func content(_ on: Bool) -> some View {
        HStack(spacing: 0) { if on { info.face().padding(.horizontal, info.parts ? 5 : 11) } }
            .font(.system(size: 13, weight: .medium)).monospacedDigit().lineLimit(1).fixedSize()
            .scaleEffect(pressed && !still ? 0.95 : 1)
            .onGeometryChange(for: CGFloat.self, of: \.size.width, action: resized)
    }
    private func press() {
        guard !info.parts else { return }
        withAnimation(.easeOut(duration: 0.07)) { pressed = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { withAnimation(.spring(duration: 0.25)) { pressed = false } }
        click()
    }
}
