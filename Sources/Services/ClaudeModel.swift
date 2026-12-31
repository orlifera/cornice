import AppKit
import Observation

/// The Claude Code sessions that are open on this Mac. Reads the files and never changes them.
@MainActor @Observable final class ClaudeModel {
    static let shared = ClaudeModel()
    private(set) var sessions: [ClaudeSession] = []
    /// Moves on when the sessions change and twice a minute, for "5 min" in the popup.
    private(set) var now = Date.now
    @ObservationIgnored private let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Grafite/Claude", isDirectory: true)

    func start() { refresh(); every(3) { [weak self] in self?.refresh() }; onWake { [weak self] in self?.refresh() } }
    #if DEBUG
    func sample() { sessions = [] }
    #endif
    func refresh() {
        guard !sampling else { return }
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }.prefix(64)
        // A file can outlive its session, for example after a crash: the process tells.
        let live = Claude.sorted(files.compactMap { (try? Data(contentsOf: $0)).flatMap(ClaudeSession.parse) }.filter { kill($0.pid, 0) == 0 || errno == EPERM })
        if live != sessions { sessions = live; now = .now } else if !live.isEmpty, Date.now.timeIntervalSince(now) >= 30 { now = .now }
    }
    /// Brings forward the app the session runs in.
    func show(_ s: ClaudeSession) { if let id = s.app { NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.activate() } }
}
