# 05 - Inyección de dependencias

[Volver al índice](README.md)

---

## Contenido

- [1. Qué es una dependencia](#1-qué-es-una-dependencia)
- [2. Qué es inyectar](#2-qué-es-inyectar)
- [3. Los tres tipos de inyección](#3-los-tres-tipos-de-inyección)
- [4. Inversión de control](#4-inversión-de-control)
- [5. Swinject en este proyecto](#5-swinject-en-este-proyecto)
- [6. Scopes](#6-scopes)
- [7. Por qué esto hace testeable el código](#7-por-qué-esto-hace-testeable-el-código)
- [8. Service Locator vs DI: la crítica honesta](#8-service-locator-vs-di-la-crítica-honesta)
- [9. Alternativas](#9-alternativas)

---

## 1. Qué es una dependencia

Si la clase A necesita a la clase B para funcionar, **B es una dependencia de A**.

```swift
final class ViewModel {
    private let api = APIClient()     // ViewModel DEPENDE de APIClient
}
```

### El problema de crearla adentro

En ese código el ViewModel **fabrica** su propia dependencia. Consecuencias:

1. **No puedes cambiarla.** Si mañana quieres otro cliente de API, hay que editar el ViewModel.
2. **No puedes probarlo.** Cualquier test va a pegarle a la red real: lento, dependiente de
   internet, y no puedes simular un error 500.
3. **Está acoplado a un tipo concreto.** El ViewModel conoce `APIClient`, no una abstracción.

---

## 2. Qué es inyectar

**Inyectar** es recibir la dependencia desde fuera en lugar de crearla adentro.

```swift
final class ViewModel {
    private let api: RickAndMortyAPI          // un PROTOCOLO

    init(api: RickAndMortyAPI) {              // la recibe
        self.api = api
    }
}
```

Dos cambios pequeños con consecuencias grandes: ahora el ViewModel **no sabe** qué
implementación le van a dar, y quien lo construye decide.

### Analogía

Un enchufe de pared. La lámpara no genera su propia electricidad: tiene una clavija y la
conecta. La pared define la forma del enchufe (el protocolo). La lámpara no sabe ni le importa
si la electricidad viene de una hidroeléctrica o de un panel solar.

Ahora imagina que quisieras probar la lámpara: no necesitas una hidroeléctrica, le conectas una
batería. Eso es exactamente lo que hace un doble de prueba.

### Los beneficios, concretos

| Beneficio | Qué significa |
| --- | --- |
| Desacoplamiento | la clase depende de una abstracción, no de un tipo concreto |
| Testabilidad | puedes meter un doble en el constructor |
| Flexibilidad | cambias la implementación sin tocar al consumidor |
| Responsabilidad única | la clase hace su trabajo, no fabrica objetos |
| Ciclo de vida controlado | quien arma decide si es singleton o instancia nueva |

---

## 3. Los tres tipos de inyección

### Por constructor (la buena)

```swift
init(getCharacters: GetCharactersUseCase) {
    self.getCharacters = getCharacters
}
```

Es la preferible porque:

- La dependencia puede ser `let`: **inmutable**.
- Es **obligatoria**: no puedes construir el objeto sin ella, así que no existe el estado "a
  medio inicializar".
- El constructor **documenta** todo lo que la clase necesita. Si tiene ocho parámetros, la
  clase está haciendo demasiado, y eso es información útil.

### Por propiedad

```swift
var api: RickAndMortyAPI?
```

Se asigna después de construir. Tiene que ser `var` y normalmente optional, así que pierdes
las garantías. Se usa cuando el framework construye el objeto por ti y no controlas el `init`.

### Por método

```swift
func configurar(api: RickAndMortyAPI) { ... }
```

La dependencia se pasa solo para una operación puntual.

### En este proyecto

Todo es inyección por constructor:

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:20
init(getCharacters: GetCharactersUseCase) {
    self.getCharacters = getCharacters
    observeSearch()
}

// RickAndMorty/Data/CharacterRepositoryImpl.swift:9
init(api: RickAndMortyAPI, store: CoreDataCharacterStore) {
    self.api = api
    self.store = store
}

// RickAndMorty/Data/RickAndMortyAPIClient.swift:32
init(session: URLSession = .shared) {
    self.session = session
}
```

Ese último tiene un detalle bueno: **valor por defecto**. En producción se llama sin
argumentos y usa la sesión compartida; en una prueba se le puede pasar una `URLSession`
configurada con un `URLProtocol` falso. Es inyección sin costo de verbosidad.

El caso más completo:

```swift
// RickAndMorty/Presentation/CharacterDetailViewModel.swift:18
init(
    character: Character,
    getEpisodes: GetEpisodesUseCase,
    isFavorite: IsFavoriteUseCase,
    toggleFavorite: ToggleFavoriteUseCase,
    setEpisodeWatched: SetEpisodeWatchedUseCase
) { ... }
```

Cuatro casos de uso inyectados. El constructor te dice exactamente qué puede hacer esta
pantalla, sin abrir el resto del archivo.

---

## 4. Inversión de control

### Qué es

**Sin inversión de control**: cada clase decide qué construir y cuándo. El control está
repartido por toda la app.

**Con inversión de control**: hay un punto central que decide qué implementación va para qué
contrato, y "inyecta" las piezas hacia abajo. Las clases ya no controlan sus dependencias:
las reciben.

La palabra "inversión" es literal: el flujo de control de la construcción se invierte, de las
clases hacia el contenedor.

### La relación con Clean Architecture

Es la misma idea vista desde dos ángulos:

- **Inversión de dependencias** (el principio, la D de SOLID): depende de abstracciones, no de
  concreciones. Es una regla de diseño.
- **Inyección de dependencias** (la técnica): pasar las dependencias desde fuera.
- **Contenedor de DI** (la herramienta): quien resuelve y arma el grafo.

Este proyecto tiene los tres: el protocolo `CharacterRepository` (el principio), los
constructores (la técnica), y Swinject (la herramienta).

---

## 5. Swinject en este proyecto

**Swinject** es un contenedor de DI para Swift. Le registras "para este protocolo, esta
implementación" y luego se lo pides.

### El registro

```swift
// RickAndMorty/DI/AppAssembly.swift:4
final class AppAssembly: Assembly {
    func assemble(container: Container) {
        // Persistencia
        container.register(PersistenceController.self) { _ in
            PersistenceController.shared
        }.inObjectScope(.container)

        container.register(CoreDataCharacterStore.self) { resolver in
            CoreDataCharacterStore(container: resolver.resolve(PersistenceController.self)!.container)
        }.inObjectScope(.container)

        // Red
        container.register(RickAndMortyAPI.self) { _ in
            RickAndMortyAPIClient()
        }.inObjectScope(.container)

        // Repositorio
        container.register(CharacterRepository.self) { resolver in
            CharacterRepositoryImpl(
                api: resolver.resolve(RickAndMortyAPI.self)!,
                store: resolver.resolve(CoreDataCharacterStore.self)!
            )
        }.inObjectScope(.container)

        // Casos de uso
        container.register(GetCharactersUseCase.self) { r in
            GetCharactersUseCase(repository: r.resolve(CharacterRepository.self)!)
        }
        ...
    }
}
```

Lo importante de leer aquí:

- **`register(CharacterRepository.self) { CharacterRepositoryImpl(...) }`** es *la* línea
  clave: mapea el **protocolo del dominio** a la **implementación de datos**. Ese registro es
  el punto donde la inversión de dependencias se materializa en tiempo de ejecución.
- **El `resolver` que recibe cada closure** permite construir dependencias anidadas: para
  armar el repositorio, primero resuelve el API y el store.
- **El orden de registro no importa**, porque las closures se ejecutan al resolver, no al
  registrar.

### El acceso

```swift
// RickAndMorty/DI/DIContainer.swift:3
final class DIContainer: @unchecked Sendable {
    static let shared = DIContainer()
    private let assembler: Assembler

    private init() {
        assembler = Assembler([AppAssembly()])
    }

    func resolve<Service>(_ type: Service.Type) -> Service {
        guard let service = assembler.resolver.resolve(type) else {
            fatalError("No se pudo resolver la dependencia: \(type)")
        }
        return service
    }
}
```

Tres cosas defendibles:

- **`Assembler`** agrupa varios `Assembly`. Hoy hay uno, pero si la app creciera podrías tener
  `NetworkAssembly`, `PersistenceAssembly`, `FeatureXAssembly` y componerlos. Es la razón de
  usar `Assembly` en vez de registrar todo suelto.
- **`private init`** fuerza el singleton: nadie puede crear un segundo contenedor.
- **`fatalError` en vez de devolver optional**: si una dependencia no resuelve es un error de
  configuración del desarrollador, no una condición de ejecución. Es preferible que truene de
  inmediato en desarrollo a que la app siga con un estado inválido. Y el mensaje incluye el
  tipo, así que el diagnóstico es inmediato.

### El uso

```swift
// RickAndMorty/Presentation/CharactersView.swift:7
init() {
    _viewModel = StateObject(wrappedValue: CharactersViewModel(
        getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
    ))
}
```

---

## 6. Scopes

El scope define **cuántas instancias** se crean.

| Scope de Swinject | Comportamiento |
| --- | --- |
| `.graph` (por defecto) | una instancia por resolución; se comparte dentro del mismo grafo |
| `.container` | una sola instancia para toda la vida del contenedor (singleton) |
| `.transient` | una instancia nueva cada vez |
| `.weak` | se reutiliza mientras alguien la retenga |

### Qué se decidió aquí y por qué

**Con `.inObjectScope(.container)`** (singletons):

- `PersistenceController` — el contenedor de Core Data tiene que ser uno solo.
- `CoreDataCharacterStore` — comparte contextos; tener dos sería un problema de consistencia.
- `RickAndMortyAPI` — la `URLSession` y su caché deben compartirse. Crear un cliente nuevo por
  pantalla desperdiciaría la caché HTTP.
- `CharacterRepository` — es sin estado propio, pero comparte API y store, así que no tiene
  sentido duplicarlo.

**Sin scope explícito** (default `.graph`):

- Los nueve casos de uso. Son structs sin estado que solo guardan una referencia al
  repositorio: crearlos es prácticamente gratis, así que no vale la pena mantenerlos vivos.

Esa distinción —singleton para lo que tiene estado o recursos compartidos, transitorio para lo
que es barato y sin estado— es exactamente el criterio que se espera que sepas explicar.

### Cómo se dice en voz alta

> "Registro como singleton de contenedor todo lo que tiene estado o recursos compartidos: el
> contenedor de Core Data, el store, el cliente de API con su `URLSession` y su caché, y el
> repositorio. Los casos de uso los dejo en el scope por defecto porque son structs sin estado
> que solo guardan la referencia al repositorio; crearlos es gratis y mantenerlos vivos no
> aporta nada."

---

## 7. Por qué esto hace testeable el código

Aquí es donde todo lo anterior se cobra. Se ve en una sola comparación.

**Producción:**

```swift
CharactersViewModel(getCharacters: GetCharactersUseCase(repository: CharacterRepositoryImpl(...)))
```

**Prueba:**

```swift
// RickAndMortyTests/RickAndMortyTests.swift:82
let mock = MockCharacterRepository()
mock.pages[1] = Page(items: [makeCharacter(id: 1), makeCharacter(id: 2, name: "Morty")], page: 1, hasNextPage: true)
let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

await viewModel.loadFirstPage()

XCTAssertEqual(viewModel.characters.count, 2)
```

**Es el mismo constructor.** El ViewModel no se enteró de nada. Y con eso puedes probar cosas
que con la API real serían imposibles o poco fiables:

```swift
// RickAndMortyTests/RickAndMortyTests.swift:92
mock.shouldThrow = true
await viewModel.loadFirstPage()
XCTAssertNotNil(viewModel.errorMessage)
```

Forzar un error 500 a voluntad. Con la red real tendrías que esperar a que la API fallara.

### La frase

> "La testabilidad no es un beneficio abstracto de la inyección de dependencias, es literal: en
> las pruebas construyo el ViewModel con el mismo constructor de producción, pero le paso un
> repositorio falso en memoria. Con eso pruebo la paginación, el manejo de error y el toggle de
> favoritos sin red, sin base de datos y sin simulador. Y puedo forzar escenarios que con la
> API real no controlo, como un error 500."

---

## 8. Service Locator vs DI: la crítica honesta

Este punto vale mucho, porque es una debilidad real del diseño y saber señalarla te pone por
encima.

### La diferencia

- **Inyección de dependencias**: la clase **recibe** lo que necesita. Sus dependencias son
  visibles en el constructor.
- **Service Locator**: la clase **va a buscar** lo que necesita a un registro global. Sus
  dependencias quedan ocultas dentro de la implementación.

### El caso en este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:7
init() {
    _viewModel = StateObject(wrappedValue: CharactersViewModel(
        getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
    ))
}
```

La vista **va a buscar** al singleton global. Técnicamente eso es un **Service Locator**, no
inyección pura. El ViewModel sí recibe inyección limpia por constructor —esa parte está
perfecta—, pero la vista no.

### La respuesta preparada

> "Los ViewModels y los repositorios usan inyección por constructor pura, y eso es lo que hace
> testeable la lógica. En las vistas uso `DIContainer.shared.resolve(...)` dentro del `init`, que
> técnicamente es un Service Locator: la vista va a buscar la dependencia a un singleton global
> en lugar de recibirla. Lo hice porque SwiftUI construye las vistas y no me da un punto de
> extensión para inyectarles dependencias desde fuera sin propagarlas por toda la jerarquía. Las
> alternativas serían inyectar por `@Environment` desde la raíz, o tener una fábrica de vistas.
> El costo real es acotado: las vistas no son la parte que pruebo unitariamente, para eso están
> las pruebas de interfaz. Pero sí, es la parte del diseño donde la pureza cedió a la
> ergonomía de SwiftUI, y en un proyecto más grande lo resolvería con inyección por entorno."

Esa respuesta hace tres cosas a la vez: reconoce el problema con su nombre técnico, explica
por qué existe, y ofrece la alternativa. Es exactamente lo que se espera de un senior.

---

## 9. Alternativas

| Enfoque | Ventajas | Desventajas |
| --- | --- | --- |
| Manual (composition root) | cero dependencias, todo explícito | verboso en apps grandes |
| Swinject | registro centralizado, scopes, ensamblajes componibles | dependencia externa, resolución en ejecución |
| Factory | moderno, tipado, sin strings | menos conocido |
| `@Environment` de SwiftUI | idiomático, propagación automática | acoplado a SwiftUI, no sirve fuera de vistas |

### La respuesta si preguntan "¿por qué Swinject?"

> "El enunciado pedía usar un mecanismo de inyección de dependencias y elegí Swinject porque es
> la opción más establecida del ecosistema iOS y porque los `Assembly` me dejan agrupar el
> registro por módulo, que es lo que escala cuando la app crece. Para una app de este tamaño, un
> composition root manual habría bastado y habría evitado la dependencia externa. La ventaja
> concreta que sí aprovecho son los scopes, para controlar qué es singleton y qué no."

### La trampa: resolución en tiempo de ejecución

Un contenedor como Swinject resuelve **en ejecución**. Si olvidas registrar algo, el error no
aparece al compilar sino al abrir la pantalla. Por eso el `fatalError` con el nombre del tipo
es importante: convierte un fallo silencioso en un crash inmediato y legible.

En Android, Hilt resuelve esto generando código en compilación. Vale la pena saberlo, porque es
la crítica estándar a los contenedores basados en resolución dinámica.

---

[Anterior: 04 - Arquitectura](04-arquitectura.md) | [Siguiente: 06 - Patrones y SOLID](06-patrones-y-solid.md) | [Índice](README.md)
