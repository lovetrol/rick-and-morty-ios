import Foundation
import os

enum APIError: LocalizedError {
    case invalidURL
    case requestFailed(Int)
    case noConnection
    case decoding

    var message: String {
        switch self {
        case .invalidURL: return "URL invalida"
        case .requestFailed(let code): return "La solicitud fallo (codigo \(code))"
        case .noConnection: return "Sin conexion a internet"
        case .decoding: return "No se pudo procesar la respuesta"
        }
    }

    var errorDescription: String? { message }
}

protocol RickAndMortyAPI: Sendable {
    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> CharactersResponseDTO
    func getCharacter(id: Int) async throws -> CharacterDTO
    func getEpisodes(ids: [Int]) async throws -> [EpisodeDTO]
}

final class RickAndMortyAPIClient: RickAndMortyAPI {
    private let baseURL = "https://rickandmortyapi.com/api"
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> CharactersResponseDTO {
        var components = URLComponents(string: "\(baseURL)/character")
        var queryItems = [URLQueryItem(name: "page", value: String(page))]
        if let name, !name.isEmpty { queryItems.append(URLQueryItem(name: "name", value: name)) }
        if let status, !status.isEmpty { queryItems.append(URLQueryItem(name: "status", value: status)) }
        if let species, !species.isEmpty { queryItems.append(URLQueryItem(name: "species", value: species)) }
        components?.queryItems = queryItems

        do {
            return try await get(components?.url)
        } catch APIError.requestFailed(404) {
            // La API responde 404 cuando ningún personaje coincide: lo tratamos como lista vacía.
            AppLog.network.info("Sin resultados para los filtros aplicados (404)")
            return CharactersResponseDTO(
                info: PageInfoDTO(count: 0, pages: 0, next: nil, prev: nil),
                results: []
            )
        }
    }

    func getCharacter(id: Int) async throws -> CharacterDTO {
        try await get(URL(string: "\(baseURL)/character/\(id)"))
    }

    func getEpisodes(ids: [Int]) async throws -> [EpisodeDTO] {
        guard !ids.isEmpty else { return [] }
        // El endpoint devuelve un objeto cuando es un solo id y un arreglo cuando son varios.
        if ids.count == 1 {
            let single: EpisodeDTO = try await get(URL(string: "\(baseURL)/episode/\(ids[0])"))
            return [single]
        }
        let joined = ids.map(String.init).joined(separator: ",")
        return try await get(URL(string: "\(baseURL)/episode/\(joined)"))
    }

    private func get<T: Decodable>(_ url: URL?) async throws -> T {
        guard let url else { throw APIError.invalidURL }
        AppLog.network.debug("GET \(url.absoluteString, privacy: .public)")
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.requestFailed(-1)
            }
            guard (200..<300).contains(http.statusCode) else {
                AppLog.network.error("HTTP \(http.statusCode) en \(url.absoluteString, privacy: .public)")
                throw APIError.requestFailed(http.statusCode)
            }
            AppLog.network.debug("HTTP \(http.statusCode) OK (\(data.count) bytes)")
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                AppLog.network.error("Error de decodificacion: \(String(describing: error), privacy: .public)")
                throw APIError.decoding
            }
        } catch let error as APIError {
            throw error
        } catch let urlError as URLError where urlError.code == .notConnectedToInternet {
            AppLog.network.error("Sin conexion a internet")
            throw APIError.noConnection
        }
    }
}
