import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var windowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        applyAppIcon()

        let controller = MainWindowController()
        windowController = controller
        controller.showWindow(nil)
        if let session = SessionStore.load(), !session.tabs.isEmpty {
            controller.restoreSession(session)
        } else {
            controller.newTab()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard let controller = windowController else { return }
        guard let session = controller.makeSessionState() else { return }
        SessionStore.save(session)
    }

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(
            withTitle: "Quit iNotepad++",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu
        fileMenu.addItem(withTitle: "New Tab", action: #selector(MainWindowController.newTabAction(_:)), keyEquivalent: "t")
        fileMenu.addItem(withTitle: "Close Tab", action: #selector(MainWindowController.closeCurrentTabAction(_:)), keyEquivalent: "w")
        fileMenu.addItem(withTitle: "Open...", action: #selector(MainWindowController.openFileAction(_:)), keyEquivalent: "o")
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(withTitle: "Save", action: #selector(MainWindowController.saveFileAction(_:)), keyEquivalent: "s")
        fileMenu.addItem(withTitle: "Save As...", action: #selector(MainWindowController.saveAsFileAction(_:)), keyEquivalent: "S")

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Find", action: #selector(MainWindowController.showFindAction(_:)), keyEquivalent: "f")
        editMenu.addItem(withTitle: "Replace", action: #selector(MainWindowController.showReplaceAction(_:)), keyEquivalent: "h")
        editMenu.addItem(withTitle: "Find Next", action: #selector(MainWindowController.findNextAction(_:)), keyEquivalent: "g")

        NSApp.mainMenu = mainMenu
    }

    private func applyAppIcon() {
        guard let url = Bundle.module.url(forResource: "AppIcon", withExtension: "icns"),
              let icon = NSImage(contentsOf: url) else {
            return
        }
        NSApp.applicationIconImage = icon
    }
}
