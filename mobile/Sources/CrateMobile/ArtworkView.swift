import SwiftUI
#if os(Android)
import SkipFuseUI
#else
import UIKit
#endif

/// Tiny in-memory cache so scrolling the library or queue does not refetch the
/// same cover over and over during one session.
@MainActor final class ImageCache {
    static let shared = ImageCache()
    private var storage: [String: Data] = [:]
    private var order: [String] = []
    private let limit = 120

    func data(for key: String) -> Data? {
        storage[key]
    }

    func store(_ data: Data, for key: String) {
        if storage[key] == nil { order.append(key) }
        storage[key] = data
        while order.count > limit {
            let old = order.removeFirst()
            storage.removeValue(forKey: old)
        }
    }
}

/// Remote cover art that falls back to a titled letter tile while loading, when
/// missing, or when the image cannot be decoded. Library covers are fetched
/// with the owner's credentials; external source thumbnails are fetched without
/// them so the key or cookie never leaves the Crate server.
struct ArtworkView: View {
    @Environment(AppModel.self) private var model
    let url: URL?
    let title: String
    var authenticated = false
    var size: CGFloat = 40
    var cornerRadius: CGFloat = 8

    @State private var data: Data?
    @State private var failed = false

    var body: some View {
        ZStack {
            if let data, let decoded = UIImage(data: data) {
                Image(uiImage: decoded)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Color.accentColor.opacity(0.18)
                Text(String(title.prefix(1)).uppercased())
                    .font(.system(size: max(11, size * 0.38), weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task(id: url?.absoluteString ?? "") {
            await load()
        }
    }

    private func load() async {
        data = nil
        failed = false
        guard let url else { return }
        let key = url.absoluteString
        if let cached = ImageCache.shared.data(for: key) {
            data = cached
            return
        }
        if let cached = model.cachedImage(key) {
            data = cached
            return
        }
        do {
            let bytes = try await model.fetchImage(url: url, authenticated: authenticated)
            guard !Task.isCancelled else { return }
            model.cacheImage(bytes, key: key)
            data = bytes
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
