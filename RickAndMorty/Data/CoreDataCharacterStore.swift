import CoreData
import Combine

/// Fuente de datos local sobre Core Data: cachea personajes, favoritos y episodios vistos.
final class CoreDataCharacterStore: @unchecked Sendable {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func upsert(_ characters: [Character]) {
        context.performAndWait {
            for character in characters {
                if let existing = entity(for: character.id) {
                    fill(existing, with: character, isFavorite: existing.isFavorite)
                } else {
                    fill(CDCharacter(context: context), with: character, isFavorite: false)
                }
            }
            saveIfNeeded()
        }
    }

    func favorites() -> [Character] {
        var result: [Character] = []
        context.performAndWait {
            let request = CDCharacter.fetchRequest()
            request.predicate = NSPredicate(format: "isFavorite == YES")
            request.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
            let entities = (try? context.fetch(request)) ?? []
            result = entities.map { $0.toDomain() }
        }
        return result
    }

    /// Emite los favoritos y vuelve a emitir en cada guardado de Core Data, para que la
    /// lista se actualice al instante (equivalente al Flow de Room en Android).
    func favoritesPublisher() -> AnyPublisher<[Character], Never> {
        let store = self
        let initial = Deferred { Just(store.favorites()) }
        let updates = NotificationCenter.default
            .publisher(for: .NSManagedObjectContextDidSave, object: context)
            .map { _ in store.favorites() }
        return initial
            .merge(with: updates)
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    func isFavorite(id: Int) -> Bool {
        var favorite = false
        context.performAndWait {
            favorite = entity(for: id)?.isFavorite ?? false
        }
        return favorite
    }

    func toggleFavorite(_ character: Character) {
        context.performAndWait {
            if let existing = entity(for: character.id) {
                existing.isFavorite.toggle()
            } else {
                fill(CDCharacter(context: context), with: character, isFavorite: true)
            }
            saveIfNeeded()
        }
    }

    func watchedEpisodeIds() -> Set<Int> {
        var ids: Set<Int> = []
        context.performAndWait {
            let request = CDWatchedEpisode.fetchRequest()
            let entities = (try? context.fetch(request)) ?? []
            ids = Set(entities.map { Int($0.episodeId) })
        }
        return ids
    }

    func setEpisodeWatched(id: Int, watched: Bool) {
        context.performAndWait {
            let request = CDWatchedEpisode.fetchRequest()
            request.predicate = NSPredicate(format: "episodeId == %d", id)
            let existing = (try? context.fetch(request))?.first
            if watched {
                if existing == nil {
                    CDWatchedEpisode(context: context).episodeId = Int64(id)
                }
            } else if let existing {
                context.delete(existing)
            }
            saveIfNeeded()
        }
    }

    // MARK: - Helpers

    private func entity(for id: Int) -> CDCharacter? {
        let request = CDCharacter.fetchRequest()
        request.predicate = NSPredicate(format: "id == %d", id)
        request.fetchLimit = 1
        return (try? context.fetch(request))?.first
    }

    private func fill(_ entity: CDCharacter, with character: Character, isFavorite: Bool) {
        entity.id = Int64(character.id)
        entity.name = character.name
        entity.status = character.status.rawValue
        entity.species = character.species
        entity.type = character.type
        entity.gender = character.gender
        entity.imageURL = character.imageURL
        entity.originName = character.originName
        entity.locationName = character.locationName
        entity.episodeIds = character.episodeIds.map(String.init).joined(separator: ",")
        entity.isFavorite = isFavorite
    }

    private func saveIfNeeded() {
        guard context.hasChanges else { return }
        try? context.save()
    }
}

extension CDCharacter {
    func toDomain() -> Character {
        let ids = (episodeIds ?? "")
            .split(separator: ",")
            .compactMap { Int($0) }
        return Character(
            id: Int(id),
            name: name ?? "",
            status: CharacterStatus(rawValue: status ?? "") ?? .unknown,
            species: species ?? "",
            type: type ?? "",
            gender: gender ?? "",
            imageURL: imageURL ?? "",
            originName: originName ?? "",
            locationName: locationName ?? "",
            episodeIds: ids
        )
    }
}
