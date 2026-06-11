import Foundation

struct CharactersResponseDTO: Decodable {
    let info: PageInfoDTO
    let results: [CharacterDTO]
}

struct PageInfoDTO: Decodable {
    let count: Int
    let pages: Int
    let next: String?
    let prev: String?
}

struct CharacterDTO: Decodable {
    let id: Int
    let name: String
    let status: String
    let species: String
    let type: String
    let gender: String
    let image: String
    let origin: LocationRefDTO
    let location: LocationRefDTO
    let episode: [String]
}

struct LocationRefDTO: Decodable {
    let name: String
    let url: String
}

struct EpisodeDTO: Decodable {
    let id: Int
    let name: String
    let episode: String
    let airDate: String

    enum CodingKeys: String, CodingKey {
        case id, name, episode
        case airDate = "air_date"
    }
}
