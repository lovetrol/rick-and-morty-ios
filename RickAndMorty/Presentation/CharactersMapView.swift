import SwiftUI
import MapKit

struct CharactersMapView: View {
    @StateObject private var viewModel: MapViewModel
    @State private var selectedCharacterId: Int?

    init() {
        _viewModel = StateObject(wrappedValue: MapViewModel(
            getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
        ))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(selection: $selectedCharacterId) {
                    ForEach(viewModel.characters) { character in
                        Marker(
                            character.name,
                            systemImage: "person.fill",
                            coordinate: SimulatedLocation.coordinate(for: character.id)
                        )
                        .tag(character.id)
                    }
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding()
                        .background(.thinMaterial, in: Capsule())
                        .padding(.bottom, 24)
                }

                if let character = selectedCharacter {
                    selectionCard(character)
                }
            }
            .navigationTitle("Mapa")
            .navigationDestination(for: Character.self) { character in
                CharacterDetailView(character: character)
            }
            .task { await viewModel.load() }
        }
    }

    private var selectedCharacter: Character? {
        guard let id = selectedCharacterId else { return nil }
        return viewModel.characters.first { $0.id == id }
    }

    private func selectionCard(_ character: Character) -> some View {
        NavigationLink(value: character) {
            HStack(spacing: 12) {
                CachedAsyncImage(url: URL(string: character.imageURL)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.gray.opacity(0.2)
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(character.name).font(.headline)
                    Text("\(character.species) - \(character.status.label)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding()
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding()
        }
        .buttonStyle(.plain)
    }
}

struct CharacterLocationMapView: View {
    let character: Character

    var body: some View {
        Map(initialPosition: .region(MKCoordinateRegion(
            center: SimulatedLocation.coordinate(for: character.id),
            span: MKCoordinateSpan(latitudeDelta: 35, longitudeDelta: 35)
        ))) {
            Marker(
                character.name,
                systemImage: "person.fill",
                coordinate: SimulatedLocation.coordinate(for: character.id)
            )
        }
        .navigationTitle(character.locationName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
