import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var library: Library

    @State private var searchText = ""
    @State private var results: [SearchResult] = []
    @State private var charts: [SearchResult] = []
    @State private var isSearching = false
    @State private var subscribing: Set<String> = []
    @State private var showingAddFeed = false
    @State private var feedURLText = ""
    @State private var errorMessage: String?
    @State private var searchTask: Task<Void, Never>?

    private var subscribedFeeds: Set<String> { Set(library.podcasts.map(\.feedURL)) }

    var body: some View {
        List {
            if results.isEmpty && !isSearching {
                Section("Top Shows") {
                    if charts.isEmpty {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text("Loading charts…").foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                    }
                    ForEach(charts) { ResultRow(result: $0, subscribed: subscribedFeeds.contains($0.feedURL),
                                                subscribing: subscribing.contains($0.feedURL)) {
                        subscribe(feedURL: $0)
                    } }
                }
            } else {
                Section(isSearching ? "Searching…" : "Results") {
                    ForEach(results) { ResultRow(result: $0, subscribed: subscribedFeeds.contains($0.feedURL),
                                                 subscribing: subscribing.contains($0.feedURL)) {
                        subscribe(feedURL: $0)
                    } }
                }
            }
        }
        .listStyle(.inset)
        .navigationTitle("Discover")
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search podcasts")
        .onSubmit(of: .search) { runSearch() }
        .onChange(of: searchText) { _, newValue in
            if newValue.isEmpty {
                searchTask?.cancel()
                isSearching = false
                results = []
            }
        }
        .toolbar {
            Button {
                showingAddFeed.toggle()
            } label: {
                Label("Add by URL", systemImage: "plus")
            }
            .help("Subscribe to an RSS feed URL")
            .popover(isPresented: $showingAddFeed, arrowEdge: .bottom) {
                addFeedPopover
            }
        }
        .task {
            if charts.isEmpty {
                charts = (try? await SearchService.topCharts()) ?? []
            }
        }
        .alert("Couldn't subscribe", isPresented: .init(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var addFeedPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Subscribe by RSS URL")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            HStack {
                TextField("https://example.com/feed.xml", text: $feedURLText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                    .onSubmit { subscribeToURL() }
                Button("Add") { subscribeToURL() }
                    .buttonStyle(.borderedProminent)
                    .disabled(feedURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
    }

    private func subscribe(feedURL: String) {
        subscribing.insert(feedURL)
        Task {
            defer { subscribing.remove(feedURL) }
            do {
                try await library.subscribe(feedURL: feedURL)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func subscribeToURL() {
        let url = feedURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        subscribe(feedURL: url)
        feedURLText = ""
        showingAddFeed = false
    }

    private func runSearch() {
        let term = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        searchTask?.cancel()
        isSearching = true
        searchTask = Task {
            do {
                let searchResults = try await SearchService.search(term: term)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == term else { return }
                    results = searchResults
                    isSearching = false
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == term else { return }
                    results = []
                    isSearching = false
                }
            }
        }
    }
}

private struct ResultRow: View {
    let result: SearchResult
    let subscribed: Bool
    let subscribing: Bool
    let action: (String) -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(urlString: result.artworkURL, size: 52, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title).font(.body.weight(.semibold)).lineLimit(1)
                Text(result.author).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if subscribed {
                Label("Subscribed", systemImage: "checkmark")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
            } else if subscribing {
                ProgressView().controlSize(.small)
            } else {
                Button("Subscribe") { action(result.feedURL) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .opacity(hovering ? 1 : 0.75)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? Theme.hover : .clear)
        )
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .listRowSeparator(.hidden)
    }
}
