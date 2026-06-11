import Foundation

protocol CharacterRepository: Sendable {
    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character>
    func getCharacter(id: Int) async throws -> Character
    func getEpisodes(ids: [Int]) async throws -> [Episode]
}
