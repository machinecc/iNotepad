import AppKit

final class EditorViewController: NSViewController, NSTextViewDelegate {
    private static let editorFontSize: CGFloat = 15
    private static let editorLineSpacing: CGFloat = 4

    var onTitleChanged: ((String) -> Void)?

    var tabTitle: String {
        document.isDirty ? "\(document.displayName) *" : document.displayName
    }
    
    var documentURL: URL? {
        document.url
    }

    private var document: TextDocument
    private var textView: NSTextView!
    private var editorScrollView: NSScrollView!
    private var lineNumberTextView: NSTextView!
    private var lineNumberScrollView: NSScrollView!
    private let findBar = FindBarView()
    private let highlighter = SyntaxHighlighter()
    private var highlightWorkItem: DispatchWorkItem?
    private let editorFont = NSFont.monospacedSystemFont(ofSize: editorFontSize, weight: .regular)
    private lazy var editorParagraphStyle: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = Self.editorLineSpacing
        return style
    }()

    init(document: TextDocument) {
        self.document = document
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func loadView() {
        view = NSView()

        let editorScrollView = NSTextView.scrollablePlainDocumentContentTextView()
        editorScrollView.hasVerticalScroller = true
        editorScrollView.hasHorizontalScroller = true
        editorScrollView.autohidesScrollers = true
        editorScrollView.borderType = .noBorder
        editorScrollView.translatesAutoresizingMaskIntoConstraints = false
        self.editorScrollView = editorScrollView

        guard let textView = editorScrollView.documentView as? NSTextView else {
            fatalError("Failed to construct NSTextView from AppKit helper")
        }
        self.textView = textView

        textView.isRichText = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.usesFontPanel = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.defaultParagraphStyle = editorParagraphStyle
        textView.font = editorFont
        textView.typingAttributes = [
            .font: editorFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: editorParagraphStyle
        ]
        textView.delegate = self
        textView.string = document.text
        
        editorScrollView.contentView.postsBoundsChangedNotifications = true
        
        let lineNumberTextView = NSTextView()
        self.lineNumberTextView = lineNumberTextView
        lineNumberTextView.isEditable = false
        lineNumberTextView.isSelectable = false
        lineNumberTextView.drawsBackground = true
        lineNumberTextView.backgroundColor = .windowBackgroundColor
        lineNumberTextView.textColor = .secondaryLabelColor
        lineNumberTextView.font = editorFont
        lineNumberTextView.defaultParagraphStyle = lineNumberParagraphStyle()
        lineNumberTextView.alignment = .right
        lineNumberTextView.textContainerInset = textView.textContainerInset
        lineNumberTextView.textContainer?.lineFragmentPadding = textView.textContainer?.lineFragmentPadding ?? 0
        
        let lineNumberScrollView = NSScrollView()
        self.lineNumberScrollView = lineNumberScrollView
        lineNumberScrollView.translatesAutoresizingMaskIntoConstraints = false
        lineNumberScrollView.hasVerticalScroller = false
        lineNumberScrollView.hasHorizontalScroller = false
        lineNumberScrollView.borderType = .noBorder
        lineNumberScrollView.autohidesScrollers = true
        lineNumberScrollView.drawsBackground = true
        lineNumberScrollView.backgroundColor = .windowBackgroundColor
        lineNumberScrollView.documentView = lineNumberTextView
        
        let lineClickRecognizer = NSClickGestureRecognizer(target: self, action: #selector(handleLineNumberClick(_:)))
        lineNumberScrollView.contentView.addGestureRecognizer(lineClickRecognizer)
        
        let editorContainer = NSView()
        editorContainer.translatesAutoresizingMaskIntoConstraints = false
        editorContainer.addSubview(lineNumberScrollView)
        editorContainer.addSubview(editorScrollView)

        findBar.translatesAutoresizingMaskIntoConstraints = false
        findBar.isHidden = true
        findBar.setReplaceVisible(false)

        findBar.nextButton.target = self
        findBar.nextButton.action = #selector(findNextButtonAction(_:))
        findBar.replaceButton.target = self
        findBar.replaceButton.action = #selector(replaceButtonAction(_:))
        findBar.replaceAllButton.target = self
        findBar.replaceAllButton.action = #selector(replaceAllButtonAction(_:))
        findBar.closeButton.target = self
        findBar.closeButton.action = #selector(closeFindBarAction(_:))

        view.addSubview(findBar)
        view.addSubview(editorContainer)

        NSLayoutConstraint.activate([
            findBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            findBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            findBar.topAnchor.constraint(equalTo: view.topAnchor),

            editorContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            editorContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            editorContainer.topAnchor.constraint(equalTo: findBar.bottomAnchor),
            editorContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            lineNumberScrollView.leadingAnchor.constraint(equalTo: editorContainer.leadingAnchor),
            lineNumberScrollView.topAnchor.constraint(equalTo: editorContainer.topAnchor),
            lineNumberScrollView.bottomAnchor.constraint(equalTo: editorContainer.bottomAnchor),
            lineNumberScrollView.widthAnchor.constraint(equalToConstant: 56),
            
            editorScrollView.leadingAnchor.constraint(equalTo: lineNumberScrollView.trailingAnchor),
            editorScrollView.trailingAnchor.constraint(equalTo: editorContainer.trailingAnchor),
            editorScrollView.topAnchor.constraint(equalTo: editorContainer.topAnchor),
            editorScrollView.bottomAnchor.constraint(equalTo: editorContainer.bottomAnchor)
        ])
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(editorBoundsDidChange(_:)),
            name: NSView.boundsDidChangeNotification,
            object: editorScrollView.contentView
        )
        refreshLineNumbers()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        applyHighlighting()
    }
    
    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(textView)
    }

    func setFindBar(visible: Bool, showReplace: Bool) {
        findBar.isHidden = !visible
        findBar.setReplaceVisible(showReplace)

        if visible {
            if findBar.findField.stringValue.isEmpty,
               let selected = selectedText(),
               !selected.isEmpty {
                findBar.findField.stringValue = selected
            }
            view.window?.makeFirstResponder(findBar.findField)
        }
    }

    @discardableResult
    func findNext() -> Bool {
        let needle = findBar.findField.stringValue
        guard !needle.isEmpty else { return false }

        let text = textView.string as NSString
        let selectedRange = textView.selectedRange()
        var searchRange = NSRange(location: selectedRange.location + selectedRange.length, length: max(0, text.length - selectedRange.location - selectedRange.length))
        var found = text.range(of: needle, options: [.caseInsensitive], range: searchRange)

        if found.location == NSNotFound {
            searchRange = NSRange(location: 0, length: text.length)
            found = text.range(of: needle, options: [.caseInsensitive], range: searchRange)
        }

        guard found.location != NSNotFound else {
            NSSound.beep()
            return false
        }

        textView.setSelectedRange(found)
        textView.scrollRangeToVisible(found)
        return true
    }

    @discardableResult
    func replaceCurrent() -> Bool {
        let needle = findBar.findField.stringValue
        guard !needle.isEmpty else { return false }

        let selectedRange = textView.selectedRange()
        let text = textView.string as NSString
        if selectedRange.location == NSNotFound || selectedRange.length == 0 {
            return findNext()
        }

        let current = text.substring(with: selectedRange)
        if current.caseInsensitiveCompare(needle) == .orderedSame {
            textView.insertText(findBar.replaceField.stringValue, replacementRange: selectedRange)
            return findNext()
        }

        return findNext()
    }

    @discardableResult
    func replaceAll() -> Int {
        let needle = findBar.findField.stringValue
        guard !needle.isEmpty else { return 0 }

        let replacement = findBar.replaceField.stringValue
        let source = textView.string as NSString
        let mutable = NSMutableString(string: source)

        var replaced = 0
        var searchRange = NSRange(location: 0, length: mutable.length)
        while true {
            let found = mutable.range(of: needle, options: [.caseInsensitive], range: searchRange)
            if found.location == NSNotFound { break }
            mutable.replaceCharacters(in: found, with: replacement)
            replaced += 1
            let nextLocation = found.location + (replacement as NSString).length
            searchRange = NSRange(location: nextLocation, length: max(0, mutable.length - nextLocation))
        }

        if replaced > 0 {
            textView.string = String(mutable)
            markDirty()
            applyHighlighting()
        }
        return replaced
    }

    func save() throws {
        if document.url == nil {
            try saveAs()
            return
        }

        try persistDocument(to: document.url!)
    }

    func saveAs() throws {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = document.displayName

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        document.url = url
        try persistDocument(to: url)
    }

    func textDidChange(_ notification: Notification) {
        markDirty()
        scheduleHighlighting()
        refreshLineNumbers()
    }

    func focusLine(_ line: Int, query: String? = nil) {
        let lineStart = offsetForLine(line)
        guard lineStart >= 0 else { return }

        let range: NSRange
        if let query, !query.isEmpty {
            let text = textView.string as NSString
            let lineRange = text.lineRange(for: NSRange(location: lineStart, length: 0))
            let found = text.range(of: query, options: [.caseInsensitive], range: lineRange)
            range = found.location == NSNotFound ? NSRange(location: lineStart, length: 0) : found
        } else {
            range = NSRange(location: lineStart, length: 0)
        }

        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        view.window?.makeFirstResponder(textView)
    }
    
    func focusEditor() {
        view.window?.makeFirstResponder(textView)
    }

    func makeSessionState() -> TabSessionState {
        TabSessionState(
            filePath: document.url?.path,
            text: textView.string,
            encodingRawValue: UInt(document.encoding.rawValue),
            isDirty: document.isDirty
        )
    }

    @objc private func findNextButtonAction(_ sender: Any?) {
        _ = findNext()
    }

    @objc private func replaceButtonAction(_ sender: Any?) {
        _ = replaceCurrent()
    }

    @objc private func replaceAllButtonAction(_ sender: Any?) {
        let count = replaceAll()
        if count == 0 {
            NSSound.beep()
        }
    }

    @objc private func closeFindBarAction(_ sender: Any?) {
        setFindBar(visible: false, showReplace: false)
    }
    
    @objc private func handleLineNumberClick(_ sender: Any?) {
        focusEditor()
    }
    
    @objc private func editorBoundsDidChange(_ notification: Notification) {
        syncLineNumberScrollPosition()
    }

    private func persistDocument(to url: URL) throws {
        let text = textView.string
        guard let data = text.data(using: document.encoding) ?? text.data(using: .utf8) else {
            throw NSError(
                domain: "NotepadPPMac",
                code: 1002,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode content."]
            )
        }

        try data.write(to: url)
        document.isDirty = false
        onTitleChanged?(tabTitle)
    }

    private func markDirty() {
        if !document.isDirty {
            document.isDirty = true
            onTitleChanged?(tabTitle)
        }
    }

    private func selectedText() -> String? {
        let range = textView.selectedRange()
        guard range.location != NSNotFound, range.length > 0 else { return nil }
        return (textView.string as NSString).substring(with: range)
    }
    
    private func offsetForLine(_ targetLine: Int) -> Int {
        guard targetLine > 0 else { return 0 }
        let ns = textView.string as NSString
        var line = 1
        var index = 0
        while index < ns.length && line < targetLine {
            let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
            index = NSMaxRange(lineRange)
            line += 1
        }
        return index
    }

    private func applyHighlighting() {
        guard let storage = textView.textStorage else { return }
        highlighter.highlight(textStorage: storage)
    }

    private func scheduleHighlighting() {
        highlightWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.applyHighlighting()
        }
        highlightWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: workItem)
    }
    
    private func refreshLineNumbers() {
        let lineCount = max(1, textView.string.reduce(1) { $1 == "\n" ? $0 + 1 : $0 })
        let numberText = (1...lineCount).map(String.init).joined(separator: "\n")
        if lineNumberTextView.string != numberText {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: editorFont,
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: lineNumberParagraphStyle()
            ]
            lineNumberTextView.textStorage?.setAttributedString(NSAttributedString(string: numberText, attributes: attrs))
        }
        syncLineNumberScrollPosition()
    }
    
    private func syncLineNumberScrollPosition() {
        let y = editorScrollView.contentView.bounds.origin.y
        var origin = lineNumberScrollView.contentView.bounds.origin
        origin.y = y
        lineNumberScrollView.contentView.scroll(to: origin)
        lineNumberScrollView.reflectScrolledClipView(lineNumberScrollView.contentView)
    }
    
    private func lineNumberParagraphStyle() -> NSParagraphStyle {
        let style = (editorParagraphStyle.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
        style.alignment = .right
        return style
    }
}
