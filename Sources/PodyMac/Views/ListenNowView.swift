import SwiftUI

/// Home screen: episodes in progress, then the newest unplayed episodes.
struct ListenNowView: View {
    @Binding var selection: SidebarItem?
    @EnvironmentObject private var library: Library

    private var sorted: [Episode] {
        library.episodes.sorted { $0.publishedAt > $1.publishedAt }
    }

    private var inProgress: [Episode] {
        sorted.filter { !$0.isPlayed && $0.progress > 0.01 && $0.progress < 0.98 }
    }

    private var latest: [Episode] {
        Array(sorted.filter { !$0.isPlayed && $0.progress <= 0.01 }.prefix(30))
    }

    var body: some View {
        Group {
            if library.podcasts.isEmpty {
                emptyState
            } else {
                List {
                    if !inProgress.isEmpty {
                        Section("Continue Listening") {
                            ForEach(inProgress) { EpisodeRow(episode: $0) }
                        }
                    }
                    Section("Latest Episodes") {
                        if latest.isEmpty {
                            Text("You're all caught up")
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 12)
                        }
                        ForEach(latest) { EpisodeRow(episode: $0) }
                    }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle("Listen Now")
        .toolbar {
            Button {
                Task { await library.refreshAll(olderThan: 0) }
            } label: {
                Label("Refresh All", systemImage: "arrow.clockwise")
            }
            .help("Refresh all shows")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 64))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Theme.accent)
            Text("Welcome to \(AppInfo.displayName)")
                .font(.largeTitle.weight(.bold))
            Text("Subscribe to your first show to get started.")
                .foregroundStyle(.secondary)
            Button {
                selection = .discover
            } label: {
                Label("Discover Podcasts", systemImage: "sparkle.magnifyingglass")
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
