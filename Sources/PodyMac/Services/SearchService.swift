import Foundation

struct SearchResult: Identifiable, Hashable {
    let id: Int
    let title: String
    let author: String
    let feedURL: String
    let artworkURL: String?
}

enum SearchService {
    /// Searches the iTunes podcast directory.
    static func search(term: String) async throws -> [SearchResult] {
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "media", value: "podcast"),
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "limit", value: "30"),
        ]
        let data = try await fetchData(from: components.url!)
        return try decodeResults(from: data)
    }

    /// Fetches the top-charts podcasts (US) and resolves their feed URLs.
    static func topCharts(limit: Int = 20) async throws -> [SearchResult] {
        let chartsURL = URL(string: "https://rss.applemarketingtools.com/api/v2/us/podcasts/top/\(limit)/podcasts.json")!
        let data = try await fetchData(from: chartsURL)
        struct Charts: Decodable {
            struct Feed: Decodable {
                struct Entry: Decodable { let id: String }
                let results: [Entry]
            }
            let feed: Feed
        }
        let ids = try JSONDecoder().decode(Charts.self, from: data).feed.results.map(\.id)
        guard !ids.isEmpty else { return [] }

        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [URLQueryItem(name: "id", value: ids.joined(separator: ","))]
        let lookupData = try await fetchData(from: components.url!)
        let results = try decodeResults(from: lookupData)
        // Preserve chart order.
        let order = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        return results.sorted { (order[String($0.id)] ?? .max) < (order[String($1.id)] ?? .max) }
    }

    private static func fetchData(from url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse else { return data }
        guard (200..<300).contains(http.statusCode) else {
            throw NSError(
                domain: "PodyMac.SearchService",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Server returned HTTP \(http.statusCode)."]
            )
        }
        return data
    }

    private static func decodeResults(from data: Data) throws -> [SearchResult] {
        struct Response: Decodable {
            struct Item: Decodable {
                let trackId: Int?
                let collectionName: String?
                let artistName: String?
                let feedUrl: String?
                let artworkUrl600: String?
            }
            let results: [Item]
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.results.compactMap { item in
            guard let id = item.trackId, let feed = item.feedUrl, let title = item.collectionName else { return nil }
            return SearchResult(id: id, title: title, author: item.artistName ?? "",
                                feedURL: feed, artworkURL: item.artworkUrl600)
        }
    }
}
