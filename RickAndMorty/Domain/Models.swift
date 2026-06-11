import Foundation

struct Character: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let status: CharacterStatus
    let species: String
    let type: String
    let gender: String
    let imageURL: String
    let originName: String
    let locationName: String
    let episodeIds: [Int]
}

enum CharacterStatus: String, Sendable {
    case alive
    case dead
    case unknown
}

struct Episode: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let code: String
    let airDate: String
    var watched: Bool = false
}

struct Page<Item: Sendable>: Sendable {
    let items: [Item]
    let page: Int
    let hasNextPage: Bool
}
