import SwiftUI

/// Full player shown as an in-window overlay covering the whole window.
struct ExpandedPlayerView: View {
    @Binding var expanded: Bool
    @EnvironmentObject private var player: PlayerEngine
    @State private var scrubTime: Double?

    var body: some View {
        GeometryReader { geo in
            let artSize = min(320, max(180, geo.size.height - 400))
            ZStack {
                Theme.artworkGradient.opacity(0.35)
                    .background(.thickMaterial)

                VStack(spacing: 24) {
                    Spacer(minLength: 0)

                    ArtworkView(urlString: player.currentArtworkURL, size: artSize, cornerRadius: 22)
                        .scaleEffect(player.isPlaying ? 1.0 : 0.94)
                        .animation(.spring(duration: 0.35), value: player.isPlaying)

                    VStack(spacing: 6) {
                        Text(player.currentEpisode?.title ?? "")
                            .font(.title3.weight(.bold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(player.currentPodcastTitle)
                            .font(.callout)
                            .foregroundStyle(Theme.accent)
                    }

                    VStack(spacing: 6) {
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
                        HStack {
                            Text((scrubTime ?? player.currentTime).playerFormatted)
                            Spacer()
                            Text("-" + max(0, player.duration - (scrubTime ?? player.currentTime)).playerFormatted)
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 36) {
                        Button { player.skipBackward() } label: {
                            Image(systemName: "gobackward.\(Int(player.skipBackwardInterval))")
                                .font(.system(size: 26))
                        }
                        .buttonStyle(.plain)
                        .help("Back \(Int(player.skipBackwardInterval)) seconds")

                        Button { player.togglePlayPause() } label: {
                            Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 64))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(Theme.accent)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)

                        Button { player.skipForward() } label: {
                            Image(systemName: "goforward.\(Int(player.skipForwardInterval))")
                                .font(.system(size: 26))
                        }
                        .buttonStyle(.plain)
                        .help("Forward \(Int(player.skipForwardInterval)) seconds")
                    }

                    speedRow

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 48)
                .padding(.vertical, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Button { expanded = false } label: {
                Image(systemName: "chevron.down.circle.fill")
                    .font(.system(size: 26))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(16)
            .help("Collapse player")
        }
        .onExitCommand { expanded = false }
    }

    /// Compact one-row speed control: ±0.05 stepper plus quick presets.
    private var speedRow: some View {
        HStack(spacing: 12) {
            Button { player.adjustRate(by: -PlayerEngine.rateStep) } label: {
                Image(systemName: "minus")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.primary.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help("Slower (−0.05×)")

            Text(player.rate.rateLabel)
                .font(.headline.monospacedDigit())
                .foregroundStyle(player.rate == 1.0 ? Color.primary : Theme.accent)
                .frame(width: 58)
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.15), value: player.rate)

            Button { player.adjustRate(by: PlayerEngine.rateStep) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.primary.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help("Faster (+0.05×)")

            Divider().frame(height: 16)

            ForEach(PlayerEngine.presetRates, id: \.self) { preset in
                Button {
                    player.setRate(preset)
                } label: {
                    Text(preset.rateLabel)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(abs(player.rate - preset) < 0.001
                                           ? Theme.accent : Color.primary.opacity(0.08))
                        )
                        .foregroundStyle(abs(player.rate - preset) < 0.001 ? .white : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.primary.opacity(0.05)))
    }
}
