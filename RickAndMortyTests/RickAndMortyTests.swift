import XCTest
import Combine
@testable import RickAndMorty

// MARK: - Mock

final class MockCharacterRepository: CharacterRepository, @unchecked Sendable {
    var pages: [Int: Page<Character>] = [:]
    var charactersById: [Int: Character] = [:]
    var episodesToReturn: [Episode] = []
    var favoriteIds: Set<Int> = []
    var watchedIds: Set<Int> = []
    var shouldThrow = false

    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character> {
        if shouldThrow { throw APIError.requestFailed(500) }
        return pages[page] ?? Page(items: [], page: page, hasNextPage: false)
    }

    func getCharacter(id: Int) async throws -> Character {
        if let character = charactersById[id] { return character }
        throw APIError.requestFailed(404)
    }

    func getEpisodes(ids: [Int]) async throws -> [Episode] {
        episodesToReturn
    }

    func favorites() -> [Character] {
        charactersById.values.filter { favoriteIds.contains($0.id) }
    }

    func observeFavorites() -> AnyPublisher<[Character], Never> {
        Just(favorites()).eraseToAnyPublisher()
    }

    func isFavorite(id: Int) -> Bool {
        favoriteIds.contains(id)
    }

    func toggleFavorite(_ character: Character) {
        charactersById[character.id] = character
        if favoriteIds.contains(character.id) {
            favoriteIds.remove(character.id)
        } else {
            favoriteIds.insert(character.id)
        }
    }

    func watchedEpisodeIds() -> Set<Int> {
        watchedIds
    }

    func setEpisodeWatched(id: Int, watched: Bool) {
        if watched { watchedIds.insert(id) } else { watchedIds.remove(id) }
    }
}

func makeCharacter(id: Int, name: String = "Rick Sanchez") -> Character {
    Character(
        id: id,
        name: name,
        status: .alive,
        species: "Human",
        type: "",
        gender: "Male",
        imageURL: "https://example.com/\(id).png",
        originName: "Earth",
        locationName: "Earth",
        episodeIds: [1, 2]
    )
}

// MARK: - CharactersViewModel

final class CharactersViewModelTests: XCTestCase {

    @MainActor
    func testLoadFirstPagePopulatesCharacters() async {
        let mock = MockCharacterRepository()
        mock.pages[1] = Page(items: [makeCharacter(id: 1), makeCharacter(id: 2, name: "Morty")], page: 1, hasNextPage: true)
        let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

        await viewModel.loadFirstPage()

        XCTAssertEqual(viewModel.characters.count, 2)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)
    }

    @MainActor
    func testErrorIsSurfaced() async {
        let mock = MockCharacterRepository()
        mock.shouldThrow = true
        let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

        await viewModel.loadFirstPage()

        XCTAssertTrue(viewModel.characters.isEmpty)
        XCTAssertNotNil(viewModel.errorMessage)
    }

    @MainActor
    func testPaginationAppendsNextPage() async {
        let mock = MockCharacterRepository()
        mock.pages[1] = Page(items: [makeCharacter(id: 1)], page: 1, hasNextPage: true)
        mock.pages[2] = Page(items: [makeCharacter(id: 2)], page: 2, hasNextPage: false)
        let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

        await viewModel.loadFirstPage()
        await viewModel.loadNextPageIfNeeded(current: viewModel.characters.last!)

        XCTAssertEqual(viewModel.characters.count, 2)
    }
}

// MARK: - CharacterDetailViewModel

final class CharacterDetailViewModelTests: XCTestCase {

    @MainActor
    private func makeViewModel(_ mock: MockCharacterRepository, character: Character) -> CharacterDetailViewModel {
        CharacterDetailViewModel(
            character: character,
            getEpisodes: GetEpisodesUseCase(repository: mock),
            isFavorite: IsFavoriteUseCase(repository: mock),
            toggleFavorite: ToggleFavoriteUseCase(repository: mock),
            setEpisodeWatched: SetEpisodeWatchedUseCase(repository: mock)
        )
    }

    @MainActor
    func testToggleFavorite() {
        let mock = MockCharacterRepository()
        let viewModel = makeViewModel(mock, character: makeCharacter(id: 1))

        XCTAssertFalse(viewModel.isFavorite)
        viewModel.toggleFavorite()
        XCTAssertTrue(viewModel.isFavorite)
        XCTAssertTrue(mock.favoriteIds.contains(1))
        viewModel.toggleFavorite()
        XCTAssertFalse(viewModel.isFavorite)
    }

    @MainActor
    func testToggleWatchedUpdatesEpisodeAndStore() async {
        let mock = MockCharacterRepository()
        mock.episodesToReturn = [Episode(id: 1, name: "Pilot", code: "S01E01", airDate: "2013")]
        let viewModel = makeViewModel(mock, character: makeCharacter(id: 1))

        await viewModel.loadEpisodes()
        XCTAssertEqual(viewModel.episodes.count, 1)
        XCTAssertFalse(viewModel.episodes[0].watched)

        viewModel.toggleWatched(viewModel.episodes[0])

        XCTAssertTrue(viewModel.episodes[0].watched)
        XCTAssertTrue(mock.watchedIds.contains(1))
    }
}

// MARK: - Mappers / Modelo

final class MapperTests: XCTestCase {

    func testCharacterDtoMapsToDomain() {
        let dto = CharacterDTO(
            id: 1,
            name: "Rick",
            status: "Alive",
            species: "Human",
            type: "",
            gender: "Male",
            image: "url",
            origin: LocationRefDTO(name: "Earth", url: ""),
            location: LocationRefDTO(name: "Earth", url: ""),
            episode: [
                "https://rickandmortyapi.com/api/episode/1",
                "https://rickandmortyapi.com/api/episode/2"
            ]
        )

        let domain = dto.toDomain()

        XCTAssertEqual(domain.id, 1)
        XCTAssertEqual(domain.status, .alive)
        XCTAssertEqual(domain.episodeIds, [1, 2])
    }

    func testStatusFallsBackToUnknown() {
        XCTAssertEqual(CharacterStatus(rawValue: "weird") ?? .unknown, .unknown)
    }
}
