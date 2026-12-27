import AppKit

/// `theme <name> | auto | list`: sets the matching wallpaper on every Space, or pins a palette that has none.
enum ThemeCommand {
    static func run(_ args: [String]) -> Int32 {
        let name = args.first ?? "list"
        if ["list", "-h", "--help"].contains(name) {
            print("usage: theme <name>|auto|tavolozza\navailable: \(Palette.names.joined(separator: " "))\ncurrent setting: \(store.state.theme)"); return 0
        }
        guard name == "auto" || name == Palette.tavolozza || Palette.named(name) != nil else { return fail("unknown theme '\(name)' (see: theme list)") }
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Wallpapers")
        let picture = name == Palette.tavolozza ? nil : ["jpg", "jpeg", "png", "heic"].map { folder.appendingPathComponent("\(name).\($0)") }.first { FileManager.default.fileExists(atPath: $0.path) }
        do {
            if name != "auto", let picture {
                for s in NSScreen.screens { try NSWorkspace.shared.setDesktopImageURL(picture, for: s) }
                let n = try Wallpaper.syncEverySpace(to: picture.path)
                if n > 0 { ThemeService.signal("WallpaperAgent", SIGTERM); print("  updated \(n) more \(n == 1 ? "desktop" : "desktops")") } // it restarts by itself and reads the store again
                print("wallpaper -> \(picture.path)")
            }
            store.update { $0.theme = name == "auto" || picture != nil ? "auto" : name }
            let palette = picture != nil && name != "auto" ? Palette.named(name)! : ThemeService.current()
            let shells = try ThemeService.export(palette)
            DistributedNotificationCenter.default().postNotificationName(ThemeService.changed, object: nil, userInfo: nil, deliverImmediately: true)
            if shells > 0 { print("reloaded \(shells) shell(s)") }
            print("theme -> \(palette.name)"); return 0
        } catch { return fail(error.localizedDescription) }
    }
    private static func fail(_ s: String) -> Int32 { FileHandle.standardError.write(Data((s + "\n").utf8)); return 1 }
}
