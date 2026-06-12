import Foundation
import Combine

@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var favorites: [Character] = []
    @Published var isUnlocked = false
    @Published var isAuthenticating = false
    @Published var authError: String?

    private let observeFavorites: ObserveFavoritesUseCase
    private let biometric: BiometricAuthenticator
    private var isObserving = false

    init(observeFavorites: ObserveFavoritesUseCase, biometric: BiometricAuthenticator) {
        self.observeFavorites = observeFavorites
        self.biometric = biometric
    }

    func unlock() async {
        isAuthenticating = true
        authError = nil
        let success = await biometric.authenticate(reason: "Accede a tus personajes favoritos")
        isAuthenticating = false
        isUnlocked = success
        if success {
            observe()
        } else {
            authError = "No se pudo autenticar. Intenta de nuevo."
        }
    }

    /// Se suscribe una sola vez al flujo de favoritos; a partir de aqui la lista se
    /// actualiza al instante cuando se marca o desmarca un favorito en cualquier pantalla.
    private func observe() {
        guard !isObserving else { return }
        isObserving = true
        observeFavorites()
            .receive(on: DispatchQueue.main)
            .assign(to: &$favorites)
    }
}
