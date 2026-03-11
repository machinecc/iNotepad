import AppKit
import QuartzCore

final class TabsViewController: NSViewController {
    private let gradientLayerName = "tab-gradient"
    private let topHighlightLayerName = "tab-top-highlight"
    private let bottomEdgeLayerName = "tab-bottom-edge"

    private struct TabItem {
        let editor: EditorViewController
        let button: NSButton
        let icon: NSImage
        var isDirty: Bool
    }

    private var tabs: [TabItem] = []
    private var selectedIndex: Int? {
        didSet { updateSelectionUI() }
    }

    private let tabBar = NSView()
    private let tabStack = NSStackView()
    private let tabScrollView = NSScrollView()
    private let contentContainer = NSView()
    var onRequestNewTab: (() -> Void)?

    var activeEditor: EditorViewController? {
        guard let selectedIndex, selectedIndex >= 0, selectedIndex < tabs.count else { return nil }
        return tabs[selectedIndex].editor
    }

    override func loadView() {
        view = NSView()

        tabBar.wantsLayer = true
        tabBar.layer?.backgroundColor = NSColor(calibratedWhite: 0.94, alpha: 1).cgColor
        tabBar.layer?.shadowColor = NSColor.black.withAlphaComponent(0.08).cgColor
        tabBar.layer?.shadowOpacity = 1
        tabBar.layer?.shadowRadius = 1.5
        tabBar.layer?.shadowOffset = CGSize(width: 0, height: -1)
        tabBar.translatesAutoresizingMaskIntoConstraints = false

        let doubleClick = NSClickGestureRecognizer(target: self, action: #selector(tabBarDoubleClicked(_:)))
        doubleClick.numberOfClicksRequired = 2
        tabBar.addGestureRecognizer(doubleClick)

        tabStack.orientation = .horizontal
        tabStack.alignment = .centerY
        tabStack.spacing = 0
        tabStack.edgeInsets = NSEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)

        let tabDocumentView = NSView()
        tabDocumentView.translatesAutoresizingMaskIntoConstraints = false
        tabDocumentView.addSubview(tabStack)
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tabStack.leadingAnchor.constraint(equalTo: tabDocumentView.leadingAnchor),
            tabStack.trailingAnchor.constraint(lessThanOrEqualTo: tabDocumentView.trailingAnchor),
            tabStack.topAnchor.constraint(equalTo: tabDocumentView.topAnchor),
            tabStack.bottomAnchor.constraint(equalTo: tabDocumentView.bottomAnchor),
            tabDocumentView.heightAnchor.constraint(equalToConstant: 34)
        ])

        tabScrollView.translatesAutoresizingMaskIntoConstraints = false
        tabScrollView.borderType = .noBorder
        tabScrollView.hasHorizontalScroller = true
        tabScrollView.hasVerticalScroller = false
        tabScrollView.autohidesScrollers = true
        tabScrollView.drawsBackground = false
        tabScrollView.documentView = tabDocumentView

        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(tabBar)
        tabBar.addSubview(tabScrollView)
        view.addSubview(contentContainer)

        NSLayoutConstraint.activate([
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.topAnchor.constraint(equalTo: view.topAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 34),

            tabScrollView.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabScrollView.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabScrollView.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabScrollView.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),

            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentContainer.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        updateSelectionUI()
    }

    @discardableResult
    func addTab(document: TextDocument) -> EditorViewController {
        let editor = EditorViewController(document: document)
        addChild(editor)

        let button = makeTabButton(title: editor.tabTitle)
        button.tag = tabs.count
        let icon = iconForDocumentURL(editor.documentURL)
        button.image = icon
        button.imagePosition = .imageLeft
        button.imageScaling = .scaleProportionallyDown

        tabs.append(TabItem(editor: editor, button: button, icon: icon, isDirty: document.isDirty))
        tabStack.addArrangedSubview(button)

        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            button.heightAnchor.constraint(equalToConstant: 24)
        ])

        editor.onTitleChanged = { [weak self, weak editor] title in
            guard let self, let editor else { return }
            guard let index = self.tabs.firstIndex(where: { $0.editor === editor }) else { return }
            self.tabs[index].isDirty = title.hasSuffix(" *")
            self.tabs[index].button.title = title
            self.style(tabButton: self.tabs[index].button, selected: index == self.selectedIndex, dirty: self.tabs[index].isDirty)
        }

        selectTab(at: tabs.count - 1)
        return editor
    }

    @discardableResult
    func openDocument(_ document: TextDocument) -> EditorViewController {
        if let url = document.url {
            for (index, tab) in tabs.enumerated() where tab.editor.documentURL == url {
                selectTab(at: index)
                return tab.editor
            }
        }
        return addTab(document: document)
    }

    @discardableResult
    func closeSelectedTab() -> Bool {
        guard let index = selectedIndex, index >= 0, index < tabs.count else { return false }
        closeTab(at: index)
        return true
    }

    func restoreSession(_ session: AppSessionState) {
        clearAllTabs()
        guard !session.tabs.isEmpty else { return }

        for tab in session.tabs {
            let url = tab.filePath.map(URL.init(fileURLWithPath:))
            let encoding = String.Encoding(rawValue: UInt(tab.encodingRawValue))
            let doc = TextDocument(url: url, text: tab.text, encoding: encoding, isDirty: tab.isDirty)
            _ = addTab(document: doc)
        }

        let safeSelected = min(max(session.selectedIndex, 0), tabs.count - 1)
        selectTab(at: safeSelected)
    }

    func makeSessionState() -> AppSessionState? {
        guard !tabs.isEmpty else { return nil }
        let selected = selectedIndex ?? 0
        let tabStates = tabs.map { $0.editor.makeSessionState() }
        return AppSessionState(tabs: tabStates, selectedIndex: selected)
    }

    var hasTabs: Bool {
        !tabs.isEmpty
    }

    private func makeTabButton(title: String) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(tabButtonClicked(_:)))
        button.translatesAutoresizingMaskIntoConstraints = false
        button.bezelStyle = .regularSquare
        button.isBordered = false
        button.setButtonType(.momentaryPushIn)
        button.wantsLayer = true
        button.layer?.cornerRadius = 0
        button.layer?.borderWidth = 0
        button.layer?.masksToBounds = false
        return button
    }

    private func selectTab(at index: Int) {
        guard index >= 0, index < tabs.count else { return }
        selectedIndex = index

        for subview in contentContainer.subviews {
            subview.removeFromSuperview()
        }

        let selectedEditor = tabs[index].editor
        let editorView = selectedEditor.view
        editorView.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.addSubview(editorView)
        NSLayoutConstraint.activate([
            editorView.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            editorView.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            editorView.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            editorView.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor)
        ])

        DispatchQueue.main.async {
            selectedEditor.focusEditor()
        }
    }

    private func clearAllTabs() {
        for tab in tabs {
            tabStack.removeArrangedSubview(tab.button)
            tab.button.removeFromSuperview()
            tab.editor.view.removeFromSuperview()
            tab.editor.removeFromParent()
        }
        tabs.removeAll()
        selectedIndex = nil
        contentContainer.subviews.forEach { $0.removeFromSuperview() }
    }

    private func closeTab(at index: Int) {
        guard index >= 0, index < tabs.count else { return }

        let tab = tabs[index]
        tabStack.removeArrangedSubview(tab.button)
        tab.button.removeFromSuperview()
        tab.editor.view.removeFromSuperview()
        tab.editor.removeFromParent()
        tabs.remove(at: index)

        if tabs.isEmpty {
            selectedIndex = nil
            contentContainer.subviews.forEach { $0.removeFromSuperview() }
            return
        }

        for (i, item) in tabs.enumerated() {
            item.button.tag = i
        }

        let nextIndex = min(index, tabs.count - 1)
        selectTab(at: nextIndex)
    }

    private func updateSelectionUI() {
        for (index, tab) in tabs.enumerated() {
            let selected = index == selectedIndex
            style(tabButton: tab.button, selected: selected, dirty: tab.isDirty)
        }
    }

    private func style(tabButton: NSButton, selected: Bool, dirty: Bool) {
        guard let layer = tabButton.layer else { return }
        layer.backgroundColor = NSColor.clear.cgColor
        layer.shadowColor = NSColor.black.withAlphaComponent(0.10).cgColor
        layer.shadowOpacity = selected ? 0 : 1
        layer.shadowRadius = selected ? 0 : 1.2
        layer.shadowOffset = CGSize(width: 0, height: -1)
        layer.borderWidth = 0

        let gradient = ensureGradientLayer(on: layer)
        gradient.frame = layer.bounds.insetBy(dx: 0, dy: 0.5)
        gradient.colors = selected
            ? [
                NSColor(calibratedWhite: 1.0, alpha: 1).cgColor,
                NSColor(calibratedWhite: 0.965, alpha: 1).cgColor
            ]
            : [
                NSColor(calibratedWhite: 0.95, alpha: 1).cgColor,
                NSColor(calibratedWhite: 0.90, alpha: 1).cgColor
            ]
        gradient.startPoint = CGPoint(x: 0.5, y: 1.0)
        gradient.endPoint = CGPoint(x: 0.5, y: 0.0)

        let highlight = ensureTopHighlightLayer(on: layer)
        highlight.frame = CGRect(x: 0, y: layer.bounds.height - 1, width: layer.bounds.width, height: 1)
        highlight.backgroundColor = NSColor.white.withAlphaComponent(selected ? 0.95 : 0.7).cgColor

        let bottomEdge = ensureBottomEdgeLayer(on: layer)
        bottomEdge.frame = CGRect(x: 0, y: 0, width: layer.bounds.width, height: 1)
        bottomEdge.backgroundColor = selected
            ? NSColor(calibratedWhite: 0.965, alpha: 1).cgColor
            : NSColor(calibratedWhite: 0.83, alpha: 1).cgColor

        let color = selected ? NSColor.labelColor : NSColor.secondaryLabelColor
        tabButton.attributedTitle = NSAttributedString(
            string: tabButton.title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: selected ? .semibold : .regular),
                .foregroundColor: color
            ]
        )
        tabButton.contentTintColor = dirty
            ? NSColor.systemRed
            : (selected ? NSColor.labelColor : NSColor.secondaryLabelColor)
    }

    private func ensureGradientLayer(on layer: CALayer) -> CAGradientLayer {
        if let existing = layer.sublayers?.first(where: { $0.name == gradientLayerName }) as? CAGradientLayer {
            return existing
        }
        let gradient = CAGradientLayer()
        gradient.name = gradientLayerName
        layer.insertSublayer(gradient, at: 0)
        return gradient
    }

    private func ensureTopHighlightLayer(on layer: CALayer) -> CALayer {
        if let existing = layer.sublayers?.first(where: { $0.name == topHighlightLayerName }) {
            return existing
        }
        let line = CALayer()
        line.name = topHighlightLayerName
        layer.addSublayer(line)
        return line
    }

    private func ensureBottomEdgeLayer(on layer: CALayer) -> CALayer {
        if let existing = layer.sublayers?.first(where: { $0.name == bottomEdgeLayerName }) {
            return existing
        }
        let line = CALayer()
        line.name = bottomEdgeLayerName
        layer.addSublayer(line)
        return line
    }

    @objc private func tabButtonClicked(_ sender: NSButton) {
        selectTab(at: sender.tag)
    }

    @objc private func tabBarDoubleClicked(_ sender: NSClickGestureRecognizer) {
        guard sender.state == .ended else { return }
        onRequestNewTab?()
    }

    private func iconForDocumentURL(_ url: URL?) -> NSImage {
        let ext = url?.pathExtension.lowercased() ?? ""
        let symbolName: String
        switch ext {
        case "swift":
            symbolName = "swift"
        case "md", "txt", "rtf":
            symbolName = "doc.text"
        case "json", "yaml", "yml", "toml", "xml":
            symbolName = "curlybraces"
        case "js", "ts", "jsx", "tsx":
            symbolName = "chevron.left.slash.chevron.right"
        case "html", "css":
            symbolName = "globe"
        case "py":
            symbolName = "terminal"
        case "sql":
            symbolName = "cylinder"
        case "png", "jpg", "jpeg", "gif", "webp":
            symbolName = "photo"
        default:
            symbolName = "doc"
        }

        let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) ?? NSImage()
        return withLeftInset(base, inset: 6)
    }

    private func withLeftInset(_ image: NSImage, inset: CGFloat) -> NSImage {
        guard image.size.width > 0, image.size.height > 0 else { return image }
        let newSize = NSSize(width: image.size.width + inset, height: image.size.height)
        let result = NSImage(size: newSize)
        result.lockFocus()
        image.draw(at: NSPoint(x: inset, y: 0), from: .zero, operation: .sourceOver, fraction: 1)
        result.unlockFocus()
        result.isTemplate = true
        return result
    }
}
