import SwiftUI

struct CharactersView: View {
    @StateObject private var viewModel: CharactersViewModel
    @State private var showFilters = false

    init() {
        _viewModel = StateObject(wrappedValue: CharactersViewModel(
            getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
        ))
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Personajes")
                .searchable(text: $viewModel.query, prompt: "Buscar por nombre")
                .onSubmit(of: .search) {
                    Task { await viewModel.search() }
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showFilters = true
                        } label: {
                            Image(systemName: viewModel.hasActiveFilters
                                  ? "line.3.horizontal.decrease.circle.fill"
                                  : "line.3.horizontal.decrease.circle")
                        }
                    }
                }
                .sheet(isPresented: $showFilters) {
                    CharacterFiltersView(
                        status: $viewModel.statusFilter,
                        species: $viewModel.speciesFilter,
                        onApply: { Task { await viewModel.applyFilters() } },
                        onClear: { Task { await viewModel.clearFilters() } }
                    )
                }
                .navigationDestination(for: Character.self) { character in
                    CharacterDetailView(character: character)
                }
                .task { await viewModel.onAppearLoad() }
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
                    NavigationLink(value: character) {
                        CharacterRow(character: character)
                    }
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
            .refreshable { await viewModel.loadFirstPage() }
        }
    }
}

struct CharacterRow: View {
    let character: Character

    var body: some View {
        HStack(spacing: 12) {
            CachedAsyncImage(url: URL(string: character.imageURL)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.2)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(character.name)
                    .font(.headline)
                Text("\(character.species) - \(character.status.label)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CharacterFiltersView: View {
    @Binding var status: CharacterStatus?
    @Binding var species: String
    let onApply: () -> Void
    let onClear: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Estado") {
                    Picker("Estado", selection: $status) {
                        Text("Todos").tag(CharacterStatus?.none)
                        ForEach(CharacterStatus.allCases, id: \.self) { value in
                            Text(value.label).tag(CharacterStatus?.some(value))
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Especie") {
                    TextField("Ej. Human, Alien", text: $species)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Limpiar") {
                        onClear()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aplicar") {
                        onApply()
                        dismiss()
                    }
                }
            }
        }
    }
}
