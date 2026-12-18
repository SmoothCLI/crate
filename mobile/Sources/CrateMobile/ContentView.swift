import SwiftUI

struct ContentView: View {
    @State private var model = AppModel()

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Connecting to Crate…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            case .onboarding:
                OnboardingView()
            case .serverSetup:
                ServerSetupView()
            case .auth:
                AuthView()
            case .main, .demo:
                MainView()
            }
        }
        .environment(model)
        .task {
            if model.phase == .loading {
                await model.bootstrap()
            }
        }
        .alert("Preview mode", isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}
