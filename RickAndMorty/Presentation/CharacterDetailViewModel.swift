import Foundation
import Combine

@MainActor
final class CharacterDetailViewModel: ObservableObject {
    let character: Character

    @Published var episodes: [Episode] = []
    @Published var isLoadingEpisodes = false
    @Published var episodesError: String?
    @Published var isFavorite = false

    private let getEpisodes: GetEpisodesUseCase
    private let isFavoriteUseCase: IsFavoriteUseCase
    private let toggleFavoriteUseCase: ToggleFavoriteUseCase
    private let setEpisodeWatchedUseCase: SetEpisodeWatchedUseCase

    init(
        character: Character,
        getEpisodes: GetEpisodesUseCase,
        isFavorite: IsFavoriteUseCase,
        toggleFavorite: ToggleFavoriteUseCase,
        setEpisodeWatched: SetEpisodeWatchedUseCase
    ) {
        self.character = character
        self.getEpisodes = getEpisodes
        self.isFavoriteUseCase = isFavorite
        self.toggleFavoriteUseCase = toggleFavorite
        self.setEpisodeWatchedUseCase = setEpisodeWatched
    }

    func onAppear() async {
        isFavorite = isFavoriteUseCase(id: character.id)
        if episodes.isEmpty {
            await loadEpisodes()
        }
    }

    func loadEpisodes() async {
        guard !character.episodeIds.isEmpty else {
            episodes = []
            return
        }
        isLoadingEpisodes = true
        episodesError = nil
        do {
            episodes = try await getEpisodes(ids: character.episodeIds)
        } catch {
            episodesError = (error as? APIError)?.message ?? "Error al cargar episodios"
        }
        isLoadingEpisodes = false
    }

    func toggleFavorite() {
        toggleFavoriteUseCase(character)
        isFavorite = isFavoriteUseCase(id: character.id)
    }

    func toggleWatched(_ episode: Episode) {
        let newValue = !episode.watched
        setEpisodeWatchedUseCase(id: episode.id, watched: newValue)
        if let index = episodes.firstIndex(where: { $0.id == episode.id }) {
            episodes[index].watched = newValue
        }
    }
}
