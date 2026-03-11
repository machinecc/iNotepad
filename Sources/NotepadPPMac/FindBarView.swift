import AppKit

final class FindBarView: NSView {
    let findField = NSSearchField()
    let replaceField = NSTextField()
    let nextButton = NSButton(title: "Next", target: nil, action: nil)
    let replaceButton = NSButton(title: "Replace", target: nil, action: nil)
    let replaceAllButton = NSButton(title: "Replace All", target: nil, action: nil)
    let closeButton = NSButton(title: "Close", target: nil, action: nil)

    private let replaceLabel = NSTextField(labelWithString: "Replace:")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        findField.placeholderString = "Find"
        replaceField.placeholderString = "Replace"

        let findLabel = NSTextField(labelWithString: "Find:")

        let stack = NSStackView(views: [
            findLabel,
            findField,
            replaceLabel,
            replaceField,
            nextButton,
            replaceButton,
            replaceAllButton,
            closeButton
        ])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            findField.widthAnchor.constraint(equalToConstant: 220),
            replaceField.widthAnchor.constraint(equalToConstant: 220)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func setReplaceVisible(_ visible: Bool) {
        replaceField.isHidden = !visible
        replaceLabel.isHidden = !visible
        replaceButton.isHidden = !visible
        replaceAllButton.isHidden = !visible
    }
}
