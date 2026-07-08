import SwiftUI

/// Compact floating player: shows the artwork; controls fade in on hover.
struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var hovering = false
    @State private var scrubTime: Double?

    private static let side: CGFloat = 260

    var body: some View {
        ZStack {
            ArtworkView(urlString: player.currentArtworkURL, size: Self.side, cornerRadius: 0)
                .gesture(WindowDragGesture())

            if player.currentEpisode == nil {
                emptyState
            } else if hovering {
                controls
            }
        }
        .frame(width: Self.side, height: Self.side)
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.15), value: hovering)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 28))
                .foregroundStyle(.white.opacity(0.7))
            Text("Nothing playing")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.35))
        .allowsHitTesting(false)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top) {
                Button {
                    openWindow(id: "main")
                    dismissWindow(id: "mini-player")
                } label: {
                    Image(systemName: "pip.exit")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help("Back to full window")

                Text(player.currentEpisode?.title ?? "")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                // Symmetric spacer so the title stays centered.
                Image(systemName: "pip.exit")
                    .font(.system(size: 14, weight: .medium))
                    .hidden()
            }

            Spacer()

            HStack(spacing: 26) {
                Button { player.skipBackward() } label: {
                    Image(systemName: "gobackward.\(Int(player.skipBackwardInterval))")
                        .font(.system(size: 20, weight: .medium))
                }
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 46))
                        .symbolRenderingMode(.hierarchical)
                }
                Button { player.skipForward() } label: {
                    Image(systemName: "goforward.\(Int(player.skipForwardInterval))")
                        .font(.system(size: 20, weight: .medium))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)

            Spacer()

            VStack(spacing: 5) {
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
                .controlSize(.mini)
                .tint(.white)

                HStack {
                    Text((scrubTime ?? player.currentTime).playerFormatted)
                    Spacer()
                    speedStepper
                    Spacer()
                    Text("-" + max(0, player.duration - (scrubTime ?? player.currentTime)).playerFormatted)
                }
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(14)
        .background(
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.35), .black.opacity(0.65)],
                           startPoint: .top, endPoint: .bottom)
        )
    }

    private var speedStepper: some View {
        HStack(spacing: 7) {
            Button { player.adjustRate(by: -PlayerEngine.rateStep) } label: {
                Image(systemName: "minus")
            }
            Text(player.rate.rateLabel)
                .frame(width: 34)
            Button { player.adjustRate(by: PlayerEngine.rateStep) } label: {
                Image(systemName: "plus")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .help("Playback speed (±0.05×)")
    }
}
