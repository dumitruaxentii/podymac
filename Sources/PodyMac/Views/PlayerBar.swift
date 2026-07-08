import SwiftUI

/// Persistent now-playing bar pinned to the bottom of the window.
struct PlayerBar: View {
    @Binding var expanded: Bool
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.openWindow) private var openWindow
    @State private var scrubTime: Double?
    @State private var showingSpeed = false

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 16) {
                nowPlayingInfo
                transportControls
                scrubber
                speedMenu
                miniPlayerButton
                expandButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }

    private var nowPlayingInfo: some View {
        HStack(spacing: 10) {
            ArtworkView(urlString: player.currentArtworkURL, size: 44, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentEpisode?.title ?? "")
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Text(player.currentPodcastTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: 240, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { expanded = true }
    }

    private var transportControls: some View {
        HStack(spacing: 14) {
            Button { player.skipBackward() } label: {
                Image(systemName: "gobackward.\(Int(player.skipBackwardInterval))")
                    .font(.system(size: 17, weight: .medium))
            }
            .buttonStyle(.plain)
            .help("Back \(Int(player.skipBackwardInterval)) seconds")

            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 34))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .help(player.isPlaying ? "Pause" : "Play")

            Button { player.skipForward() } label: {
                Image(systemName: "goforward.\(Int(player.skipForwardInterval))")
                    .font(.system(size: 17, weight: .medium))
            }
            .buttonStyle(.plain)
            .help("Forward \(Int(player.skipForwardInterval)) seconds")
        }
    }

    private var scrubber: some View {
        HStack(spacing: 8) {
            Text((scrubTime ?? player.currentTime).playerFormatted)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)

            Slider(
                value: Binding(
                    get: { scrubTime ?? player.currentTime },
                    set: { scrubTime = $0 }
                ),
                in: 0...max(player.duration, 1)
            ) { editing in
                if !editing, let t = scrubTime {
                    player.seek(to: t)
                    scrubTime = nil
                }
            }
            .controlSize(.small)

            Text("-" + ((scrubTime.map { max(0, player.duration - $0) } ?? max(0, player.duration - player.currentTime)).playerFormatted))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 60, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    private var speedMenu: some View {
        Button {
            showingSpeed.toggle()
        } label: {
            Text(player.rate.rateLabel)
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(player.rate == 1.0 ? Color.secondary : Theme.accent)
                .frame(width: 52)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(showingSpeed ? 0.12 : 0.06))
                )
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showingSpeed, arrowEdge: .top) {
            SpeedControl()
        }
        .help("Playback speed")
    }

    private var miniPlayerButton: some View {
        Button { openWindow(id: "mini-player") } label: {
            Image(systemName: "pip.enter")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("Open mini player")
    }

    private var expandButton: some View {
        Button { expanded = true } label: {
            Image(systemName: "chevron.up")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("Show full player")
    }
}

