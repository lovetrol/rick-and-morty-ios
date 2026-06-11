import Foundation

struct Character: Identifiable, Equatable, Hashable, Sendable {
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

enum CharacterStatus: String, Sendable, Hashable, CaseIterable {
    case alive
    case dead
    case unknown

    var label: String {
        switch self {
        case .alive: return "Vivo"
        case .dead: return "Muerto"
        case .unknown: return "Desconocido"
        }
    }
}

struct Episode: Identifiable, Equatable, Hashable, Sendable {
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
