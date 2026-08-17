# 08 - Testing

[Volver al índice](README.md)

---

## Contenido

- [1. Para qué se prueba](#1-para-qué-se-prueba)
- [2. La pirámide de pruebas](#2-la-pirámide-de-pruebas)
- [3. XCTest y la estructura de una prueba](#3-xctest-y-la-estructura-de-una-prueba)
- [4. Dobles de prueba](#4-dobles-de-prueba)
- [5. El mock de este proyecto](#5-el-mock-de-este-proyecto)
- [6. Las pruebas unitarias de este proyecto](#6-las-pruebas-unitarias-de-este-proyecto)
- [7. Pruebas asíncronas](#7-pruebas-asíncronas)
- [8. Pruebas de interfaz](#8-pruebas-de-interfaz)
- [9. Qué falta por probar](#9-qué-falta-por-probar)
- [10. Linter y calidad](#10-linter-y-calidad)

---

## 1. Para qué se prueba

### La respuesta honesta

No es "para que no haya bugs". Es **para poder cambiar el código sin miedo**.

Sin pruebas, cada refactorización es una apuesta: cambias algo y no sabes qué rompiste hasta
que un usuario lo reporta. Con pruebas, cambias, corres la suite y sabes en segundos.

Los otros beneficios reales:

- **Documentan el comportamiento esperado.** Un test bien nombrado explica qué debe hacer el
  sistema mejor que un comentario.
- **Obligan a un diseño desacoplado.** Si algo es difícil de probar, casi siempre está mal
  diseñado: tiene demasiadas dependencias o crea las suyas adentro. La dificultad de probar es
  una señal de diseño, no un problema del test.
- **Previenen regresiones.** El bug que ya arreglaste una vez, con su test, no vuelve.

### La frase

> "Las pruebas no las escribo para demostrar que el código funciona hoy, sino para poder
> cambiarlo mañana sin romperlo. Y hay un efecto secundario que me parece igual de valioso:
> cuando algo es difícil de probar, casi siempre es porque está mal diseñado. La testabilidad
> es un indicador de acoplamiento."

---

## 2. La pirámide de pruebas

```
          /\
         /  \        UI  (pocas, lentas, frágiles, alta confianza)
        /----\
       /      \      Integración  (medias)
      /--------\
     /          \    Unitarias  (muchas, rápidas, estables)
    /____________\
```

| Nivel | Qué prueba | Velocidad | Cantidad |
| --- | --- | --- | --- |
| Unitaria | una clase aislada, con dobles | milisegundos | muchas |
| Integración | varias piezas juntas de verdad | segundos | algunas |
| UI | la app completa como la usa una persona | minutos | pocas |

**La regla**: muchas unitarias, algunas de integración, pocas de UI. Las de UI son las más
valiosas por cobertura de flujo pero las más lentas y frágiles, así que se reservan para los
recorridos críticos.

### En este proyecto

- **Unitarias**: `RickAndMortyTests/RickAndMortyTests.swift` — ViewModels y mappers.
- **UI**: `RickAndMortyUITests/RickAndMortyUITests.swift` — dos flujos principales.

---

## 3. XCTest y la estructura de una prueba

### Lo básico

- La clase hereda de `XCTestCase`.
- Los métodos de prueba empiezan con `test`.
- `setUp` / `tearDown` corren antes y después de **cada** prueba.
- Se verifica con `XCTAssert...`.

### El patrón AAA

Toda prueba tiene tres partes: **Arrange, Act, Assert** (preparar, ejecutar, verificar).

```swift
// RickAndMortyTests/RickAndMortyTests.swift:79
@MainActor
func testLoadFirstPagePopulatesCharacters() async {
    // ARRANGE: preparar el escenario
    let mock = MockCharacterRepository()
    mock.pages[1] = Page(items: [makeCharacter(id: 1), makeCharacter(id: 2, name: "Morty")], page: 1, hasNextPage: true)
    let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

    // ACT: ejecutar lo que se prueba
    await viewModel.loadFirstPage()

    // ASSERT: verificar
    XCTAssertEqual(viewModel.characters.count, 2)
    XCTAssertNil(viewModel.errorMessage)
    XCTAssertFalse(viewModel.isLoading)
}
```

Fíjate en el nombre: `testLoadFirstPagePopulatesCharacters`. Dice **qué se hace** y **qué se
espera**. Un buen nombre de prueba se lee como una especificación.

### Las aserciones más usadas

| Aserción | Qué verifica |
| --- | --- |
| `XCTAssertEqual(a, b)` | son iguales |
| `XCTAssertTrue(x)` / `XCTAssertFalse(x)` | booleano |
| `XCTAssertNil(x)` / `XCTAssertNotNil(x)` | optional |
| `XCTAssertThrowsError(try f())` | lanzó error |
| `XCTFail("mensaje")` | falla incondicional |

### El principio FIRST

Una buena prueba unitaria es:

- **Fast** — milisegundos, para poder correrlas todo el tiempo.
- **Independent** — no depende del orden ni de otras pruebas.
- **Repeatable** — mismo resultado siempre, sin red ni fecha del sistema.
- **Self-validating** — pasa o falla, sin que nadie interprete la salida.
- **Timely** — escrita cerca del código que prueba.

---

## 4. Dobles de prueba

**Doble de prueba** (*test double*) es el término genérico para cualquier objeto falso que
sustituye a uno real. "Mock" se usa coloquialmente para todos, pero técnicamente son cinco
cosas distintas:

| Tipo | Qué hace |
| --- | --- |
| **Dummy** | se pasa solo para llenar un parámetro; nunca se usa |
| **Stub** | devuelve respuestas fijas preconfiguradas |
| **Spy** | además registra cómo lo llamaron (cuántas veces, con qué) |
| **Mock** | tiene expectativas: falla si no lo llamaron como se esperaba |
| **Fake** | implementación real pero simplificada (una base de datos en memoria) |

### La distinción que vale la pena decir

> "Coloquialmente le decimos mock a todo, pero el mío es en rigor un **fake**: es una
> implementación funcional en memoria, con diccionarios que guardan estado, no solo respuestas
> preprogramadas. Cuando llamo `toggleFavorite`, de verdad cambia el conjunto de favoritos, y
> por eso puedo verificar el efecto después. Un stub solo devolvería un valor fijo."

---

## 5. El mock de este proyecto

```swift
// RickAndMortyTests/RickAndMortyTests.swift:7
final class MockCharacterRepository: CharacterRepository, @unchecked Sendable {
    var pages: [Int: Page<Character>] = [:]
    var charactersById: [Int: Character] = [:]
    var episodesToReturn: [Episode] = []
    var favoriteIds: Set<Int> = []
    var watchedIds: Set<Int> = []
    var shouldThrow = false

    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character> {
        if shouldThrow { throw APIError.requestFailed(500) }
        return pages[page] ?? Page(items: [], page: page, hasNextPage: false)
    }

    func toggleFavorite(_ character: Character) {
        charactersById[character.id] = character
        if favoriteIds.contains(character.id) {
            favoriteIds.remove(character.id)
        } else {
            favoriteIds.insert(character.id)
        }
    }
    ...
}
```

Lo que hay que poder señalar:

- **Implementa `CharacterRepository`**, el mismo protocolo que la clase real. Por eso encaja
  en el constructor de producción sin ningún cambio.
- **`pages` como diccionario** permite preparar escenarios de paginación: página 1 con dos
  personajes y `hasNextPage: true`, página 2 con uno y `false`.
- **`shouldThrow`** es la palanca para forzar errores. Con la API real no puedes provocar un
  500 a voluntad.
- **Guarda estado de verdad**: `toggleFavorite` modifica `favoriteIds`, así que después se
  puede verificar `XCTAssertTrue(mock.favoriteIds.contains(1))`. Eso es lo que lo hace un fake
  y no un stub.

### El helper de datos

```swift
// RickAndMortyTests/RickAndMortyTests.swift:59
func makeCharacter(id: Int, name: String = "Rick Sanchez") -> Character {
    Character(id: id, name: name, status: .alive, species: "Human", ...)
}
```

Esto se llama **Object Mother** o factoría de datos de prueba. Sin él, cada test tendría diez
líneas construyendo un `Character` con campos que no le importan. Con parámetros por defecto,
cada prueba solo especifica lo que de verdad afecta al caso.

---

## 6. Las pruebas unitarias de este proyecto

### Las tres del listado

```swift
// RickAndMortyTests/RickAndMortyTests.swift:79
testLoadFirstPagePopulatesCharacters   // camino feliz: carga y llena la lista
testErrorIsSurfaced                    // camino de error: propaga el mensaje
testPaginationAppendsNextPage          // paginación: la segunda página se AGREGA, no reemplaza
```

La de error es especialmente buena porque prueba lo que suele quedar sin probar:

```swift
// RickAndMortyTests/RickAndMortyTests.swift:92
func testErrorIsSurfaced() async {
    let mock = MockCharacterRepository()
    mock.shouldThrow = true
    let viewModel = CharactersViewModel(getCharacters: GetCharactersUseCase(repository: mock))

    await viewModel.loadFirstPage()

    XCTAssertTrue(viewModel.characters.isEmpty)
    XCTAssertNotNil(viewModel.errorMessage)
}
```

Y la de paginación verifica la parte que es fácil equivocar: que se **concatene** en lugar de
reemplazar.

```swift
// RickAndMortyTests/RickAndMortyTests.swift:104
mock.pages[1] = Page(items: [makeCharacter(id: 1)], page: 1, hasNextPage: true)
mock.pages[2] = Page(items: [makeCharacter(id: 2)], page: 2, hasNextPage: false)
...
await viewModel.loadFirstPage()
await viewModel.loadNextPageIfNeeded(current: viewModel.characters.last!)
XCTAssertEqual(viewModel.characters.count, 2)     // 2, no 1: se agregó
```

### Las del detalle

```swift
// RickAndMortyTests/RickAndMortyTests.swift:133
func testToggleFavorite() {
    let mock = MockCharacterRepository()
    let viewModel = makeViewModel(mock, character: makeCharacter(id: 1))

    XCTAssertFalse(viewModel.isFavorite)
    viewModel.toggleFavorite()
    XCTAssertTrue(viewModel.isFavorite)
    XCTAssertTrue(mock.favoriteIds.contains(1))   // <- verifica el EFECTO en el repositorio
    viewModel.toggleFavorite()
    XCTAssertFalse(viewModel.isFavorite)          // <- y que sea reversible
}
```

Esta prueba verifica dos niveles: el estado del ViewModel **y** que el efecto llegó al
repositorio. Y prueba el toggle en ambas direcciones, que es lo correcto para una operación
que alterna.

### Las del mapper

```swift
// RickAndMortyTests/RickAndMortyTests.swift:166
func testCharacterDtoMapsToDomain() {
    let dto = CharacterDTO(..., episode: [
        "https://rickandmortyapi.com/api/episode/1",
        "https://rickandmortyapi.com/api/episode/2"
    ])

    let domain = dto.toDomain()

    XCTAssertEqual(domain.status, .alive)          // "Alive" -> .alive (con lowercased)
    XCTAssertEqual(domain.episodeIds, [1, 2])      // URLs -> Ints
}

func testStatusFallsBackToUnknown() {
    XCTAssertEqual(CharacterStatus(rawValue: "weird") ?? .unknown, .unknown)
}
```

El mapper es un candidato ideal para pruebas unitarias: es una función pura, sin dependencias,
con lógica de transformación real (extraer el número de una URL, normalizar mayúsculas, caer a
un valor por defecto). Máximo valor por el mínimo esfuerzo.

---

## 7. Pruebas asíncronas

### Con async/await (la forma moderna)

```swift
@MainActor
func testLoadFirstPagePopulatesCharacters() async {
    await viewModel.loadFirstPage()
    XCTAssertEqual(viewModel.characters.count, 2)
}
```

Marcar el método `async` y usar `await`. XCTest lo espera solo. Es limpio y no hay riesgo de
timeouts arbitrarios.

### Por qué el @MainActor en las pruebas

Los ViewModels están marcados `@MainActor`, así que **cualquier código que los toque tiene que
estar en el mismo contexto de aislamiento**. Sin el `@MainActor` en el método de prueba, el
compilador no deja acceder a `viewModel.characters`.

Es una consecuencia directa del modelo de concurrencia: el aislamiento se propaga a quien
consume.

### Con XCTestExpectation (la forma vieja)

```swift
func testConCallback() {
    let expectation = expectation(description: "carga")
    servicio.cargar { resultado in
        XCTAssertNotNil(resultado)
        expectation.fulfill()
    }
    wait(for: [expectation], timeout: 5)
}
```

Sigue siendo necesaria para APIs basadas en callbacks o para verificar publishers de Combine.
Conviene saber que existe, pero con async/await se usa mucho menos.

### La trampa

Probar código con `Task.sleep` o esperas de tiempo real hace las pruebas **lentas y frágiles**.
Si necesitas controlar el tiempo, se inyecta un scheduler falso. Es la razón por la que el
`debounce` de la búsqueda no está cubierto por pruebas en este proyecto: probarlo bien
requeriría inyectar el scheduler de Combine en lugar de usar `DispatchQueue.main` directamente.

Esa es una respuesta buena si preguntan por qué no está probado:

> "El `debounce` de la búsqueda no está probado porque el scheduler está fijo a
> `DispatchQueue.main` dentro del ViewModel. Para probarlo bien inyectaría el scheduler como
> dependencia y usaría uno de prueba que me deje avanzar el tiempo virtualmente, en lugar de
> esperar 400 milisegundos reales en cada corrida. Es una refactorización pequeña y es lo que
> haría si esa lógica creciera."

---

## 8. Pruebas de interfaz

### Qué son

Manejan la app **de verdad**, como un usuario: tocan, escriben, hacen scroll. Corren en un
proceso separado y solo pueden interactuar a través de la interfaz.

### En este proyecto

```swift
// RickAndMortyUITests/RickAndMortyUITests.swift:10
@MainActor
func testCharactersListLoadsAndOpensDetail() throws {
    let app = XCUIApplication()
    app.launch()

    XCTAssertTrue(
        app.navigationBars["Personajes"].waitForExistence(timeout: 15),
        "No apareció la pantalla de Personajes"
    )

    let firstCell = app.cells.firstMatch
    XCTAssertTrue(firstCell.waitForExistence(timeout: 20), "No se cargó la lista de personajes")
    firstCell.tap()

    XCTAssertTrue(
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Episodios'")).firstMatch.waitForExistence(timeout: 20),
        "No se abrió el detalle del personaje"
    )
}
```

Lo que hay que saber explicar:

- **`waitForExistence(timeout:)`** en lugar de `exists`. Es la diferencia entre una prueba de
  UI estable y una que falla al azar: la app es asíncrona, así que hay que **esperar** a que el
  elemento aparezca, no verificar si ya está.
- **Los timeouts generosos (15 y 20 segundos)** son deliberados: esta prueba **le pega a la API
  real**, así que depende de la red.
- **Los mensajes de fallo** ("No se cargó la lista de personajes"). Cuando una prueba de UI
  falla en CI, ese mensaje es lo único que tienes para diagnosticar.
- **`NSPredicate(format: "label BEGINSWITH 'Episodios'")`** porque el texto real es
  "Episodios (51)" y el número varía por personaje. Buscar por prefijo lo hace robusto.

```swift
// RickAndMortyUITests/RickAndMortyUITests.swift:33
func testTabsExist() throws {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Personajes"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.tabBars.buttons["Favoritos"].exists)
    XCTAssertTrue(app.tabBars.buttons["Mapa"].exists)
}
```

Prueba de humo: verifica que la estructura de navegación existe. Barata y detecta roturas
graves de inmediato.

### La conexión con la accesibilidad

Los `accessibilityLabel` que se pusieron para VoiceOver son **los mismos identificadores** que
usan las pruebas de UI para encontrar elementos. Es un beneficio doble que vale la pena
mencionar: trabajar la accesibilidad hace la app testeable.

### La limitación honesta

> "Estas pruebas de UI dependen de la API real, así que son más pruebas de integración de punta
> a punta que pruebas de interfaz puras. Eso las hace útiles como verificación de que todo el
> sistema está conectado, pero también las hace lentas y sensibles a la red, que es justo lo
> que no quieres en integración continua. La mejora sería lanzar la app con un argumento de
> lanzamiento tipo `--uitesting` que registre un repositorio en memoria con datos fijos, para
> que la prueba sea determinista y rápida."

Esa respuesta es fuerte: reconoce la limitación con precisión y da la solución concreta.

---

## 9. Qué falta por probar

Si te preguntan por cobertura, es mejor tener el mapa claro que decir "está bien cubierto".

| Componente | Estado | Comentario |
| --- | --- | --- |
| `CharactersViewModel` | probado | carga, error, paginación |
| `CharacterDetailViewModel` | probado | favoritos y episodios vistos |
| Mappers | probado | transformación y respaldo a `.unknown` |
| `FavoritesViewModel` | sin probar | requiere doble del autenticador biométrico |
| `MapViewModel` | sin probar | lógica simple, similar a la de personajes |
| `RickAndMortyAPIClient` | sin probar | requiere `URLProtocol` falso |
| `CoreDataCharacterStore` | sin probar | requiere stack en memoria |
| `ImageLoader` | sin probar | concurrencia y caché |

### Las dos que son fáciles y de alto valor

**`FavoritesViewModel`** solo necesita que `BiometricAuthenticator` sea un protocolo en lugar
de una clase concreta:

```swift
// hoy:
private let biometric: BiometricAuthenticator     // clase concreta

// probable:
protocol BiometricAuthenticating { func authenticate(reason: String) async -> Bool }
private let biometric: BiometricAuthenticating
```

Con ese cambio se podría probar el flujo de desbloqueo exitoso y fallido sin biometría real.

**`CoreDataCharacterStore`** ya tiene la puerta abierta:

```swift
// RickAndMorty/Persistence.swift:8
init(inMemory: Bool = false) { ... }
```

`PersistenceController(inMemory: true)` crea un stack que no toca disco. Se puede probar upsert,
favoritos y episodios vistos con base limpia en cada prueba. **Ya está preparado, solo faltan
las pruebas.**

### La frase

> "Las pruebas unitarias cubren los ViewModels principales y los mappers, que es donde está la
> lógica que se puede equivocar. Lo que falta lo tengo mapeado: `FavoritesViewModel` necesita
> que el autenticador biométrico sea un protocolo para poder inyectar un doble, y el store de
> Core Data ya tiene un inicializador `inMemory` justamente para probarse sin tocar disco; ahí
> solo faltan las pruebas. El cliente de API se probaría con un `URLProtocol` personalizado que
> devuelva JSON fijo, sin red."

---

## 10. Linter y calidad

```yaml
# .swiftlint.yml
disabled_rules:
  - trailing_whitespace
  - todo

opt_in_rules:
  - empty_count
  - closure_spacing
  - operator_usage_whitespace

line_length:
  warning: 140
  error: 220
```

**SwiftLint** es un analizador estático: revisa estilo y detecta patrones problemáticos sin
ejecutar el código.

Lo que hay que poder defender de esta configuración:

- **`empty_count`** activada: obliga a `array.isEmpty` en vez de `array.count == 0`. No es
  cosmético: `isEmpty` es O(1) garantizado en cualquier colección, `count` puede ser O(n) en
  colecciones no indexadas.
- **`line_length` en 140** en lugar del default de 120: es una decisión consciente, porque las
  firmas de Swift con async, throws y varios parámetros con nombre son largas por naturaleza.
- **`todo` desactivada**: los TODO no deben romper la compilación durante el desarrollo.
- **`type_body_length` y `file_length`** configuradas: son las reglas que impiden que vuelva a
  aparecer un Massive View Controller sin que nadie se dé cuenta.

> "Uso SwiftLint para mantener el estilo consistente y detectar problemas de forma automática.
> Ajusté la longitud de línea a 140 porque las firmas de Swift con `async throws` y parámetros
> nombrados son largas, y activé reglas opcionales como `empty_count`, que obliga a usar
> `isEmpty` en lugar de comparar `count` contra cero, porque `isEmpty` es O(1) garantizado. Las
> reglas de longitud de archivo y de tipo son las que evitan que una clase crezca sin control
> sin que nadie lo note en la revisión."

---

[Anterior: 07 - Red y persistencia](07-red-y-persistencia.md) | [Siguiente: 09 - Recorrido del código](09-recorrido-del-codigo.md) | [Índice](README.md)
