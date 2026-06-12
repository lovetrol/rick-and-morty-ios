import Foundation
import Combine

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

struct GetFavoritesUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction() -> [Character] {
        repository.favorites()
    }
}

struct ObserveFavoritesUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction() -> AnyPublisher<[Character], Never> {
        repository.observeFavorites()
    }
}

struct IsFavoriteUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(id: Int) -> Bool {
        repository.isFavorite(id: id)
    }
}

struct ToggleFavoriteUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(_ character: Character) {
        repository.toggleFavorite(character)
    }
}

struct GetWatchedEpisodesUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction() -> Set<Int> {
        repository.watchedEpisodeIds()
    }
}

struct SetEpisodeWatchedUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(id: Int, watched: Bool) {
        repository.setEpisodeWatched(id: id, watched: watched)
    }
}
