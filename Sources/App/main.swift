import AppKit

// The same binary is the `theme` command, when it is called through a link of that name.
let arguments = CommandLine.arguments
if (arguments[0] as NSString).lastPathComponent == "theme" { exit(ThemeCommand.run(Array(arguments.dropFirst()))) }
if arguments.dropFirst().first == "theme" { exit(ThemeCommand.run(Array(arguments.dropFirst(2)))) }

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
