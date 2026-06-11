import Swinject

final class AppAssembly: Assembly {
    func assemble(container: Container) {
        container.register(RickAndMortyAPI.self) { _ in
            RickAndMortyAPIClient()
        }.inObjectScope(.container)

        container.register(CharacterRepository.self) { resolver in
            CharacterRepositoryImpl(api: resolver.resolve(RickAndMortyAPI.self)!)
        }.inObjectScope(.container)

        container.register(GetCharactersUseCase.self) { resolver in
            GetCharactersUseCase(repository: resolver.resolve(CharacterRepository.self)!)
        }

        container.register(GetCharacterDetailUseCase.self) { resolver in
            GetCharacterDetailUseCase(repository: resolver.resolve(CharacterRepository.self)!)
        }

        container.register(GetEpisodesUseCase.self) { resolver in
            GetEpisodesUseCase(repository: resolver.resolve(CharacterRepository.self)!)
        }
    }
}
