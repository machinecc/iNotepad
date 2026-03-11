import Foundation

struct TabSessionState: Codable {
    var filePath: String?
    var text: String
    var encodingRawValue: UInt
    var isDirty: Bool
}

struct AppSessionState: Codable {
    var tabs: [TabSessionState]
    var selectedIndex: Int
}

enum SessionStore {
    private static let sessionFileName = "session.json"

    static func load() -> AppSessionState? {
        guard let fileURL = sessionFileURL() else { return nil }
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(AppSessionState.self, from: data)
    }

    static func save(_ session: AppSessionState) {
        guard let fileURL = sessionFileURL(createDirectory: true) else { return }
        guard let data = try? JSONEncoder().encode(session) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func sessionFileURL(createDirectory: Bool = false) -> URL? {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("NotepadPPMac", isDirectory: true)
        if createDirectory {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent(sessionFileName)
    }
}
