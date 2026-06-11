import Foundation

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
        return try await get(components?.url)
    }

    func getCharacter(id: Int) async throws -> CharacterDTO {
        try await get(URL(string: "\(baseURL)/character/\(id)"))
    }

    func getEpisodes(ids: [Int]) async throws -> [EpisodeDTO] {
        let joined = ids.map(String.init).joined(separator: ",")
        return try await get(URL(string: "\(baseURL)/episode/\(joined)"))
    }

    private func get<T: Decodable>(_ url: URL?) async throws -> T {
        guard let url else { throw APIError.invalidURL }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.requestFailed(-1)
            }
            guard (200..<300).contains(http.statusCode) else {
                throw APIError.requestFailed(http.statusCode)
            }
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                throw APIError.decoding
            }
        } catch let error as APIError {
            throw error
        } catch let urlError as URLError where urlError.code == .notConnectedToInternet {
            throw APIError.noConnection
        }
    }
}
