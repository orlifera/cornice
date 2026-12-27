import AppKit
import SwiftUI

/// A borderless Liquid Glass panel that never takes focus from the app in front.
final class GlassPanel: NSPanel {
    private let glass = NSGlassEffectView()
    private let takesKeys: Bool
    /// Clear space around the glass, so that its shadow is not cut off.
    let inset: CGFloat
    init(level: NSWindow.Level, takesKeys: Bool = false, inset: CGFloat = 0) {
        self.takesKeys = takesKeys; self.inset = inset
        super.init(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level; hidesOnDeactivate = false; becomesKeyOnlyIfNeeded = !takesKeys
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        backgroundColor = .clear; isOpaque = false; hasShadow = false; isReleasedWhenClosed = false; animationBehavior = .none; isMovable = false
        let v = NSView(); contentView = v; glass.frame = v.bounds.insetBy(dx: inset, dy: inset); glass.autoresizingMask = [.width, .height]; v.addSubview(glass)
    }
    override var canBecomeKey: Bool { takesKeys }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
    override func sendEvent(_ e: NSEvent) {
        guard let v = contentView, menuOnClick, e.type == .rightMouseDown || e.type == .leftMouseDown && e.modifierFlags.contains(.control) else { super.sendEvent(e); return }
        Bars.shared.closePopup(); NSMenu.popUpContextMenu(BarMenu.make(), with: e, for: v)
    }
    var menuOnClick = false
    /// Where the glass is on the screen.
    var glassFrame: CGRect { get { frame.insetBy(dx: inset, dy: inset) } set { setFrame(newValue.insetBy(dx: -inset, dy: -inset), display: true) } }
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
