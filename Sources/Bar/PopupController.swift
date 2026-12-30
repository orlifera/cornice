import AppKit
import SwiftUI

/// The glass card under a pill. Closes on Escape, a click elsewhere, or when the pointer leaves it.
@MainActor final class PopupController {
    static let width: CGFloat = 264
    let id: String
    private(set) weak var pill: PillController?
    private let panel = GlassPanel(level: .popUpMenu, takesKeys: true, inset: 24)
    private var height: CGFloat = 0, monitors: [Any] = [], watch: Timer?, outside: Date?, entered = false

    init(id: String, name: String, pill: PillController, content: AnyView) {
        self.id = id; self.pill = pill; panel.radius = 20; panel.setAccessibilityLabel(name)
        panel.glassFrame = CGRect(x: 0, y: 0, width: Self.width, height: 200)
        panel.host(Self.card(content)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { [weak self] h in self?.resized(h) }.frame(maxHeight: .infinity, alignment: .top).background(Shade(radius: 20)))
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { _ in MainActor.assumeIsolated { Bars.shared.closePopup() } }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { e in guard e.keyCode == 53 else { return e }; MainActor.assumeIsolated { Bars.shared.closePopup() }; return nil }) { monitors.append(m) }
        let t = Timer(timeInterval: 0.15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }; RunLoop.main.add(t, forMode: .common); watch = t
        panel.contentView?.layoutSubtreeIfNeeded()
    }
    static func card(_ content: AnyView) -> some View { VStack(alignment: .leading, spacing: 8) { content }.font(.system(size: 13)).padding(16).frame(width: width) }
    private func resized(_ h: CGFloat) {
        guard h > 0, h != height else { return }
        let first = height == 0; height = h
        afterLayout { [weak self] in guard let self, self.watch != nil else { return }; self.place(); if first { self.panel.makeKeyAndOrderFront(nil) } }
    }
    func place() {
        guard height > 0, let pill, let s = pill.bar?.screen?.frame else { return }
        let p = pill.panel.frame, x = min(max(p.midX - Self.width / 2, s.minX + BarController.margin), s.maxX - BarController.margin - Self.width)
        panel.glassFrame = CGRect(x: x, y: p.minY - 10 - height, width: Self.width, height: height)
    }
    private func follow() {
        guard let pill, NSEvent.pressedMouseButtons == 0 else { return } // dragging a slider past the edge is fine
        // The pill, the card and the way between them count as inside.
        if pill.panel.frame.union(panel.glassFrame).insetBy(dx: -8, dy: -8).contains(NSEvent.mouseLocation) { entered = true; outside = nil }
        else if entered { if let o = outside { if Date.now.timeIntervalSince(o) > 0.4 { Bars.shared.closePopup() } } else { outside = .now } }
    }
    func close() { watch?.invalidate(); watch = nil; monitors.forEach(NSEvent.removeMonitor); monitors = []; panel.orderOut(nil) }
}
