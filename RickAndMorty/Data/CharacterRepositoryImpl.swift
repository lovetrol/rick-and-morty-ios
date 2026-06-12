import Foundation
import Combine
import os

final class CharacterRepositoryImpl: CharacterRepository {
    private let api: RickAndMortyAPI
    private let store: CoreDataCharacterStore

    init(api: RickAndMortyAPI, store: CoreDataCharacterStore) {
        self.api = api
        self.store = store
    }

    // MARK: - Remoto

    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character> {
        let response = try await api.getCharacters(page: page, name: name, status: status, species: species)
        let items = response.results.map { $0.toDomain() }
        store.upsert(items)
        AppLog.data.debug("Personajes obtenidos y cacheados: \(items.count) (pagina \(page))")
        return Page(items: items, page: page, hasNextPage: response.info.next != nil)
    }

    func getCharacter(id: Int) async throws -> Character {
        try await api.getCharacter(id: id).toDomain()
    }

    func getEpisodes(ids: [Int]) async throws -> [Episode] {
        guard !ids.isEmpty else { return [] }
        let watched = store.watchedEpisodeIds()
        return try await api.getEpisodes(ids: ids).map { dto in
            var episode = dto.toDomain()
            episode.watched = watched.contains(episode.id)
            return episode
        }
    }

    // MARK: - Persistencia local

    func favorites() -> [Character] {
        store.favorites()
    }

    func observeFavorites() -> AnyPublisher<[Character], Never> {
        store.favoritesPublisher()
    }

    func isFavorite(id: Int) -> Bool {
        store.isFavorite(id: id)
    }

    func toggleFavorite(_ character: Character) {
        store.toggleFavorite(character)
        AppLog.data.info("Favorito alternado para personaje \(character.id)")
    }

    func watchedEpisodeIds() -> Set<Int> {
        store.watchedEpisodeIds()
    }

    func setEpisodeWatched(id: Int, watched: Bool) {
        store.setEpisodeWatched(id: id, watched: watched)
    }
}
