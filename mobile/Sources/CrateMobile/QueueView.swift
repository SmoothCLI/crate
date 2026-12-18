import SwiftUI

struct QueueView: View {
    @Environment(AppModel.self) private var model
    @State private var link = ""
    @State private var draft: Draft?
    @State private var plan: Preview?
    @State private var inspecting = false
    @State private var queuing = false
    @State private var error: String?
    @State private var showOverwriteConfirm = false
    @State private var pendingConflicts = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ComposerCard(
                    link: $link,
                    inspecting: inspecting,
                    isDemo: model.isDemo,
                    onInspect: inspect,
                    onDemo: { model.demoBlocked("inspect and queue links") }
                )

                if inspecting {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Reading the link with yt-dlp…")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if let draft {
                    ReviewCard(
                        draft: Binding(
                            get: { self.draft ?? draft },
                            set: { self.draft = $0 }
                        ),
                        plan: plan,
                        queuing: queuing,
                        onQueue: queueDownload,
                        onDiscard: {
                            self.draft = nil
                            self.plan = nil
                            self.error = nil
                            self.link = ""
                        }
                    )
                }

                if let error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if let notice = model.notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                queueSection
            }
            .padding(16)
        }
        .alert("Overwrite existing files?", isPresented: $showOverwriteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Overwrite", role: .destructive) {
                Task { await submitQueue(conflicts: pendingConflicts) }
            }
        } message: {
            Text("\(pendingConflicts) file\(pendingConflicts == 1 ? "" : "s") already exist in the library and will be replaced.")
        }
    }

    // MARK: - Queue list

    private var queueSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Queue")
                    .font(.headline)
                if model.jobs.contains(where: { $0.isActive }) {
                    Text("\(model.jobs.filter { $0.isActive }.count) active")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                }
                Spacer()
                if model.jobs.contains(where: { $0.isFinished }) {
                    Button("Clear finished") {
                        Task { await model.clearFinished() }
                    }
                    .font(.caption)
                }
            }

            if model.jobs.isEmpty {
                VStack(spacing: 6) {
                    Text("Nothing queued yet")
                        .font(.subheadline)
                    Text("Paste a track or playlist link above and the finished files show up here.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            } else {
                ForEach(model.jobs) { job in
                    JobCard(job: job)
                }
            }
        }
    }

    // MARK: - Actions

    private func inspect() {
        if model.isDemo {
            model.demoBlocked("inspect and queue links")
            return
        }
        let raw = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.lowercased().hasPrefix("http://") || raw.lowercased().hasPrefix("https://") else {
            error = "That does not look like a link — paste a track or playlist URL."
            return
        }
        inspecting = true
        error = nil
        plan = nil
        Task {
            do {
                let preview = try await model.inspect(raw)
                let newDraft = Draft(preview: preview)
                draft = newDraft
                if let previewPlan = try? await model.plan(newDraft) {
                    plan = previewPlan
                }
            } catch {
                self.error = error.localizedDescription
                draft = nil
            }
            inspecting = false
        }
    }

    private func queueDownload() {
        guard let draft else { return }
        if model.isDemo {
            model.demoBlocked("queue downloads")
            return
        }
        guard !draft.selectedRows.isEmpty else {
            error = "Select at least one track to download."
            return
        }
        queuing = true
        error = nil
        Task {
            do {
                let fresh = try await model.plan(draft)
                plan = fresh
                let conflicts = fresh.conflicts ?? 0
                if conflicts > 0 && draft.policy == "overwrite" {
                    pendingConflicts = conflicts
                    showOverwriteConfirm = true
                    queuing = false
                    return
                }
                await submitQueue(conflicts: conflicts)
            } catch {
                self.error = error.localizedDescription
                queuing = false
            }
        }
    }

    private func submitQueue(conflicts: Int) async {
        guard let draft else { return }
        queuing = true
        error = nil
        do {
            try await model.queue(draft, conflicts: conflicts)
            self.draft = nil
            self.plan = nil
            self.link = ""
        } catch {
            self.error = error.localizedDescription
        }
        queuing = false
    }
}

// MARK: - Composer

