import Foundation

struct ParsedFeed {
    var title: String = ""
    var author: String = ""
    var about: String = ""
    var artworkURL: String?
    var episodes: [ParsedEpisode] = []
}

struct ParsedEpisode {
    var guid: String = ""
    var title: String = ""
    var about: String = ""
    var audioURL: String = ""
    var publishedAt: Date = .distantPast
    var duration: TimeInterval = 0
    var artworkURL: String?
}

/// Parses RSS 2.0 podcast feeds including the iTunes namespace.
final class FeedParser: NSObject, XMLParserDelegate {
    private var feed = ParsedFeed()
    private var currentEpisode: ParsedEpisode?
    private var currentElement = ""
    private var currentText = ""
    private var inChannel = false

    private static let dateFormats: [DateFormatter] = {
        ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "yyyy-MM-dd'T'HH:mm:ssZ"].map {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = $0
            return f
        }
    }()

    static func parse(data: Data) throws -> ParsedFeed {
        let delegate = FeedParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        guard parser.parse() || !delegate.feed.title.isEmpty else {
            throw NSError(domain: "PodyMac.FeedParser", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Could not parse podcast feed."])
        }
        return delegate.feed
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        currentText = ""
        switch elementName {
        case "channel":
            inChannel = true
        case "item":
            currentEpisode = ParsedEpisode()
        case "enclosure":
            if let url = attributeDict["url"] {
                currentEpisode?.audioURL = url
            }
        case "itunes:image":
            if let href = attributeDict["href"] {
                if currentEpisode != nil {
                    currentEpisode?.artworkURL = href
                } else if inChannel {
                    feed.artworkURL = href
                }
            }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        currentText += String(data: CDATABlock, encoding: .utf8) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let text = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if var episode = currentEpisode {
            switch elementName {
            case "title": episode.title = text
            case "guid": episode.guid = text
            case "description", "itunes:summary":
                if episode.about.isEmpty || elementName == "description" { episode.about = text }
            case "pubDate": episode.publishedAt = Self.parseDate(text) ?? .distantPast
            case "itunes:duration": episode.duration = Self.parseDuration(text)
            case "item":
                if episode.guid.isEmpty { episode.guid = episode.audioURL }
                if !episode.audioURL.isEmpty { feed.episodes.append(episode) }
                currentEpisode = nil
                return
            default: break
            }
            currentEpisode = episode
        } else if inChannel {
            switch elementName {
            case "title": if feed.title.isEmpty { feed.title = text }
            case "itunes:author": feed.author = text
            case "description", "itunes:summary":
                if feed.about.isEmpty || elementName == "description" { feed.about = text }
            default: break
            }
        }
    }

    private static func parseDate(_ string: String) -> Date? {
        for formatter in dateFormats {
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }

    private static func parseDuration(_ string: String) -> TimeInterval {
        let parts = string.split(separator: ":").compactMap { Double($0) }
        switch parts.count {
        case 3: return parts[0] * 3600 + parts[1] * 60 + parts[2]
        case 2: return parts[0] * 60 + parts[1]
        case 1: return parts[0]
        default: return 0
        }
    }
}

extension String {
    /// Crude HTML-to-plain-text for feed descriptions.
    var strippedHTML: String {
        replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "</p>", with: "\n\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
