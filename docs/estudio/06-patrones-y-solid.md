# 06 - Patrones y SOLID

[Volver al índice](README.md)

---

## Contenido

- [Parte A: Patrones de diseño](#parte-a-patrones-de-diseño)
  - [1. Repository](#1-repository)
  - [2. Singleton](#2-singleton)
  - [3. Factory](#3-factory)
  - [4. Adapter / Mapper](#4-adapter--mapper)
  - [5. Observer](#5-observer)
  - [6. Strategy](#6-strategy)
  - [7. Facade](#7-facade)
  - [8. Delegate](#8-delegate)
  - [9. Builder](#9-builder)
  - [10. Cache-aside](#10-cache-aside)
- [Parte B: SOLID](#parte-b-solid)

---

# Parte A: Patrones de diseño

Un patrón de diseño es una **solución conocida a un problema que se repite**. No es código
para copiar: es un nombre para una forma de resolver algo, que permite que dos personas se
entiendan en una frase.

Lo que sigue son los patrones que **ya están en este proyecto**. Poder señalarlos en tu
propio código vale mucho más que recitar el catálogo.

---

## 1. Repository

### Qué es

Una capa que abstrae **de dónde vienen los datos**. Quien la usa pide información sin saber si
sale de la red, de una base local o de memoria.

### Analogía

Un bibliotecario. Le pides "el libro tal" y te lo trae. No te dice si estaba en el estante, en
la bodega o si lo pidió prestado a otra biblioteca. Tú pediste un libro, recibiste un libro.

### En este proyecto

```swift
// RickAndMorty/Domain/CharacterRepository.swift:4     <- el contrato (dominio)
protocol CharacterRepository: Sendable { ... }

// RickAndMorty/Data/CharacterRepositoryImpl.swift:5   <- la implementación (datos)
final class CharacterRepositoryImpl: CharacterRepository {
    private let api: RickAndMortyAPI
    private let store: CoreDataCharacterStore
    ...
}
```

Y dentro se ve por qué el patrón vale la pena:

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:16
func getCharacters(...) async throws -> Page<Character> {
    let response = try await api.getCharacters(...)      // fuente 1: la red
    let items = response.results.map { $0.toDomain() }
    store.upsert(items)                                   // fuente 2: la base local
    return Page(items: items, page: page, hasNextPage: response.info.next != nil)
}

func favorites() -> [Character] {
    store.favorites()                                     // aquí solo la base local
}
```

El ViewModel llama a las dos igual. **No sabe** que una va a la red y la otra a Core Data.

### La frase

> "El repositorio abstrae el origen de los datos. Su valor concreto es que el caso de uso pide
> personajes sin saber si vienen de la API o de la caché local, así que puedo cambiar esa
> estrategia —agregar una política de caché, cambiar Core Data por otra cosa— sin tocar una sola
> línea de la capa de presentación."

---

## 2. Singleton

### Qué es

Garantizar que de una clase exista **una sola instancia** en toda la app, con un punto de
acceso global.

### En este proyecto

```swift
// RickAndMorty/DI/DIContainer.swift:4
static let shared = DIContainer()
private init() { ... }                    // <- lo que lo hace singleton de verdad

// RickAndMorty/Core/CachedAsyncImage.swift:13
static let shared = ImageLoader()
private init() { ... }

// RickAndMorty/Persistence.swift:4
static let shared = PersistenceController()
```

El detalle que hay que saber: **`private init` es lo que lo convierte en singleton**. Sin él,
cualquiera podría hacer `DIContainer()` y tendrías dos. `static let shared` por sí solo es
solo una instancia compartida disponible.

Y en Swift, `static let` es **lazy y thread-safe por definición del lenguaje**: se inicializa
una sola vez, la primera vez que se usa, aunque varios hilos lleguen al mismo tiempo. No hace
falta el doble bloqueo que se usa en otros lenguajes.

### Por qué está justificado aquí

- `PersistenceController`: el stack de Core Data debe ser uno. Dos contenedores sobre la misma
  base es un problema.
- `ImageLoader`: la caché no sirve de nada si cada vista tiene la suya.
- `DIContainer`: el registro de dependencias es global por naturaleza.

### La crítica que hay que conocer

El singleton tiene mala reputación merecida:

- **Estado global**: cualquiera puede tocarlo desde cualquier parte, y eso hace el flujo
  difícil de seguir.
- **Dificulta las pruebas**: no puedes sustituirlo fácil, y el estado persiste entre pruebas,
  lo que las vuelve dependientes del orden de ejecución.
- **Oculta dependencias**: una clase que usa `X.shared` no lo declara en su constructor, así
  que su dependencia es invisible.

> "Uso singletons solo para recursos que por naturaleza deben ser únicos: el stack de Core
> Data, la caché de imágenes y el contenedor de DI. Soy consciente de sus problemas —estado
> global y dependencias ocultas— y por eso el resto del sistema no los usa: los ViewModels y
> repositorios reciben todo por constructor. El singleton está confinado a la raíz de
> composición."

---

## 3. Factory

### Qué es

Delegar la creación de objetos a algo dedicado a eso, en vez de instanciar directo.

### En este proyecto

Cada closure de registro en Swinject **es una factory**:

```swift
// RickAndMorty/DI/AppAssembly.swift:21
container.register(CharacterRepository.self) { resolver in
    CharacterRepositoryImpl(
        api: resolver.resolve(RickAndMortyAPI.self)!,
        store: resolver.resolve(CoreDataCharacterStore.self)!
    )
}
```

Esa closure no se ejecuta al registrarla: se guarda y se ejecuta **cuando alguien pide** un
`CharacterRepository`. Es una fábrica diferida.

El resultado es que **todo el conocimiento de cómo se construye el grafo de objetos está en un
solo archivo**. Ninguna otra parte de la app sabe que `CharacterRepositoryImpl` necesita un API
y un store.

---

## 4. Adapter / Mapper

### Qué es

Traducir de un formato a otro, para que dos partes que no hablan el mismo idioma puedan
trabajar juntas.

### Analogía

Un adaptador de corriente de viaje. El enchufe europeo y el americano no encajan; el adaptador
va en medio y traduce la forma. Ninguno de los dos tuvo que cambiar.

### En este proyecto

```swift
// RickAndMorty/Data/Mappers.swift:3
extension CharacterDTO {
    func toDomain() -> Character {
        Character(
            id: id,
            name: name,
            status: CharacterStatus(rawValue: status.lowercased()) ?? .unknown,
            ...
            episodeIds: episode.compactMap { urlString in
                Int(urlString.split(separator: "/").last.map(String.init) ?? "")
            }
        )
    }
}
```

### Por qué existe la separación DTO / modelo de dominio

Esta es una pregunta muy común: "¿por qué no usar directamente el objeto que viene del JSON?"
La respuesta tiene cuatro partes:

1. **La API manda `episode: [String]`**, un arreglo de URLs completas
   (`"https://.../episode/1"`). El dominio quiere `episodeIds: [Int]`. El mapper extrae el
   número de la URL.
2. **La API manda `status: String`** con valores como `"Alive"`. El dominio quiere un enum
   `CharacterStatus`. Si llegara un valor desconocido, el `?? .unknown` evita que truene.
3. **Aísla del backend.** Si mañana la API renombra un campo o cambia la forma, **solo cambia
   el DTO y el mapper**. Los ViewModels, las vistas y las pruebas no se enteran.
4. **El dominio queda limpio.** `Character` no arrastra `LocationRefDTO` ni campos que solo
   existen por cómo está armado el JSON.

### La frase

> "Separo el DTO del modelo de dominio porque son dos contratos distintos: el DTO es la forma
> que tiene el JSON de la API y el modelo es la forma que le sirve a mi aplicación. El mapper
> es el único punto que conoce las dos. Eso me da dos cosas: puedo transformar en el mapeo, por
> ejemplo extraer los IDs de episodio de sus URLs y convertir el status a un enum con respaldo
> a `unknown`; y si el backend cambia, el impacto queda contenido en dos archivos."

---

## 5. Observer

### Qué es

Un objeto notifica a los interesados cuando algo cambia, sin conocerlos.

### En este proyecto

Está en tres formas distintas, y vale la pena poder nombrarlas todas:

**1. `ObservableObject` + `@Published`** — el ViewModel notifica, la vista observa.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:5
final class CharactersViewModel: ObservableObject {
    @Published var characters: [Character] = []
```

**2. Combine con `sink`** — reacción a un flujo de valores.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:28
$query.debounce(...).sink { [weak self] _ in ... }
```

**3. NotificationCenter** — el observer clásico de Apple, aquí envuelto en Combine.

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:51
NotificationCenter.default
    .publisher(for: .NSManagedObjectContextDidSave, object: viewContext)
    .map { _ in store.favorites() }
```

El punto clave del patrón: `CoreDataCharacterStore` **no sabe** que `FavoritesViewModel`
existe. Solo emite. Y `FavoritesViewModel` no sabe que la fuente es Core Data. Están
desacoplados por completo, unidos solo por el flujo.

---

## 6. Strategy

### Qué es

Definir una familia de algoritmos intercambiables detrás de una misma interfaz.

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:22
protocol RickAndMortyAPI: Sendable { ... }
```

Cualquier implementación de ese protocolo sirve: la real con `URLSession`, una falsa que
devuelve JSON de un archivo local, o una que simule latencia. `CharacterRepositoryImpl` recibe
la que sea y funciona igual.

Lo mismo con `CharacterRepository`: `CharacterRepositoryImpl` en producción,
`MockCharacterRepository` en pruebas. Son dos estrategias del mismo contrato.

---

## 7. Facade

### Qué es

Una interfaz simple que esconde un subsistema complicado.

### En este proyecto

`CharacterRepositoryImpl` es una fachada. Por fuera expone métodos simples; por dentro coordina
tres cosas:

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:28
func getEpisodes(ids: [Int]) async throws -> [Episode] {
    guard !ids.isEmpty else { return [] }
    let watched = store.watchedEpisodeIds()             // 1. lee Core Data
    return try await api.getEpisodes(ids: ids).map { dto in   // 2. pide a la API
        var episode = dto.toDomain()                    // 3. mapea
        episode.watched = watched.contains(episode.id)  // 4. FUSIONA las dos fuentes
        return episode
    }
}
```

Este método es un ejemplo excelente para entrevista, porque hace algo que ninguna de las dos
fuentes puede hacer sola: **combina datos remotos con estado local**. Los episodios vienen de
la API, pero "visto / no visto" solo existe en el dispositivo. El repositorio los fusiona y
entrega un `Episode` completo. El ViewModel recibe la verdad ya integrada.

---

## 8. Delegate

### Qué es

Un objeto delega parte de su comportamiento en otro, a través de un protocolo.

Es **el patrón fundamental de UIKit** (`UITableViewDelegate`, `UITextFieldDelegate`), así que
conviene saber definirlo aunque este proyecto sea SwiftUI.

### En este proyecto

No hay delegates clásicos, porque SwiftUI los reemplaza con closures y bindings. El equivalente
funcional es esto:

```swift
// RickAndMorty/Presentation/CharactersView.swift:35
CharacterFiltersView(
    status: $viewModel.statusFilter,
    species: $viewModel.speciesFilter,
    onApply: { Task { await viewModel.applyFilters() } },
    onClear: { Task { await viewModel.clearFilters() } }
)
```

`CharacterFiltersView` no sabe qué significa "aplicar filtros". Recibe closures y las ejecuta.
Es delegación de comportamiento sin protocolo.

> "SwiftUI sustituye el patrón delegate por closures y bindings. En mi hoja de filtros, la
> vista hija recibe `onApply` y `onClear` como closures: no sabe qué hacen, solo las invoca.
> Es la misma idea de delegación —quien sabe qué hacer es el padre— con menos ceremonia que un
> protocolo de delegado."

---

## 9. Builder

### Qué es

Construir un objeto complejo paso a paso.

### En este proyecto

SwiftUI lo usa en su núcleo, con los *result builders*:

```swift
// RickAndMorty/Presentation/CharactersView.swift:49
@ViewBuilder
private var content: some View { ... }
```

`@ViewBuilder` toma un bloque con varias vistas y condicionales y construye una sola vista
compuesta. Toda la sintaxis declarativa de SwiftUI se apoya en esto.

Los modificadores encadenados son la otra cara del mismo patrón:

```swift
Text("Hola")
    .font(.headline)
    .foregroundStyle(.secondary)
    .padding()
```

Cada llamada devuelve una vista nueva envolviendo la anterior. Es construcción por pasos.

---

## 10. Cache-aside

### Qué es

La app consulta la caché, y si no está o no sirve, va a la fuente real y de paso guarda el
resultado.

### En este proyecto

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:16
let response = try await api.getCharacters(...)
let items = response.results.map { $0.toDomain() }
store.upsert(items)                                  // guarda de paso
return Page(items: items, ...)
```

Y en las imágenes, con dos niveles:

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:38
func image(for url: URL) async -> UIImage? {
    if let cached = memory.object(forKey: url as NSURL) { return cached }   // nivel 1: memoria
    return await downloadTask(for: url).value                               // nivel 2: red (con caché de disco)
}
```

Tres niveles en total si se cuenta el `URLCache` en disco configurado en la línea 21.

### Lo honesto que hay que decir

> "Implemento cache-aside en la escritura: cada página que llega de la red se guarda en Core
> Data. La lectura, en cambio, siempre va a la red primero; el caché de personajes está armado
> pero no se usa como respaldo offline en el listado. Fue una decisión de alcance: sí lo uso
> para favoritos y episodios vistos, que son el estado que de verdad tiene que sobrevivir sin
> conexión. Extenderlo sería directo: en el `catch` de red, devolver lo que hay en el store en
> lugar de propagar el error."

Esa es una respuesta fuerte: reconoce con precisión qué está y qué no, y demuestra que sabes
cómo cerrarlo.

---

# Parte B: SOLID

Cinco principios de diseño orientado a objetos. Hay que poder decir cada uno en una frase, dar
la analogía y señalarlo en el código.

---

## S — Single Responsibility (responsabilidad única)

### La frase

**Una clase debe tener una sola razón para cambiar.**

Ojo con la formulación: no es "hace una sola cosa", es "tiene **una sola razón para cambiar**".
Es más preciso y suena mejor.

### Analogía

Un restaurante donde el mesero también cocina, también cobra y también lava los platos. Cuando
cambie el menú, cuando cambie el sistema de pago o cuando cambie el detergente, esa persona se
ve afectada. Tres razones distintas para cambiar en un solo puesto.

### En este proyecto

| Clase | Su única razón para cambiar |
| --- | --- |
| `RickAndMortyAPIClient` | cambió la API remota |
| `CoreDataCharacterStore` | cambió el esquema de persistencia |
| `Mappers` | cambió la forma del JSON o del modelo |
| `CharacterRepositoryImpl` | cambió la estrategia de origen de datos |
| `CharactersViewModel` | cambió la lógica de presentación del listado |
| `CharactersView` | cambió el diseño del listado |
| `AppAssembly` | cambió el grafo de dependencias |

Si el ViewModel hiciera la petición HTTP, tendría dos razones para cambiar: el diseño de la
pantalla y el contrato de la API.

---

## O — Open/Closed (abierto/cerrado)

### La frase

**Abierto a la extensión, cerrado a la modificación.** Se debe poder agregar comportamiento sin
editar el código existente.

### Analogía

Una barra de herramientas eléctrica con puntas intercambiables. Para atornillar en cruz no
compras un taladro nuevo: le pones otra punta. El taladro está cerrado (no lo modificas) pero
abierto (acepta puntas nuevas).

### En este proyecto

```swift
// RickAndMorty/Domain/CharacterRepository.swift:4
protocol CharacterRepository: Sendable { ... }
```

Agregar una fuente de datos nueva —por ejemplo un repositorio que lea de un archivo local o de
GraphQL— **no requiere modificar** ni los casos de uso ni los ViewModels: se crea una
implementación nueva del protocolo y se registra en el assembly.

`MockCharacterRepository` en las pruebas es exactamente eso: comportamiento nuevo sin tocar una
línea de producción.

Las extensiones de Swift son otra herramienta directa de este principio: agregas `toDomain()` a
`CharacterDTO` sin modificar `CharacterDTO`.

---

## L — Liskov Substitution (sustitución de Liskov)

### La frase

**Cualquier implementación de un contrato debe poder sustituir a otra sin romper a quien la
usa.**

### Analogía

Un enchufe de pared. Cualquier aparato que respete la forma debe funcionar. Si conectas una
lámpara y en lugar de encender hace explotar la instalación, ese aparato **cumplía la forma
pero violó el contrato**. Encajar no basta: hay que comportarse como se espera.

### En este proyecto

```swift
CharacterRepositoryImpl   // producción
MockCharacterRepository   // pruebas
```

Ambos implementan `CharacterRepository`, y `GetCharactersUseCase` funciona idéntico con
cualquiera de los dos. Si el mock lanzara un error donde el real devuelve una lista vacía,
estaría violando Liskov: mismo tipo, comportamiento incompatible.

Un ejemplo real de dónde se cuidó esto:

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:46
} catch APIError.requestFailed(404) {
    return CharactersResponseDTO(info: PageInfoDTO(count: 0, pages: 0, next: nil, prev: nil), results: [])
}
```

La API responde 404 cuando ningún personaje coincide. Si eso se propagara como error, el
contrato "buscar devuelve una página, posiblemente vacía" quedaría roto para el caso de
búsqueda sin resultados. Traducirlo a una página vacía mantiene el contrato coherente sin
importar la consulta.

### La trampa clásica

El ejemplo de libro es `Cuadrado` heredando de `Rectángulo`: un rectángulo permite cambiar
ancho y alto por separado, un cuadrado no. El cuadrado **es un** rectángulo en geometría, pero
no cumple su contrato en código. Por eso "es un" no siempre justifica la herencia.

---

## I — Interface Segregation (segregación de interfaces)

### La frase

**Nadie debería depender de métodos que no usa.** Mejor varias interfaces específicas que una
gigante.

### Analogía

Un control remoto con ochenta botones cuando solo usas cuatro. Cada botón extra es superficie
que puedes tocar por error y que tienes que entender.

### En este proyecto: aquí NO se cumple, y hay que decirlo

```swift
// RickAndMorty/Domain/CharacterRepository.swift:4
protocol CharacterRepository: Sendable {
    func getCharacters(...) async throws -> Page<Character>
    func getCharacter(id: Int) async throws -> Character
    func getEpisodes(ids: [Int]) async throws -> [Episode]
    func favorites() -> [Character]
    func observeFavorites() -> AnyPublisher<[Character], Never>
    func isFavorite(id: Int) -> Bool
    func toggleFavorite(_ character: Character)
    func watchedEpisodeIds() -> Set<Int>
    func setEpisodeWatched(id: Int, watched: Bool)
}
```

Nueve métodos. `MapViewModel` solo necesita uno (`getCharacters`) y `FavoritesViewModel` solo
necesita `observeFavorites`. Y se nota en las pruebas: `MockCharacterRepository` tiene que
implementar los nueve aunque el test solo use dos.

**La respuesta preparada:**

> "El principio que menos respeta este proyecto es la segregación de interfaces.
> `CharacterRepository` tiene nueve métodos que mezclan tres responsabilidades: consulta
> remota, favoritos y episodios vistos. El síntoma más claro es que mi mock de pruebas tiene
> que implementar los nueve aunque un test solo use dos. Lo dividiría en
> `CharacterRemoteRepository`, `FavoritesRepository` y `WatchedEpisodesRepository`. Lo dejé así
> porque para una app de este tamaño la fricción de mantener tres protocolos con una sola
> implementación era mayor que el beneficio, pero lo tengo identificado como la primera
> refactorización si el proyecto creciera."

Esta respuesta es de las mejores que puedes dar en toda la entrevista: nombras el principio con
precisión, señalas la violación **en tu propio código**, das el síntoma concreto, propones la
solución y justificas por qué no la aplicaste. Eso es criterio de ingeniería, no memorización.

**Nota:** el mitigante real es que la separación **sí existe a nivel de casos de uso**. Cada
caso de uso expone una sola operación, así que el ViewModel solo recibe lo que usa:
`MapViewModel` recibe únicamente `GetCharactersUseCase`, no el repositorio completo. La
interfaz gorda queda contenida en la capa de datos y no se filtra a la presentación. Vale la
pena decir esto también.

---

## D — Dependency Inversion (inversión de dependencias)

### La frase

**Los módulos de alto nivel no deben depender de los de bajo nivel. Ambos deben depender de
abstracciones.**

Y la segunda mitad, que casi nadie dice y es la que importa: **la abstracción le pertenece al
módulo de alto nivel.**

### Analogía

La pared define la forma del enchufe, no el fabricante de la lámpara. Quien manda es quien
consume.

### En este proyecto

Es el principio mejor implementado, y se demuestra en una línea:

```swift
// RickAndMorty/Domain/UseCases.swift:5
let repository: CharacterRepository        // el protocolo, NO CharacterRepositoryImpl
```

Y el protocolo vive en `Domain/`, no en `Data/`. Ese detalle es la segunda mitad del principio:
la abstracción pertenece a la capa de arriba. Si `CharacterRepository` viviera en `Data/`, el
dominio dependería de la capa de datos y la inversión sería falsa.

El diagrama de dependencia real:

```
GetCharactersUseCase  ------>  CharacterRepository (protocolo, en Domain/)
                                        ^
                                        | implementa
                                        |
                              CharacterRepositoryImpl (en Data/)
```

Las dos flechas apuntan **hacia el dominio**. Ninguna sale de él.

---

## Cómo resumir SOLID en la entrevista

Si te piden "explícame SOLID", no recites cinco definiciones de manual. Ancla cada una:

> "**S**, responsabilidad única: cada clase tiene una sola razón para cambiar. En mi proyecto el
> cliente de API cambia si cambia la API, el store si cambia la persistencia, el ViewModel si
> cambia la presentación.
>
> **O**, abierto/cerrado: agregar una fuente de datos nueva no requiere modificar los casos de
> uso, solo implementar el protocolo del repositorio y registrarla.
>
> **L**, sustitución de Liskov: mi repositorio real y mi mock son intercambiables y el caso de
> uso se comporta igual con los dos.
>
> **I**, segregación de interfaces: es el que menos cumplo. Mi `CharacterRepository` tiene nueve
> métodos y debería estar dividido en tres. Lo tengo identificado.
>
> **D**, inversión de dependencias: el caso de uso depende del protocolo `CharacterRepository`,
> que vive en el dominio, y la implementación está en datos. Las dependencias apuntan hacia
> adentro."

El punto de la **I** es el que hace la diferencia. Cualquiera puede recitar cinco principios;
poca gente señala dónde su propio código no los cumple.

---

[Anterior: 05 - Inyección de dependencias](05-inyeccion-dependencias.md) | [Siguiente: 07 - Red y persistencia](07-red-y-persistencia.md) | [Índice](README.md)
