import Foundation
import Observation
import SkipFuse

enum AppPhase: Equatable {
    case loading
    case onboarding
    case serverSetup
    case auth
    case main
    case demo
}

/// Sample content shown in preview mode (no account / no server access).
enum DemoData {
    static let jobs: [Job] = [
        Job(
            id: "demo-running",
            url: "https://soundcloud.com/example/aurora-lights",
            kind: "playlist",
            title: "Northern Sky EP",
            artist: "Aurora Lane",
            album: "Northern Sky",
            genre: "Electronic",
            format: "m4a",
            total: 4,
            completed: 1,
            state: "running",
            tracks: [
                JobTrack(i: 1, title: "Aurora Lights", duration: 214, state: "done", stage: nil, pct: 100, path: "/media/music/Aurora Lane/Northern Sky/01 - Aurora Lights.m4a", size: 8_420_000, error: nil, duplicatePath: nil),
                JobTrack(i: 2, title: "Midnight Drive", duration: 198, state: "running", stage: "encode", pct: 62, path: nil, size: nil, error: nil, duplicatePath: nil),
                JobTrack(i: 3, title: "Paper Planes", duration: 186, state: "queued", stage: nil, pct: 0, path: nil, size: nil, error: nil, duplicatePath: nil),
                JobTrack(i: 4, title: "First Light", duration: 241, state: "queued", stage: nil, pct: 0, path: nil, size: nil, error: nil, duplicatePath: nil)
            ]
        ),
        Job(
            id: "demo-done",
            url: "https://soundcloud.com/example/glass-tides",
            kind: "track",
            title: "Glass Tides",
            artist: "Milo Fenn",
            album: "Tidal",
            genre: "Ambient",
            format: "flac",
            total: 1,
            completed: 1,
            state: "done",
            tracks: [
                JobTrack(i: 1, title: "Glass Tides", duration: 305, state: "done", stage: nil, pct: 100, path: "/media/music/Milo Fenn/Tidal/01 - Glass Tides.flac", size: 41_200_000, error: nil, duplicatePath: nil)
            ]
        )
    ]

    static let library: LibraryBrowse = LibraryBrowse(
        root: "/media/music",
        scannedAt: 0,
        truncated: false,
        total: 6,
        q: "",
        sort: "track",
        matched: 6,
        artists: [
            LibraryArtist(name: "Aurora Lane", tracks: 4, bytes: 34_600_000, albums: 1),
            LibraryArtist(name: "Milo Fenn", tracks: 2, bytes: 58_900_000, albums: 1)
        ],
        albums: [
            LibraryAlbum(name: "Northern Sky", artist: "Aurora Lane", dir: "/media/music/Aurora Lane/Northern Sky", tracks: 4, bytes: 34_600_000),
            LibraryAlbum(name: "Tidal", artist: "Milo Fenn", dir: "/media/music/Milo Fenn/Tidal", tracks: 2, bytes: 58_900_000)
        ],
        tracks: [
            LibraryTrack(path: "/media/music/Aurora Lane/Northern Sky/01 - Aurora Lights.m4a", name: "01 - Aurora Lights.m4a", artist: "Aurora Lane", album: "Northern Sky", dir: "/media/music/Aurora Lane/Northern Sky", title: "Aurora Lights", track: 1, ext: "m4a", bytes: 8_420_000, mtime: 0),
            LibraryTrack(path: "/media/music/Aurora Lane/Northern Sky/02 - Midnight Drive.m4a", name: "02 - Midnight Drive.m4a", artist: "Aurora Lane", album: "Northern Sky", dir: "/media/music/Aurora Lane/Northern Sky", title: "Midnight Drive", track: 2, ext: "m4a", bytes: 8_110_000, mtime: 0),
            LibraryTrack(path: "/media/music/Aurora Lane/Northern Sky/03 - Paper Planes.m4a", name: "03 - Paper Planes.m4a", artist: "Aurora Lane", album: "Northern Sky", dir: "/media/music/Aurora Lane/Northern Sky", title: "Paper Planes", track: 3, ext: "m4a", bytes: 7_950_000, mtime: 0),
            LibraryTrack(path: "/media/music/Aurora Lane/Northern Sky/04 - First Light.m4a", name: "04 - First Light.m4a", artist: "Aurora Lane", album: "Northern Sky", dir: "/media/music/Aurora Lane/Northern Sky", title: "First Light", track: 4, ext: "m4a", bytes: 10_120_000, mtime: 0),
            LibraryTrack(path: "/media/music/Milo Fenn/Tidal/01 - Glass Tides.flac", name: "01 - Glass Tides.flac", artist: "Milo Fenn", album: "Tidal", dir: "/media/music/Milo Fenn/Tidal", title: "Glass Tides", track: 1, ext: "flac", bytes: 41_200_000, mtime: 0),
            LibraryTrack(path: "/media/music/Milo Fenn/Tidal/02 - Low Water.flac", name: "02 - Low Water.flac", artist: "Milo Fenn", album: "Tidal", dir: "/media/music/Milo Fenn/Tidal", title: "Low Water", track: 2, ext: "flac", bytes: 17_700_000, mtime: 0)
        ]
    )
}

