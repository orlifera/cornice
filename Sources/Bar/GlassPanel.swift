import AppKit
import SwiftUI

/// A borderless Liquid Glass panel that never takes focus from the app in front.
final class GlassPanel: NSPanel {
    private let glass = NSGlassEffectView()
    private let takesKeys: Bool
    init(level: NSWindow.Level, takesKeys: Bool = false) {
        self.takesKeys = takesKeys
        super.init(contentRect: CGRect(x: 0, y: 0, width: 60, height: 30), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level; hidesOnDeactivate = false; becomesKeyOnlyIfNeeded = !takesKeys
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        backgroundColor = .clear; isOpaque = false; hasShadow = false; isReleasedWhenClosed = false; animationBehavior = .none; isMovable = false
        contentView = glass
    }
    override var canBecomeKey: Bool { takesKeys }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
    override func sendEvent(_ e: NSEvent) {
        guard let v = contentView, menuOnClick, e.type == .rightMouseDown || e.type == .leftMouseDown && e.modifierFlags.contains(.control) else { super.sendEvent(e); return }
        Bars.shared.closePopup(); NSMenu.popUpContextMenu(BarMenu.make(), with: e, for: v)
    }
    var menuOnClick = false
    var radius: CGFloat { get { glass.cornerRadius } set { glass.cornerRadius = newValue } }
    func host<V: View>(_ view: V) {
        let h = FirstClickView(rootView: view); h.sizingOptions = []; h.frame = glass.bounds; h.autoresizingMask = [.width, .height]; glass.contentView = h
    }
}
/// Reacts to the first click even though the app is not active.
private final class FirstClickView<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true } }

/// SwiftUI reports a new size in the middle of the window's layout pass. Resize the window once that is over.
@MainActor func afterLayout(_ work: @escaping @MainActor () -> Void) { RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated(work) } }
extension NSScreen { var id: CGDirectDisplayID { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 } }
