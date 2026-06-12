import Foundation
import Combine

protocol CharacterRepository: Sendable {
    // Remoto
    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character>
    func getCharacter(id: Int) async throws -> Character
    func getEpisodes(ids: [Int]) async throws -> [Episode]

    // Persistencia local (Core Data)
    func favorites() -> [Character]
    func observeFavorites() -> AnyPublisher<[Character], Never>
    func isFavorite(id: Int) -> Bool
    func toggleFavorite(_ character: Character)
    func watchedEpisodeIds() -> Set<Int>
    func setEpisodeWatched(id: Int, watched: Bool)
}
