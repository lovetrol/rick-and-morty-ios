import SwiftUI
import ImageIO

/// Decodifica un GIF animado a un UIImage con todos sus fotogramas, respetando la duracion
/// total (suma de delays). SwiftUI no anima GIFs de forma nativa; esto usa ImageIO (sin
/// dependencias externas). `nonisolated` para poder decodificar fuera del hilo principal.
nonisolated enum GIFDecoder {
    static func animatedImage(from data: Data, maxPixelSize: Int = 800) -> (image: UIImage, duration: Double)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        // Decodifica a tamaño reducido (thumbnail): mas rapido y mucha menos memoria, ya que el
        // splash muestra el GIF en pequeño. Acorta el "negro" inicial del arranque.
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        var frames: [UIImage] = []
        frames.reserveCapacity(count)
        var totalDuration = 0.0

        for index in 0..<count {
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, index, thumbOptions as CFDictionary) else { continue }
            frames.append(UIImage(cgImage: cgImage))
            totalDuration += frameDelay(source: source, index: index)
        }

        guard !frames.isEmpty else { return nil }
        if totalDuration <= 0 { totalDuration = Double(frames.count) / 24.0 }

        guard let animated = UIImage.animatedImage(with: frames, duration: totalDuration) else { return nil }
        return (animated, totalDuration)
    }

    /// Decodifica solo el primer fotograma (rapido): sirve para mostrar algo al instante
    /// mientras se decodifica el GIF completo, evitando el "negro" inicial.
    static func firstFrame(from data: Data, maxPixelSize: Int = 800) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func frameDelay(source: CGImageSource, index: Int) -> Double {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gif = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return 0.1
        }
        let delay = (gif[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
            ?? (gif[kCGImagePropertyGIFDelayTime] as? Double)
            ?? 0.1
        // Algunos GIF traen delays de 0; los navegadores los normalizan a ~0.1s.
        return delay < 0.011 ? 0.1 : delay
    }
}

/// Muestra un UIImage animado (los fotogramas del GIF) en bucle dentro de un UIImageView.
struct GIFPlayerView: UIViewRepresentable {
    let image: UIImage
    var contentMode: UIView.ContentMode = .scaleAspectFit

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = contentMode
        view.image = image
        view.clipsToBounds = true
        view.startAnimating()
        // Que no imponga el tamaño nativo del GIF: debe ajustarse al frame que le da SwiftUI.
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.contentMode = contentMode
        if uiView.image !== image { uiView.image = image }
        if !uiView.isAnimating { uiView.startAnimating() }
    }
}
