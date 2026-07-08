<p align="center">
  <img src="docs/icon.png" width="128" alt="PodyMac icon">
</p>

<h1 align="center">PodyMac</h1>

<p align="center">
  A fast, native macOS podcast player — built with Swift and SwiftUI.<br>
  Inspired by Overcast and Pocket Casts.
</p>

---

## Features

- **Discover** — search the iTunes podcast directory, browse top charts, or subscribe by RSS URL
- **Listen Now** — continue-listening section plus the newest unplayed episodes across all shows
- **Episode search** — search within a show's episode list (titles *and* descriptions)
- **Playback** — pitch-corrected speed from 0.5× to 3× in fine 0.05 steps, per-episode resume
- **Customizable skips** — set skip-forward/back to 5–90 seconds (Settings, ⌘,)
- **Up Next queue** — play-next / add-to-queue, drag to reorder, auto-advance
- **Downloads** — offline episodes with progress indicators
- **Mini player** — a small always-on-top floating window: artwork when idle, full controls on hover
- **Full player** — in-window now-playing view with large artwork
- **Native macOS** — media keys, Now Playing widget, keyboard shortcuts (space, ⌘←/→, ⌘↑/↓), light & dark mode

## Install

**Requirements:** macOS 15+ on Apple Silicon.

1. Download `PodyMac.app.zip` from the [latest release](../../releases/latest) and unzip it
2. Move `PodyMac.app` to your Applications folder
3. First launch: right-click the app → **Open**. If macOS still blocks it, go to
   **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```sh
   xattr -dr com.apple.quarantine /Applications/PodyMac.app
   ```
   (The app is open source but not notarized with a paid Apple developer certificate,
   so Gatekeeper is cautious with the downloaded copy. Building from source avoids this entirely.)

## Build from source

Only the Xcode **Command Line Tools** are required — no Xcode:

```sh
git clone https://github.com/dumitruaxentii/podymac.git
cd podymac
./scripts/build-app.sh          # produces build/PodyMac.app
./scripts/build-app.sh install  # or: build and install to /Applications
```

The shipped app is ~2.5 MB with zero third-party dependencies.

## GitHub releases

This repository includes GitHub Actions for CI and tagged releases:

```sh
git tag v1.0.0
git push origin v1.0.0
```

Pushing a `v*` tag builds `PodyMac.app`, zips it as `PodyMac.app.zip`, and attaches it to a GitHub release.

## Architecture

- `Sources/PodyMac/Models` — `Podcast` / `Episode` value types (Codable structs)
- `Sources/PodyMac/Services`
  - `Library` — single source of truth; JSON-persisted (debounced) to `~/Library/Application Support/PodyMac/`
  - `PlayerEngine` — AVPlayer wrapper, Now Playing/remote commands, queue auto-advance
  - `DownloadManager` — episode downloads with progress
  - `FeedParser` — RSS 2.0 + iTunes namespace parser (XMLParser)
  - `SearchService` — iTunes Search API + top charts
- `Sources/PodyMac/Views` — SwiftUI: sidebar navigation, Listen Now, Discover, show pages, Up Next, Downloads, player bar, full player, mini player
- `scripts/make-icon.swift` — the app icon, drawn programmatically with Core Graphics

> Persistence is a JSON store rather than SwiftData because the SwiftData `@Model`
> macro plugin ships only with full Xcode, not the Command Line Tools. The `Library`
> API is deliberately narrow so a SwiftData migration later is straightforward.

## License

[MIT](LICENSE)
