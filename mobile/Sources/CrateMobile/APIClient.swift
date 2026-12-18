import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum Credential: Sendable, Equatable {
    case none
    case apiKey(String)
    case session(String)
}

struct APIRequestError: Error, LocalizedError, Sendable {
    var status: Int
    var message: String
    var needsCookies: Bool = false

    var errorDescription: String? { message }
}

private struct ErrorBody: Decodable {
    var error: String?
    var needsCookies: Bool?
}

/// Talks to a Crate server using either its app API key or a remembered
/// owner session cookie. All requests are plain JSON over `/api`.
actor APIClient {
    private var base: String
    private var credential: Credential

    init(baseURL: String, credential: Credential = .none) {
        var normalized = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while normalized.hasSuffix("/") { normalized.removeLast() }
        self.base = normalized
        self.credential = credential
    }

    func update(baseURL: String, credential: Credential) {
        var normalized = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while normalized.hasSuffix("/") { normalized.removeLast() }
        self.base = normalized
        self.credential = credential
    }

    // MARK: - Public endpoints

    /// `/api/me` is public, but it only reports the signed-in owner when the
    /// stored key or cookie is sent along; without one it stays anonymous.
    func me() async throws -> MeResponse {
        try await request("GET", "/api/me").0
    }

    func setupInfo() async throws -> SetupInfo {
        try await request("GET", "/api/setup", auth: false).0
    }

    func health() async throws -> MeResponse {
        try await me()
    }

    // MARK: - Auth

    /// Returns the parsed login response plus any `audiodl_session` cookie the
    /// server set (which the app stores to stay signed in across launches).
    func login(username: String, password: String) async throws -> (LoginResponse, String?) {
        let body = try JSONEncoder().encode(LoginRequest(username: username, password: password, remember: "forever"))
        let (response, http): (LoginResponse, HTTPURLResponse) = try await request(
            "POST", "/api/login", bodyData: body, auth: false
        )
        return (response, Self.sessionCookie(from: http))
    }

    func loginTwoFactor(challenge: String, code: String) async throws -> (LoginResponse, String?) {
        let body = try JSONEncoder().encode(TwoFactorRequest(challenge: challenge, code: code))
        let (response, http): (LoginResponse, HTTPURLResponse) = try await request(
            "POST", "/api/login/2fa", bodyData: body, auth: false
        )
        return (response, Self.sessionCookie(from: http))
    }

    func finishSetup(_ payload: SetupRequest) async throws -> (OkResponse, String?) {
        let body = try JSONEncoder().encode(payload)
        let (response, http): (OkResponse, HTTPURLResponse) = try await request(
            "POST", "/api/setup", bodyData: body, auth: false
        )
        return (response, Self.sessionCookie(from: http))
    }

    func logout() async {
        _ = try? await requestRaw("POST", "/api/logout", bodyData: nil, auth: true)
    }

    // MARK: - Owner endpoints

    func settings() async throws -> SettingsResponse {
        try await request("GET", "/api/settings").0
    }

    func jobs() async throws -> [Job] {
        let response: JobsResponse = try await request("GET", "/api/jobs").0
        return response.jobs
    }

    func inspect(url: String) async throws -> Preview {
        let body = try JSONEncoder().encode(InspectRequest(url: url))
        return try await request("POST", "/api/inspect", bodyData: body).0
    }

    func plan(_ draft: Draft) async throws -> Preview {
        let body = try JSONEncoder().encode(draft.planRequest())
        return try await request("POST", "/api/plan", bodyData: body).0
    }

    func queue(_ draft: Draft, conflicts: Int) async throws -> Job {
        let body = try JSONEncoder().encode(draft.queueRequest(conflicts: conflicts))
        let response: JobWrapper = try await request("POST", "/api/jobs", bodyData: body).0
        return response.job
    }

    func cancel(jobID: String) async throws -> Job {
        let response: JobWrapper = try await request("POST", "/api/jobs/\(jobID)/cancel").0
        return response.job
    }

    func retry(jobID: String) async throws -> Job {
        let response: JobWrapper = try await request("POST", "/api/jobs/\(jobID)/retry").0
        return response.job
    }

    func remove(jobID: String) async throws {
        let _: OkResponse = try await request("DELETE", "/api/jobs/\(jobID)").0
    }

    func browseLibrary(q: String = "", artist: String = "", album: String = "", sort: String = "track") async throws -> LibraryBrowse {
        var query: [URLQueryItem] = []
        if !q.isEmpty { query.append(URLQueryItem(name: "q", value: q)) }
        if !artist.isEmpty { query.append(URLQueryItem(name: "artist", value: artist)) }
        if !album.isEmpty { query.append(URLQueryItem(name: "album", value: album)) }
        if !sort.isEmpty { query.append(URLQueryItem(name: "sort", value: sort)) }
        return try await request("GET", "/api/library/browse", query: query).0
    }

    /// Fetch a cover or thumbnail as raw image bytes. `authenticated` decides
    /// whether the owner credential is attached: true only for Crate's own
    /// `/api/library/cover` (and uploaded cover paths), false for external CDNs.
    func imageData(url: URL, authenticated: Bool) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if authenticated {
            applyAuth(to: &request)
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIRequestError(status: 0, message: "Could not load the image.")
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIRequestError(status: http.statusCode, message: "Image request failed (\(http.statusCode)).")
        }
        return data
    }

    private func applyAuth(to request: inout URLRequest) {
        switch credential {
        case .apiKey(let key):
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        case .session(let cookie):
            request.setValue("audiodl_session=\(cookie)", forHTTPHeaderField: "Cookie")
        case .none:
            break
        }
    }

    /// URL for a library cover image, carrying the API key when that is the
    /// credential (the session cookie is sent as a header instead).
    nonisolated static func coverURL(baseURL: String, dir: String, credential: Credential) -> URL? {
        var normalized = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while normalized.hasSuffix("/") { normalized.removeLast() }
        var components = URLComponents(string: normalized + "/api/library/cover")
        var items = [URLQueryItem(name: "dir", value: dir)]
        if case .apiKey(let key) = credential {
            items.append(URLQueryItem(name: "apiKey", value: key))
        }
        components?.queryItems = items
        return components?.url
    }

    // MARK: - Request plumbing

    private static func sessionCookie(from response: HTTPURLResponse) -> String? {
        let raw = response.value(forHTTPHeaderField: "Set-Cookie")
        guard let raw, let regex = try? NSRegularExpression(pattern: "audiodl_session=([^;]+)") else {
            return nil
        }
        let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        guard let match = regex.firstMatch(in: raw, range: range), match.numberOfRanges > 1,
              let swiftRange = Range(match.range(at: 1), in: raw) else {
            return nil
        }
        return String(raw[swiftRange]).removingPercentEncoding ?? String(raw[swiftRange])
    }

    private func buildRequest(
        _ method: String,
        _ path: String,
        query: [URLQueryItem],
        bodyData: Data?,
        auth: Bool
    ) throws -> URLRequest {
        guard var components = URLComponents(string: base + path) else {
            throw APIRequestError(status: 0, message: "Invalid server address.")
        }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else {
            throw APIRequestError(status: 0, message: "Invalid server address.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 60
        if let bodyData {
            request.httpBody = bodyData
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if auth {
            applyAuth(to: &request)
        }
        return request
    }

    private func requestRaw(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        bodyData: Data? = nil,
        auth: Bool = true
    ) async throws -> (Data, HTTPURLResponse) {
        let request = try buildRequest(method, path, query: query, bodyData: bodyData, auth: auth)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIRequestError(status: 0, message: "Could not reach the server. Check the address and connection.")
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIRequestError(status: 0, message: "The server sent an unexpected response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let parsed = try? JSONDecoder().decode(ErrorBody.self, from: data)
            let message = parsed?.error ?? "Request failed (\(http.statusCode))."
            throw APIRequestError(status: http.statusCode, message: message, needsCookies: parsed?.needsCookies ?? false)
        }
        return (data, http)
    }

    private func request<T: Decodable>(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        bodyData: Data? = nil,
        auth: Bool = true
    ) async throws -> (T, HTTPURLResponse) {
        let (data, http) = try await requestRaw(method, path, query: query, bodyData: bodyData, auth: auth)
        do {
            let decoded = try JSONDecoder().decode(T.self, from: data)
            return (decoded, http)
        } catch {
            throw APIRequestError(status: http.statusCode, message: "Could not read the server's reply.")
        }
    }
}