struct ComposerCard: View {
    @Binding var link: String
    var inspecting: Bool
    var isDemo: Bool
    var onInspect: () -> Void
    var onDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add a link")
                .font(.subheadline.bold())
            HStack(spacing: 8) {
                TextField("https://soundcloud.com/artist/track", text: $link)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .onSubmit {
                        if isDemo { onDemo() } else { onInspect() }
                    }
                Button(inspecting ? "Reading…" : "Inspect") {
                    if isDemo { onDemo() } else { onInspect() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(inspecting)
            }
            if isDemo {
                Text("Preview mode: the inspector and download queue are disabled until you sign in.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Nothing is downloaded until you review what the link contains.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Review

struct ReviewCard: View {
    @Binding var draft: Draft
    var plan: Preview?
    var queuing: Bool
    var onQueue: () -> Void
    var onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ArtworkView(
                    url: URL(string: draft.thumbnail),
                    title: draft.title,
                    size: 56,
                    cornerRadius: 12
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("Review")
                        .font(.headline)
                    Text(draft.kind == "playlist" ? "\(draft.rows.count) tracks" : "Single track")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.15), in: Capsule())
                }
                Spacer()
            }

            if draft.kind == "playlist" {
                labeled("Playlist title") {
                    TextField("Title", text: $draft.title)
                        .textFieldStyle(.roundedBorder)
                }
            }
            labeled("Artist") {
                TextField("Artist", text: $draft.artist)
                    .textFieldStyle(.roundedBorder)
            }
            labeled("Album") {
                TextField("Album", text: $draft.album)
                    .textFieldStyle(.roundedBorder)
            }
            labeled("Genre") {
                TextField("Genre (optional)", text: $draft.genre)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 14) {
                labeled("Format") {
                    Picker("Format", selection: $draft.format) {
                        ForEach(CrateFormat.allCases) { format in
                            Text(format.label).tag(format.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Quality")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Stepper("\(draft.quality) / 5", value: $draft.quality, in: 1...5)
                        .font(.footnote)
                }
            }

            Toggle("Cover art", isOn: $draft.art)
            Toggle("Filename track numbers", isOn: $draft.trackPrefix)
            Toggle("One-pass loudness (faster)", isOn: $draft.onePass)

            if draft.kind == "playlist" {
                HStack {
                    Text("Tracks")
                        .font(.subheadline.bold())
                    Spacer()
                    Button("All") {
                        for index in draft.rows.indices { draft.rows[index].selected = true }
                    }
                    .font(.caption)
                    Button("None") {
                        for index in draft.rows.indices { draft.rows[index].selected = false }
                    }
                    .font(.caption)
                }
                ForEach($draft.rows) { $row in
                    HStack(spacing: 8) {
                        Toggle("", isOn: $row.selected)
                            .labelsHidden()
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(row.track). \(row.title)")
                                .font(.footnote)
                                .lineLimit(1)
                            Text(Fmt.duration(row.duration))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            } else if let first = draft.rows.first {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(first.title)
                            .font(.footnote.bold())
                        Text(Fmt.duration(first.duration))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }

            if let path = plan?.tracks.first(where: { $0.path != nil })?.path {
                labeled("Saves to") {
                    Text(path)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            let conflicts = plan?.conflicts ?? 0
            if conflicts > 0 {
                Text("\(conflicts) existing file\(conflicts == 1 ? "" : "s") will be affected by the overwrite policy.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Picker("Existing files", selection: $draft.policy) {
                    Text("Skip existing").tag("skip")
                    Text("Overwrite").tag("overwrite")
                }
                .pickerStyle(.segmented)
            }

            HStack(spacing: 10) {
                Button {
                    onQueue()
                } label: {
                    HStack {
                        Spacer()
                        Text(queuing ? "Queueing…" : "Queue download")
                            .fontWeight(.semibold)
                        Spacer()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(queuing || draft.selectedRows.isEmpty)

                Button("Discard", role: .cancel) {
                    onDiscard()
                }
                .buttonStyle(.bordered)
                .disabled(queuing)
            }
        }
        .padding(16)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            content()
        }
    }
}

// MARK: - Job row

struct JobCard: View {
    @Environment(AppModel.self) private var model
    let job: Job

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                ArtworkView(
                    url: job.thumb.flatMap { URL(string: $0) },
                    title: job.title,
                    size: 44,
                    cornerRadius: 10
                )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Image(systemName: iconName)
                            .font(.caption)
                            .foregroundStyle(iconColor)
                        Text(job.title)
                            .font(.subheadline.bold())
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if job.isActive {
                ProgressView(value: job.progress)
                Text(statusLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if job.state == "failed" {
                Text(job.error ?? "The download failed.")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else {
                Text(statusLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            ForEach(job.tracks) { track in
                HStack(spacing: 6) {
                    Text(track.title)
                        .font(.caption)
                        .lineLimit(1)
                    Spacer()
                    if let error = track.error, track.state == "failed" {
                        Text(error)
                            .font(.caption2)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                    } else if let size = track.size, size > 0 {
                        Text(Fmt.bytes(size))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(track.state)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if job.kind == "track", job.total == 1, let path = job.tracks.first?.path {
                Text(path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                if job.isActive && job.state != "cancelling" {
                    Button("Cancel") {
                        Task { await model.cancel(job) }
                    }
                    .font(.caption)
                }
                if !job.isActive && (job.state == "failed" || job.state == "cancelled") {
                    Button("Retry") {
                        Task { await model.retry(job) }
                    }
                    .font(.caption)
                }
                if !job.isActive {
                    Button("Remove", role: .destructive) {
                        Task { await model.remove(job) }
                    }
                    .font(.caption)
                }
                Spacer()
                Text(job.format.uppercased())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    private var iconName: String {
        switch job.state {
        case "running": return "arrow.down.circle.fill"
        case "queued": return "clock"
        case "done": return "checkmark.circle.fill"
        case "failed": return "exclamationmark.triangle.fill"
        case "cancelled": return "xmark.circle"
        default: return "ellipsis.circle"
        }
    }

    private var iconColor: Color {
        switch job.state {
        case "done": return .green
        case "failed": return .red
        case "running": return .accentColor
        default: return .secondary
        }
    }

    private var subtitle: String {
        let parts = [job.artist, job.album].filter { !$0.isEmpty }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        return job.kind == "playlist" ? "\(job.total) tracks" : job.format.uppercased()
    }

    private var statusLine: String {
        switch job.state {
        case "queued":
            return "Queued — starts after the current download"
        case "running":
            return "Downloading \(min(job.completed + 1, job.total)) of \(job.total) · \(Int(job.progress * 100))%"
        case "cancelling":
            return "Stopping — the partial file is kept"
        case "done":
            var bits = ["\(job.completed) of \(job.total) saved"]
            if let skipped = job.skipped, skipped > 0 { bits.append("\(skipped) skipped") }
            if let failed = job.failed, failed > 0 { bits.append("\(failed) failed") }
            return bits.joined(separator: " · ")
        case "failed":
            return job.error ?? "Failed"
        case "cancelled":
            return job.error ?? "Cancelled — retry to continue"
        default:
            return job.state
        }
    }
}
