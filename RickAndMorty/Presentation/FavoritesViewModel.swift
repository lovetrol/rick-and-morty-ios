import Foundation
import Combine

@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var favorites: [Character] = []
    @Published var isUnlocked = false
    @Published var isAuthenticating = false
    @Published var authError: String?

    private let getFavorites: GetFavoritesUseCase
    private let biometric: BiometricAuthenticator

    init(getFavorites: GetFavoritesUseCase, biometric: BiometricAuthenticator) {
        self.getFavorites = getFavorites
        self.biometric = biometric
    }

    func unlock() async {
        isAuthenticating = true
        authError = nil
        let success = await biometric.authenticate(reason: "Accede a tus personajes favoritos")
        isAuthenticating = false
        isUnlocked = success
        if success {
            load()
        } else {
            authError = "No se pudo autenticar. Intenta de nuevo."
        }
    }

    func load() {
        favorites = getFavorites()
    }
}
