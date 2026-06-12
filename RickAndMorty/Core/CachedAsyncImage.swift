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

/// Imagen remota con cache. Mientras no haya imagen muestra un esqueleto con shimmer y
/// reintenta ante fallos transitorios (red lenta/saturada): el esqueleto se mantiene hasta
/// que la imagen aparece, en vez de mostrar un icono de error de forma prematura.
struct CachedAsyncImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ShimmerView()
            }
        }
        .task(id: url) { await load() }
    }

    @MainActor
    private func load() async {
        image = nil
        guard let url else { return }
        if let cached = ImageLoader.shared.cachedImage(for: url) {
            image = cached
            return
        }
        // Reintenta con backoff ante fallos transitorios; mantiene el shimmer entre intentos.
        for attempt in 0..<5 {
            if Task.isCancelled { return }
            if let loaded = await ImageLoader.shared.image(for: url) {
                if !Task.isCancelled { image = loaded }
                return
            }
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: UInt64(attempt + 1) * 500_000_000)
        }
        // Tras varios intentos seguimos sin imagen: se mantiene el shimmer (preferible al icono).
    }
}

/// Esqueleto con un brillo que se desplaza, para indicar "cargando" de forma inequivoca.
struct ShimmerView: View {
    @State private var animating = false

    var body: some View {
        GeometryReader { geo in
            Color.gray.opacity(0.22)
                .overlay(
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.45), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width)
                    .offset(x: animating ? geo.size.width : -geo.size.width)
                )
                .clipped()
        }
        .onAppear {
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                animating = true
            }
        }
        .accessibilityHidden(true)
    }
}
