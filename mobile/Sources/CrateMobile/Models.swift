import Foundation

// MARK: - Auth and server info

struct GuestTally: Codable, Sendable, Equatable {
    var guests: Int
    var tracks: Int
}

struct MeResponse: Codable, Sendable {
    var authed: Bool
    var role: String?
    var guestEnabled: Bool
    var setupNeeded: Bool
    var siteName: String
    var version: String?
    var repo: String?
    var contact: String?
    var stats: GuestTally?
}

struct SetupInfo: Codable, Sendable {
    var needed: Bool
    var siteName: String
    var username: String
    var guestEnabled: Bool
}

struct LoginResponse: Codable, Sendable {
    var ok: Bool?
    var role: String?
    var twoFactor: Bool?
    var challenge: String?
    var remembered: Bool?
}

struct SetupRequest: Codable, Sendable {
    var siteName: String
    var username: String
    var contact: String
    var password: String
    var guestEnabled: Bool
}

struct LoginRequest: Codable, Sendable {
    var username: String
    var password: String
    var remember: String
}

struct TwoFactorRequest: Codable, Sendable {
    var challenge: String
    var code: String
}

struct OkResponse: Codable, Sendable {
    var ok: Bool?
    var role: String?
}

struct SettingsResponse: Codable, Sendable {
    var siteName: String?
    var contact: String?
    var username: String?
    var musicDir: String?
    var format: String?
    var quality: Int?
    var lufs: Int?
    var guestEnabled: Bool?
    var twoFactor: Bool?
    var maxJobs: Int?
    var perHost: Int?
    var guestQuota: Int?
    var guestQuotaUsed: Int?
    var api: ApiSettings?
}

struct ApiSettings: Codable, Sendable {
    var key: String?
}

// MARK: - Inspect / plan / queue

struct PreviewPlaylist: Codable, Sendable {
    var id: String?
    var title: String?
    var count: Int?
}

struct PreviewDefaults: Codable, Sendable {
    var artist: String
    var album: String
    var genre: String
    var date: String
    var thumbnail: String
    var lufs: Int
    var quality: Int
    var format: String
    var trackPrefix: Bool
    var musicDir: String
}

struct PreviewTrack: Codable, Sendable, Identifiable {
    var i: Int
    var id: String?
    var title: String
    var url: String?
    var duration: Double?
    var path: String?
    var exists: Bool?
    var artist: String?
    var album: String?
    var track: Int?
    var date: String?
    var duplicate: String?

    var identifier: Int { i }
}

struct Preview: Codable, Sendable {
    var event: String?
    var kind: String
    var url: String
    var playlist: PreviewPlaylist?
    var defaults: PreviewDefaults
    var conflicts: Int?
    var genres: [String]?
    var tracks: [PreviewTrack]
}

struct InspectRequest: Codable, Sendable {
    var url: String
}

struct PlanRow: Codable, Sendable {
    var i: Int
    var title: String
    var track: Int
    var date: String
    var art: String
}

struct PlanRequest: Codable, Sendable {
    var url: String
    var kind: String
    var lufs: Int
    var format: String
    var artist: String
    var album: String
    var genre: String
    var trackPrefix: Bool
    var selection: [Int]
    var rows: [PlanRow]
}

struct QueueRow: Codable, Sendable {
    var i: Int
    var title: String
    var track: Int
    var date: String
    var art: String
    var duration: Double
    var sourceTitle: String
}

struct QueueRequest: Codable, Sendable {
    var url: String
    var thumb: String
    var kind: String
    var title: String
    var artist: String
    var album: String
    var genre: String
    var lufs: Int
    var quality: Int
    var format: String
    var onePass: Bool
    var art: Bool
    var trackPrefix: Bool
    var policy: String
    var conflicts: Int
    var selection: [Int]
    var rows: [QueueRow]
}

struct JobWrapper: Codable, Sendable {
    var job: Job
}

struct JobsResponse: Codable, Sendable {
    var jobs: [Job]
}

struct JobTrack: Codable, Sendable, Identifiable, Hashable {
    var i: Int
    var title: String
    var duration: Double?
    var state: String
    var stage: String?
    var pct: Double?
    var path: String?
    var size: Int64?
    var error: String?
    var duplicatePath: String?

    var id: Int { i }
}

