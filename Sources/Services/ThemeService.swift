import AppKit
import Observation

/// The palette in use. Follows the wallpaper, or stays on the one picked in the settings.
@MainActor @Observable final class ThemeService {
    static let shared = ThemeService()
    nonisolated static let changed = Notification.Name("app.cornice.theme")
    /// Where Tavolozza keeps its palette. It posts `app.tavolozza.palette` after each change.
    nonisolated static let tavolozza = ProcessInfo.processInfo.environment["CORNICE_TAVOLOZZA"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Tavolozza/palette.json")
    nonisolated static func current() -> Palette { Palette.resolve(store.state.theme, wallpaper: Wallpaper.current(), tavolozza: try? Data(contentsOf: tavolozza)) }
    private(set) var palette = Palette.named(Palette.fallback)!

    #if DEBUG
    /// The palette from the settings, without telling the terminal.
    func sample() { palette = Self.current() }
    #endif
    func start() {
        palette = Self.current(); export()
        store.onChange.append { [weak self] in self?.check() }
        every(20) { [weak self] in self?.check() }; onWake { [weak self] in self?.check() }
        DistributedNotificationCenter.default().addObserver(forName: Self.changed, object: nil, queue: .main) { _ in MainActor.assumeIsolated { store.reload(); ThemeService.shared.check() } }
        DistributedNotificationCenter.default().addObserver(forName: .init("app.tavolozza.palette"), object: nil, queue: .main) { _ in MainActor.assumeIsolated { ThemeService.shared.check() } }
    }
    func check() {
        let p = Self.current()
        if p != palette { palette = p; export() }
    }
    private func export() {
        if let customData { // a development copy leaves the terminal alone
            #if DEBUG
            try? Data("\(palette.name) \(RGB.hex(palette.pill))".utf8).write(to: URL(fileURLWithPath: customData).appendingPathComponent("theme.txt"))
            #endif
            return
        }
        do { _ = try Self.export(palette) } catch { NSLog("Cornice could not write the terminal colours: %@", error.localizedDescription) }
    }

    /// Writes the colour files, then tells Ghostty and the open shells. Returns how many shells were told.
    @discardableResult nonisolated static func export(_ p: Palette) throws -> Int {
        try ThemeExport.write(p, home: FileManager.default.homeDirectoryForCurrentUser)
        signal("ghostty", SIGUSR2)
        // Only shells that registered themselves: SIGUSR1 ends any program that does not expect it.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pkt-theme-shells")
        var told = 0
        for f in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            guard let pid = pid_t(f.lastPathComponent), pid > 1 else { continue }
            // A process id can be reused after a shell died without cleaning up.
            if name(of: pid)?.contains("zsh") == true { if kill(pid, SIGUSR1) == 0 { told += 1 } } else { try? FileManager.default.removeItem(at: f) }
        }
        return told
    }
    nonisolated static func signal(_ process: String, _ s: Int32) {
        var pids = [pid_t](repeating: 0, count: 8192)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        for p in pids.prefix(max(0, Int(n))) where p > 1 && name(of: p) == process { kill(p, s) }
    }
    nonisolated private static func name(of pid: pid_t) -> String? {
        var b = [CChar](repeating: 0, count: 256); return proc_name(pid, &b, 256) > 0 ? String(cString: b) : nil
    }
}
