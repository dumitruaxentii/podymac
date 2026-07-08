import SwiftUI

struct UpNextView: View {
    @EnvironmentObject private var library: Library

    var body: some View {
        Group {
            if library.queue.isEmpty {
                ContentUnavailableView(
                    "Nothing queued",
                    systemImage: "text.line.first.and.arrowtriangle.forward",
                    description: Text("Right-click an episode and choose “Play Next” or “Add to Up Next”.")
                )
            } else {
                List {
                    ForEach(library.queue) { episode in
                        EpisodeRow(episode: episode)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    library.removeFromQueue(uid: episode.uid)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                    }
                    .onMove { source, destination in
                        library.moveInQueue(from: source, to: destination)
                    }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle("Up Next")
        .toolbar {
            if !library.queue.isEmpty {
                Button("Clear") { library.clearQueue() }
                    .help("Clear the queue")
            }
        }
    }
}

struct DownloadsView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var downloads: DownloadManager

    private var inProgress: [Episode] {
        library.episodes
            .filter { downloads.activeDownloads[$0.uid] != nil }
            .sorted { $0.publishedAt > $1.publishedAt }
    }

    private var downloaded: [Episode] {
        library.episodes
            .filter { $0.downloadedFileName != nil }
            .sorted { $0.publishedAt > $1.publishedAt }
    }

    var body: some View {
        Group {
            if downloaded.isEmpty && inProgress.isEmpty {
                ContentUnavailableView(
                    "No downloads",
                    systemImage: "arrow.down.circle",
                    description: Text("Downloaded episodes are available offline and play instantly.")
                )
            } else {
                List {
                    if !inProgress.isEmpty {
                        Section("Downloading") {
                            ForEach(inProgress) { EpisodeRow(episode: $0) }
                        }
                    }
                    if !downloaded.isEmpty {
                        Section("Downloaded") {
                            ForEach(downloaded) { EpisodeRow(episode: $0) }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle("Downloads")
    }
}
