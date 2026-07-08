import SwiftUI

struct EpisodeRow: View {
    let episode: Episode
    var showArtwork = true

    @EnvironmentObject private var library: Library
    @EnvironmentObject private var player: PlayerEngine
    @EnvironmentObject private var downloads: DownloadManager
    @State private var hovering = false

    private var isCurrent: Bool { player.currentEpisode?.uid == episode.uid }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if showArtwork {
                ArtworkView(urlString: library.artworkURL(for: episode), size: 56, cornerRadius: 8)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(episode.publishedAt.episodeFormatted)
                    if episode.duration > 0 {
                        Text("·")
                        Text(episode.isPlayed ? episode.duration.compactFormatted
                             : episode.progress > 0.01 ? "\(episode.remainingTime.compactFormatted) left"
                             : episode.duration.compactFormatted)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    if isCurrent {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
                    }
                    Text(episode.title)
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(isCurrent ? Theme.accent
                                         : episode.isPlayed ? .secondary : .primary)
                        .lineLimit(2)
                }

                if !episode.about.isEmpty {
                    Text(episode.about)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if episode.progress > 0.01, !episode.isPlayed {
                    EpisodeProgressBar(progress: isCurrent && player.duration > 0
                                       ? player.currentTime / player.duration
                                       : episode.progress)
                        .frame(maxWidth: 220)
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 8)

            // Progressive disclosure: secondary actions appear on hover;
            // persistent only while downloading / downloaded.
            HStack(spacing: 10) {
                if hovering {
                    queueButton
                }
                if hovering || downloads.isDownloading(episode) || episode.localFileURL != nil {
                    downloadIndicator
                }
                playButton
                    .opacity(hovering || isCurrent ? 1 : 0.55)
            }
            .padding(.top, 8)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? Theme.hover : .clear)
        )
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .listRowSeparator(.hidden)
        .contextMenu { contextMenuItems }
    }

    private var playButton: some View {
        Button {
            if isCurrent {
                player.togglePlayPause()
            } else {
                player.play(episode)
            }
        } label: {
            Image(systemName: isCurrent && player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: 30))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isCurrent || hovering ? Theme.accent : Color.primary.opacity(0.8))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .help(isCurrent && player.isPlaying ? "Pause" : "Play")
    }

    private var queueButton: some View {
        Button {
            library.addToQueue(episode, playNext: false)
        } label: {
            Image(systemName: episode.queueIndex >= 0
                  ? "text.badge.checkmark" : "text.badge.plus")
                .foregroundStyle(episode.queueIndex >= 0 ? Theme.accent : .secondary)
        }
        .buttonStyle(.plain)
        .disabled(episode.queueIndex >= 0)
        .help(episode.queueIndex >= 0 ? "In Up Next" : "Add to Up Next")
    }

    @ViewBuilder
    private var downloadIndicator: some View {
        if let progress = downloads.activeDownloads[episode.uid] {
            ProgressView(value: progress)
                .progressViewStyle(.circular)
                .controlSize(.small)
                .help("Downloading…")
        } else if episode.localFileURL != nil {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(.green)
                .help("Downloaded")
        } else {
            Button {
                downloads.download(episode)
            } label: {
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Download")
        }
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(isCurrent && player.isPlaying ? "Pause" : "Play") {
            if isCurrent { player.togglePlayPause() } else { player.play(episode) }
        }
        Divider()
        Button("Play Next") { library.addToQueue(episode, playNext: true) }
        Button("Add to Up Next") { library.addToQueue(episode, playNext: false) }
        if episode.queueIndex >= 0 {
            Button("Remove from Up Next") { library.removeFromQueue(uid: episode.uid) }
        }
        Divider()
        if episode.localFileURL != nil {
            Button("Remove Download", role: .destructive) { downloads.removeDownload(for: episode) }
        } else if downloads.isDownloading(episode) {
            Button("Cancel Download") { downloads.cancelDownload(for: episode) }
        } else {
            Button("Download") { downloads.download(episode) }
        }
        Divider()
        Button(episode.isPlayed ? "Mark as Unplayed" : "Mark as Played") {
            library.updateEpisode(uid: episode.uid) {
                $0.isPlayed.toggle()
                if $0.isPlayed { $0.playbackPosition = 0 }
            }
        }
    }
}