struct Job: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var url: String
    var thumb: String?
    var kind: String
    var stream: Bool?
    var title: String
    var artist: String
    var album: String
    var genre: String?
    var lufs: Int?
    var quality: Int?
    var format: String
    var onePass: Bool?
    var art: Bool?
    var trackPrefix: Bool?
    var policy: String?
    var total: Int
    var completed: Int
    var skipped: Int?
    var failed: Int?
    var conflicts: Int?
    var state: String
    var createdAt: Double?
    var startedAt: Double?
    var finishedAt: Double?
    var error: String?
    var needsCookies: Bool?
    var log: [String]?
    var tracks: [JobTrack]

    var isActive: Bool {
        state == "running" || state == "queued" || state == "cancelling"
    }

    var isFinished: Bool {
        state == "done" || state == "failed" || state == "cancelled"
    }

    var progress: Double {
        if state == "done" { return 1 }
        guard total > 0 else { return 0 }
        let settled = tracks.filter { $0.state == "done" || $0.state == "skipped" }.count
        let live = tracks.first { $0.state == "running" }
        let partial = (live?.pct ?? 0) / 100.0
        return min(1, (Double(settled) + partial) / Double(total))
    }
}

// MARK: - Library

struct LibraryArtist: Codable, Sendable, Identifiable, Hashable {
    var name: String
    var tracks: Int
    var bytes: Int64
    var albums: Int

    var id: String { name }
}

struct LibraryAlbum: Codable, Sendable, Identifiable, Hashable {
    var name: String
    var artist: String
    var dir: String
    var tracks: Int
    var bytes: Int64

    var id: String { dir + "/" + name }
}

struct LibraryTrack: Codable, Sendable, Identifiable, Hashable {
    var path: String
    var name: String
    var artist: String
    var album: String
    var dir: String
    var title: String
    var track: Int?
    var ext: String
    var bytes: Int64
    var mtime: Double?

    var id: String { path }
}

struct LibraryBrowse: Codable, Sendable {
    var root: String?
    var scannedAt: Double?
    var truncated: Bool?
    var total: Int
    var q: String?
    var sort: String?
    var matched: Int?
    var artists: [LibraryArtist]
    var albums: [LibraryAlbum]
    var tracks: [LibraryTrack]
}

// MARK: - Draft used by the review screen

struct DraftRow: Identifiable, Hashable {
    var i: Int
    var sourceTitle: String
    var title: String
    var track: Int
    var date: String
    var art: String
    var duration: Double
    var selected: Bool

    var id: Int { i }
}

struct Draft {
    var url: String
    var kind: String
    var title: String
    var thumbnail: String
    var artist: String
    var album: String
    var genre: String
    var date: String
    var lufs: Int
    var quality: Int
    var format: String
    var onePass: Bool
    var art: Bool
    var trackPrefix: Bool
    var policy: String
    var rows: [DraftRow]
    var genres: [String]

    init(preview: Preview) {
        let d = preview.defaults
        url = preview.url
        kind = preview.kind
        title = preview.kind == "playlist"
            ? (preview.playlist?.title ?? "Playlist")
            : (preview.tracks.first?.title ?? "Track")
        thumbnail = d.thumbnail
        artist = d.artist
        album = d.album
        genre = d.genre
        date = d.date
        lufs = d.lufs
        quality = d.quality
        format = d.format
        onePass = false
        art = true
        trackPrefix = d.trackPrefix
        policy = "skip"
        genres = preview.genres ?? []
        rows = preview.tracks.map { track in
            DraftRow(
                i: track.i,
                sourceTitle: track.title,
                title: track.title,
                track: track.track ?? track.i,
                date: d.date,
                art: "",
                duration: track.duration ?? 0,
                selected: true
            )
        }
    }

    var selectedRows: [DraftRow] {
        rows.filter { $0.selected }
    }

    func planRequest() -> PlanRequest {
        let picked = selectedRows
        return PlanRequest(
            url: url,
            kind: kind,
            lufs: lufs,
            format: format,
            artist: artist,
            album: album,
            genre: genre,
            trackPrefix: trackPrefix,
            selection: picked.map { $0.i },
            rows: picked.map { PlanRow(i: $0.i, title: $0.title, track: $0.track, date: $0.date, art: $0.art) }
        )
    }

    func queueRequest(conflicts: Int) -> QueueRequest {
        let picked = selectedRows
        return QueueRequest(
            url: url,
            thumb: thumbnail,
            kind: kind,
            title: kind == "playlist" ? (title.isEmpty ? album : title) : (picked.first?.title ?? "Single track"),
            artist: artist,
            album: album,
            genre: genre,
            lufs: lufs,
            quality: quality,
            format: format,
            onePass: onePass,
            art: art,
            trackPrefix: trackPrefix,
            policy: policy,
            conflicts: conflicts,
            selection: picked.map { $0.i },
            rows: picked.map {
                QueueRow(
                    i: $0.i,
                    title: $0.title,
                    track: $0.track,
                    date: $0.date,
                    art: $0.art,
                    duration: $0.duration,
                    sourceTitle: $0.sourceTitle
                )
            }
        )
    }
}

enum CrateFormat: String, CaseIterable, Identifiable {
    case m4a, mp3, flac, opus, wav

    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
}
