import SwiftUI

/// Splash de entrada: reproduce el GIF (RickAndMortySplash) centrado sobre fondo negro, a un
/// tamaño acotado (fraccion del ancho de pantalla) para que se vea completo y no se desborde.
/// Muestra el primer fotograma de inmediato (mientras decodifica el resto) para evitar el
/// "negro" inicial, y arranca la animacion al terminar. Al cumplir su duracion, avisa para
/// fundir hacia la app.
struct SplashView: View {
    var onFinish: () -> Void = {}

    /// Proporcion del ancho de pantalla que ocupa el GIF (centrado). Subir/bajar para escalarlo.
    private let widthFraction = 0.85

    @State private var firstFrame: UIImage?
    @State private var animated: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                // Mientras llega el GIF animado, se muestra el primer fotograma (estatico).
                if let display = animated ?? firstFrame {
                    let aspect = max(display.size.width / max(display.size.height, 1), 0.1)
                    // Cabe en cualquier orientacion: se limita por ancho Y por alto (la
                    // restriccion menor), manteniendo la proporcion del GIF.
                    let maxW = geo.size.width * widthFraction
                    let maxH = geo.size.height * widthFraction
                    let w = min(maxW, maxH * aspect)
                    let h = w / aspect

                    GIFPlayerView(image: display, contentMode: .scaleAspectFit)
                        .frame(width: w, height: h)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .task {
            let data = NSDataAsset(name: "RickAndMortySplash")?.data

            // 1. Primer fotograma cuanto antes (decodificarlo es casi instantaneo).
            if let data {
                firstFrame = await Task.detached(priority: .userInitiated) {
                    GIFDecoder.firstFrame(from: data)
                }.value
            }

            // 2. GIF completo; al llegar, reemplaza al fotograma estatico y empieza a animar.
            let decoded = await Task.detached(priority: .userInitiated) {
                data.flatMap { GIFDecoder.animatedImage(from: $0) }
            }.value
            animated = decoded?.image

            let duration = decoded?.duration ?? 2.5
            let wait = min(max(duration, 2.0), 5.0)
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            onFinish()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rick and Morty")
        .accessibilityAddTraits(.isImage)
    }
}
