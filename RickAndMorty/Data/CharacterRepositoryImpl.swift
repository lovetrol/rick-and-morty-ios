import Foundation

final class CharacterRepositoryImpl: CharacterRepository {
    private let api: RickAndMortyAPI

    init(api: RickAndMortyAPI) {
        self.api = api
    }

    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character> {
        let response = try await api.getCharacters(page: page, name: name, status: status, species: species)
        return Page(
            items: response.results.map { $0.toDomain() },
            page: page,
            hasNextPage: response.info.next != nil
        )
    }

    func getCharacter(id: Int) async throws -> Character {
        try await api.getCharacter(id: id).toDomain()
    }

    func getEpisodes(ids: [Int]) async throws -> [Episode] {
        guard !ids.isEmpty else { return [] }
        return try await api.getEpisodes(ids: ids).map { $0.toDomain() }
    }
}