/// The single source of truth for the app: connection state, credentials,
/// the owner's queue/library and preview mode.
@Observable @MainActor final class AppModel {
    var phase: AppPhase = .loading

    // Connection / session
    var serverURL: String = ""
    var siteName: String = "Crate"
    var version: String = ""
    var username: String = ""
    var savedUsername: String = ""
    var credential: Credential = .none
    var setupDefaults: SetupInfo?
    var authError: String?
    var authBusy = false
    var needsTwoFactor = false
    var twoFactorChallenge = ""

    // Owner data
    var jobs: [Job] = []
    var library: LibraryBrowse?
    var libraryLoading = false
    var settings: SettingsResponse?
    var notice: String?
    var alertMessage: String?

    private var api: APIClient?
    private var pollTask: Task<Void, Never>?

    var isDemo: Bool { phase == .demo }
    var isOwner: Bool { phase == .main }

    init() {
        serverURL = SessionStore.shared.serverURL ?? ""
        savedUsername = SessionStore.shared.username ?? ""
        siteName = SessionStore.shared.lastSiteName ?? "Crate"
    }

    // MARK: - Startup and connection

    func bootstrap() async {
        let store = SessionStore.shared
        guard let savedURL = store.serverURL, store.credential != .none else {
            phase = .onboarding
            return
        }
        serverURL = savedURL
        credential = store.credential
        api = APIClient(baseURL: savedURL, credential: credential)
        do {
            let me = try await api!.me()
            if me.authed && me.role == "owner" {
                try await enterMain(me: me)
            } else {
                store.clearCredential()
                credential = .none
                await routeWithoutSession(me: me, message: "Your saved session is no longer valid. Sign in again.")
            }
        } catch {
            // Keep the saved address so the user can retry or edit it.
            phase = .onboarding
            authError = "Could not reach \(displayHost(savedURL)). \(error.localizedDescription)"
        }
    }

    private func displayHost(_ url: String) -> String {
        guard let components = URLComponents(string: url), let host = components.host else { return url }
        return host
    }

    private func routeWithoutSession(me: MeResponse, message: String?) async {
        siteName = me.siteName
        version = me.version ?? ""
        if me.setupNeeded {
            await prepareServerSetup()
        } else {
            phase = .auth
            authError = message
        }
    }

    /// Validate and connect to a server address. Shows owner setup when the
    /// server has no password yet, otherwise the sign-in screen.
    func connect() async {
        authBusy = true
        authError = nil
        defer { authBusy = false }
        var raw = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty {
            authError = "Enter your Crate server address."
            return
        }
        if !raw.contains("://") { raw = "https://" + raw }
        while raw.hasSuffix("/") { raw.removeLast() }
        guard let components = URLComponents(string: raw), components.host != nil else {
            authError = "That does not look like a valid server address."
            return
        }
        let client = APIClient(baseURL: raw)
        do {
            let setup = try await client.setupInfo()
            let me = try await client.me()
            serverURL = raw
            siteName = me.siteName
            version = me.version ?? ""
            credential = .none
            api = client
            SessionStore.shared.serverURL = raw
            SessionStore.shared.lastSiteName = me.siteName
            if setup.needed {
                setupDefaults = setup
                phase = .serverSetup
            } else {
                phase = .auth
            }
        } catch {
            authError = error.localizedDescription
        }
    }

    private func prepareServerSetup() async {
        if let api {
            setupDefaults = try? await api.setupInfo()
        }
        phase = .serverSetup
    }

