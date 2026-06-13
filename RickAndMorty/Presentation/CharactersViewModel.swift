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

    @Published private(set) var endReached = false

    private let getCharacters: GetCharactersUseCase
    private var nextPage = 1
    private var cancellables = Set<AnyCancellable>()

    init(getCharacters: GetCharactersUseCase) {
        self.getCharacters = getCharacters
        observeSearch()
    }

    /// Busqueda en vivo: al escribir, espera una micro-pausa (debounce) antes de consultar la
    /// API, para no lanzar una peticion por cada tecla.
    private func observeSearch() {
        $query
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] _ in
                Task { await self?.loadFirstPage() }
            }
            .store(in: &cancellables)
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

    func loadNextPage() async {
        guard !isLoadingMore, !isLoading, !endReached else { return }
        isLoadingMore = true
        await fetch(reset: false)
    }

    func loadNextPageIfNeeded(current: Character) async {
        // Prefetch: dispara la siguiente pagina cuando faltan ~5 filas para el final,
        // para que el usuario no perciba un final abrupto al hacer scroll rapido.
        guard characters.suffix(5).contains(where: { $0.id == current.id }) else { return }
        await loadNextPage()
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
            // Calienta la cache de miniaturas en segundo plano: cuando la fila aparezca, la
            // imagen ya estara lista (no depende de que se complete el .task de cada celda).
            ImageLoader.shared.prefetch(result.items.compactMap { URL(string: $0.imageURL) })
            errorMessage = nil
        } catch {
            if reset { characters = [] }
            errorMessage = (error as? APIError)?.message ?? "Ocurrio un error inesperado"
        }
        isLoading = false
        isLoadingMore = false
    }
}
