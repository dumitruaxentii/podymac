import SwiftUI

/// Fine-grained playback speed control: ±0.05 stepper, slider, and quick presets.
struct SpeedControl: View {
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        VStack(spacing: 14) {
            Text("Playback Speed")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            HStack(spacing: 18) {
                stepButton(systemImage: "minus", delta: -PlayerEngine.rateStep)
                Text(player.rate.rateLabel)
                    .font(.system(size: 28, weight: .bold).monospacedDigit())
                    .foregroundStyle(player.rate == 1.0 ? Color.primary : Theme.accent)
                    .frame(width: 100)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.15), value: player.rate)
                stepButton(systemImage: "plus", delta: PlayerEngine.rateStep)
            }

            Slider(
                value: Binding(
                    get: { Double(player.rate) },
                    set: { player.setRate(Float($0)) }
                ),
                in: Double(PlayerEngine.rateRange.lowerBound)...Double(PlayerEngine.rateRange.upperBound)
            )
            .controlSize(.small)

            HStack(spacing: 8) {
                ForEach(PlayerEngine.presetRates, id: \.self) { preset in
                    Button {
                        player.setRate(preset)
                    } label: {
                        Text(preset.rateLabel)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule().fill(abs(player.rate - preset) < 0.001
                                               ? Theme.accent : Color.primary.opacity(0.08))
                            )
                            .foregroundStyle(abs(player.rate - preset) < 0.001 ? .white : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frame(width: 250)
    }

    private func stepButton(systemImage: String, delta: Float) -> some View {
        Button {
            player.adjustRate(by: delta)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .bold))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .help(delta > 0 ? "Faster (+0.05×)" : "Slower (−0.05×)")
    }
}

extension Float {
    /// "1×", "1.5×", "1.35×"
    var rateLabel: String {
        let snapped = (self * 100).rounded() / 100
        if snapped == snapped.rounded() {
            return String(format: "%.0f×", snapped)
        }
        var text = String(format: "%.2f", snapped)
        if text.hasSuffix("0") { text.removeLast() }
        return text + "×"
    }
}
