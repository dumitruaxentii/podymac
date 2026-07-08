import AppKit
import SwiftUI

enum Theme {
    /// Warm coral — the app's signature accent.
    /// Slightly deeper in light mode (contrast on white), brighter in dark mode
    /// (compensating for less ambient light) — never a straight inversion.
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.00, green: 0.52, blue: 0.36, alpha: 1)
            : NSColor(srgbRed: 0.95, green: 0.38, blue: 0.24, alpha: 1)
    })
    static let accentSoft = Color(red: 1.00, green: 0.55, blue: 0.40)

    /// Subtle hover wash for list rows and buttons.
    static let hover = Color.primary.opacity(0.05)

    static let artworkGradient = LinearGradient(
        colors: [Color(red: 0.35, green: 0.20, blue: 0.45), Color(red: 0.15, green: 0.10, blue: 0.25)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

/// Rounded podcast artwork with a graceful placeholder.
struct ArtworkView: View {
    let urlString: String?
    var size: CGFloat
    var cornerRadius: CGFloat = 8

    var body: some View {
        Group {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: size / 24, y: size / 48)
    }

    private var placeholder: some View {
        ZStack {
            Theme.artworkGradient
            Image(systemName: "waveform")
                .font(.system(size: size * 0.32, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
    }
}

/// Thin progress line shown under partially-played episodes.
struct EpisodeProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: max(3, geo.size.width * progress))
            }
        }
        .frame(height: 3)
    }
}

extension Date {
    var episodeFormatted: String {
        if Calendar.current.isDateInToday(self) { return "Today" }
        if Calendar.current.isDateInYesterday(self) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: self)
    }
}
