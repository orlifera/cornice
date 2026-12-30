import AppKit
import Observation

/// The time for the clock and the date. A timer of our own: SwiftUI's TimelineView can stop for good in a window that is
/// always there, after a switch to another desktop.
@MainActor @Observable final class Minute {
    static let shared = Minute()
    private(set) var now = clock
    @ObservationIgnored private var timer: Timer?

    func start() {
        tick(); onWake { [weak self] in self?.tick() }
        for n in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Minute.shared.tick() } }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Minute.shared.tick() } }
    }
    /// Shows the time, then waits for the next whole minute.
    private func tick() {
        now = clock; timer?.invalidate()
        let t = Timer(fire: Date.now.nextMinute, interval: 0, repeats: false) { _ in MainActor.assumeIsolated { Minute.shared.tick() } }
        RunLoop.main.add(t, forMode: .common); timer = t
    }
}
