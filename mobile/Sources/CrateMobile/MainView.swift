import SwiftUI

struct MainView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            if model.isDemo {
                HStack(spacing: 10) {
                    Image(systemName: "eye")
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Preview mode")
                            .font(.caption.bold())
                        Text("Read-only sample. Sign in to connect to your server.")
                            .font(.caption2)
                    }
                    Spacer()
                    Button("Sign in") {
                        model.leaveDemo()
                    }
                    .font(.caption.bold())
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.18))
            }
            TabView(selection: $tab) {
                NavigationStack {
                    QueueView()
                        .navigationTitle("Queue")
                }
                .tabItem { Label("Queue", systemImage: "arrow.down.circle") }
                .tag(0)

                NavigationStack {
                    LibraryView()
                        .navigationTitle("Library")
                }
                .tabItem { Label("Library", systemImage: "music.note.list") }
                .tag(1)

                NavigationStack {
                    SettingsView()
                        .navigationTitle("Settings")
                }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(2)
            }
        }
    }
}

// MARK: - Formatting helpers

enum Fmt {
    static func bytes(_ value: Int64) -> String {
        if value <= 0 { return "0 B" }
        let units = ["B", "KB", "MB", "GB", "TB"]
        var size = Double(value)
        var index = 0
        while size >= 1024 && index < units.count - 1 {
            size /= 1024
            index += 1
        }
        return index == 0 ? "\(Int(size)) \(units[index])" : String(format: "%.1f %@", size, units[index])
    }

    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}
