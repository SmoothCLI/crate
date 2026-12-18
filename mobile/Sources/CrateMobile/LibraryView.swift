import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var artist: String?
    @State private var album: String?
    @State private var query = ""
    @State private var sort = "track"
    @State private var loadedForPhase = false
    @State private var searchTask: Task<Void, Never>?

    private let sorts: [(String, String)] = [
        ("track", "Album order"),
        ("title", "Title"),
        ("artist", "Artist"),
        ("album", "Album"),
        ("added", "Recently added"),
        ("size", "Largest first")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                searchBar
                content
            }
            .padding(16)
        }
        .task {
            if !loadedForPhase {
                loadedForPhase = true
                await reload()
            }
        }
    }

    private var searchBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Search titles, artists, albums", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: query) { _, newValue in
                        searchTask?.cancel()
                        searchTask = Task {
                            try? await Task.sleep(nanoseconds: 300_000_000)
                            if Task.isCancelled { return }
                            if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                                await reload()
                            } else {
                                await reload()
                            }
                        }
                    }
                if !query.isEmpty {
                    Button("Clear") {
                        query = ""
                    }
                    .font(.caption)
                }
            }
            HStack {
                Text(summaryLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("Sort", selection: $sort) {
                    ForEach(sorts, id: \.0) { option in
                        Text(option.1).tag(option.0)
                    }
                }
                .pickerStyle(.menu)
                .font(.caption)
                .onChange(of: sort) { _, _ in
                    Task { await reload() }
                }
            }
        }
    }

    private var summaryLine: String {
        guard let browse = model.library else { return model.isDemo ? "Sample library" : "Loading library…" }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let matched = browse.matched ?? browse.tracks.count
            return "\(matched) match\(matched == 1 ? "" : "es")"
        }
        if let artist, let album {
            return "\(artist) · \(album) · \(browse.tracks.count) tracks"
        }
        if let artist {
            return "\(artist) · \(browse.albums.count) albums"
        }
        return "\(browse.artists.count) artists · \(browse.total) tracks"
    }

    @ViewBuilder
    private var content: some View {
        if let browse = model.library {
            let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
            if searching {
                trackList(browse.tracks, showArtist: true)
            } else if let artist, let album {
                albumHeader(artist: artist, album: album, browse: browse)
                trackList(browse.tracks, showArtist: false)
            } else if let artist {
                subHeader(title: artist, back: "All artists") {
                    self.artist = nil
                    self.album = nil
                    Task { await reload() }
                }
                if browse.albums.isEmpty {
                    emptyNote("No albums under this artist.")
                } else {
                    ForEach(browse.albums) { entry in
                        Button {
                            self.album = entry.name
                            Task { await reload() }
                        } label: {
                            HStack(spacing: 12) {
                                coverThumb(dir: entry.dir, title: entry.name)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name).font(.subheadline.bold())
                                    Text("\(entry.tracks) track\(entry.tracks == 1 ? "" : "s") · \(Fmt.bytes(entry.bytes))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.secondary)
                            }
                            .padding(10)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                if browse.artists.isEmpty {
                    emptyNote(model.isDemo ? "No sample artists." : "Nothing in the library yet.")
                } else {
                    ForEach(browse.artists) { entry in
                        Button {
                            self.artist = entry.name
                            self.album = nil
                            Task { await reload() }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "music.mic")
                                    .frame(width: 32, height: 32)
                                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name).font(.subheadline.bold())
                                    Text("\(entry.albums) album\(entry.albums == 1 ? "" : "s") · \(entry.tracks) track\(entry.tracks == 1 ? "" : "s")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.secondary)
                            }
                            .padding(10)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else if model.libraryLoading {
            HStack(spacing: 8) {
                ProgressView()
                Text("Reading the library…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            emptyNote("No library loaded yet.")
        }
    }

    private func subHeader(title: String, back: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Button(back) { action() }
                .font(.caption)
            Spacer()
            Text(title)
                .font(.subheadline.bold())
                .lineLimit(1)
            Spacer()
        }
    }

    private func albumHeader(artist: String, album: String, browse: LibraryBrowse) -> some View {
        let entry = browse.albums.first { $0.name == album }
        return HStack(spacing: 10) {
            Button("All albums") {
                self.album = nil
                Task { await reload() }
            }
            .font(.caption)
            Spacer()
            if let entry {
                coverThumb(dir: entry.dir, title: entry.name)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(album).font(.subheadline.bold()).lineLimit(1)
                Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    private func coverThumb(dir: String, title: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.accentColor.opacity(0.18))
            Text(String(title.prefix(1)).uppercased())
                .font(.caption.bold())
        }
        .frame(width: 36, height: 36)
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }

    private func trackList(_ tracks: [LibraryTrack], showArtist: Bool) -> some View {
        VStack(spacing: 6) {
            if tracks.isEmpty {
                emptyNote("No tracks found.")
            }
            ForEach(tracks) { track in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(track.track.map { "\($0). " } ?? "")\(track.title)")
                            .font(.footnote)
                            .lineLimit(1)
                        Text(showArtist ? "\(track.artist) · \(track.album)" : track.artist)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(Fmt.bytes(track.bytes))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
            }
        }
    }

    private func reload() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if model.isDemo {
            applyDemoFilter(q: q)
            return
        }
        await model.refreshLibrary(
            query: q,
            artist: artist ?? "",
            album: album ?? "",
            sort: sort
        )
    }

    private func applyDemoFilter(q: String) {
        let source = DemoData.library
        if q.isEmpty {
            if artist == nil {
                model.library = LibraryBrowse(root: source.root, scannedAt: 0, truncated: false, total: source.total, q: "", sort: sort, matched: source.total, artists: source.artists, albums: [], tracks: [])
            } else if album == nil {
                let albums = source.albums.filter { $0.artist == artist }
                model.library = LibraryBrowse(root: source.root, scannedAt: 0, truncated: false, total: source.total, q: "", sort: sort, matched: source.total, artists: source.artists, albums: albums, tracks: [])
            } else {
                let tracks = source.tracks.filter { $0.artist == artist && $0.album == album }
                model.library = LibraryBrowse(root: source.root, scannedAt: 0, truncated: false, total: source.total, q: "", sort: sort, matched: tracks.count, artists: source.artists, albums: source.albums, tracks: tracks)
            }
        } else {
            let needle = q.lowercased()
            let tracks = source.tracks.filter {
                "\($0.artist) \($0.album) \($0.title)".lowercased().contains(needle)
            }
            model.library = LibraryBrowse(root: source.root, scannedAt: 0, truncated: false, total: source.total, q: q, sort: sort, matched: tracks.count, artists: source.artists, albums: source.albums, tracks: tracks)
        }
    }
}
