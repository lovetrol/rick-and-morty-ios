import SwiftUI
import Combine

/// Cache de imagenes en memoria (NSCache) respaldada por la cache en disco de URLSession.
/// AsyncImage nativo no cachea: reinicia la descarga cada vez que se reusa una celda al
/// hacer scroll, por eso las miniaturas parpadean o desaparecen. Este cargador las conserva.
///
/// Clave del diseño: la descarga vive en una Task INDEPENDIENTE (no atada al .task de la
/// vista que la pidio) y se DEDUPLICA por URL. Asi, aunque la lista se re-renderice en bucle
/// al paginar y cancele/reinicie el .task de una fila, la descarga NO se cancela: conserva su
/// progreso y termina. Esto corrige el bug de "la imagen no carga hasta que me muevo".
final class ImageLoader: @unchecked Sendable {
    static let shared = ImageLoader()

    private let memory = NSCache<NSURL, UIImage>()
    private let session: URLSession
    private let lock = NSLock()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    private init() {
        let urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024, diskCapacity: 256 * 1024 * 1024)
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = urlCache
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: configuration)
        memory.countLimit = 500
    }

    /// Lectura sincrona de la cache en memoria; permite mostrar la imagen sin parpadeo y
    /// re-mostrarla en cada re-render aunque el .task de la vista se haya reiniciado.
    func cachedImage(for url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    /// Devuelve la imagen, reutilizando la descarga en curso si ya hay una para esta URL.
    /// El que awaita puede cancelarse sin abortar la descarga compartida.
    func image(for url: URL) async -> UIImage? {
        if let cached = memory.object(forKey: url as NSURL) { return cached }
        return await downloadTask(for: url).value
    }

    /// Prefetch en segundo plano: calienta la cache para una lista de URLs sin atarlas a
    /// ninguna vista. Cuando la fila aparezca, la imagen ya estara en memoria (sin shimmer).
    func prefetch(_ urls: [URL]) {
        for url in urls where memory.object(forKey: url as NSURL) == nil {
            _ = downloadTask(for: url)
        }
    }

    /// Crea (o reutiliza) la Task de descarga para la URL. La Task es no estructurada, por lo
    /// que sobrevive a la cancelacion de quien la pidio.
    private func downloadTask(for url: URL) -> Task<UIImage?, Never> {
        lock.withLock {
            if let existing = inFlight[url] { return existing }
            let task = Task<UIImage?, Never> { [weak self] in
                await self?.download(url) ?? nil
            }
            inFlight[url] = task
            return task
        }
    }

    private func download(_ url: URL) async -> UIImage? {
        var result: UIImage?
        do {
            let (data, _) = try await session.data(from: url)
            if let image = UIImage(data: data) {
                memory.setObject(image, forKey: url as NSURL, cost: data.count)
                result = image
            }
        } catch {
            result = nil
        }
        lock.withLock { inFlight[url] = nil }
        return result
    }
}

/// Imagen remota con cache. Mientras no haya imagen muestra un esqueleto con shimmer.
///
/// La carga la maneja un @StateObject (RemoteImageModel), NO el .task de la celda. La Task de
/// descarga es independiente del ciclo de vida de la fila: aunque la lista se re-renderice en
/// bucle al paginar (lo que cancela el .task de las celdas visibles), la descarga no se aborta
/// y, al terminar, publica la imagen en el hilo principal forzando el repintado. Por eso ya no
/// hace falta hacer scroll para que aparezca. El modelo persiste entre re-renders de la fila.
struct CachedAsyncImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill

    @StateObject private var model = RemoteImageModel()

    var body: some View {
        Group {
            if let image = model.image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ShimmerView()
            }
        }
        .onChange(of: url, initial: true) { _, newURL in
            model.load(newURL)
        }
    }
}

/// Carga la imagen en una Task propia, desacoplada de la vista. Reutiliza la cache y la
/// descarga deduplicada del ImageLoader; al terminar publica la imagen (en el hilo principal),
/// lo que repinta la celda aunque su .task se hubiera cancelado por el scroll o la paginacion.
@MainActor
final class RemoteImageModel: ObservableObject {
    @Published private(set) var image: UIImage?
    private var currentURL: URL?
    private var task: Task<Void, Never>?

    func load(_ url: URL?) {
        guard url != currentURL else { return }
        currentURL = url
        task?.cancel()
        task = nil

        guard let url else { image = nil; return }

        // Cache caliente (p. ej. ya prefetcheada): se muestra al instante, sin shimmer.
        if let cached = ImageLoader.shared.cachedImage(for: url) {
            image = cached
            return
        }
        image = nil
        task = Task { [weak self] in
            // Reintenta ante fallos transitorios; el shimmer se mantiene mientras tanto.
            for attempt in 0..<5 {
                if let loaded = await ImageLoader.shared.image(for: url) {
                    guard let self, self.currentURL == url else { return }
                    self.image = loaded
                    return
                }
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: UInt64(attempt + 1) * 500_000_000)
            }
        }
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
