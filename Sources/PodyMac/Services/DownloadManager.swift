import CryptoKit
import Foundation

@MainActor
final class DownloadManager: NSObject, ObservableObject {
    static let shared = DownloadManager()

    /// Episode uid -> download progress (0...1).
    @Published var activeDownloads: [String: Double] = [:]

    private var tasks: [String: URLSessionDownloadTask] = [:]

    nonisolated static let downloadsDirectory: URL = {
        let base = AppInfo.supportDirectoryURL
            .appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    func isDownloading(_ episode: Episode) -> Bool {
        activeDownloads[episode.uid] != nil
    }

    func download(_ episode: Episode) {
        guard episode.localFileURL == nil, !isDownloading(episode),
              let url = URL(string: episode.audioURL) else { return }

        let uid = episode.uid
        activeDownloads[uid] = 0

        let task = URLSession.shared.downloadTask(with: url) { [weak self] tempURL, response, error in
            // The completion handler runs off the main thread and the temp file is
            // deleted when it returns, so move the file here and hop to main after.
            var savedName: String?
            if let tempURL, error == nil, Self.isSuccessful(response) {
                let suggestedExt = (response?.suggestedFilename as NSString?)?.pathExtension ?? ""
                let ext = suggestedExt.isEmpty ? url.pathExtension : suggestedExt
                let fileName = uid.sha256Prefix + "." + (ext.isEmpty ? "mp3" : ext)
                let destination = DownloadManager.downloadsDirectory.appendingPathComponent(fileName)
                try? FileManager.default.removeItem(at: destination)
                if (try? FileManager.default.moveItem(at: tempURL, to: destination)) != nil {
                    savedName = fileName
                }
            }
            Task { @MainActor in
                self?.finishDownload(uid: uid, savedName: savedName)
            }
        }
        tasks[uid] = task
        observeProgress(of: task, uid: uid)
        task.resume()
    }

    private nonisolated static func isSuccessful(_ response: URLResponse?) -> Bool {
        guard let http = response as? HTTPURLResponse else { return response != nil }
        return (200..<300).contains(http.statusCode)
    }

    func cancelDownload(for episode: Episode) {
        tasks[episode.uid]?.cancel()
        tasks[episode.uid] = nil
        activeDownloads[episode.uid] = nil
    }

    func removeDownload(for episode: Episode) {
        cancelDownload(for: episode)
        if let name = episode.downloadedFileName {
            try? FileManager.default.removeItem(
                at: Self.downloadsDirectory.appendingPathComponent(name))
        }
        Library.shared.updateEpisode(uid: episode.uid) { $0.downloadedFileName = nil }
    }

    private func observeProgress(of task: URLSessionDownloadTask, uid: String) {
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self, self.tasks[uid] === task else {
                    timer.invalidate()
                    return
                }
                self.activeDownloads[uid] = task.progress.fractionCompleted
            }
        }
    }

    private func finishDownload(uid: String, savedName: String?) {
        tasks[uid] = nil
        activeDownloads[uid] = nil
        guard let savedName else { return }
        if Library.shared.episode(uid: uid) != nil {
            Library.shared.updateEpisode(uid: uid) { $0.downloadedFileName = savedName }
        } else {
            try? FileManager.default.removeItem(
                at: Self.downloadsDirectory.appendingPathComponent(savedName))
        }
    }
}

private extension String {
    var sha256Prefix: String {
        let digest = SHA256.hash(data: Data(utf8))
        return digest.map { String(format: "%02x", $0) }.joined().prefix(24).lowercased()
    }
}
