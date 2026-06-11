import Foundation

struct GetCharactersUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(
        page: Int,
        name: String? = nil,
        status: String? = nil,
        species: String? = nil
    ) async throws -> Page<Character> {
        try await repository.getCharacters(page: page, name: name, status: status, species: species)
    }
}

struct GetCharacterDetailUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(id: Int) async throws -> Character {
        try await repository.getCharacter(id: id)
    }
}

struct GetEpisodesUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(ids: [Int]) async throws -> [Episode] {
        try await repository.getEpisodes(ids: ids)
    }
}
