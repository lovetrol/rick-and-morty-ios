import Swinject
import CoreData

final class AppAssembly: Assembly {
    func assemble(container: Container) {
        // Persistencia
        container.register(PersistenceController.self) { _ in
            PersistenceController.shared
        }.inObjectScope(.container)

        container.register(CoreDataCharacterStore.self) { resolver in
            CoreDataCharacterStore(context: resolver.resolve(PersistenceController.self)!.container.viewContext)
        }.inObjectScope(.container)

        // Red
        container.register(RickAndMortyAPI.self) { _ in
            RickAndMortyAPIClient()
        }.inObjectScope(.container)

        // Repositorio
        container.register(CharacterRepository.self) { resolver in
            CharacterRepositoryImpl(
                api: resolver.resolve(RickAndMortyAPI.self)!,
                store: resolver.resolve(CoreDataCharacterStore.self)!
            )
        }.inObjectScope(.container)

        // Casos de uso
        container.register(GetCharactersUseCase.self) { r in
            GetCharactersUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(GetCharacterDetailUseCase.self) { r in
            GetCharacterDetailUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(GetEpisodesUseCase.self) { r in
            GetEpisodesUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(GetFavoritesUseCase.self) { r in
            GetFavoritesUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(ObserveFavoritesUseCase.self) { r in
            ObserveFavoritesUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(IsFavoriteUseCase.self) { r in
            IsFavoriteUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(ToggleFavoriteUseCase.self) { r in
            ToggleFavoriteUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(GetWatchedEpisodesUseCase.self) { r in
            GetWatchedEpisodesUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        container.register(SetEpisodeWatchedUseCase.self) { r in
            SetEpisodeWatchedUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
    }
}
