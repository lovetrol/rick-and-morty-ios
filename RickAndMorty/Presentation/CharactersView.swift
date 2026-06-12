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

    /// Pie de lista: mientras falten paginas muestra SIEMPRE el indicador de carga (no solo
    /// durante la descarga en curso), y al aparecer dispara la siguiente pagina. Cuando ya no
    /// hay mas, lo cambia por "No hay mas personajes". Asi nunca parece el final por error.
    @ViewBuilder
    private var listFooter: some View {
        if !viewModel.endReached {
            HStack(spacing: 12) {
                Spacer()
                InlineSpinner()
                Text("Cargando más personajes…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.vertical, 16)
            .listRowSeparator(.hidden)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Cargando más personajes")
            // Mientras el footer este visible y falten paginas, sigue pidiendo la siguiente
            // (incluso si el usuario se queda quieto). Al salir de pantalla el .task se cancela.
            .task {
                while !Task.isCancelled && !viewModel.endReached {
                    await viewModel.loadNextPage()
                    try? await Task.sleep(nanoseconds: 400_000_000)
                }
            }
        } else {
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
            CachedAsyncImage(url: URL(string: character.imageURL))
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

/// Spinner con animacion propia (no depende de ProgressView): siempre visible y girando.
private struct InlineSpinner: View {
    @State private var spinning = false

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(Color.secondary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .frame(width: 18, height: 18)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .onAppear {
                withAnimation(.linear(duration: 0.85).repeatForever(autoreverses: false)) {
                    spinning = true
                }
            }
            .accessibilityHidden(true)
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
