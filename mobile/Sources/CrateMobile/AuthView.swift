import SwiftUI

struct AuthView: View {
    @Environment(AppModel.self) private var model
    @State private var useAPIKey = false
    @State private var apiKey = ""
    @State private var code = ""

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.siteName)
                        .font(.title.bold())
                    Text("Sign in to write to the music library and manage downloads.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                Picker("Sign-in method", selection: $useAPIKey) {
                    Text("Account").tag(false)
                    Text("API key").tag(true)
                }
                .pickerStyle(.segmented)
                .disabled(model.needsTwoFactor)

                if model.needsTwoFactor {
                    twoFactorCard
                } else if useAPIKey {
                    apiKeyCard
                } else {
                    accountCard
                }

                if let error = model.authError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    model.enterDemo()
                } label: {
                    HStack {
                        Spacer()
                        Text("Preview without signing in")
                        Spacer()
                    }
                }
                .buttonStyle(.bordered)
                .disabled(model.authBusy)

                Text("Preview mode shows a read-only sample of the queue and library. Sign in to connect to your server.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Change server") {
                    model.forgetServer()
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private var accountCard: some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: 12) {
            TextField("Username", text: $model.username)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            SecureField("Password", text: $model.signInPassword)
                .textFieldStyle(.roundedBorder)
            Button {
                Task { await model.signIn() }
            } label: {
                HStack {
                    Spacer()
                    Text(model.authBusy ? "Signing in…" : "Sign in")
                        .fontWeight(.semibold)
                    Spacer()
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.authBusy || model.signInPassword.isEmpty || model.username.trimmingCharacters(in: .whitespaces).isEmpty)
            Text("You will stay signed in on this device until you sign out.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var apiKeyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("App API key", text: $apiKey)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            Button {
                Task { await model.signInWithAPIKey(apiKey) }
            } label: {
                HStack {
                    Spacer()
                    Text(model.authBusy ? "Checking…" : "Connect with API key")
                        .fontWeight(.semibold)
                    Spacer()
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.authBusy || apiKey.trimmingCharacters(in: .whitespaces).isEmpty)
            Text("Find the key under /admin → System → App API. It grants owner access, like your password.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private var twoFactorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Two-factor authentication")
                .font(.headline)
            Text("Enter the 6-digit code from your authenticator app.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            TextField("000000", text: $code)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)
                .onChange(of: code) { _, newValue in
                    let digits = newValue.filter { $0.isNumber }
                    code = String(digits.prefix(6))
                }
            Button {
                Task { await model.verifyTwoFactor(code: code) }
            } label: {
                HStack {
                    Spacer()
                    Text(model.authBusy ? "Checking…" : "Verify")
                        .fontWeight(.semibold)
                    Spacer()
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.authBusy || code.count != 6)
            Button("Use a different account") {
                code = ""
                model.cancelTwoFactor()
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}
