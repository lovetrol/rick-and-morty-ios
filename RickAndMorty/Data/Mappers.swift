import Foundation

extension CharacterDTO {
    func toDomain() -> Character {
        Character(
            id: id,
            name: name,
            status: CharacterStatus(rawValue: status.lowercased()) ?? .unknown,
            species: species,
            type: type,
            gender: gender,
            imageURL: image,
            originName: origin.name,
            locationName: location.name,
            episodeIds: episode.compactMap { urlString in
                Int(urlString.split(separator: "/").last.map(String.init) ?? "")
            }
        )
    }
}

extension EpisodeDTO {
    func toDomain(watched: Bool = false) -> Episode {
        Episode(id: id, name: name, code: episode, airDate: airDate, watched: watched)
    }
}
