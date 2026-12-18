import SwiftUI

/// First-run owner setup for a fresh server (`POST /api/setup`), so the app
/// can finish configuring an instance without opening a browser.
struct ServerSetupView: View {
    @Environment(AppModel.self) private var model
    @State private var siteName = ""
    @State private var username = ""
    @State private var contact = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var guestAccess = true
    @State private var loaded = false
    @State private var localError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("First-time server setup")
                    .font(.title2.bold())
                Text("This Crate server has no owner account yet. Choose the instance name and owner credentials.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Instance name").font(.caption).foregroundStyle(.secondary)
                    TextField("Crate", text: $siteName)
                        .textFieldStyle(.roundedBorder)
                    Text("Contact (optional)").font(.caption).foregroundStyle(.secondary)
                    TextField("you@example.com", text: $contact)
                        .textFieldStyle(.roundedBorder)
                    Text("Owner username").font(.caption).foregroundStyle(.secondary)
                    TextField("admin", text: $username)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Text("Owner password (at least 10 characters)").font(.caption).foregroundStyle(.secondary)
                    SecureField("Password", text: $password)
                        .textFieldStyle(.roundedBorder)
                    SecureField("Confirm password", text: $confirm)
                        .textFieldStyle(.roundedBorder)
                    Toggle("Allow guest downloads", isOn: $guestAccess)
                }
                .padding(20)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))

                if let message = localError ?? model.authError {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    submit()
                } label: {
                    HStack {
                        Spacer()
                        Text(model.authBusy ? "Creating account…" : "Create owner account")
                            .fontWeight(.semibold)
                        Spacer()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.authBusy)

                Button("Change server") {
                    model.forgetServer()
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let defaults = model.setupDefaults {
                siteName = defaults.siteName
                username = defaults.username
                guestAccess = defaults.guestEnabled
            }
        }
    }

    private func submit() {
        localError = nil
        let name = siteName.trimmingCharacters(in: .whitespacesAndNewlines)
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        if user.count < 2 {
            localError = "Use 2–32 letters, digits, dots, dashes or underscores for the username."
            return
        }
        if password.count < 10 {
            localError = "Use at least 10 characters for the password."
            return
        }
        if password != confirm {
            localError = "The two passwords do not match."
            return
        }
        Task {
            await model.completeServerSetup(
                siteName: name.isEmpty ? "Crate" : name,
                username: user,
                contact: contact.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                guestEnabled: guestAccess
            )
        }
    }
}
