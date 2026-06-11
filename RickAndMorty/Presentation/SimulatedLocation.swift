import CoreLocation

/// Genera una coordenada (falsa) determinista por personaje para mostrarla en el mapa.
enum SimulatedLocation {
    static func coordinate(for characterId: Int) -> CLLocationCoordinate2D {
        let latitude = Double((characterId * 53) % 150) - 75
        let longitude = Double((characterId * 97) % 340) - 170
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
