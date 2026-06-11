import SwiftUI

struct FavoritesView: View {
    @StateObject private var viewModel: FavoritesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: FavoritesViewModel(
            getFavorites: DIContainer.shared.resolve(GetFavoritesUseCase.self),
            biometric: BiometricAuthenticator()
        ))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isUnlocked {
                    favoritesList
                } else {
                    lockedView
                }
            }
            .navigationTitle("Favoritos")
            .navigationDestination(for: Character.self) { character in
                CharacterDetailView(character: character)
            }
        }
    }

    @ViewBuilder
    private var favoritesList: some View {
        if viewModel.favorites.isEmpty {
            ContentUnavailableView(
                "Sin favoritos",
                systemImage: "star",
                description: Text("Marca personajes como favoritos desde su detalle.")
            )
        } else {
            List {
                ForEach(viewModel.favorites) { character in
                    NavigationLink(value: character) {
                        CharacterRow(character: character)
                    }
                }
            }
            .listStyle(.plain)
            .refreshable { viewModel.load() }
            .onAppear { viewModel.load() }
        }
    }

    private var lockedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Tus favoritos están protegidos")
                .font(.headline)
            Text("Usa Face ID o Touch ID para acceder.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let error = viewModel.authError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            Button {
                Task { await viewModel.unlock() }
            } label: {
                Label("Desbloquear", systemImage: "faceid")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isAuthenticating)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