    func completeServerSetup(siteName newName: String, username newUser: String, contact: String, password: String, guestEnabled: Bool) async {
        guard let api else { return }
        authBusy = true
        authError = nil
        defer { authBusy = false }
        do {
            let payload = SetupRequest(
                siteName: newName,
                username: newUser,
                contact: contact,
                password: password,
                guestEnabled: guestEnabled
            )
            let (_, cookie) = try await api.finishSetup(payload)
            guard let cookie else {
                authError = "The server did not start a session. Try signing in."
                phase = .auth
                return
            }
            credential = .session(cookie)
            username = newUser
            SessionStore.shared.saveSession(cookie: cookie, serverURL: serverURL, username: newUser)
            try await enterMain(me: nil)
        } catch {
            authError = error.localizedDescription
        }
    }

    // MARK: - Authentication

    func signIn() async {
        guard let api else { return }
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { authError = "Enter your username."; return }
        authBusy = true
        authError = nil
        defer { authBusy = false }
        do {
            let (result, cookie) = try await api.login(username: name, password: signInPassword)
            signInPassword = ""
            if result.twoFactor == true, let challenge = result.challenge {
                twoFactorChallenge = challenge
                needsTwoFactor = true
                return
            }
            guard let cookie else {
                authError = "The server did not return a session."
                return
            }
            credential = .session(cookie)
            SessionStore.shared.saveSession(cookie: cookie, serverURL: serverURL, username: name)
            try await enterMain(me: nil)
        } catch {
            authError = error.localizedDescription
        }
    }

    /// Held in memory only while the sign-in form is on screen.
    var signInPassword: String = ""

    func verifyTwoFactor(code: String) async {
        guard let api else { return }
        authBusy = true
        authError = nil
        defer { authBusy = false }
        do {
            let (_, cookie) = try await api.loginTwoFactor(challenge: twoFactorChallenge, code: code)
            guard let cookie else {
                authError = "The server did not return a session."
                return
            }
            needsTwoFactor = false
            twoFactorChallenge = ""
            credential = .session(cookie)
            SessionStore.shared.saveSession(cookie: cookie, serverURL: serverURL, username: username)
            try await enterMain(me: nil)
        } catch {
            authError = error.localizedDescription
            if (error as? APIRequestError)?.status == 401 {
                let message = error.localizedDescription
                if message.lowercased().contains("expired") {
                    needsTwoFactor = false
                    twoFactorChallenge = ""
                }
            }
        }
    }

    func cancelTwoFactor() {
        needsTwoFactor = false
        twoFactorChallenge = ""
        authError = nil
    }

    func signInWithAPIKey(_ rawKey: String) async {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { authError = "Enter the app API key from /admin."; return }
        authBusy = true
        authError = nil
        defer { authBusy = false }
        let client = APIClient(baseURL: serverURL, credential: .apiKey(key))
        do {
            let me = try await client.me()
            guard me.authed && me.role == "owner" else {
                authError = "Invalid API key."
                return
            }
            api = client
            credential = .apiKey(key)
            SessionStore.shared.saveAPIKey(key, serverURL: serverURL)
            try await enterMain(me: me)
        } catch {
            authError = error.localizedDescription
        }
    }

    private func enterMain(me: MeResponse?) async throws {
        let current: MeResponse
        if let me {
            current = me
        } else {
            guard let api else { return }
            current = try await api.me()
            guard current.authed, current.role == "owner" else {
                authError = "Sign-in did not complete. Try again."
                phase = .auth
                return
            }
        }
        siteName = current.siteName
        version = current.version ?? ""
        SessionStore.shared.lastSiteName = current.siteName
        needsTwoFactor = false
        authError = nil
        phase = .main
        await loadSettings()
        await refreshJobs()
        await refreshLibrary()
        startPolling()
    }

    func enterDemo() {
        stopPolling()
        jobs = DemoData.jobs
        library = DemoData.library
        siteName = "Crate Preview"
        phase = .demo
        authError = nil
    }

    func leaveDemo() {
        jobs = []
        library = nil
        phase = .auth
        authError = nil
    }

    func signOut() async {
        stopPolling()
        await api?.logout()
        SessionStore.shared.clearCredential()
        credential = .none
        username = ""
        needsTwoFactor = false
        jobs = []
        library = nil
        settings = nil
        phase = serverURL.isEmpty ? .onboarding : .auth
    }

