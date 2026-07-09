import AVFoundation
import Foundation
import MediaPlayer
import SwiftUI

@MainActor
final class PlayerEngine: ObservableObject {
    static let shared = PlayerEngine()

    @Published var currentEpisode: Episode?
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var rate: Float = 1.0 {
        didSet {
            UserDefaults.standard.set(rate, forKey: "playbackRate")
            if isPlaying { player.rate = rate }
            updateNowPlayingInfo()
        }
    }

    static let presetRates: [Float] = [1.0, 1.25, 1.5, 2.0]
    static let rateRange: ClosedRange<Float> = 0.5...3.0
    static let rateStep: Float = 0.05
    /// Values with a matching numbered SF Symbol (goforward.N / gobackward.N).
    static let skipIntervalOptions: [TimeInterval] = [5, 10, 15, 30, 45, 60, 90]

    @Published var skipForwardInterval: TimeInterval {
        didSet {
            UserDefaults.standard.set(skipForwardInterval, forKey: "skipForward")
            MPRemoteCommandCenter.shared().skipForwardCommand.preferredIntervals =
                [NSNumber(value: skipForwardInterval)]
        }
    }

    @Published var skipBackwardInterval: TimeInterval {
        didSet {
            UserDefaults.standard.set(skipBackwardInterval, forKey: "skipBackward")
            MPRemoteCommandCenter.shared().skipBackwardCommand.preferredIntervals =
                [NSNumber(value: skipBackwardInterval)]
        }
    }

    /// Clamps to the allowed range and snaps to 0.05 increments.
    func setRate(_ newRate: Float) {
        let clamped = min(max(newRate, Self.rateRange.lowerBound), Self.rateRange.upperBound)
        rate = (clamped / Self.rateStep).rounded() * Self.rateStep
    }

    func adjustRate(by delta: Float) {
        setRate(rate + delta)
    }

    var currentPodcastTitle: String {
        currentEpisode.flatMap { Library.shared.podcast(feedURL: $0.feedURL)?.title } ?? ""
    }

    var currentArtworkURL: String? {
        currentEpisode.flatMap { Library.shared.artworkURL(for: $0) }
    }

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var lastSavedPosition: TimeInterval = 0
    private var hasStarted = false

    private init() {
        let forward = UserDefaults.standard.double(forKey: "skipForward")
        skipForwardInterval = forward > 0 ? forward : 30
        let backward = UserDefaults.standard.double(forKey: "skipBackward")
        skipBackwardInterval = backward > 0 ? backward : 15
        let saved = UserDefaults.standard.float(forKey: "playbackRate")
        if saved > 0 { rate = saved }
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        setupRemoteCommands()
        setupTimeObserver()
        NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.episodeFinished() }
        }
    }

    // MARK: - Playback control

    func play(_ episode: Episode) {
        savePosition(force: true)
        guard let url = episode.localFileURL ?? URL(string: episode.audioURL) else { return }

        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .timeDomain
        player.replaceCurrentItem(with: item)

        currentEpisode = episode
        duration = episode.duration
        currentTime = episode.playbackPosition
        lastSavedPosition = episode.playbackPosition

        if episode.playbackPosition > 5,
           episode.duration <= 0 || episode.playbackPosition < episode.duration - 5 {
            player.seek(to: CMTime(seconds: episode.playbackPosition, preferredTimescale: 600))
        }
        player.playImmediately(atRate: rate)
        isPlaying = true
        updateNowPlayingInfo()
    }

    func togglePlayPause() {
        guard currentEpisode != nil else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
            savePosition(force: true)
        } else {
            player.playImmediately(atRate: rate)
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func stop() {
        savePosition(force: true)
        player.replaceCurrentItem(with: nil)
        currentEpisode = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
    }

    func seek(to time: TimeInterval) {
        let clamped = min(max(0, time), duration > 0 ? duration : time)
        currentTime = clamped
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600)) { [weak self] _ in
            Task { @MainActor in
                self?.savePosition(force: true)
                self?.updateNowPlayingInfo()
            }
        }
    }

    func skipForward() { seek(to: currentTime + skipForwardInterval) }
    func skipBackward() { seek(to: currentTime - skipBackwardInterval) }

    func playNextInQueue() {
        if let next = Library.shared.popNextInQueue() {
            play(next)
        } else {
            stop()
        }
    }

    func prepareForTermination() {
        savePosition(force: true)
    }

    // MARK: - Internals

    private func episodeFinished() {
        if let episode = currentEpisode {
            Library.shared.updateEpisode(uid: episode.uid) {
                $0.isPlayed = true
                $0.playbackPosition = 0
            }
        }
        playNextInQueue()
    }

    private func setupTimeObserver() {
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.tick(time) }
        }
    }

    private func tick(_ time: CMTime) {
        guard currentEpisode != nil else { return }
        currentTime = time.seconds
        if let itemDuration = player.currentItem?.duration.seconds,
           itemDuration.isFinite, itemDuration > 0 {
            duration = itemDuration
            if let episode = currentEpisode, abs(episode.duration - itemDuration) > 1 {
                currentEpisode?.duration = itemDuration
                Library.shared.updateEpisode(uid: episode.uid) { $0.duration = itemDuration }
            }
        }
        savePosition()
        updateNowPlayingElapsed()
    }

    private func savePosition(force: Bool = false) {
        guard let episode = currentEpisode, currentTime > 0 else { return }
        guard force || abs(currentTime - lastSavedPosition) >= 5 else { return }
        lastSavedPosition = currentTime
        currentEpisode?.playbackPosition = currentTime
        Library.shared.updateEpisode(uid: episode.uid) { [currentTime] in
            $0.playbackPosition = currentTime
        }
    }

    // MARK: - Now Playing / media keys

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == false { self?.togglePlayPause() }
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == true { self?.togglePlayPause() }
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: skipForwardInterval)]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipForward() }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: skipBackwardInterval)]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipBackward() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let episode = currentEpisode else { return }
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: episode.title,
            MPMediaItemPropertyArtist: currentPodcastTitle,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    private func updateNowPlayingElapsed() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPMediaItemPropertyPlaybackDuration] = duration
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

extension TimeInterval {
    /// "1:02:33" or "42:07"
    var playerFormatted: String {
        guard isFinite, self >= 0 else { return "0:00" }
        let total = Int(self)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// "1h 2m" or "42 min"
    var compactFormatted: String {
        guard isFinite, self > 0 else { return "" }
        let total = Int(self)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(max(minutes, 1)) min"
    }
}
