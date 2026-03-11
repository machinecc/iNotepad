import AppKit

struct ProjectSearchHit {
    let url: URL
    let line: Int
    let preview: String
    let query: String
}

final class WorkspaceBrowserViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    var onOpenFile: ((URL) -> Void)?
    var onOpenSearchHit: ((ProjectSearchHit) -> Void)?
    var onRequestOpenFolder: (() -> Void)?

    private let titleLabel = NSTextField(labelWithString: "No folder")
    private let searchField = NSSearchField()
    private let statusLabel = NSTextField(labelWithString: "")
    private let openFolderButton = NSButton(title: "Open Folder", target: nil, action: nil)
    private let emptyHintLabel = NSTextField(labelWithString: "Open a folder to browse files and search in project.")

    private let outlineView = NSOutlineView()
    private let tableView = NSTableView()

    private var rootNode: FileNode?
    private var searchHits: [ProjectSearchHit] = []
    private var rootURL: URL?
    private let searchQueue = DispatchQueue(label: "project.search", qos: .userInitiated)

    override func loadView() {
        view = NSView()

        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle

        searchField.placeholderString = "Search in project"
        searchField.delegate = self
        searchField.isEnabled = false

        statusLabel.font = NSFont.systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.stringValue = "Open a folder first"

        emptyHintLabel.font = NSFont.systemFont(ofSize: 12)
        emptyHintLabel.textColor = .secondaryLabelColor
        emptyHintLabel.alignment = .center
        emptyHintLabel.lineBreakMode = .byWordWrapping

        openFolderButton.target = self
        openFolderButton.action = #selector(openFolderButtonAction(_:))
        openFolderButton.bezelStyle = .rounded

        let outlineColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        outlineColumn.title = "Files"
        outlineView.addTableColumn(outlineColumn)
        outlineView.outlineTableColumn = outlineColumn
        outlineView.headerView = nil
        outlineView.rowSizeStyle = .default
        outlineView.allowsMultipleSelection = false
        outlineView.allowsEmptySelection = true
        outlineView.allowsTypeSelect = true
        outlineView.delegate = self
        outlineView.dataSource = self
        outlineView.target = self
        outlineView.doubleAction = #selector(outlineDoubleClicked(_:))
        outlineView.isEnabled = false

        let outlineScroll = NSScrollView()
        outlineScroll.hasVerticalScroller = true
        outlineScroll.borderType = .bezelBorder
        outlineScroll.documentView = outlineView

        let hitColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("hit"))
        hitColumn.title = "Results"
        tableView.addTableColumn(hitColumn)
        tableView.headerView = nil
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.delegate = self
        tableView.dataSource = self
        tableView.target = self
        tableView.doubleAction = #selector(hitDoubleClicked(_:))
        tableView.isEnabled = false

        let resultScroll = NSScrollView()
        resultScroll.hasVerticalScroller = true
        resultScroll.borderType = .bezelBorder
        resultScroll.documentView = tableView

        let stack = NSStackView(views: [titleLabel, openFolderButton, searchField, emptyHintLabel, outlineScroll, statusLabel, resultScroll])
        stack.orientation = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        outlineScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 180).isActive = true
        resultScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])
    }

    func setRoot(url: URL) {
        rootURL = url
        titleLabel.stringValue = url.lastPathComponent
        rootNode = FileNode(url: url)
        rootNode?.loadChildren()
        outlineView.reloadData()
        outlineView.expandItem(nil, expandChildren: false)
        searchField.isEnabled = true
        outlineView.isEnabled = true
        tableView.isEnabled = true
        emptyHintLabel.isHidden = true
        statusLabel.stringValue = ""
        searchHits = []
        tableView.reloadData()
        view.window?.makeFirstResponder(outlineView)
    }

    func focusSearch() {
        view.window?.makeFirstResponder(searchField)
    }

    func controlTextDidChange(_ obj: Notification) {
        runSearch(query: searchField.stringValue)
    }

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        let node = (item as? FileNode) ?? rootNode
        return node?.children.count ?? 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        let node = (item as? FileNode) ?? rootNode
        return node!.children[index]
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let node = item as? FileNode else { return false }
        return node.isDirectory
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FileNode else { return nil }
        let id = NSUserInterfaceItemIdentifier("FileCell")
        let cell = outlineView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? NSTableCellView()
        if cell.identifier == nil {
            cell.identifier = id
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            cell.textField = label
            cell.addSubview(label)
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }
        cell.textField?.stringValue = node.url.lastPathComponent
        return cell
    }

    func outlineViewItemDidExpand(_ notification: Notification) {
        guard let node = notification.userInfo?["NSObject"] as? FileNode else { return }
        node.loadChildren()
        outlineView.reloadItem(node, reloadChildren: true)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        searchHits.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < searchHits.count else { return nil }
        let hit = searchHits[row]
        let id = NSUserInterfaceItemIdentifier("HitCell")
        let cell = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? NSTableCellView()
        if cell.identifier == nil {
            cell.identifier = id
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            cell.textField = label
            cell.addSubview(label)
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }

        let relative = relativePath(for: hit.url)
        cell.textField?.stringValue = "\(relative):\(hit.line)  \(hit.preview)"
        return cell
    }

    @objc private func outlineDoubleClicked(_ sender: Any?) {
        let row = outlineView.clickedRow
        guard row >= 0, let node = outlineView.item(atRow: row) as? FileNode, !node.isDirectory else { return }
        onOpenFile?(node.url)
    }

    @objc private func hitDoubleClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard row >= 0, row < searchHits.count else { return }
        onOpenSearchHit?(searchHits[row])
    }

    @objc private func openFolderButtonAction(_ sender: Any?) {
        onRequestOpenFolder?()
    }

    private func runSearch(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchHits = []
            tableView.reloadData()
            statusLabel.stringValue = ""
            return
        }
        guard let rootURL else {
            statusLabel.stringValue = "Open a folder first"
            return
        }

        statusLabel.stringValue = "Searching..."
        searchQueue.async { [weak self] in
            guard let self else { return }
            let hits = Self.search(root: rootURL, query: trimmed)
            DispatchQueue.main.async {
                self.searchHits = hits
                self.tableView.reloadData()
                self.statusLabel.stringValue = "\(hits.count) matches"
            }
        }
    }

    private func relativePath(for url: URL) -> String {
        guard let rootURL else { return url.lastPathComponent }
        let rootPath = rootURL.path
        let fullPath = url.path
        if fullPath.hasPrefix(rootPath + "/") {
            return String(fullPath.dropFirst(rootPath.count + 1))
        }
        return url.lastPathComponent
    }

    private static func search(root: URL, query: String) -> [ProjectSearchHit] {
        var hits: [ProjectSearchHit] = []
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else {
            return []
        }

        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]), values.isRegularFile == true else { continue }
            if !isTextLike(fileURL.pathExtension) { continue }
            guard let doc = try? TextDocument.load(from: fileURL) else { continue }

            let lines = doc.text.split(separator: "\n", omittingEmptySubsequences: false)
            for (idx, line) in lines.enumerated() {
                if line.range(of: query, options: [.caseInsensitive]) != nil {
                    let preview = line.trimmingCharacters(in: .whitespaces)
                    hits.append(ProjectSearchHit(url: fileURL, line: idx + 1, preview: String(preview.prefix(120)), query: query))
                    if hits.count >= 500 {
                        return hits
                    }
                }
            }
        }
        return hits
    }

    private static func isTextLike(_ ext: String) -> Bool {
        let e = ext.lowercased()
        if e.isEmpty { return true }
        let allowed: Set<String> = [
            "txt", "md", "json", "yaml", "yml", "xml", "html", "css", "js", "ts", "tsx", "jsx",
            "swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "py", "rb", "java", "kt", "go", "rs",
            "toml", "ini", "cfg", "sh", "zsh", "bash", "sql", "csv"
        ]
        return allowed.contains(e)
    }
}

private final class FileNode {
    let url: URL
    var children: [FileNode] = []
    private(set) var didLoad = false

    var isDirectory: Bool {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        return isDir.boolValue
    }

    init(url: URL) {
        self.url = url
    }

    func loadChildren() {
        guard isDirectory, !didLoad else { return }
        didLoad = true

        let fm = FileManager.default
        guard let list = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
            return
        }

        let sorted = list.sorted { lhs, rhs in
            let leftIsDir = (try? lhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let rightIsDir = (try? rhs.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if leftIsDir != rightIsDir { return leftIsDir && !rightIsDir }
            return lhs.lastPathComponent.localizedCaseInsensitiveCompare(rhs.lastPathComponent) == .orderedAscending
        }
        children = sorted.map(FileNode.init(url:))
    }
}
