import Foundation

struct TextDocument {
    var url: URL?
    var text: String
    var encoding: String.Encoding
    var isDirty: Bool

    var displayName: String {
        url?.lastPathComponent ?? "Untitled"
    }

    static func empty() -> TextDocument {
        TextDocument(url: nil, text: "", encoding: .utf8, isDirty: false)
    }

    static func load(from url: URL) throws -> TextDocument {
        let data = try Data(contentsOf: url)

        let candidates: [String.Encoding] = [
            .utf8,
            .unicode,
            .utf16LittleEndian,
            .utf16BigEndian,
            .gb18030Compat,
            .ascii
        ]
        for encoding in candidates {
            if let text = String(data: data, encoding: encoding) {
                return TextDocument(url: url, text: text, encoding: encoding, isDirty: false)
            }
        }

        throw NSError(
            domain: "NotepadPPMac",
            code: 1001,
            userInfo: [NSLocalizedDescriptionKey: "Unsupported file encoding."]
        )
    }
}

private extension String.Encoding {
    static let gb18030Compat = String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
    )
}
