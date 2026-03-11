import AppKit

final class LineNumberRulerView: NSRulerView {
    private weak var textView: NSTextView?
    private let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)

    init(textView: NSTextView) {
        self.textView = textView
        super.init(scrollView: textView.enclosingScrollView, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = 52
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView, let layoutManager = textView.layoutManager, let textContainer = textView.textContainer else { return }

        NSColor.windowBackgroundColor.setFill()
        rect.fill()

        let visibleRect = textView.enclosingScrollView?.contentView.bounds ?? textView.visibleRect
        let glyphRange = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
        let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)

        let text = textView.string as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.secondaryLabelColor
        ]

        var lineNumber = lineNumber(at: charRange.location, in: text)
        var index = text.lineRange(for: NSRange(location: charRange.location, length: 0)).location

        while index < NSMaxRange(charRange) {
            let lineRange = text.lineRange(for: NSRange(location: index, length: 0))
            let glyphIndex = layoutManager.glyphIndexForCharacter(at: lineRange.location)
            var lineRect = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            lineRect.origin.x += textView.textContainerOrigin.x
            lineRect.origin.y += textView.textContainerOrigin.y

            let label = "\(lineNumber)" as NSString
            let size = label.size(withAttributes: attrs)
            let x = ruleThickness - size.width - 8
            let y = lineRect.minY + (lineRect.height - size.height) * 0.5
            label.draw(at: NSPoint(x: x, y: y), withAttributes: attrs)

            lineNumber += 1
            index = NSMaxRange(lineRange)
        }

        NSColor.separatorColor.setStroke()
        let border = NSBezierPath()
        border.move(to: NSPoint(x: ruleThickness - 1, y: rect.minY))
        border.line(to: NSPoint(x: ruleThickness - 1, y: rect.maxY))
        border.stroke()
    }

    private func lineNumber(at location: Int, in text: NSString) -> Int {
        if location <= 0 { return 1 }
        var count = 1
        var idx = 0
        while idx < min(location, text.length) {
            let lineRange = text.lineRange(for: NSRange(location: idx, length: 0))
            idx = NSMaxRange(lineRange)
            if idx <= location { count += 1 }
        }
        return count
    }
}
