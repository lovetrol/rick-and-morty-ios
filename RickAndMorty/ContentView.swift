import SwiftUI

/// Raiz de la app: muestra el splash del portal al arrancar y luego funde hacia el TabView.
struct ContentView: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            MainTabView()

            if showSplash {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.6)) {
                        showSplash = false
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
    }
}

private struct MainTabView: View {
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
