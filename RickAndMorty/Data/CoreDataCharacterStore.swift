import CoreData
import Combine

/// Fuente de datos local sobre Core Data: cachea personajes, favoritos y episodios vistos.
/// Las escrituras de cache (upsert) corren en un contexto en segundo plano para NO bloquear
/// el hilo principal durante la paginacion (si no, las imagenes no terminan de pintar hasta
/// que el usuario se mueve). Las lecturas y los favoritos usan el viewContext.
final class CoreDataCharacterStore: @unchecked Sendable {
    private let viewContext: NSManagedObjectContext
    private let backgroundContext: NSManagedObjectContext

    init(container: NSPersistentContainer) {
        self.viewContext = container.viewContext
        self.backgroundContext = container.newBackgroundContext()
        self.backgroundContext.automaticallyMergesChangesFromParent = true
        self.backgroundContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    func upsert(_ characters: [Character]) {
        let context = backgroundContext
        context.perform { [self] in
            for character in characters {
                if let existing = entity(for: character.id, in: context) {
                    // No tocar isFavorite en updates: evita pisar un favorito marcado.
                    fill(existing, with: character, isFavorite: nil)
                } else {
                    fill(CDCharacter(context: context), with: character, isFavorite: false)
                }
            }
            if context.hasChanges { try? context.save() }
        }
    }

    func favorites() -> [Character] {
        var result: [Character] = []
        viewContext.performAndWait {
            let request = CDCharacter.fetchRequest()
            request.predicate = NSPredicate(format: "isFavorite == YES")
            request.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
            let entities = (try? viewContext.fetch(request)) ?? []
            result = entities.map { $0.toDomain() }
        }
        return result
    }

    /// Emite los favoritos y vuelve a emitir en cada guardado del viewContext (toggleFavorite),
    /// para que la lista se actualice al instante (equivalente al Flow de Room en Android).
    func favoritesPublisher() -> AnyPublisher<[Character], Never> {
        let store = self
        let initial = Deferred { Just(store.favorites()) }
        let updates = NotificationCenter.default
            .publisher(for: .NSManagedObjectContextDidSave, object: viewContext)
            .map { _ in store.favorites() }
        return initial
            .merge(with: updates)
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    func isFavorite(id: Int) -> Bool {
        var favorite = false
        viewContext.performAndWait {
            favorite = entity(for: id, in: viewContext)?.isFavorite ?? false
        }
        return favorite
    }

    func toggleFavorite(_ character: Character) {
        viewContext.performAndWait {
            if let existing = entity(for: character.id, in: viewContext) {
                existing.isFavorite.toggle()
            } else {
                fill(CDCharacter(context: viewContext), with: character, isFavorite: true)
            }
            saveIfNeeded(viewContext)
        }
    }

    func watchedEpisodeIds() -> Set<Int> {
        var ids: Set<Int> = []
        viewContext.performAndWait {
            let request = CDWatchedEpisode.fetchRequest()
            let entities = (try? viewContext.fetch(request)) ?? []
            ids = Set(entities.map { Int($0.episodeId) })
        }
        return ids
    }

    func setEpisodeWatched(id: Int, watched: Bool) {
        viewContext.performAndWait {
            let request = CDWatchedEpisode.fetchRequest()
            request.predicate = NSPredicate(format: "episodeId == %d", id)
            let existing = (try? viewContext.fetch(request))?.first
            if watched {
                if existing == nil {
                    CDWatchedEpisode(context: viewContext).episodeId = Int64(id)
                }
            } else if let existing {
                viewContext.delete(existing)
            }
            saveIfNeeded(viewContext)
        }
    }

    // MARK: - Helpers

    private func entity(for id: Int, in context: NSManagedObjectContext) -> CDCharacter? {
        let request = CDCharacter.fetchRequest()
        request.predicate = NSPredicate(format: "id == %d", id)
        request.fetchLimit = 1
        return (try? context.fetch(request))?.first
    }

    private func fill(_ entity: CDCharacter, with character: Character, isFavorite: Bool?) {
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
        if let isFavorite {
            entity.isFavorite = isFavorite
        }
    }

    private func saveIfNeeded(_ context: NSManagedObjectContext) {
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
