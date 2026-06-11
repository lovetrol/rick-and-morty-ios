import Foundation
import Combine

@MainActor
final class MapViewModel: ObservableObject {
    @Published var characters: [Character] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let getCharacters: GetCharactersUseCase

    init(getCharacters: GetCharactersUseCase) {
        self.getCharacters = getCharacters
    }

    func load() async {
        guard characters.isEmpty else { return }
        isLoading = true
        errorMessage = nil
        do {
            var all: [Character] = []
            let first = try await getCharacters(page: 1)
            all = first.items
            if first.hasNextPage {
                let second = try await getCharacters(page: 2)
                all += second.items
            }
            characters = all
        } catch {
            errorMessage = (error as? APIError)?.message ?? "Error al cargar el mapa"
        }
        isLoading = false
    }
}
