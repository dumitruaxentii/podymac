import SwiftUI

enum SidebarItem: Hashable {
    case listenNow
    case discover
    case upNext
    case downloads
    case show(String) // podcast feed URL
}

struct ContentView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: PlayerEngine
    @State private var selection: SidebarItem? = .listenNow
    @State private var expandedPlayer = false

    var body: some View {
        ZStack {
            NavigationSplitView {
                sidebar
            } detail: {
                detail
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if player.currentEpisode != nil {
                    PlayerBar(expanded: $expandedPlayer)
                }
            }
            // Hide the window toolbar while the full player covers the window,
            // so its title and buttons don't draw on top of the overlay.
            .toolbar(expandedPlayer ? .hidden : .automatic, for: .windowToolbar)

            if expandedPlayer, player.currentEpisode != nil {
                ExpandedPlayerView(expanded: $expandedPlayer)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .animation(.spring(duration: 0.35), value: expandedPlayer)
        .onChange(of: player.currentEpisode == nil) { _, stopped in
            if stopped { expandedPlayer = false }
        }
        .tint(Theme.accent)
        .task {
            await library.refreshAll()
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                Label("Listen Now", systemImage: "play.circle.fill").tag(SidebarItem.listenNow)
                Label("Discover", systemImage: "sparkle.magnifyingglass").tag(SidebarItem.discover)
                Label("Up Next", systemImage: "text.line.first.and.arrowtriangle.forward").tag(SidebarItem.upNext)
                Label("Downloads", systemImage: "arrow.down.circle").tag(SidebarItem.downloads)
            }
            if !library.podcasts.isEmpty {
                Section("Shows") {
                    ForEach(library.podcasts) { podcast in
                        sidebarRow(podcast)
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
    }

    private func sidebarRow(_ podcast: Podcast) -> some View {
        HStack(spacing: 8) {
            ArtworkView(urlString: podcast.artworkURL, size: 22, cornerRadius: 5)
            Text(podcast.title).lineLimit(1)
            Spacer()
            let unplayed = library.unplayedCount(for: podcast.feedURL)
            if unplayed > 0 {
                Text("\(unplayed)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .tag(SidebarItem.show(podcast.feedURL))
        .contextMenu {
            Button("Refresh") {
                Task { await library.refresh(feedURL: podcast.feedURL) }
            }
            Button("Unsubscribe", role: .destructive) {
                if selection == .show(podcast.feedURL) { selection = .listenNow }
                library.unsubscribe(feedURL: podcast.feedURL)
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .listenNow, .none:
            ListenNowView(selection: $selection)
        case .discover:
            DiscoverView()
        case .upNext:
            UpNextView()
        case .downloads:
            DownloadsView()
        case .show(let feedURL):
            if let podcast = library.podcast(feedURL: feedURL) {
                PodcastDetailView(podcast: podcast)
            } else {
                ContentUnavailableView("Show not found", systemImage: "questionmark.circle")
            }
        }
    }
}
