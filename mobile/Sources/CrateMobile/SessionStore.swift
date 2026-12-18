import Foundation
import SkipKeychain

/// Persists the server address, login method and credentials so the app opens
/// straight into the connected library on every launch.
///
/// Non-secret values (address, auth mode, username) live in UserDefaults; the
/// API key and session cookie live in the platform secure store through
/// SkipKeychain (Keychain on iOS, EncryptedSharedPreferences on Android).
struct SessionStore: Sendable {
    static let shared = SessionStore()

    private let urlKey = "crate.serverURL"
    private let modeKey = "crate.authMode"
    private let usernameKey = "crate.username"
    private let siteNameKey = "crate.siteName"
    private let keychainKey = "crate.credential"

    enum Mode: String, Sendable {
        case apiKey
        case session
    }

    var serverURL: String? {
        get { UserDefaults.standard.string(forKey: urlKey) }
        nonmutating set {
            if let newValue { UserDefaults.standard.set(newValue, forKey: urlKey) }
            else { UserDefaults.standard.removeObject(forKey: urlKey) }
        }
    }

    var mode: Mode? {
        get { UserDefaults.standard.string(forKey: modeKey).flatMap(Mode.init(rawValue:)) }
        nonmutating set {
            if let newValue { UserDefaults.standard.set(newValue.rawValue, forKey: modeKey) }
            else { UserDefaults.standard.removeObject(forKey: modeKey) }
        }
    }

    var username: String? {
        get { UserDefaults.standard.string(forKey: usernameKey) }
        nonmutating set {
            if let newValue { UserDefaults.standard.set(newValue, forKey: usernameKey) }
            else { UserDefaults.standard.removeObject(forKey: usernameKey) }
        }
    }

    var lastSiteName: String? {
        get { UserDefaults.standard.string(forKey: siteNameKey) }
        nonmutating set {
            if let newValue { UserDefaults.standard.set(newValue, forKey: siteNameKey) }
            else { UserDefaults.standard.removeObject(forKey: siteNameKey) }
        }
    }

    private func secret(_ key: String) -> String? {
        do {
            let value = try Keychain.shared.string(forKey: key)
            return (value?.isEmpty ?? true) ? nil : value
        } catch {
            return nil
        }
    }

    private func setSecret(_ value: String?, forKey key: String) {
        do {
            if let value, !value.isEmpty {
                try Keychain.shared.set(value, forKey: key)
            } else {
                try Keychain.shared.removeValue(forKey: key)
            }
        } catch {
            // If secure storage is unavailable the user can still sign in for
            // this run; the app simply asks again next launch.
        }
    }

    /// The stored credential for the persisted mode, if any.
    var credential: Credential {
        guard let mode, let secret = secret(keychainKey) else { return .none }
        switch mode {
        case .apiKey: return .apiKey(secret)
        case .session: return .session(secret)
        }
    }

    func saveAPIKey(_ key: String, serverURL: String) {
        self.serverURL = serverURL
        self.mode = .apiKey
        username = nil
        setSecret(key, forKey: keychainKey)
    }

    func saveSession(cookie: String, serverURL: String, username: String?) {
        self.serverURL = serverURL
        self.mode = .session
        self.username = username
        setSecret(cookie, forKey: keychainKey)
    }

    func updateSessionCookie(_ cookie: String) {
        setSecret(cookie, forKey: keychainKey)
    }

    /// Forgets the credential and server so the next launch starts fresh.
    func clear() {
        serverURL = nil
        mode = nil
        username = nil
        setSecret(nil, forKey: keychainKey)
    }

    /// Forgets only the credential, keeping the server address as a default.
    func clearCredential() {
        mode = nil
        setSecret(nil, forKey: keychainKey)
    }

    var hasSavedLogin: Bool {
        serverURL != nil && credential != .none
    }
}
