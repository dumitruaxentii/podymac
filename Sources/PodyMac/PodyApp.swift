import SwiftUI

@main
struct PodyMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        AppInfo.migrateSupportDirectoryIfNeeded()
        PlayerEngine.shared.start()
    }

    var body: some Scene {
        Window(AppInfo.displayName, id: "main") {
            ContentView()
                .environmentObject(Library.shared)
                .environmentObject(PlayerEngine.shared)
                .environmentObject(DownloadManager.shared)
                .frame(minWidth: 980, minHeight: 640)
        }
        .commands {
            CommandMenu("Playback") {
                Button("Play / Pause") { PlayerEngine.shared.togglePlayPause() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("Skip Forward") { PlayerEngine.shared.skipForward() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Skip Back") { PlayerEngine.shared.skipBackward() }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                Divider()
                Button("Speed Up") { PlayerEngine.shared.adjustRate(by: PlayerEngine.rateStep) }
                    .keyboardShortcut(.upArrow, modifiers: .command)
                Button("Slow Down") { PlayerEngine.shared.adjustRate(by: -PlayerEngine.rateStep) }
                    .keyboardShortcut(.downArrow, modifiers: .command)
            }
        }

        Window("Mini Player", id: "mini-player") {
            MiniPlayerView()
                .environmentObject(Library.shared)
                .environmentObject(PlayerEngine.shared)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowLevel(.floating)
        .defaultPosition(UnitPoint(x: 0.92, y: 0.08))

        Settings {
            SettingsView()
                .environmentObject(PlayerEngine.shared)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor
    func applicationWillTerminate(_ notification: Notification) {
        PlayerEngine.shared.prepareForTermination()
        Library.shared.saveNow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Clicking the Dock icon always brings the main window back, even when
    /// only the mini player is open.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let main = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) {
            main.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return false
        }
        return true
    }
}
