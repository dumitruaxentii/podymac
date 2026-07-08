import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        Form {
            Section("Playback") {
                Picker("Skip forward", selection: $player.skipForwardInterval) {
                    ForEach(PlayerEngine.skipIntervalOptions, id: \.self) { seconds in
                        Text("\(Int(seconds)) seconds").tag(seconds)
                    }
                }
                Picker("Skip back", selection: $player.skipBackwardInterval) {
                    ForEach(PlayerEngine.skipIntervalOptions, id: \.self) { seconds in
                        Text("\(Int(seconds)) seconds").tag(seconds)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize()
    }
}
