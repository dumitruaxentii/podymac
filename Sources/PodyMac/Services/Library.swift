import Foundation
import SwiftUI

/// The app's single source of truth: subscriptions, episodes, queue.
/// Persisted as JSON in Application Support (debounced writes).
@MainActor
final class Library: ObservableObject {
    static let shared = Library()

    @Published private(set) var podcasts: [Podcast] = []
    @Published private(set) var episodes: [Episode] = []

    private var saveTask: Task<Void, Never>?

    private static let storeURL: URL = {
        let dir = AppInfo.supportDirectoryURL
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("library.json")
    }()

    private init() {
        load()
    }

    // MARK: - Lookups

    func podcast(feedURL: String) -> Podcast? {
        podcasts.first { $0.feedURL == feedURL }
    }

    func episode(uid: String) -> Episode? {
        episodes.first { $0.uid == uid }
    }

    func episodes(for feedURL: String) -> [Episode] {
        episodes.filter { $0.feedURL == feedURL }.sorted { $0.publishedAt > $1.publishedAt }
    }

    func artworkURL(for episode: Episode) -> String? {
        episode.episodeArtworkURL ?? podcast(feedURL: episode.feedURL)?.artworkURL
    }

    func unplayedCount(for feedURL: String) -> Int {
        episodes.reduce(0) { $0 + (($1.feedURL == feedURL && !$1.isPlayed) ? 1 : 0) }
    }

    var queue: [Episode] {
        episodes.filter { $0.queueIndex >= 0 }.sorted { $0.queueIndex < $1.queueIndex }
    }

    // MARK: - Mutations

    func update(_ episode: Episode) {
        guard let index = episodes.firstIndex(where: { $0.uid == episode.uid }) else { return }
        episodes[index] = episode
        scheduleSave()
    }

    func updateEpisode(uid: String, _ mutate: (inout Episode) -> Void) {
        guard let index = episodes.firstIndex(where: { $0.uid == uid }) else { return }
        mutate(&episodes[index])
        scheduleSave()
    }

    // MARK: - Subscriptions

    @discardableResult
    func subscribe(feedURL: String) async throws -> Podcast {
        if let existing = podcast(feedURL: feedURL) { return existing }
        let parsed = try await Self.fetchFeed(url: feedURL)
        var podcast = Podcast(feedURL: feedURL, title: parsed.title, author: parsed.author,
                              about: parsed.about.strippedHTML, artworkURL: parsed.artworkURL)
        podcast.lastRefreshed = Date()
        podcasts.append(podcast)
        podcasts.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        merge(parsed: parsed, feedURL: feedURL)
        scheduleSave()
        return podcast
    }

    func unsubscribe(feedURL: String) {
        for episode in episodes where episode.feedURL == feedURL {
            DownloadManager.shared.removeDownload(for: episode)
            if PlayerEngine.shared.currentEpisode?.uid == episode.uid {
                PlayerEngine.shared.stop()
            }
        }
        episodes.removeAll { $0.feedURL == feedURL }
        podcasts.removeAll { $0.feedURL == feedURL }
        scheduleSave()
    }

    func refresh(feedURL: String) async {
        guard let parsed = try? await Self.fetchFeed(url: feedURL),
              let index = podcasts.firstIndex(where: { $0.feedURL == feedURL }) else { return }
        if !parsed.title.isEmpty { podcasts[index].title = parsed.title }
        if !parsed.author.isEmpty { podcasts[index].author = parsed.author }
        if let art = parsed.artworkURL { podcasts[index].artworkURL = art }
        podcasts[index].lastRefreshed = Date()
        merge(parsed: parsed, feedURL: feedURL)
        scheduleSave()
    }

    func refreshAll(olderThan interval: TimeInterval = 3600) async {
        for podcast in podcasts {
            let age = podcast.lastRefreshed.map { Date().timeIntervalSince($0) } ?? .infinity
            if age > interval {
                await refresh(feedURL: podcast.feedURL)
            }
        }
    }

    private func merge(parsed: ParsedFeed, feedURL: String) {
        var seenUIDs = Set(episodes.lazy.filter { $0.feedURL == feedURL }.map(\.uid))
        for item in parsed.episodes {
            let uid = "\(feedURL)|\(item.guid)"
            guard seenUIDs.insert(uid).inserted else { continue }
            episodes.append(Episode(
                uid: uid, feedURL: feedURL, guid: item.guid, title: item.title,
                about: item.about.strippedHTML, audioURL: item.audioURL,
                publishedAt: item.publishedAt, duration: item.duration,
                episodeArtworkURL: item.artworkURL
            ))
        }
    }

    private static func fetchFeed(url: String) async throws -> ParsedFeed {
        guard let feedURL = URL(string: url), feedURL.scheme?.hasPrefix("http") == true else {
            throw NSError(domain: "PodyMac", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid feed URL."])
        }
        var request = URLRequest(url: feedURL)
        request.setValue(AppInfo.userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateHTTPResponse(response)
        return try FeedParser.parse(data: data)
    }

    private static func validateHTTPResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw NSError(
                domain: "PodyMac",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Server returned HTTP \(http.statusCode)."]
            )
        }
    }

    // MARK: - Up Next queue

    func addToQueue(_ episode: Episode, playNext: Bool) {
        var current = queue.filter { $0.uid != episode.uid }
        if playNext {
            current.insert(episode, at: 0)
        } else {
            current.append(episode)
        }
        renumberQueue(current)
    }

    func removeFromQueue(uid: String) {
        updateEpisode(uid: uid) { $0.queueIndex = -1 }
        renumberQueue(queue)
    }

    func clearQueue() {
        for episode in queue {
            updateEpisode(uid: episode.uid) { $0.queueIndex = -1 }
        }
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        var current = queue
        current.move(fromOffsets: source, toOffset: destination)
        renumberQueue(current)
    }

    func popNextInQueue() -> Episode? {
        guard let next = queue.first else { return nil }
        updateEpisode(uid: next.uid) { $0.queueIndex = -1 }
        renumberQueue(queue)
        return episode(uid: next.uid)
    }

    private func renumberQueue(_ ordered: [Episode]) {
        for (index, episode) in ordered.enumerated() {
            updateEpisode(uid: episode.uid) { $0.queueIndex = index }
        }
    }

    // MARK: - Persistence

    private struct Store: Codable {
        var podcasts: [Podcast]
        var episodes: [Episode]
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.storeURL),
              let store = try? JSONDecoder().decode(Store.self, from: data) else { return }
        podcasts = store.podcasts
        episodes = store.episodes
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        let store = Store(podcasts: podcasts, episodes: episodes)
        if let data = try? JSONEncoder().encode(store) {
            try? data.write(to: Self.storeURL, options: .atomic)
        }
    }
}
