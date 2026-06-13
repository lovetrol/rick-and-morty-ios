import SwiftUI

struct CharacterDetailView: View {
    @StateObject private var viewModel: CharacterDetailViewModel
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    init(character: Character) {
        _viewModel = StateObject(wrappedValue: CharacterDetailViewModel(
            character: character,
            getEpisodes: DIContainer.shared.resolve(GetEpisodesUseCase.self),
            isFavorite: DIContainer.shared.resolve(IsFavoriteUseCase.self),
            toggleFavorite: DIContainer.shared.resolve(ToggleFavoriteUseCase.self),
            setEpisodeWatched: DIContainer.shared.resolve(SetEpisodeWatchedUseCase.self)
        ))
    }

    private var character: Character { viewModel.character }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if verticalSizeClass == .compact {
                    // En horizontal la imagen va junto a los datos para no ocupar toda la pantalla.
                    HStack(alignment: .top, spacing: 16) {
                        CachedAsyncImage(url: URL(string: character.imageURL))
                            .frame(width: 200, height: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .accessibilityHidden(true)
                        infoColumn
                    }
                } else {
                    CachedAsyncImage(url: URL(string: character.imageURL))
                        .frame(maxWidth: .infinity)
                        .frame(height: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .accessibilityHidden(true)
                    infoColumn
                }

                NavigationLink {
                    CharacterLocationMapView(character: character)
                } label: {
                    Label("Ver en mapa", systemImage: "map")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.accentColor.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                episodesSection
            }
            .padding()
        }
        .navigationTitle(character.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.toggleFavorite()
                } label: {
                    Image(systemName: viewModel.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(viewModel.isFavorite ? Color.mortyAmber : Color.primary)
                }
                .accessibilityLabel(viewModel.isFavorite ? "Quitar de favoritos" : "Agregar a favoritos")
            }
        }
        .task { await viewModel.onAppear() }
    }

    @ViewBuilder
    private var infoColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            infoRow("Estado", character.status.label)
            infoRow("Especie", character.species)
            if !character.type.isEmpty {
                infoRow("Tipo", character.type)
            }
            infoRow("Género", character.gender)
            infoRow("Origen", character.originName)
            infoRow("Ubicación", character.locationName)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)")
    }

    @ViewBuilder
    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Episodios (\(character.episodeIds.count))")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if !viewModel.episodes.isEmpty {
                let watched = viewModel.episodes.filter { $0.watched }.count
                let total = viewModel.episodes.count
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: Double(watched), total: Double(max(total, 1)))
                        .tint(.accentColor)
                    Text("Vistos: \(watched) de \(total)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Episodios vistos: \(watched) de \(total)")
            }

            if viewModel.isLoadingEpisodes {
                ProgressView().frame(maxWidth: .infinity)
                    .accessibilityLabel("Cargando episodios")
            } else if let error = viewModel.episodesError {
                Text(error).foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.episodes) { episode in
                    Button {
                        viewModel.toggleWatched(episode)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(episode.name).foregroundStyle(.primary)
                                Text(episode.code).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: episode.watched ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(episode.watched ? Color.accentColor : Color.secondary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(episode.name), \(episode.code)")
                    .accessibilityValue(episode.watched ? "Visto" : "No visto")
                    .accessibilityHint("Toca para marcar si lo viste")
                    Divider()
                }
            }
        }
    }
}
