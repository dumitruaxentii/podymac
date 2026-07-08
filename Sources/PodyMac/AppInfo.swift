import Foundation

enum AppInfo {
    static let fallbackName = "PodyMac"
    static let supportDirectoryName = "PodyMac"
    static let previousSupportDirectoryName = "Pody"
    static let userAgent = "PodyMac/1.0"

    static var displayName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? fallbackName
    }

    static var supportDirectoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(supportDirectoryName, isDirectory: true)
    }

    static var previousSupportDirectoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(previousSupportDirectoryName, isDirectory: true)
    }

    static func migrateSupportDirectoryIfNeeded() {
        let fileManager = FileManager.default
        let destination = supportDirectoryURL
        let source = previousSupportDirectoryURL

        guard !fileManager.fileExists(atPath: destination.path),
              fileManager.fileExists(atPath: source.path) else {
            try? fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
            return
        }

        do {
            try fileManager.moveItem(at: source, to: destination)
        } catch {
            try? fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        }
    }
}
