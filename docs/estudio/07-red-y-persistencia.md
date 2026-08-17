# 07 - Red y persistencia

[Volver al índice](README.md)

---

## Contenido

- [1. URLSession](#1-urlsession)
- [2. Construir URLs con URLComponents](#2-construir-urls-con-urlcomponents)
- [3. Códigos HTTP](#3-códigos-http)
- [4. Codable y JSONDecoder](#4-codable-y-jsondecoder)
- [5. Core Data: el stack](#5-core-data-el-stack)
- [6. Core Data: contextos y concurrencia](#6-core-data-contextos-y-concurrencia)
- [7. Core Data: consultas](#7-core-data-consultas)
- [8. Caché de imágenes](#8-caché-de-imágenes)
- [9. Seguridad](#9-seguridad)

---

## 1. URLSession

### Qué es

La API de Apple para hacer peticiones de red. Desde iOS 15 tiene versión `async/await`.

### La versión moderna

```swift
let (data, response) = try await URLSession.shared.data(from: url)
```

Devuelve una tupla: los bytes y la respuesta HTTP. Una línea reemplaza el
`dataTask(with:completionHandler:)` de antes, con su closure y su `resume()`.

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:28
final class RickAndMortyAPIClient: RickAndMortyAPI {
    private let baseURL = "https://rickandmortyapi.com/api"
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }
```

La sesión se inyecta con valor por defecto. En producción usa la compartida; en una prueba se
le puede pasar una sesión con un `URLProtocol` falso para simular respuestas sin red.

### El método genérico

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:71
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
```

Los cinco pasos que hay que poder recitar:

1. **Validar la URL** — `guard let url else throw`.
2. **Hacer la petición** — `try await session.data(from:)`.
3. **Castear la respuesta a `HTTPURLResponse`** para poder leer el status. `URLResponse` a
   secas no tiene código HTTP.
4. **Validar el rango 200..<300**. Esto es lo que más se olvida: `URLSession` **no lanza error
   por un 404 o un 500**. Para ella, recibir un 500 es un éxito: la petición se completó. Si no
   validas el status, vas a intentar decodificar una página de error como si fuera tu modelo.
5. **Decodificar**, con su propio `do-catch` para distinguir un fallo de decodificación de uno
   de red.

### La frase

> "Uso `URLSession` con async/await. El punto que siempre remarco es que `URLSession` no lanza
> error por códigos HTTP de fallo: un 404 o un 500 llegan como respuesta exitosa, porque la
> petición sí se completó. Por eso casteo a `HTTPURLResponse` y valido explícitamente el rango
> 200 a 299 antes de decodificar. Además separo el error de decodificación del de red, para
> poder dar un mensaje distinto, y traduzco el `URLError` de sin conexión a mi propio
> `APIError.noConnection`, para que las capas de arriba no vean tipos de Foundation."

### URLSessionConfiguration

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:21
let urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024, diskCapacity: 256 * 1024 * 1024)
let configuration = URLSessionConfiguration.default
configuration.urlCache = urlCache
configuration.requestCachePolicy = .returnCacheDataElseLoad
session = URLSession(configuration: configuration)
```

Sesión aparte solo para imágenes, con 32 MB de caché en memoria y 256 MB en disco. La política
`.returnCacheDataElseLoad` significa "si está en caché úsala, no preguntes al servidor". Para
imágenes de personajes, que no cambian nunca, es la política correcta y ahorra muchísimo
tráfico.

---

## 2. Construir URLs con URLComponents

### Por qué no concatenar strings

```swift
let url = URL(string: "\(base)/character?name=\(nombre)")   // MAL
```

Si el usuario escribe "Rick & Morty" o un espacio, la URL queda rota. `URLComponents` escapa
los caracteres especiales por ti.

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:37
var components = URLComponents(string: "\(baseURL)/character")
var queryItems = [URLQueryItem(name: "page", value: String(page))]
if let name, !name.isEmpty { queryItems.append(URLQueryItem(name: "name", value: name)) }
if let status, !status.isEmpty { queryItems.append(URLQueryItem(name: "status", value: status)) }
if let species, !species.isEmpty { queryItems.append(URLQueryItem(name: "species", value: species)) }
components?.queryItems = queryItems
```

Dos cosas buenas: los parámetros se agregan **solo si tienen valor**, así que la URL no lleva
filtros vacíos; y el escapado lo hace `URLComponents`, no tú.

Fíjate en el patrón `if let name, !name.isEmpty`: desenvuelve el optional **y** verifica que no
esté vacío en una sola condición.

---

## 3. Códigos HTTP

| Rango | Significado | Ejemplos |
| --- | --- | --- |
| 1xx | informativo | 100 Continue |
| 2xx | éxito | 200 OK, 201 Created, 204 No Content |
| 3xx | redirección | 301 Moved, 304 Not Modified |
| 4xx | error del cliente | 400 Bad Request, 401 Unauthorized, 403 Forbidden, 404 Not Found, 429 Too Many Requests |
| 5xx | error del servidor | 500 Internal Error, 502 Bad Gateway, 503 Unavailable |

La distinción que hay que saber decir: **4xx es tu culpa (mandaste algo mal), 5xx es del
servidor**. Y **401 es "no sé quién eres"** mientras que **403 es "sé quién eres y no puedes"**.

### El caso especial de este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:46
} catch APIError.requestFailed(404) {
    AppLog.network.info("Sin resultados para los filtros aplicados (404)")
    return CharactersResponseDTO(info: PageInfoDTO(count: 0, pages: 0, next: nil, prev: nil), results: [])
}
```

> "La API de Rick and Morty responde 404 cuando ningún personaje coincide con los filtros.
> Semánticamente eso no es un error para mi app: es una búsqueda sin resultados. Si lo
> propagara, el usuario vería una pantalla de error al buscar algo que simplemente no existe.
> Lo traduzco a una respuesta válida con lista vacía, y la interfaz muestra su estado de 'sin
> resultados', que es lo correcto. Es un ejemplo de adaptar la semántica del backend a la de mi
> dominio en la capa de datos, que es donde corresponde."

---

## 4. Codable y JSONDecoder

### Qué es

`Codable` = `Encodable` + `Decodable`. Permite convertir entre JSON y tipos de Swift
automáticamente.

```swift
struct CharacterDTO: Decodable {
    let id: Int
    let name: String
}

let dto = try JSONDecoder().decode(CharacterDTO.self, from: data)
```

Si los nombres de las propiedades coinciden con las llaves del JSON, **no hay que escribir
nada más**: el compilador sintetiza la implementación.

### CodingKeys

Cuando los nombres no coinciden:

```swift
// RickAndMorty/Data/DTOs.swift:33
struct EpisodeDTO: Decodable {
    let id: Int
    let name: String
    let episode: String
    let airDate: String

    enum CodingKeys: String, CodingKey {
        case id, name, episode
        case airDate = "air_date"        // el JSON dice air_date
    }
}
```

Detalle importante: cuando declaras `CodingKeys` **tienes que listar todas las propiedades**,
no solo la que renombras. Si omites una, deja de decodificarse.

### Por qué solo Decodable

```swift
// RickAndMorty/Data/DTOs.swift:15
struct CharacterDTO: Decodable { ... }
```

La app solo **lee** de la API, nunca escribe. Poner `Codable` traería la mitad de codificación
que no se usa. Es una decisión pequeña pero que muestra atención.

### La jerarquía anidada

```swift
// RickAndMorty/Data/DTOs.swift:3
struct CharactersResponseDTO: Decodable {
    let info: PageInfoDTO
    let results: [CharacterDTO]
}

struct PageInfoDTO: Decodable {
    let count: Int
    let pages: Int
    let next: String?
    let prev: String?
}
```

Los DTOs **reflejan exactamente la forma del JSON**, incluida la envoltura `info` / `results`
que la API usa para paginar. Esa envoltura no llega al dominio: se traduce a
`Page<Character>`, donde `hasNextPage` sale de `info.next != nil`.

Fíjate que `next` y `prev` son `String?` porque la API manda `null` en la primera y la última
página. Modelar eso como optional es lo correcto.

### Las trampas

**Trampa 1: "¿qué pasa si falta un campo?"** Si la propiedad no es optional, la decodificación
**lanza error**. Si es optional, queda `nil`. Por eso `type` en `CharacterDTO` es `String` (la
API siempre lo manda, aunque sea vacío) pero `next` es `String?`.

**Trampa 2: fechas.** `JSONDecoder` tiene `dateDecodingStrategy` para ISO 8601, timestamps,
etc. Aquí `airDate` se deja como `String` porque solo se muestra, no se opera con ella. Es
defendible: convertir a `Date` para luego formatearla de vuelta a texto sería trabajo de más.

**Trampa 3: snake_case.** Dos formas de resolverlo: `CodingKeys` a mano (explícito, bueno para
una o dos llaves) o `decoder.keyDecodingStrategy = .convertFromSnakeCase` (global, bueno cuando
toda la API viene así).

---

## 5. Core Data: el stack

### Qué es

El framework de persistencia de Apple. **No es una base de datos**: es un framework de gestión
de grafos de objetos que **usa** SQLite por debajo. Esa distinción es una pregunta frecuente.

### Las piezas

| Pieza | Qué es |
| --- | --- |
| `NSManagedObjectModel` | el esquema (el archivo `.xcdatamodeld`) |
| `NSPersistentStoreCoordinator` | conecta el modelo con el archivo en disco |
| `NSManagedObjectContext` | el "borrador" donde trabajas: creas, editas, borras |
| `NSManagedObject` | una entidad (`CDCharacter`, `CDWatchedEpisode`) |
| `NSPersistentContainer` | envuelve todo lo anterior y lo configura por ti |

### El contexto como borrador

La idea central: el contexto es un **espacio de trabajo en memoria**. Todos los cambios viven
ahí hasta que llamas `save()`, y solo entonces bajan a disco.

Analogía: un documento abierto en un editor. Escribes, borras, y nada de eso está en el archivo
hasta que guardas.

### En este proyecto

```swift
// RickAndMorty/Persistence.swift:3
struct PersistenceController {
    static let shared = PersistenceController()
    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "RickAndMorty")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores { _, error in
            if let error = error as NSError? {
                fatalError("Error al cargar Core Data: \(error), \(error.userInfo)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
}
```

Tres cosas que vale la pena poder explicar:

- **`inMemory` apuntando a `/dev/null`**: crea un stack completo que no persiste nada. Es el
  truco estándar para pruebas y previews: base limpia en cada ejecución, sin tocar disco.
- **`automaticallyMergesChangesFromParent = true`**: cuando el contexto de fondo guarda, los
  cambios se propagan solos al `viewContext`. Sin esto, la interfaz no vería lo que escribió el
  fondo.
- **`mergePolicy`**: qué hacer si el mismo objeto cambió en dos contextos.
  `NSMergeByPropertyObjectTrumpMergePolicy` significa "gana el objeto en memoria, propiedad por
  propiedad". Sin política definida, un conflicto lanza error y el guardado falla.

---

## 6. Core Data: contextos y concurrencia

### La regla de oro

**Un `NSManagedObjectContext` no es thread-safe. Cada contexto tiene su propia cola, y todo
acceso debe ocurrir dentro de ella.**

De ahí salen `perform` y `performAndWait`:

- **`perform { }`** — encola el trabajo y **regresa de inmediato** (asíncrono).
- **`performAndWait { }`** — ejecuta el trabajo y **espera** a que termine (síncrono).

### Los dos contextos de este proyecto

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:8
final class CoreDataCharacterStore: @unchecked Sendable {
    private let viewContext: NSManagedObjectContext
    private let backgroundContext: NSManagedObjectContext

    init(container: NSPersistentContainer) {
        self.viewContext = container.viewContext
        self.backgroundContext = container.newBackgroundContext()
        self.backgroundContext.automaticallyMergesChangesFromParent = true
        self.backgroundContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
```

- **`viewContext`**: atado al hilo principal. Es el que lee la interfaz.
- **`backgroundContext`**: cola propia. Es donde se escriben las páginas que llegan de la red.

### El problema real que resolvió esta separación

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:19
func upsert(_ characters: [Character]) {
    let context = backgroundContext
    context.perform { [self] in
        for character in characters {
            if let existing = entity(for: character.id, in: context) {
                fill(existing, with: character, isFavorite: nil)
            } else {
                fill(CDCharacter(context: context), with: character, isFavorite: false)
            }
        }
        if context.hasChanges { try? context.save() }
    }
}
```

Y el comentario del archivo lo documenta:

> "Las escrituras de caché corren en un contexto de fondo para NO bloquear el hilo principal
> durante la paginación. Cuando corrían en el `viewContext`, escribir veinte personajes por
> página bloqueaba el hilo principal lo suficiente para que las miniaturas no terminaran de
> pintarse hasta que el usuario se movía. Moverlas a un contexto de fondo con `perform`
> asíncrono lo resolvió."

Ese es un bug real, diagnosticado y corregido. Contarlo así vale mucho más que decir "usé un
contexto de fondo porque es la buena práctica".

### El detalle de upsert

```swift
if let existing = entity(for: character.id, in: context) {
    // No tocar isFavorite en updates: evita pisar un favorito marcado.
    fill(existing, with: character, isFavorite: nil)
} else {
    fill(CDCharacter(context: context), with: character, isFavorite: false)
}
```

**Upsert** = update + insert: si existe lo actualiza, si no lo crea.

Y hay una sutileza importante: al actualizar se pasa `isFavorite: nil`, y en `fill` eso
significa "no toques ese campo":

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:125
if let isFavorite {
    entity.isFavorite = isFavorite
}
```

Sin eso, recargar la lista **borraría los favoritos del usuario**, porque el personaje que
llega de la API no trae esa información. Es un bug clásico de caché y aquí está evitado a
propósito.

### La frase

> "Core Data no es thread-safe a nivel de contexto: cada contexto tiene su cola y todo acceso
> tiene que pasar por `perform` o `performAndWait`. Uso dos contextos: el `viewContext` para
> lecturas y para los favoritos, porque está atado al hilo principal y es lo que observa la
> interfaz, y un contexto de fondo para las escrituras de caché durante la paginación. Esa
> separación resolvió un problema concreto: cuando las escrituras corrían en el `viewContext`,
> bloqueaban el hilo principal lo suficiente para que las imágenes no terminaran de pintarse.
> Y activo `automaticallyMergesChangesFromParent` para que lo que escribe el fondo aparezca
> solo en la interfaz."

---

## 7. Core Data: consultas

### NSFetchRequest y NSPredicate

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:37
let request = CDCharacter.fetchRequest()
request.predicate = NSPredicate(format: "isFavorite == YES")
request.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
let entities = (try? viewContext.fetch(request)) ?? []
```

- **`NSPredicate`** es el WHERE.
- **`NSSortDescriptor`** es el ORDER BY.
- **`fetchLimit`** es el LIMIT:

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:109
request.predicate = NSPredicate(format: "id == %d", id)
request.fetchLimit = 1
```

`fetchLimit = 1` cuando buscas por id es una optimización real: le dice a Core Data que deje de
buscar en cuanto encuentre uno.

**La trampa de seguridad:** siempre usar los marcadores (`%d`, `%@`) en lugar de interpolar el
valor en el string del predicado. Es el mismo razonamiento que las consultas parametrizadas en
SQL: evita inyección y problemas de escapado.

### El publisher de favoritos

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:48
func favoritesPublisher() -> AnyPublisher<[Character], Never> {
    let store = self
    let initial = Deferred { Just(store.favorites()) }
    let updates = NotificationCenter.default
        .publisher(for: .NSManagedObjectContextDidSave, object: viewContext)
        .map { _ in store.favorites() }
    return initial
        .merge(with: updates)
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
}
```

Convierte Core Data en algo observable escuchando la notificación de guardado del contexto. El
comentario del código lo compara con el Flow de Room en Android, que es la analogía correcta.

**Alternativa que vale la pena mencionar si preguntan:** `NSFetchedResultsController` es la
herramienta nativa de Core Data para esto, y da además cambios granulares (qué fila se insertó,
cuál se movió) que se pueden animar. Está pensada para `UITableView`; en SwiftUI el equivalente
es `@FetchRequest`. La solución con `NotificationCenter` es más simple y suficiente para una
lista de favoritos, que es corta y se repinta completa sin costo.

### Core Data vs las alternativas

| | Core Data | SwiftData | Realm | SQLite directo |
| --- | --- | --- | --- | --- |
| De Apple | sí | sí (iOS 17+) | no | sí (C) |
| Curva | pronunciada | suave | media | alta |
| Migraciones | soportadas | soportadas | soportadas | manuales |
| Observación | notificaciones / `@FetchRequest` | nativa | nativa | manual |

> "Usé Core Data porque el enunciado pedía persistencia local y es la solución nativa madura
> para esto. SwiftData sería mi elección hoy en un proyecto nuevo con target iOS 17 o superior,
> porque es la misma tecnología por debajo con una API mucho más simple y observación
> integrada; la razón para no usarlo aquí sería mantener compatibilidad y evitar su API todavía
> joven."

---

## 8. Caché de imágenes

### Por qué se necesitó

`AsyncImage`, el componente nativo de SwiftUI, **no cachea**. Al hacer scroll en una lista, las
celdas se reusan y `AsyncImage` reinicia la descarga cada vez. El resultado visible es que las
miniaturas parpadean o desaparecen.

### La solución: tres niveles

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:12
final class ImageLoader: @unchecked Sendable {
    static let shared = ImageLoader()
    private let memory = NSCache<NSURL, UIImage>()      // nivel 1
    private let session: URLSession                     // nivel 2: URLCache en disco
    private let lock = NSLock()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]
```

1. **`NSCache` en memoria** — instantáneo. `NSCache` es mejor que un diccionario porque
   **libera automáticamente** bajo presión de memoria, y además es thread-safe.
   `memory.countLimit = 500` acota el máximo de imágenes.
2. **`URLCache` en disco** — 256 MB configurados en la sesión.
3. **La red** — solo si no está en ninguno de los dos.

### La deduplicación

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:52
private func downloadTask(for url: URL) -> Task<UIImage?, Never> {
    lock.withLock {
        if let existing = inFlight[url] { return existing }
        let task = Task<UIImage?, Never> { [weak self] in
            await self?.download(url) ?? nil
        }
        inFlight[url] = task
        return task
    }
}
```

Si diez celdas piden la misma URL al mismo tiempo, se crea **una sola descarga** y todas esperan
la misma Task. El `NSLock` garantiza que la comprobación y la inserción sean atómicas: sin él,
dos celdas podrían pasar la comprobación simultáneamente y crear descargas duplicadas.

### El prefetch

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:44
func prefetch(_ urls: [URL]) {
    for url in urls where memory.object(forKey: url as NSURL) == nil {
        _ = downloadTask(for: url)
    }
}
```

Llamado desde el ViewModel al recibir cada página:

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:95
ImageLoader.shared.prefetch(result.items.compactMap { URL(string: $0.imageURL) })
```

Cuando la fila aparezca en pantalla, la imagen ya está en memoria y se muestra sin shimmer.

### La frase

> "`AsyncImage` no cachea, así que al hacer scroll reinicia cada descarga y las miniaturas
> parpadean. Implementé un cargador con tres niveles: `NSCache` en memoria, que libera solo bajo
> presión de memoria, `URLCache` en disco configurado en una sesión propia, y la red como último
> recurso. Además deduplico por URL con un diccionario de tareas en vuelo protegido por un lock,
> para que diez celdas pidiendo la misma imagen generen una sola descarga, y hago prefetch de
> cada página al recibirla para que las imágenes ya estén listas cuando la fila aparezca. La
> descarga vive en una tarea no estructurada, así que sobrevive a la cancelación del `.task` de
> la celda: ese fue el bug que estaba causando que las imágenes no aparecieran hasta hacer
> scroll."

---

## 9. Seguridad

### Biometría

```swift
// RickAndMorty/Data/BiometricAuthenticator.swift:5
final class BiometricAuthenticator: @unchecked Sendable {
    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "Usar código"

        var error: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(policy, localizedReason: reason) { success, evalError in
                continuation.resume(returning: success)
            }
        }
    }
}
```

Las dos políticas:

- **`.deviceOwnerAuthenticationWithBiometrics`** — solo Face ID / Touch ID.
- **`.deviceOwnerAuthentication`** — biometría **con respaldo al código** del dispositivo.

El código elige la primera si hay biometría disponible y cae a la segunda si no. Eso importa
porque sin ese respaldo, un dispositivo sin Face ID configurado dejaría al usuario sin forma de
entrar a sus favoritos.

**El dato de seguridad que hay que saber:** la app **nunca ve la huella ni el rostro**. Todo el
procesamiento ocurre en el **Secure Enclave**, un coprocesador aislado. `LocalAuthentication`
solo devuelve un booleano. Eso es lo que hace que el modelo sea seguro: no hay dato biométrico
que la app pueda filtrar porque nunca lo recibe.

### El resto de la superficie de seguridad

| Aspecto | Cómo está resuelto |
| --- | --- |
| Transporte | todo por HTTPS; App Transport Security bloquea HTTP por defecto |
| Secretos | no hay: la API es pública y MapKit no requiere clave, así que no hay nada que versionar |
| Datos locales | Core Data en el contenedor privado de la app, aislado por el sandbox de iOS |
| Acceso a favoritos | protegido con Face ID / Touch ID |
| Logging | `os.Logger`, que **redacta valores dinámicos por defecto**; solo se marca `.public` lo que es seguro mostrar |

Ese último punto es un detalle que casi nadie menciona:

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:73
AppLog.network.debug("GET \(url.absoluteString, privacy: .public)")
```

`os.Logger` oculta por defecto los valores interpolados en los logs del sistema, para que no se
filtre información sensible. Marcar `.public` es una decisión explícita, y aquí es correcta
porque es una URL pública sin credenciales.

### Lo que faltaría en una app real

Vale la pena tenerlo listo, porque es la pregunta de seguimiento natural:

> "Esta app no maneja credenciales ni datos sensibles, así que la superficie de seguridad es
> pequeña. En una app con autenticación agregaría: los tokens en el Keychain y nunca en
> `UserDefaults`, porque el Keychain está cifrado por hardware; certificate pinning si el
> requisito de seguridad lo justifica; protección de datos en reposo con
> `NSFileProtectionComplete`; y detección de jailbreak si el modelo de amenaza lo pide. También
> revisaría que ningún dato sensible llegue a los logs, cosa que `os.Logger` ya ayuda a evitar
> porque redacta los valores interpolados por defecto."

---

[Anterior: 06 - Patrones y SOLID](06-patrones-y-solid.md) | [Siguiente: 08 - Testing](08-testing.md) | [Índice](README.md)
