import AppKit

final class SyntaxHighlighter {
    private let baseAttributes: [NSAttributedString.Key: Any] = [
        .foregroundColor: NSColor.textColor,
        .font: NSFont.monospacedSystemFont(ofSize: 15, weight: .regular),
        .paragraphStyle: {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 4
            return style
        }()
    ]

    private let keywordAttributes: [NSAttributedString.Key: Any] = [
        .foregroundColor: NSColor.systemBlue
    ]

    private let stringAttributes: [NSAttributedString.Key: Any] = [
        .foregroundColor: NSColor.systemRed
    ]

    private let commentAttributes: [NSAttributedString.Key: Any] = [
        .foregroundColor: NSColor.systemGreen
    ]

    private let keywords = [
        "func", "let", "var", "if", "else", "for", "while", "switch", "case", "class", "struct",
        "enum", "import", "return", "public", "private", "internal", "true", "false", "nil"
    ]

    func highlight(textStorage: NSTextStorage) {
        let fullRange = NSRange(location: 0, length: textStorage.length)
        guard let text = textStorage.string as NSString? else { return }

        textStorage.beginEditing()
        textStorage.setAttributes(baseAttributes, range: fullRange)

        applyRegex(#"\"(?:\\.|[^\"\\])*\""#, in: text, textStorage: textStorage, attributes: stringAttributes)
        applyRegex(#"//.*"#, in: text, textStorage: textStorage, attributes: commentAttributes)
        applyRegex(#"/\*[\s\S]*?\*/"#, in: text, textStorage: textStorage, attributes: commentAttributes)

        for keyword in keywords {
            let pattern = #"\b"# + NSRegularExpression.escapedPattern(for: keyword) + #"\b"#
            applyRegex(pattern, in: text, textStorage: textStorage, attributes: keywordAttributes)
        }

        textStorage.endEditing()
    }

    private func applyRegex(
        _ pattern: String,
        in text: NSString,
        textStorage: NSTextStorage,
        attributes: [NSAttributedString.Key: Any]
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
        let range = NSRange(location: 0, length: text.length)
        regex.enumerateMatches(in: text as String, range: range) { match, _, _ in
            guard let matchRange = match?.range else { return }
            textStorage.addAttributes(attributes, range: matchRange)
        }
    }
}
