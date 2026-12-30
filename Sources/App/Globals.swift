import AppKit
import SwiftUI

/// Set CORNICE_DATA to run against another folder, for example while developing.
let customData = ProcessInfo.processInfo.environment["CORNICE_DATA"]
let dataFolder = customData.map { URL(fileURLWithPath: $0, isDirectory: true) }
    ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Cornice", isDirectory: true)
let store = Store(folder: dataFolder)
#if DEBUG
/// Made-up readings are on show, for pictures. See DebugDriver.
nonisolated(unsafe) var sampling = false
#else
let sampling = false
#endif

/// The time, except in the pictures for the tests, where it stands still.
var clock: Date {
    #if DEBUG
    if let t = Shot.time { return t }
    #endif
    return .now
}

/// Main thread only.
enum Fmt {
    private static var made: [String: DateFormatter] = [:]
    static func date(_ d: Date, _ pattern: String) -> String {
        let f = made[pattern] ?? { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = pattern; made[pattern] = f; return f }()
        f.timeZone = .current; return f.string(from: d)
    }
}

@MainActor func openTarget(_ t: String) { if let u = t.hasPrefix("/") ? URL(fileURLWithPath: t) : URL(string: t) { NSWorkspace.shared.open(u) } }

/// Runs a command-line tool and returns what it said, or nil when it failed.
func run(_ tool: String, _ args: [String]) async -> String? {
    await withCheckedContinuation { done in
        DispatchQueue.global(qos: .utility).async {
            let p = Process(), out = Pipe()
            p.executableURL = URL(fileURLWithPath: tool); p.arguments = args; p.standardOutput = out; p.standardError = FileHandle.nullDevice
            do { try p.run() } catch { done.resume(returning: nil); return }
            let o = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            done.resume(returning: p.terminationStatus == 0 ? String(decoding: o, as: UTF8.self) : nil)
        }
    }
}
/// Repeats for as long as the app runs, also while a menu is open.
@MainActor func every(_ seconds: TimeInterval, _ work: @escaping @MainActor () -> Void) {
    let t = Timer(timeInterval: seconds, repeats: true) { _ in MainActor.assumeIsolated(work) }
    t.tolerance = seconds / 10; RunLoop.main.add(t, forMode: .common)
}
@MainActor func onWake(_ work: @escaping @MainActor () -> Void) {
    NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated(work) }
}
