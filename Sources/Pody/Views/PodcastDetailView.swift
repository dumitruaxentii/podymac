import SwiftUI

struct PodcastDetailView: View {
    let podcast: Podcast
    @EnvironmentObject private var library: Library
    @State private var isRefreshing = false
    @State private var filter: Filter = .all
    @State private var searchText = ""

    enum Filter: String, CaseIterable {
        case all = "All"
        case unplayed = "Unplayed"
        case downloaded = "Downloaded"
    }

    private var episodes: [Episode] {
        var result = library.episodes(for: podcast.feedURL)
        switch filter {
        case .all: break
        case .unplayed: result = result.filter { !$0.isPlayed }
        case .downloaded: result = result.filter { $0.localFileURL != nil }
        }
        let term = searchText.trimmingCharacters(in: .whitespaces)
        if !term.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(term)
                    || $0.about.localizedCaseInsensitiveContains(term)
            }
        }
        return result
    }

    var body: some View {
        List {
            Section {
                header
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 8, trailing: 20))
            }
            Section {
                if episodes.isEmpty, !searchText.isEmpty {
                    Text("No episodes match “\(searchText)”")
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                }
                ForEach(episodes) { EpisodeRow(episode: $0, showArtwork: false) }
            } header: {
                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 320)
                .padding(.vertical, 4)
            }
        }
        .listStyle(.inset)
        .navigationTitle(podcast.title)
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search episodes in this show")
        .toolbar {
            Button {
                isRefreshing = true
                Task {
                    await library.refresh(feedURL: podcast.feedURL)
                    isRefreshing = false
                }
            } label: {
                if isRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
            .help("Refresh this show")
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 20) {
            ArtworkView(urlString: podcast.artworkURL, size: 148, cornerRadius: 14)
            VStack(alignment: .leading, spacing: 6) {
                Text(podcast.title)
                    .font(.system(size: 26, weight: .bold))
                if !podcast.author.isEmpty {
                    Text(podcast.author)
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                }
                if !podcast.about.isEmpty {
                    Text(podcast.about)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
                let total = library.episodes(for: podcast.feedURL).count
                Text("\(total) episodes · \(library.unplayedCount(for: podcast.feedURL)) unplayed")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 148)
            Spacer()
        }
    }
}
