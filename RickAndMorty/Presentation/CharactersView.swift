import SwiftUI

struct CharactersView: View {
    @StateObject private var viewModel: CharactersViewModel

    init(viewModel: CharactersViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Personajes")
                .searchable(text: $viewModel.query, prompt: "Buscar personaje")
                .onSubmit(of: .search) {
                    Task { await viewModel.search() }
                }
                .task {
                    await viewModel.onAppearLoad()
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.characters.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.errorMessage, viewModel.characters.isEmpty {
            ContentUnavailableView("Error", systemImage: "exclamationmark.triangle", description: Text(error))
        } else if viewModel.characters.isEmpty {
            ContentUnavailableView("Sin resultados", systemImage: "magnifyingglass")
        } else {
            List {
                ForEach(viewModel.characters) { character in
                    CharacterRow(character: character)
                        .task {
                            await viewModel.loadNextPageIfNeeded(current: character)
                        }
                }
                if viewModel.isLoadingMore {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                }
            }
            .listStyle(.plain)
            .refreshable {
                await viewModel.loadFirstPage()
            }
        }
    }
}

private struct CharacterRow: View {
    let character: Character

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: character.imageURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.2)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(character.name)
                    .font(.headline)
                Text("\(character.species) - \(character.status.rawValue)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
