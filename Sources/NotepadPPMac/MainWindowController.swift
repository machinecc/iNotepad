import AppKit

final class MainWindowController: NSWindowController {
    private let tabController = TabsViewController()
    private var didApplyInitialFrame = false

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "iNotepad++"
        super.init(window: window)
        
        tabController.onRequestNewTab = { [weak self] in
            self?.newTab()
        }

        contentViewController = tabController
        window.contentViewController = tabController
    }
    
    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        applyInitialMaximizedFrameIfNeeded()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    var activeEditor: EditorViewController? {
        tabController.activeEditor
    }

    func newTab(with document: TextDocument = TextDocument.empty()) {
        _ = tabController.addTab(document: document)
    }

    func restoreSession(_ session: AppSessionState) {
        tabController.restoreSession(session)
    }

    func makeSessionState() -> AppSessionState? {
        tabController.makeSessionState()
    }

    var hasTabs: Bool {
        tabController.hasTabs
    }

    private func applyInitialMaximizedFrameIfNeeded() {
        guard !didApplyInitialFrame, let window else { return }
        didApplyInitialFrame = true
        let targetScreen = window.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let frame = targetScreen?.visibleFrame else { return }
        window.setFrame(frame, display: true)
    }

    @objc func newTabAction(_ sender: Any?) {
        newTab()
    }

    @objc func openFileAction(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false

        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            openDocument(at: url)
        }
    }

    @objc func closeCurrentTabAction(_ sender: Any?) {
        guard tabController.closeSelectedTab() else { return }
        if !tabController.hasTabs {
            newTab()
        }
    }

    @objc func saveFileAction(_ sender: Any?) {
        guard let editor = activeEditor else { return }
        do {
            try editor.save()
        } catch {
            showError("Failed to save file", error: error)
        }
    }

    @objc func saveAsFileAction(_ sender: Any?) {
        guard let editor = activeEditor else { return }
        do {
            try editor.saveAs()
        } catch {
            showError("Failed to save file", error: error)
        }
    }

    @objc func showFindAction(_ sender: Any?) {
        activeEditor?.setFindBar(visible: true, showReplace: false)
    }

    @objc func showReplaceAction(_ sender: Any?) {
        activeEditor?.setFindBar(visible: true, showReplace: true)
    }

    @objc func findNextAction(_ sender: Any?) {
        _ = activeEditor?.findNext()
    }

    private func openDocument(at url: URL) {
        do {
            let doc = try TextDocument.load(from: url)
            _ = tabController.openDocument(doc)
        } catch {
            showError("Failed to open file", error: error)
        }
    }

    private func showError(_ title: String, error: Error) {
        let alert = NSAlert(error: error)
        alert.messageText = title
        alert.runModal()
    }
}
