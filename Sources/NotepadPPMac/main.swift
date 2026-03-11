import AppKit

let app = NSApplication.shared
ProcessInfo.processInfo.processName = "iNotepad++"
let delegate = AppDelegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.activate(ignoringOtherApps: true)
app.run()
