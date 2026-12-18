import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            if model.isDemo {
                Section("Preview mode") {
                    Text("You are looking at sample content. Sign in with an owner account, a two-factor code, or the app API key to connect to your Crate server.")
                        .font(.footnote)
                    Button("Sign in") {
                        model.leaveDemo()
                    }
                }
            }

            Section("Server") {
                row("Instance", model.siteName)
                row("Address", model.serverURL.isEmpty ? "Not connected" : model.serverURL)
                if !model.version.isEmpty {
                    row("Version", model.version)
                }
                if let settings = model.settings, let music = settings.musicDir, !music.isEmpty {
                    row("Library folder", music)
                }
            }

            if model.isOwner {
                Section("Session") {
                    row("Signed in as", "Owner")
                    row("Method", credentialMethod)
                    if let settings = model.settings {
                        if let username = settings.username, !username.isEmpty {
                            row("Username", username)
                        }
                        if let twoFactor = settings.twoFactor {
                            row("Two-factor", twoFactor ? "Enabled" : "Off")
                        }
                        if let guests = settings.guestEnabled {
                            row("Guest access", guests ? "Allowed" : "Blocked")
                        }
                    }
                    Button("Sign out") {
                        Task { await model.signOut() }
                    }
                    .foregroundStyle(.red)
                }

                if let settings = model.settings {
                    Section("Download defaults") {
                        if let format = settings.format {
                            row("Format", format.uppercased())
                        }
                        if let quality = settings.quality {
                            row("Quality", "\(quality) / 5")
                        }
                        if let lufs = settings.lufs {
                            row("Target loudness", "\(lufs) LUFS")
                        }
                        if let maxJobs = settings.maxJobs {
                            row("Downloads at once", "\(maxJobs)")
                        }
                        if let perHost = settings.perHost {
                            row("Per source host", "\(perHost)")
                        }
                    }
                }
            }

            Section("Connection") {
                Button("Forget server and credentials") {
                    model.forgetServer()
                }
                .foregroundStyle(.red)
            }

            Section("About") {
                Text("Crate for iOS and Android. Built with Skip from a shared SwiftUI codebase.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let repo = model.settings?.siteName {
                    row("Server", repo)
                }
                row("Source", "github.com/SmoothCLI/crate")
            }
        }
    }

    private var credentialMethod: String {
        switch model.credential {
        case .apiKey: return "App API key"
        case .session: return "Username, password and two-factor"
        case .none: return "Not signed in"
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .font(.footnote)
    }
}
