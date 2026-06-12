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
                        .accessibilityLabel("Filtros")
                        .accessibilityValue(viewModel.hasActiveFilters ? "Filtros activos" : "Sin filtros")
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
            skeletonList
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
                listFooter
            }
            .listStyle(.plain)
            .refreshable { await viewModel.loadFirstPage() }
        }
    }

    /// Pie de lista: indica con claridad si sigue cargando mas o si ya no hay mas,
    /// para que el usuario no confunda "cargando" con "fin de la lista".
    @ViewBuilder
    private var listFooter: some View {
        if viewModel.isLoadingMore {
            HStack(spacing: 10) {
                Spacer()
                ProgressView()
                Text("Cargando más personajes…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.vertical, 12)
            .listRowSeparator(.hidden)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Cargando más personajes")
        } else if viewModel.endReached {
            HStack {
                Spacer()
                Text("No hay más personajes")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.vertical, 12)
            .listRowSeparator(.hidden)
            .accessibilityLabel("Fin de la lista. No hay más personajes")
        }
    }

    /// Esqueleto de carga inicial: filas atenuadas (redacted) para anticipar la estructura.
    private var skeletonList: some View {
        List(0..<8, id: \.self) { _ in
            CharacterRow(character: .placeholder)
                .redacted(reason: .placeholder)
        }
        .listStyle(.plain)
        .disabled(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cargando personajes")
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
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(character.name)
                    .font(.headline)
                Text("\(character.species) - \(character.status.label)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(character.name). \(character.species), \(character.status.label)")
        .accessibilityHint("Toca para ver el detalle")
    }
}

private extension Character {
    /// Personaje ficticio para el esqueleto de carga (se muestra atenuado).
    static var placeholder: Character {
        Character(
            id: -1,
            name: "Nombre del personaje",
            status: .alive,
            species: "Especie",
            type: "",
            gender: "",
            imageURL: "",
            originName: "",
            locationName: "",
            episodeIds: []
        )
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
