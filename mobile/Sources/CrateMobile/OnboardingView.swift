import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Crate")
                            .font(.largeTitle.bold())
                        Text("Your self-hosted music downloader and library, on the go.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 32)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Connect to your server")
                            .font(.headline)
                        Text("Enter the address of your Crate instance. You will sign in with your owner account, a two-factor code, or the app API key.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        TextField("https://crate.example.com", text: $model.serverURL)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                        if let error = model.authError {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                        Button {
                            Task { await model.connect() }
                        } label: {
                            HStack {
                                Spacer()
                                Text(model.authBusy ? "Connecting…" : "Connect")
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.authBusy || model.serverURL.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(20)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))

                    Button {
                        model.enterDemo()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Preview how it works")
                            Spacer()
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(24)
            }
            .navigationTitle("")
        }
    }
}
