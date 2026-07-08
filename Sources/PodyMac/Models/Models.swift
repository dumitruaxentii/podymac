import Foundation

struct Podcast: Codable, Identifiable, Hashable {
    var id: String { feedURL }
    let feedURL: String
    var title: String
    var author: String
    var about: String
    var artworkURL: String?
    var subscribedAt: Date = Date()
    var lastRefreshed: Date?
}

struct Episode: Codable, Identifiable, Hashable {
    var id: String { uid }
    /// Globally unique: "<feedURL>|<guid>"
    let uid: String
    /// Owning podcast's feed URL.
    let feedURL: String
    var guid: String
    var title: String
    var about: String
    var audioURL: String
    var publishedAt: Date
    var duration: TimeInterval
    var playbackPosition: TimeInterval = 0
    var isPlayed: Bool = false
    /// File name inside the app's Downloads directory; nil when not downloaded.
    var downloadedFileName: String?
    /// Position in the Up Next queue; -1 when not queued.
    var queueIndex: Int = -1
    var episodeArtworkURL: String?

    var localFileURL: URL? {
        guard let name = downloadedFileName else { return nil }
        let url = DownloadManager.downloadsDirectory.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    var remainingTime: TimeInterval {
        max(0, duration - playbackPosition)
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, playbackPosition / duration)
    }
}
