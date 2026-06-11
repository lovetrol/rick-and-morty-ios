import Foundation
import Combine

@MainActor
final class CharactersViewModel: ObservableObject {
    @Published var characters: [Character] = []
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?
    @Published var query: String = ""
    @Published var statusFilter: CharacterStatus?
    @Published var speciesFilter: String = ""

    private let getCharacters: GetCharactersUseCase
    private var nextPage = 1
    private var endReached = false

    init(getCharacters: GetCharactersUseCase) {
        self.getCharacters = getCharacters
    }

    var hasActiveFilters: Bool {
        statusFilter != nil || !speciesFilter.isEmpty
    }

    func onAppearLoad() async {
        guard characters.isEmpty, !isLoading else { return }
        await loadFirstPage()
    }

    func loadFirstPage() async {
        nextPage = 1
        endReached = false
        isLoading = true
        errorMessage = nil
        await fetch(reset: true)
    }

    func search() async {
        await loadFirstPage()
    }

    func applyFilters() async {
        await loadFirstPage()
    }

    func clearFilters() async {
        statusFilter = nil
        speciesFilter = ""
        await loadFirstPage()
    }

    func loadNextPageIfNeeded(current: Character) async {
        guard !isLoadingMore, !isLoading, !endReached else { return }
        guard current.id == characters.last?.id else { return }
        isLoadingMore = true
        await fetch(reset: false)
    }

    private func fetch(reset: Bool) async {
        do {
            let result = try await getCharacters(
                page: nextPage,
                name: query.isEmpty ? nil : query,
                status: statusFilter?.rawValue,
                species: speciesFilter.isEmpty ? nil : speciesFilter
            )
            nextPage += 1
            endReached = !result.hasNextPage
            characters = reset ? result.items : characters + result.items
            errorMessage = nil
        } catch {
            if reset { characters = [] }
            errorMessage = (error as? APIError)?.message ?? "Ocurrio un error inesperado"
        }
        isLoading = false
        isLoadingMore = false
    }
}