    /// Forget the server as well, returning to first-run onboarding.
    func forgetServer() {
        stopPolling()
        SessionStore.shared.clear()
        api = nil
        credential = .none
        serverURL = ""
        username = ""
        savedUsername = ""
        siteName = "Crate"
        jobs = []
        library = nil
        settings = nil
        authError = nil
        phase = .onboarding
    }

    // MARK: - Owner data and polling

    private func startPolling() {
        stopPolling()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard let self, self.phase == .main else { return }
                await self.refreshJobs()
            }
        }
    }

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refreshJobs() async {
        guard phase == .main, let api else { return }
        do {
            jobs = try await api.jobs()
        } catch let error as APIRequestError where error.status == 401 {
            await handleExpiredSession()
        } catch {
            // Keep the last snapshot while offline.
        }
    }

    private func handleExpiredSession() async {
        stopPolling()
        SessionStore.shared.clearCredential()
        credential = .none
        jobs = []
        library = nil
        if let api {
            let me = try? await api.me()
            if me?.setupNeeded == true {
                phase = .serverSetup
            } else {
                phase = .auth
                authError = "Your session expired. Sign in again."
            }
        } else {
            phase = .auth
            authError = "Your session expired. Sign in again."
        }
    }

    func loadSettings() async {
        guard phase == .main, let api else { return }
        settings = try? await api.settings()
    }

    func refreshLibrary(query: String = "", artist: String = "", album: String = "", sort: String = "track") async {
        guard phase == .main, let api else { return }
        libraryLoading = true
        defer { libraryLoading = false }
        do {
            library = try await api.browseLibrary(q: query, artist: artist, album: album, sort: sort)
        } catch let error as APIRequestError where error.status == 401 {
            await handleExpiredSession()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func inspect(_ url: String) async throws -> Preview {
        guard let api else { throw APIRequestError(status: 0, message: "Not connected.") }
        return try await api.inspect(url: url)
    }

    func plan(_ draft: Draft) async throws -> Preview {
        guard let api else { throw APIRequestError(status: 0, message: "Not connected.") }
        return try await api.plan(draft)
    }

    func queue(_ draft: Draft, conflicts: Int) async throws {
        guard let api else { throw APIRequestError(status: 0, message: "Not connected.") }
        _ = try await api.queue(draft, conflicts: conflicts)
        notice = jobs.contains(where: { $0.isActive })
            ? "Added to the queue — it starts after the current download."
            : "Queued — the download starts now."
        await refreshJobs()
    }

    func cancel(_ job: Job) async {
        guard phase == .main, let api else { demoBlocked("cancel downloads"); return }
        do {
            _ = try await api.cancel(jobID: job.id)
            await refreshJobs()
        } catch {
            notice = error.localizedDescription
        }
    }

    func retry(_ job: Job) async {
        guard phase == .main, let api else { demoBlocked("retry downloads"); return }
        do {
            _ = try await api.retry(jobID: job.id)
            await refreshJobs()
        } catch {
            notice = error.localizedDescription
        }
    }

    func remove(_ job: Job) async {
        guard phase == .main, let api else { demoBlocked("remove jobs"); return }
        do {
            try await api.remove(jobID: job.id)
            jobs.removeAll { $0.id == job.id }
        } catch {
            notice = error.localizedDescription
        }
    }

    func clearFinished() async {
        guard phase == .main, let api else { demoBlocked("clear finished jobs"); return }
        let finished = jobs.filter { $0.isFinished }
        for job in finished {
            try? await api.remove(jobID: job.id)
        }
        jobs.removeAll { $0.isFinished }
    }

    func coverURL(dir: String) -> URL? {
        guard phase == .main else { return nil }
        return APIClient.coverURL(baseURL: serverURL, dir: dir, credential: credential)
    }

    func fetchImage(url: URL, authenticated: Bool) async throws -> Data {
        guard let api else {
            throw APIRequestError(status: 0, message: "Not connected.")
        }
        return try await api.imageData(url: url, authenticated: authenticated)
    }

    func cachedImage(_ key: String) -> Data? {
        ImageCache.shared.data(for: key)
    }

    func cacheImage(_ data: Data, key: String) {
        ImageCache.shared.store(data, for: key)
    }

    func demoBlocked(_ action: String) {
        if isDemo {
            alertMessage = "Preview mode is read-only. Sign in with your owner account or API key to \(action)."
        }
    }
}
