import SwiftUI

@main
struct RickAndMortyApp: App {
    var body: some Scene {
        WindowGroup {
            CharactersView(
                viewModel: CharactersViewModel(
                    getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
                )
            )
        }
    }
}
