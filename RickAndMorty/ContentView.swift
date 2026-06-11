import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            CharactersView()
                .tabItem {
                    Label("Personajes", systemImage: "person.3.fill")
                }
            FavoritesView()
                .tabItem {
                    Label("Favoritos", systemImage: "star.fill")
                }
            CharactersMapView()
                .tabItem {
                    Label("Mapa", systemImage: "map.fill")
                }
        }
    }
}
