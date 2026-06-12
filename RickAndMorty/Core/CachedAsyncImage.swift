import SwiftUI

/// Cache de imagenes en memoria (NSCache) respaldada por la cache en disco de URLSession.
/// AsyncImage nativo no cachea: reinicia la descarga cada vez que se reusa una celda al
/// hacer scroll, por eso las miniaturas parpadean o desaparecen. Este cargador las conserva.
final class ImageLoader: @unchecked Sendable {
    static let shared = ImageLoader()

    private let memory = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        let urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024, diskCapacity: 256 * 1024 * 1024)
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = urlCache
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: configuration)
        memory.countLimit = 400
    }

    /// Lectura sincrona de la cache en memoria; permite mostrar la imagen sin parpadeo.
    func cachedImage(for url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func image(for url: URL) async -> UIImage? {
        if let cached = memory.object(forKey: url as NSURL) { return cached }
        do {
            let (data, _) = try await session.data(from: url)
            guard let image = UIImage(data: data) else { return nil }
            memory.setObject(image, forKey: url as NSURL, cost: data.count)
            return image
        } catch {
            return nil
        }
    }
}

/// Reemplazo directo de `AsyncImage(url:content:placeholder:)` con cache en memoria y disco.
struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    private let url: URL?
    private let content: (Image) -> Content
    private let placeholder: () -> Placeholder

    @State private var uiImage: UIImage?

    init(
        url: URL?,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
    }

    var body: some View {
        ZStack {
            if let uiImage {
                content(Image(uiImage: uiImage))
            } else {
                placeholder()
            }
        }
        .task(id: url) { await load() }
    }

    private func load() async {
        guard let url else {
            uiImage = nil
            return
        }
        if let cached = ImageLoader.shared.cachedImage(for: url) {
            uiImage = cached
            return
        }
        uiImage = nil
        if let loaded = await ImageLoader.shared.image(for: url), !Task.isCancelled {
            uiImage = loaded
        }
    }
}
