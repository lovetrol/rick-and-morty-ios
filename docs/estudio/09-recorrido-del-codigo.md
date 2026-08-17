# 09 - Recorrido del código, archivo por archivo

[Volver al índice](README.md)

Para cada archivo: qué hace, qué conceptos contiene y qué te pueden preguntar de él.

La forma de usar este documento es abrir el archivo real al lado y leer la sección. Si te
preguntan "explícame este script", esto es el guion.

---

## Índice

**Arranque**
- [RickAndMortyApp.swift](#rickandmortyappswift)
- [ContentView.swift](#contentviewswift)
- [Persistence.swift](#persistenceswift)

**Domain/**
- [Models.swift](#domainmodelsswift)
- [CharacterRepository.swift](#domaincharacterrepositoryswift)
- [UseCases.swift](#domainusecasesswift)

**Data/**
- [DTOs.swift](#datadtosswift)
- [Mappers.swift](#datamappersswift)
- [RickAndMortyAPIClient.swift](#datarickandmortyapiclientswift)
- [CoreDataCharacterStore.swift](#datacoredatacharacterstoreswift)
- [CharacterRepositoryImpl.swift](#datacharacterrepositoryimplswift)
- [BiometricAuthenticator.swift](#databiometricauthenticatorswift)

**DI/**
- [AppAssembly.swift](#diappassemblyswift)
- [DIContainer.swift](#didicontainerswift)

**Presentation/**
- [CharactersViewModel.swift](#presentationcharactersviewmodelswift)
- [CharactersView.swift](#presentationcharactersviewswift)
- [CharacterDetailViewModel.swift](#presentationcharacterdetailviewmodelswift)
- [CharacterDetailView.swift](#presentationcharacterdetailviewswift)
- [FavoritesViewModel.swift](#presentationfavoritesviewmodelswift)
- [FavoritesView.swift](#presentationfavoritesviewswift)
- [MapViewModel.swift](#presentationmapviewmodelswift)
- [CharactersMapView.swift](#presentationcharactersmapviewswift)
- [SimulatedLocation.swift](#presentationsimulatedlocationswift)
- [SplashView.swift](#presentationsplashviewswift)

**Core/**
- [AppLogger.swift](#coreapploggerswift)
- [CachedAsyncImage.swift](#corecachedasyncimageswift)
- [GIFImage.swift](#coregifimageswift)

**Tests**
- [RickAndMortyTests.swift](#rickandmortyteststestsswift)
- [RickAndMortyUITests.swift](#rickandmortyuitestsswift)

---

# Arranque

## RickAndMortyApp.swift

**10 líneas. Es el punto de entrada.**

```swift
@main
struct RickAndMortyApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}
```

**Conceptos**: `@main`, protocolo `App`, `Scene`, `WindowGroup`.

**Qué pueden preguntar:**

- *"¿Qué hace `@main`?"* — Marca el punto de entrada de la app. Sustituye al `AppDelegate` y
  al `main.swift` de UIKit. Solo puede haber uno en todo el proyecto.
- *"¿Qué es un `Scene`?"* — Una unidad de interfaz que el sistema puede presentar. En iPhone
  normalmente hay una; en iPad o macOS pueden ser varias ventanas de la misma app.
- *"¿Qué es `WindowGroup`?"* — Una escena que puede tener múltiples ventanas idénticas. En iOS
  es una sola; en iPadOS soporta multi-ventana.
- *"¿Dónde está el `AppDelegate`?"* — No hay. Si se necesitara (notificaciones push, por
  ejemplo) se agrega con `@UIApplicationDelegateAdaptor`.

---

## ContentView.swift

**41 líneas. La raíz visual: splash encima del TabView.**

```swift
struct ContentView: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            MainTabView()
            if showSplash {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.6)) { showSplash = false }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
    }
}
```

**Conceptos**: `@State`, `ZStack`, `zIndex`, `transition`, `withAnimation`, `TabView`,
`tabItem`, closure como callback.

**Qué pueden preguntar:**

- *"¿Por qué `ZStack` y no mostrar una vista u otra?"* — Porque con `ZStack` la app **ya está
  montada por debajo** mientras el splash está encima. Cuando el splash se desvanece, no hay
  salto ni pantalla en blanco: la lista ya está ahí. Si fuera un `if/else`, `MainTabView` se
  construiría en el momento de la transición y se vería el arranque.
- *"¿Qué hace `zIndex(1)`?"* — Fuerza al splash a quedar por encima. En un `ZStack` el orden
  natural es el de declaración, pero `zIndex` lo hace explícito y sobrevive a cambios de orden.
- *"¿Cómo se comunica el splash con esta vista?"* — Con una closure. `SplashView` recibe
  `onFinish` y la ejecuta cuando termina. El splash no sabe qué pasa después: solo avisa. Es
  delegación de comportamiento.
- *"¿Por qué `withAnimation` y no `.animation()`?"* — Porque `withAnimation` anima **el cambio
  de estado**, que es lo correcto. El modificador `.animation()` sin valor asociado está
  deprecado justo por ser ambiguo sobre qué anima.

---

## Persistence.swift

**21 líneas. El stack de Core Data.**

**Conceptos**: `NSPersistentContainer`, `loadPersistentStores`, `viewContext`, merge policy,
singleton, inicializador con parámetro por defecto.

**Qué pueden preguntar:**

- *"¿Qué hace `inMemory: true`?"* — Apunta el store a `/dev/null`, así que se crea un stack
  completo que no persiste nada. Es el patrón estándar para pruebas y previews: base limpia en
  cada ejecución.
- *"¿Por qué `fatalError` si falla la carga?"* — Si el stack de persistencia no carga, la app
  no puede funcionar. Es un error irrecuperable de configuración —modelo corrupto, migración
  fallida— y es mejor que truene en desarrollo que seguir con un estado inválido.
- *"¿Qué es `mergePolicy`?"* — Qué hacer cuando el mismo objeto cambió en dos contextos.
  `NSMergeByPropertyObjectTrumpMergePolicy` significa que gana el objeto en memoria, propiedad
  por propiedad. Sin política, un conflicto hace fallar el `save()`.
- *"¿`automaticallyMergesChangesFromParent`?"* — Que los cambios guardados en el contexto de
  fondo aparezcan solos en el `viewContext`. Sin esto, la interfaz no vería lo que escribió el
  fondo.

---

# Domain/

## Domain/Models.swift

**42 líneas. Los modelos de negocio. El centro de la arquitectura.**

**Conceptos**: struct como tipo de valor, `let` para inmutabilidad, `Identifiable`, `Equatable`,
`Hashable`, `Sendable`, enum con raw value, `CaseIterable`, propiedad calculada, genéricos con
restricción.

**Qué pueden preguntar:**

- *"¿Por qué struct y no clase?"* — Es un modelo de datos puro. Como tipo de valor se copia, así
  que ninguna capa puede modificar el modelo de otra sin que se entere. Además no necesita
  identidad ni herencia, y al no ser tipo de referencia no pasa por ARC.
- *"¿Por qué todas las propiedades son `let`?"* — Inmutabilidad total. Un `Character` que sale
  del repositorio no se puede alterar. Si hay que cambiar algo, se construye uno nuevo, y eso
  hace el flujo de datos trazable.
- *"¿Por qué `Identifiable`?"* — Para que `ForEach` sepa qué fila es cuál sin pasarle `id:`
  manualmente, y pueda animar inserciones correctamente.
- *"¿Por qué `Hashable`?"* — Lo exige `NavigationLink(value:)` y `.navigationDestination(for:)`:
  el valor se mete en la ruta de navegación y tiene que ser hashable.
- *"¿Por qué `Episode.watched` es `var` si todo lo demás es `let`?"* — Porque es el único campo
  que la app modifica localmente, cuando el usuario marca un episodio como visto. Se ve en
  `CharacterDetailViewModel.swift:63`: `episodes[index].watched = newValue`.
- *"¿Qué es `Page<Item: Sendable>`?"* — Un tipo genérico que modela una página de resultados.
  Hoy solo se usa como `Page<Character>`, pero paginar episodios o ubicaciones no requeriría
  duplicar la estructura. La restricción `Sendable` obliga a que el contenido sea seguro entre
  hilos.
- *"¿Por qué `var label` dentro del enum?"* — Mantiene la traducción a español pegada al modelo,
  en un solo lugar. Si estuviera en la vista, habría que repetirla en cada pantalla que muestre
  un estado.

---

## Domain/CharacterRepository.swift

**17 líneas. El protocolo más importante del proyecto.**

**Conceptos**: protocolo como contrato, inversión de dependencias, `async throws`, `Sendable`,
`AnyPublisher`.

**Qué pueden preguntar:**

- *"¿Por qué el protocolo está en Domain y la implementación en Data?"* — Esa es exactamente la
  inversión de dependencias. La capa de arriba define el contrato; la de abajo lo cumple. Si el
  protocolo viviera en `Data/`, el dominio dependería de la capa de datos y la inversión sería
  falsa.
- *"¿Por qué unos métodos son `async throws` y otros no?"* — Porque los remotos pueden fallar y
  tardan: red. Los locales leen Core Data de forma síncrona desde el `viewContext`, que ya está
  en el hilo principal. Es una distinción semántica: la firma comunica el costo de la operación.
- *"¿No es problema que el dominio importe Combine?"* — Sí, es la concesión conocida del diseño.
  Está solo por el tipo de retorno de `observeFavorites`. La alternativa purista sería
  `AsyncStream`, que es del lenguaje y no de un framework, y hoy sería la preferencia. Se dejó
  así porque `AnyPublisher` se integra directo con `assign(to: &$favorites)` en el ViewModel.
- *"¿Este protocolo cumple segregación de interfaces?"* — No. Tiene nueve métodos y mezcla tres
  responsabilidades: consulta remota, favoritos y episodios vistos. Se dividiría en tres. Ver
  [06 - Patrones y SOLID](06-patrones-y-solid.md#i--interface-segregation-segregación-de-interfaces).

---

## Domain/UseCases.swift

**79 líneas. Nueve casos de uso, uno por acción del negocio.**

**Conceptos**: struct sin estado, `callAsFunction`, inyección por constructor, parámetros con
valor por defecto.

**Qué pueden preguntar:**

- *"¿Para qué sirve un caso de uso si solo delega al repositorio?"* — Tres razones. Primero,
  documenta lo que la app puede hacer: abres el archivo y ves las capacidades del sistema.
  Segundo, el ViewModel recibe solo la operación que necesita en lugar del repositorio completo,
  lo que mitiga el problema de segregación de interfaces. Tercero, es el lugar natural donde
  crecería la lógica de negocio si apareciera: hoy `GetCharactersUseCase` delega, pero si mañana
  hubiera que filtrar, combinar dos fuentes o aplicar una regla, iría ahí sin tocar el ViewModel
  ni el repositorio.
- *"¿Es sobreingeniería?"* — Para una app de tres pantallas, es más indirección de la que
  estrictamente se necesita, y lo reconozco. El valor está en el crecimiento, no en el tamaño de
  hoy. Ver la respuesta completa en
  [04 - Arquitectura](04-arquitectura.md#9-trade-offs-honestos).
- *"¿Por qué struct y no clase?"* — No tienen estado propio, solo guardan una referencia al
  repositorio. Como structs son baratos de crear y no pasan por ARC.
- *"¿Qué es `callAsFunction`?"* — Permite invocar la instancia como si fuera una función. En el
  ViewModel se lee `try await getCharacters(page: 1)` en lugar de `getCharacters.execute(...)`.
  El caso de uso representa una acción, así que se lee mejor como verbo.

---

# Data/

## Data/DTOs.swift

**43 líneas. Los objetos que reflejan el JSON tal como llega.**

**Conceptos**: `Decodable`, `CodingKeys`, optionals para campos nulos, tipos anidados.

**Qué pueden preguntar:**

- *"¿Por qué `Decodable` y no `Codable`?"* — La app solo lee de la API, nunca escribe. `Codable`
  traería la mitad de codificación sin uso.
- *"¿Qué es `CodingKeys`?"* — Mapea nombres del JSON a nombres de Swift. La API manda `air_date`
  y el modelo lo quiere como `airDate`. Detalle: al declarar `CodingKeys` hay que listar
  **todas** las propiedades, no solo la renombrada.
- *"¿Por qué `next` y `prev` son optionals?"* — La API manda `null` en la primera y la última
  página. Y de ahí sale `hasNextPage: response.info.next != nil` en el repositorio.
- *"¿Por qué no usar el DTO directamente en la app?"* — Ver la respuesta completa en
  [06 - Patrones](06-patrones-y-solid.md#4-adapter--mapper). Resumen: el DTO es la forma del
  JSON, el modelo es la forma que le sirve a la app. Separarlos permite transformar en el mapeo
  y aísla de cambios del backend.

---

## Data/Mappers.swift

**26 líneas. La traducción de DTO a dominio.**

```swift
extension CharacterDTO {
    func toDomain() -> Character {
        Character(
            ...
            status: CharacterStatus(rawValue: status.lowercased()) ?? .unknown,
            episodeIds: episode.compactMap { urlString in
                Int(urlString.split(separator: "/").last.map(String.init) ?? "")
            }
        )
    }
}
```

**Conceptos**: extension, `init?(rawValue:)` fallible, `??`, `compactMap`, `split`, `map` sobre
optional.

**Qué pueden preguntar:**

- *"Explícame la línea de `episodeIds`."* — La API manda las URLs completas de los episodios
  (`"https://.../episode/1"`). Se parte por `/`, se toma el último segmento —que es un optional
  porque el arreglo podría estar vacío—, se convierte a `String`, se aterriza con `?? ""` y se
  intenta convertir a `Int`. Como `Int(...)` devuelve optional, se usa `compactMap` en lugar de
  `map`: si una URL viniera malformada, ese elemento simplemente no entra al arreglo, en lugar
  de tronar o meter un nil.
- *"¿Por qué `?? .unknown` en el status?"* — `init?(rawValue:)` es fallible. Si el backend
  agregara un estado nuevo, sin el respaldo la app tronaría al decodificar. Es defensa contra
  cambios del servidor.
- *"¿Por qué `.lowercased()`?"* — La API manda `"Alive"` con mayúscula y los casos del enum son
  minúsculas. Normalizar antes de mapear evita que el `rawValue` falle por eso.
- *"¿Por qué el mapper es una extensión y no un método del DTO?"* — Separación de
  responsabilidades: el DTO solo describe la forma del JSON, el mapeo es otra responsabilidad y
  vive en su propio archivo.

---

## Data/RickAndMortyAPIClient.swift

**97 líneas. El cliente de red.**

**Conceptos**: enum de errores con valores asociados, `LocalizedError`, protocolo para
testabilidad, `URLSession` con async/await, `URLComponents`, generics con restricción,
`do-catch` con patrones y `where`, `HTTPURLResponse`, validación de status, `os.Logger`.

**Qué pueden preguntar:**

- *"Recórreme el método `get`."* — Ver el desglose de cinco pasos en
  [07 - Red y persistencia](07-red-y-persistencia.md#1-urlsession).
- *"¿Por qué es genérico?"* — Una sola función hace petición, validación, manejo de errores y
  decodificación, y sirve para cualquier respuesta. El tipo lo infiere el compilador del lado
  izquierdo de la asignación. Sin generics habría que duplicar todo ese código por cada endpoint.
- *"¿Por qué el 404 se traduce a lista vacía?"* — La API responde 404 cuando ningún personaje
  coincide con los filtros. Eso no es un error para la app, es una búsqueda sin resultados. Si
  se propagara, el usuario vería una pantalla de error al buscar algo inexistente.
- *"¿Por qué `getEpisodes` tiene un caso especial para un solo id?"* — Porque el endpoint de la
  API devuelve **un objeto** cuando le pides un id y **un arreglo** cuando le pides varios. Es
  una inconsistencia del backend, y el cliente la absorbe para que las capas de arriba siempre
  reciban `[EpisodeDTO]`.
- *"¿Por qué `catch let error as APIError { throw error }`?"* — Para re-lanzar sin envolver los
  errores que ya son del dominio de la app. Sin eso, un `APIError.requestFailed(404)` lanzado
  adentro podría quedar atrapado por un catch más genérico y perder su tipo.
- *"¿Por qué se inyecta la `URLSession`?"* — Testabilidad: en una prueba se le puede pasar una
  sesión con `URLProtocol` falso. El valor por defecto `.shared` hace que en producción no
  cueste verbosidad.
- *"¿Qué es `privacy: .public` en el log?"* — `os.Logger` **redacta por defecto** los valores
  interpolados en los logs del sistema, para no filtrar información sensible. Marcar `.public`
  es una decisión explícita; aquí es correcta porque es una URL pública sin credenciales.

---

## Data/CoreDataCharacterStore.swift

**154 líneas. La fuente de datos local. El archivo más denso de la capa de datos.**

**Conceptos**: dos contextos de Core Data, `perform` vs `performAndWait`, upsert,
`NSPredicate`, `NSSortDescriptor`, `fetchLimit`, publisher desde `NotificationCenter`,
`Deferred`, `Just`, `merge`, `eraseToAnyPublisher`, `@unchecked Sendable`, extension para mapear
entidad a dominio.

**Qué pueden preguntar:**

- *"¿Por qué dos contextos?"* — El `viewContext` está atado al hilo principal y es el que lee la
  interfaz; el de fondo es para las escrituras de caché durante la paginación. Resolvió un
  problema concreto: cuando las escrituras corrían en el `viewContext`, bloqueaban el hilo
  principal lo suficiente para que las miniaturas no terminaran de pintarse hasta que el usuario
  se movía.
- *"¿`perform` o `performAndWait`?"* — `perform` encola y regresa de inmediato: se usa para las
  escrituras de caché, que no bloquean el retorno. `performAndWait` espera: se usa para las
  lecturas, porque el llamador necesita el resultado ahí mismo.
- *"¿Qué es upsert y por qué `isFavorite: nil`?"* — Upsert es update-o-insert. El `nil` en las
  actualizaciones significa "no toques ese campo": sin eso, recargar la lista **borraría los
  favoritos del usuario**, porque el personaje que llega de la API no trae esa información. Es
  un bug clásico de caché, evitado a propósito.
- *"Explícame `favoritesPublisher`."* — Convierte Core Data en algo observable. `Deferred` +
  `Just` emite el estado actual al suscribirse (diferido para que lea el valor fresco, no uno
  capturado al construir el publisher); el publisher de `NotificationCenter` escucha cada
  guardado del contexto y vuelve a leer; `merge` los une; `receive(on: .main)` garantiza que
  lleguen en el hilo principal; y `eraseToAnyPublisher` oculta el tipo interno de la cadena.
- *"¿Por qué `@unchecked Sendable`?"* — Tiene estado mutable que el compilador no puede
  verificar, pero la seguridad la da Core Data: todo acceso pasa por `perform` o
  `performAndWait`, y cada contexto serializa el trabajo en su propia cola.
- *"¿Por qué `episodeIds` se guarda como string separado por comas?"* — Core Data no tiene un
  tipo nativo para arreglos de enteros sin usar transformables o una entidad relacionada. Para
  una lista corta de IDs, serializarlos como texto es más simple y suficiente. Un modelo más
  formal usaría una relación a una entidad de episodios.
- *"¿Y `NSFetchedResultsController`?"* — Es la herramienta nativa para observar cambios, y da
  además granularidad (qué fila se insertó, cuál se movió) para animar. Está pensada para
  `UITableView`; en SwiftUI el equivalente es `@FetchRequest`. La solución con
  `NotificationCenter` es más simple y suficiente para una lista de favoritos, que es corta y se
  repinta completa sin costo.

---

## Data/CharacterRepositoryImpl.swift

**64 líneas. La implementación del repositorio: donde se decide de dónde salen los datos.**

**Conceptos**: patrón Repository, patrón Facade, inyección por constructor, coordinación de dos
fuentes, `MARK:` para organizar.

**Qué pueden preguntar:**

- *"¿Qué hace este archivo?"* — Implementa el protocolo del dominio y decide, para cada
  operación, si los datos vienen de la API, de Core Data, o de la combinación de ambos.
- *"¿Por qué `store.upsert(items)` no lleva `await`?"* — Porque el cacheo no debe bloquear el
  retorno. El usuario ve los personajes en cuanto llegan de la red; el guardado local corre en
  un contexto de fondo. Es intencional.
- *"Explícame `getEpisodes`."* — Es el mejor ejemplo de por qué existe esta capa. Lee de Core
  Data qué episodios están marcados como vistos, pide los episodios a la API, mapea a dominio y
  **fusiona** las dos fuentes: el contenido viene del servidor, el estado de visto solo existe
  en el dispositivo. Ninguna de las dos fuentes puede producir sola el `Episode` completo.
- *"¿Por qué recibe `RickAndMortyAPI` (protocolo) pero `CoreDataCharacterStore` (clase
  concreta)?"* — Es una inconsistencia real del diseño. Lo correcto sería que el store también
  fuera un protocolo, para poder sustituirlo en pruebas. La justificación práctica es que el
  store ya se puede sustituir por otra vía, con `PersistenceController(inMemory: true)`, pero
  extraer un protocolo sería más limpio.

Ese último punto es bueno mencionarlo por iniciativa propia: señalar una inconsistencia de tu
propio código antes de que te la señalen demuestra que lo revisaste con criterio.

---

## Data/BiometricAuthenticator.swift

**27 líneas. Face ID / Touch ID.**

**Conceptos**: `LocalAuthentication`, `LAContext`, `LAPolicy`, `withCheckedContinuation`,
puente de callback a async, parámetro `inout` con `&error`.

**Qué pueden preguntar:**

- *"¿Cómo funciona la biometría?"* — Se crea un `LAContext`, se comprueba si hay biometría
  disponible con `canEvaluatePolicy` y se elige la política: solo biometría si está disponible,
  o biometría con respaldo al código del dispositivo si no. Después se evalúa y se devuelve el
  resultado.
- *"¿La app recibe la huella o el rostro?"* — **No.** Todo el procesamiento ocurre en el Secure
  Enclave, un coprocesador aislado. `LocalAuthentication` solo devuelve un booleano. Eso es lo
  que hace seguro el modelo: no hay dato biométrico que la app pueda filtrar porque nunca lo
  recibe.
- *"¿Qué es `withCheckedContinuation`?"* — El puente entre una API de callbacks y async/await.
  `LocalAuthentication` no tiene versión asíncrona, así que la continuation pausa la función
  `async`, guarda el punto donde iba, y `resume` la reanuda cuando llega el callback. La versión
  `checked` verifica en ejecución que `resume` se llame exactamente una vez.
- *"¿Por qué el respaldo al código del dispositivo?"* — Sin él, un dispositivo sin Face ID
  configurado dejaría al usuario sin forma de acceder a sus favoritos.
- *"¿Qué mejorarías?"* — Que fuera un protocolo en lugar de una clase concreta, para poder
  inyectar un doble y probar `FavoritesViewModel`. Es la refactorización de mayor valor
  pendiente en pruebas.

---

# DI/

## DI/AppAssembly.swift

**57 líneas. El registro de dependencias. La raíz de composición.**

**Conceptos**: Swinject, `Assembly`, `Container`, `register`, `resolver`, `inObjectScope`,
factory diferida.

**Qué pueden preguntar:**

- *"¿Qué es este archivo?"* — La raíz de composición: el único lugar de la app que sabe qué
  implementación concreta va para cada protocolo, y cómo se construye cada objeto. Ninguna otra
  parte lo sabe.
- *"¿Cuál es la línea más importante?"* — `container.register(CharacterRepository.self) { CharacterRepositoryImpl(...) }`.
  Ahí es donde el protocolo del dominio se ata a la implementación de datos, y donde la
  inversión de dependencias se materializa en tiempo de ejecución.
- *"¿Por qué unos tienen `.inObjectScope(.container)` y otros no?"* — Singleton para lo que
  tiene estado o recursos compartidos: el contenedor de Core Data, el store, el cliente de API
  con su sesión y caché, y el repositorio. Los casos de uso van en el scope por defecto porque
  son structs sin estado, baratos de crear y sin nada que compartir.
- *"¿Por qué `Assembly` y no registrar todo suelto?"* — Los `Assembly` se componen: hoy hay uno,
  pero si la app creciera podría haber `NetworkAssembly`, `PersistenceAssembly` y uno por
  feature, agrupados por el `Assembler`.
- *"¿Y los force unwrap del `resolve`?"* — Si una dependencia no resuelve es porque olvidé
  registrarla: un error de configuración mío, no una condición de ejecución. Es preferible que
  truene de inmediato en desarrollo a que la app siga con un estado inválido.

---

## DI/DIContainer.swift

**18 líneas. El punto de acceso al contenedor.**

**Conceptos**: singleton con `private init`, `Assembler`, método genérico, metatipo
(`Service.Type`), `fatalError` como contrato, `@unchecked Sendable`.

**Qué pueden preguntar:**

- *"¿Por qué `private init`?"* — Es lo que fuerza el singleton de verdad. Sin él, cualquiera
  podría hacer `DIContainer()` y tener un segundo contenedor con su propio grafo.
- *"¿Qué es `Service.Type`?"* — Un metatipo: el tipo del tipo. Permite pasar
  `GetCharactersUseCase.self` como argumento, y por eso el retorno puede ser `Service` ya tipado,
  sin castear en el sitio de llamada.
- *"¿No es esto un Service Locator?"* — Sí, y hay que decirlo. La crítica y su respuesta
  completa están en
  [05 - Inyección de dependencias](05-inyeccion-dependencias.md#8-service-locator-vs-di-la-crítica-honesta).

---

# Presentation/

## Presentation/CharactersViewModel.swift

**104 líneas. El ViewModel más completo del proyecto. Prepárate para que te pidan explicarlo
línea por línea.**

**Conceptos**: `@MainActor`, `ObservableObject`, `@Published`, `private(set)`, Combine con
`debounce`, `[weak self]`, `AnyCancellable`, `async/await`, `guard` de idempotencia, paginación,
prefetch, propiedad calculada.

**Qué pueden preguntar:**

- *"¿Por qué `@MainActor`?"* — Publica estado que la vista observa; cualquier cambio en un
  `@Published` dispara un redibujo, que tiene que ocurrir en el hilo principal. Marcando la clase
  entera me ahorro envolver cada asignación en un salto manual al main, y el compilador lo
  verifica en compilación en lugar de que aparezca como crash intermitente.
- *"¿Por qué `final`?"* — No está diseñada para heredarse, y permite despacho estático.
- *"¿Por qué `isLoading` e `isLoadingMore` separados?"* — Son dos estados visuales distintos: la
  carga inicial muestra el esqueleto de la lista completa, la paginación muestra un spinner en
  el pie. Con una sola bandera no podrías distinguirlos.
- *"¿Por qué `endReached` es `private(set)`?"* — La vista necesita leerlo para decidir qué pinta
  el pie de lista, pero solo el ViewModel decide cuándo se acabaron las páginas.
- *"Explícame `observeSearch`."* — Ver el desglose operador por operador en
  [02 - Concurrencia](02-concurrencia.md#11-combine). Resumen: `$query` es el publisher de la
  propiedad, `dropFirst` ignora el valor inicial para no buscar al arrancar, `debounce(400ms)`
  espera a que el usuario deje de teclear, `removeDuplicates` evita repetir la misma búsqueda,
  `sink` con `[weak self]` para no crear un ciclo, y `store(in:)` guarda el `AnyCancellable`
  sin el cual la suscripción moriría de inmediato.
- *"¿Por qué el `guard` en `onAppearLoad`?"* — Para hacerlo idempotente. `.task` puede
  dispararse más de una vez, por ejemplo al volver a la pestaña, y no quiero repetir la petición
  si ya hay datos.
- *"¿Por qué el `guard` de tres condiciones en `loadNextPage`?"* — Evita una condición de carrera
  lógica: sin él, el scroll rápido podría disparar la paginación varias veces y duplicar filas.
- *"Explícame `loadNextPageIfNeeded`."* — Es prefetch. Cuando aparece una fila, comprueba si está
  entre las últimas cinco; si sí, pide la siguiente página. Así el contenido llega **antes** de
  que el usuario toque el final, y no percibe una pausa.
- *"¿Qué hace `characters = reset ? result.items : characters + result.items`?"* — Un solo método
  sirve para la primera carga y para la paginación: si es reset, reemplaza; si no, concatena.
- *"¿Por qué el prefetch de imágenes está aquí y no en la vista?"* — Porque el ViewModel es quien
  sabe qué personajes acaban de llegar. Hacerlo en la vista implicaría atarlo al ciclo de vida de
  las celdas, que es justo lo que se quería evitar.
- *"¿Por qué el `catch` traduce el error a string?"* — Porque el ViewModel es la capa que sabe
  qué mostrarle al usuario. Las capas de abajo propagan tipos de error; la presentación decide el
  mensaje.

---

## Presentation/CharactersView.swift

**232 líneas. La pantalla principal. El archivo más grande del proyecto.**

**Conceptos**: `@StateObject` con inicialización manual, `@State`, `NavigationStack`,
`.searchable`, `.toolbar`, `.sheet`, `.navigationDestination`, `.task`, `.refreshable`,
`@ViewBuilder`, `List`, `ForEach`, `ContentUnavailableView`, `.redacted`, animación
personalizada, `@Binding`, `Picker` con tag, accesibilidad, extensión privada.

**Qué pueden preguntar:**

- *"¿Por qué `_viewModel = StateObject(wrappedValue:)` en el `init`?"* — Es la única forma de
  inicializar un `@StateObject` con una dependencia inyectada desde fuera. `_viewModel` es el
  wrapper en sí, no el valor. Y `wrappedValue` recibe una autoclosure, así que aunque el `init`
  de la vista corra muchas veces, el ViewModel se construye una sola.
- *"¿Por qué `@StateObject` y no `@ObservedObject`?"* — Ver
  [03 - SwiftUI](03-swiftui.md#5-stateobject-vs-observedobject). Con `@ObservedObject` se
  crearía un ViewModel nuevo en cada reconstrucción de la vista, se relanzaría la petición y la
  lista se reiniciaría.
- *"¿Por qué `content` es `@ViewBuilder`?"* — Porque devuelve tipos distintos según la
  condición: `skeletonList`, `ContentUnavailableView` o `List`. Sin el atributo no compila.
- *"Explícame el pie de lista."* — Ver
  [03 - SwiftUI](03-swiftui.md#el-pie-de-lista-de-este-proyecto). Dos funciones: comunicar
  visualmente que quedan páginas, y seguir pidiendo la siguiente mientras esté en pantalla, con
  un bucle cooperativo que revisa `Task.isCancelled`.
- *"¿Por qué un `InlineSpinner` propio en vez de `ProgressView`?"* — Porque `ProgressView` dentro
  de una `List` que se re-renderiza durante la paginación a veces deja de animar. El spinner
  propio con `rotationEffect` y `repeatForever` siempre gira.
- *"¿Qué hace `.redacted(reason: .placeholder)`?"* — Muestra la vista atenuada, con el contenido
  en gris. Se usa con un `Character.placeholder` para el esqueleto de carga. Es mejor que un
  spinner centrado porque anticipa la estructura y la transición al contenido real no cambia el
  layout.
- *"¿Por qué `Character.placeholder` está en una extensión `private`?"* — Porque es un detalle
  de presentación de esta pantalla. Marcarla `private` evita contaminar el modelo de dominio con
  algo que no le pertenece.
- *"¿Qué hace `.tag(CharacterStatus?.some(value))`?"* — El picker maneja un valor optional para
  poder representar "Todos" como `nil`. Los tags tienen que ser del mismo tipo que la selección,
  así que hay que escribir explícitamente `CharacterStatus?.none` y `CharacterStatus?.some(value)`.
  Es una de las sutilezas menos obvias de SwiftUI.

---

## Presentation/CharacterDetailViewModel.swift

**66 líneas. El ViewModel del detalle.**

**Conceptos**: cuatro casos de uso inyectados, estado inmutable inyectado (`let character`),
actualización local de un elemento del arreglo.

**Qué pueden preguntar:**

- *"¿Por qué `character` es `let` y no `@Published`?"* — Porque el personaje llega ya cargado
  desde la navegación y no cambia. Solo cambian los episodios y el estado de favorito, y esos sí
  son `@Published`.
- *"Explícame `toggleWatched`."* — Escribe en el repositorio y **además** actualiza el elemento
  local del arreglo, buscándolo por índice. Sin esa segunda parte la interfaz no reflejaría el
  cambio hasta recargar. Es actualización optimista de la interfaz.
- *"¿Por qué `toggleFavorite` vuelve a consultar `isFavoriteUseCase`?"* — Para leer el estado
  real después de escribir, en lugar de asumir que se invirtió. Es más seguro, aunque implica una
  consulta extra. Una alternativa sería suscribirse al mismo publisher que usa la pantalla de
  favoritos, y así quedaría consistente por diseño.
- *"¿Cuatro dependencias no son muchas?"* — Es la señal de que esta pantalla hace cuatro cosas:
  cargar episodios, consultar favorito, alternar favorito y marcar episodios vistos. El
  constructor lo documenta, que es justamente el valor de la inyección explícita.

---

## Presentation/CharacterDetailView.swift

**147 líneas. La pantalla de detalle.**

**Conceptos**: `@Environment(\.verticalSizeClass)`, layout adaptativo, `ScrollView`,
`NavigationLink` a mapa, `ProgressView` con valor, `toolbar`, `buttonStyle(.plain)`,
`contentShape`, accesibilidad con `accessibilityValue`.

**Qué pueden preguntar:**

- *"¿Cómo se adapta a horizontal?"* — Con `@Environment(\.verticalSizeClass)`. En `.compact`
  (horizontal en iPhone) la imagen va al lado de los datos en un `HStack`; en vertical va arriba
  en un `VStack`. Es adaptación por clase de tamaño, no por modelo de dispositivo, que es lo
  correcto: funciona igual en iPad, en Split View y en cualquier tamaño futuro.
- *"¿Qué hace `.contentShape(Rectangle())`?"* — Define el área tocable. Sin él, en un `HStack`
  con un `Spacer` el espacio vacío no responde al toque, y el usuario tendría que atinarle
  exactamente al texto o al ícono.
- *"¿Por qué `.buttonStyle(.plain)`?"* — Para que el botón no herede el estilo por defecto, que
  pinta todo de azul. La fila del episodio debe verse como una fila, no como un enlace.
- *"¿Qué hace `ProgressView(value:total:)`?"* — La barra de progreso de episodios vistos. El
  `max(total, 1)` evita una división entre cero cuando la lista está vacía.
- *"¿Por qué `private var character: Character { viewModel.character }`?"* — Una propiedad
  calculada como atajo de lectura, para no escribir `viewModel.character` treinta veces en el
  `body`.

---

## Presentation/FavoritesViewModel.swift

**42 líneas. El ViewModel de favoritos: biometría más flujo reactivo.**

**Conceptos**: `async` sin `throws` (devuelve `Bool`), bandera de suscripción única,
`assign(to: &$favorites)`.

**Qué pueden preguntar:**

- *"¿Por qué la bandera `isObserving`?"* — Para no suscribirse dos veces si el usuario desbloquea
  más de una vez. Sin ella habría suscripciones duplicadas y la lista se actualizaría varias
  veces por cambio.
- *"¿Qué hace `assign(to: &$favorites)`?"* — Conecta el publisher directamente a la propiedad
  `@Published`. Esta variante con `&$` **gestiona la cancelación sola**, por eso aquí no hace
  falta guardar un `AnyCancellable` como en `CharactersViewModel`.
- *"¿Por qué `authenticate` devuelve `Bool` en vez de lanzar?"* — Porque un fallo de
  autenticación no es un error del sistema: es un resultado válido del flujo (el usuario canceló,
  o no lo reconoció). Modelar eso como excepción sería usar errores para control de flujo.
- *"¿Se puede probar esto?"* — Hoy no, porque `BiometricAuthenticator` es una clase concreta. Con
  un protocolo se podría inyectar un doble y probar los dos caminos. Es la refactorización
  pendiente de mayor valor.
- *"¿El desbloqueo persiste?"* — No: `isUnlocked` es estado del ViewModel, y el ViewModel vive
  mientras viva la vista. Es una decisión razonable para una pantalla protegida, aunque en una
  app real habría que definir explícitamente si se re-bloquea al salir a segundo plano.

---

## Presentation/FavoritesView.swift

**77 líneas. La pantalla de favoritos, con su estado bloqueado.**

**Conceptos**: `Group` para aplicar modificadores a una condición, `ContentUnavailableView`,
`buttonStyle(.borderedProminent)`, `.disabled` durante la autenticación, reutilización de
`CharacterRow`.

**Qué pueden preguntar:**

- *"¿Por qué `Group`?"* — Para poder aplicar `.navigationTitle` y `.navigationDestination` a
  cualquiera de las dos ramas del `if` sin repetirlos en cada una.
- *"¿Por qué se reutiliza `CharacterRow` de otro archivo?"* — Porque es la misma fila. Está
  declarada como `internal` en `CharactersView.swift:127` justamente para poder compartirla. Las
  vistas auxiliares que sí son privadas de esa pantalla (`InlineSpinner`, `CharacterFiltersView`)
  están marcadas `private`.
- *"¿Qué pasa si el usuario cancela la biometría?"* — `isUnlocked` queda en `false` y se muestra
  `authError` con un mensaje. El botón sigue disponible para reintentar.
- *"¿Por qué `.disabled(viewModel.isAuthenticating)`?"* — Para que el usuario no dispare varias
  solicitudes de Face ID seguidas mientras una está en curso.

---

## Presentation/MapViewModel.swift

**34 líneas. El ViewModel más simple. Buen candidato para que te pidan explicarlo rápido.**

**Qué pueden preguntar:**

- *"¿Por qué solo dos páginas?"* — Decisión de alcance: el mapa muestra una muestra
  representativa de personajes, no los ochocientos y pico de la API. Cargarlos todos serían
  decenas de peticiones y cientos de marcadores, que degradarían el rendimiento del mapa sin
  aportar nada.
- *"¿Se podrían pedir en paralelo?"* — Sí, y es la mejora que tengo identificada. Hoy son
  secuenciales porque la segunda depende de saber si existe (`hasNextPage`). Si asumiera que
  siempre hay dos, con `async let` bajarían en paralelo y el tiempo de carga se cortaría casi a
  la mitad.
- *"¿Por qué `guard characters.isEmpty else { return }`?"* — Idempotencia: el `.task` puede
  dispararse al volver a la pestaña y no tiene caso recargar.
- *"¿Reutiliza el mismo caso de uso que la lista?"* — Sí, `GetCharactersUseCase`. Es
  exactamente el argumento a favor de tener casos de uso: la misma operación de negocio, usada
  por dos pantallas distintas, sin duplicar nada.

---

## Presentation/SimulatedLocation.swift

**10 líneas. Genera coordenadas falsas pero deterministas.**

```swift
enum SimulatedLocation {
    static func coordinate(for characterId: Int) -> CLLocationCoordinate2D {
        let latitude = Double((characterId * 53) % 150) - 75
        let longitude = Double((characterId * 97) % 340) - 170
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
```

**Qué pueden preguntar:**

- *"¿Por qué coordenadas simuladas?"* — Porque la API de Rick and Morty da ubicaciones ficticias
  (planetas, dimensiones), no coordenadas geográficas. El requisito pedía un mapa, así que hay
  que generar una posición.
- *"¿Por qué determinista y no aleatoria?"* — Ese es el punto interesante. Con `Int.random` cada
  personaje saltaría de lugar en cada render y sería imposible de probar. Usando el id como
  semilla, el mismo personaje **siempre** cae en el mismo punto: es reproducible, estable entre
  ejecuciones y verificable en una prueba.
- *"¿Por qué esos números?"* — 53 y 97 son primos, lo que dispersa mejor los valores al aplicar
  el módulo y evita que los personajes se agrupen en patrones. Los rangos se ajustan a latitud
  válida (-75 a 75) y longitud válida (-170 a 170).
- *"¿Por qué un `enum` sin casos?"* — Un enum sin casos **no se puede instanciar**, así que deja
  claro que es un espacio de nombres para funciones estáticas y no un objeto. Es el idioma de
  Swift para eso; en otros lenguajes sería una clase con constructor privado.

---

## Presentation/SplashView.swift

**64 líneas. La pantalla de arranque con el GIF.**

**Conceptos**: `GeometryReader`, cálculo de proporción, `Task.detached`, decodificación en dos
fases, `NSDataAsset`, `Task.sleep`, closure de finalización, `clamp` con `min`/`max`.

**Qué pueden preguntar:**

- *"¿Por qué dos fases de decodificación?"* — Decodificar el GIF completo tarda. Si se esperara,
  la pantalla estaría negra ese tiempo. Entonces primero se decodifica **solo el primer
  fotograma**, que es casi instantáneo y se muestra de inmediato; después llega el GIF completo
  y reemplaza al estático empezando a animar. El usuario nunca ve negro.
- *"¿Por qué `Task.detached`?"* — Porque `SplashView` es una vista, o sea contexto `@MainActor`.
  Decodificar es trabajo de CPU puro. Con `Task { }` heredaría el hilo principal y congelaría el
  arranque. `detached` lo saca del actor principal.
- *"¿Qué hace `min(max(duration, 2.0), 5.0)`?"* — Acota la duración entre 2 y 5 segundos. Si el
  GIF fuera muy corto se vería un parpadeo; si fuera muy largo el usuario esperaría de más. Es un
  clamp.
- *"Explícame el cálculo del tamaño."* — Se toma la proporción del GIF, se calculan el ancho y
  alto máximos como fracción de la pantalla, y se elige el ancho como el menor entre el máximo
  por ancho y el que resultaría de limitar por alto. Así cabe en cualquier orientación sin
  deformarse.
- *"¿Cómo avisa que terminó?"* — Con la closure `onFinish`, que `ContentView` usa para animar la
  desaparición. El splash no sabe qué viene después.

---

# Core/

## Core/AppLogger.swift

**11 líneas. Logging estructurado.**

```swift
enum AppLog {
    private static let subsystem = "FallenScript.RickAndMorty"
    static let network = Logger(subsystem: subsystem, category: "network")
    static let data = Logger(subsystem: subsystem, category: "data")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let ui = Logger(subsystem: subsystem, category: "ui")
}
```

**Qué pueden preguntar:**

- *"¿Por qué `os.Logger` y no `print`?"* — `print` no existe en builds de release, no tiene
  niveles, no se puede filtrar y no aparece en Console.app ni en los diagnósticos del sistema.
  `os.Logger` se integra con el sistema unificado de logging: se filtra por subsistema y
  categoría, tiene niveles (debug, info, error, fault) y el sistema decide qué persistir.
- *"¿Qué son subsystem y category?"* — El subsistema identifica la app (por convención en DNS
  inverso) y la categoría agrupa por área. Permiten filtrar en Console.app: "muéstrame solo los
  logs de red de esta app".
- *"¿Qué es lo de `privacy`?"* — `os.Logger` **redacta por defecto** los valores interpolados,
  para que no se filtren datos sensibles en los logs del dispositivo. Hay que marcar `.public`
  explícitamente lo que sí es seguro mostrar, como se hace con las URLs públicas en el cliente
  de API.
- *"¿Y por qué `enum`?"* — Sin casos, no se puede instanciar. Deja claro que es un espacio de
  nombres.

---

## Core/CachedAsyncImage.swift

**171 líneas. El sistema de caché de imágenes. El archivo más complejo del proyecto.**

**Conceptos**: `NSCache`, `URLCache`, `NSLock`, deduplicación de tareas, tareas no
estructuradas, `@unchecked Sendable`, `@StateObject` en una celda, `[weak self]`, reintentos con
backoff, `onChange(of:initial:)`, `GeometryReader` para el shimmer, animación infinita.

Este archivo da para una respuesta larga y es de lo mejor que tienes para demostrar nivel.

**Qué pueden preguntar:**

- *"¿Por qué no usar `AsyncImage`?"* — Porque no cachea. Al hacer scroll, las celdas se reusan y
  `AsyncImage` reinicia la descarga cada vez, así que las miniaturas parpadean o desaparecen.
- *"¿Cómo funciona la caché?"* — Tres niveles: `NSCache` en memoria (instantáneo, y libera solo
  bajo presión de memoria, que es la ventaja sobre un diccionario), `URLCache` en disco (256 MB
  en una sesión propia) y la red como último recurso.
- *"¿Qué es la deduplicación?"* — Un diccionario de tareas en vuelo por URL, protegido por
  `NSLock`. Si diez celdas piden la misma imagen, se crea **una sola** descarga y todas esperan
  la misma Task.
- *"¿Por qué `NSLock` y no un actor?"* — Porque `cachedImage(for:)` tiene que ser **síncrono**:
  se lee durante el render para mostrar la imagen sin parpadeo, y ahí no se puede hacer `await`.
  Con un actor, todo acceso sería asíncrono. Si esa restricción no existiera, un actor sería más
  idiomático.
- *"¿Por qué la Task es no estructurada?"* — Ese es el corazón del arreglo. Si la descarga
  estuviera atada al `.task` de la celda, se cancelaría cada vez que la lista se re-renderiza al
  paginar, y la imagen nunca terminaría de bajar. Al vivir en el diccionario, la descarga
  sobrevive a la cancelación de quien la pidió y conserva su progreso.
- *"¿Por qué `RemoteImageModel` es `@StateObject` y no un `.task`?"* — Misma razón: el modelo
  persiste entre reconstrucciones de la fila. Un `.task` se cancelaría; el `@StateObject` no.
- *"Explícame el reintento."* — Hasta cinco intentos, con espera creciente
  (`(attempt + 1) * 500ms`): 0.5s, 1s, 1.5s, 2s, 2.5s. Es backoff lineal, para no insistir a la
  misma velocidad ante un fallo transitorio. Y revisa `Task.isCancelled` entre intentos.
- *"¿Qué hace `guard let self, self.currentURL == url else { return }`?"* — Verifica que la URL
  siga siendo la vigente antes de publicar la imagen. Si la celda se reusó para otro personaje
  mientras la descarga corría, el resultado viejo se descarta. Sin esa guarda tendrías la foto
  equivocada en la fila, que es el bug clásico de listas recicladas.
- *"¿Qué es el shimmer?"* — Un esqueleto con un brillo que se desplaza, hecho con un
  `LinearGradient` animado en bucle sobre un `GeometryReader`. Comunica "cargando" de forma
  inequívoca, mejor que un rectángulo gris estático.

---

## Core/GIFImage.swift

**91 líneas. Decodificación y reproducción de GIF.**

**Conceptos**: `ImageIO`, `CGImageSource`, thumbnails, `nonisolated`, `UIViewRepresentable`,
`makeUIView` / `updateUIView`, operador de identidad `!==`, prioridades de contenido de Auto
Layout.

**Qué pueden preguntar:**

- *"¿Por qué hay que decodificar el GIF a mano?"* — SwiftUI no anima GIFs de forma nativa.
  `Image` muestra solo el primer fotograma. Había dos opciones: una dependencia externa como
  SDWebImage, o usar `ImageIO`, que ya viene en el sistema. Se eligió lo segundo para no agregar
  dependencias por una sola pantalla.
- *"¿Qué hace `CGImageSourceCreateThumbnailAtIndex`?"* — Decodifica a tamaño reducido en lugar de
  a resolución completa. Es mucho más rápido y usa mucha menos memoria, y el splash muestra el
  GIF en pequeño de todos modos. Acorta el negro inicial del arranque.
- *"¿Qué es `nonisolated`?"* — Marca que el tipo no pertenece a ningún actor, así que se puede
  llamar desde cualquier contexto. Es lo que permite decodificar dentro de un `Task.detached`
  sin fricción con el compilador.
- *"¿Por qué el ajuste de delays?"* — Algunos GIF traen delays de cero o casi cero por fotograma.
  Los navegadores los normalizan a ~0.1 segundos; si no se hiciera, el GIF se reproduciría a
  velocidad absurda o no se movería. Es un detalle de compatibilidad real del formato.
- *"¿Por qué `!==` y no `!=` en `updateUIView`?"* — `!==` compara **identidad de referencia**:
  si es literalmente el mismo objeto. Comparar dos `UIImage` por igualdad de contenido sería
  costoso; comparar referencias es instantáneo. Es un uso legítimo del operador que solo existe
  para tipos de referencia.
- *"¿Para qué las prioridades de hugging y compression?"* — Para que el `UIImageView` no imponga
  el tamaño nativo del GIF y se ajuste al frame que le da SwiftUI. Sin eso, un GIF grande
  desbordaría el contenedor.

---

# Tests

## RickAndMortyTests/Tests.swift

**193 líneas. Las pruebas unitarias.**

Ver el desglose completo en [08 - Testing](08-testing.md).

**Lo esencial**: un fake en memoria del repositorio, un helper de datos de prueba, tres pruebas
del ViewModel de listado (carga, error, paginación), dos del detalle (favoritos y episodios
vistos) y dos del mapper.

---

## RickAndMortyUITests.swift

**41 líneas. Dos pruebas de interfaz.**

Ver el desglose en [08 - Testing](08-testing.md#8-pruebas-de-interfaz).

**Lo esencial**: `waitForExistence` en lugar de `exists` porque la app es asíncrona, timeouts
generosos porque le pega a la API real, mensajes de fallo descriptivos para diagnosticar en CI,
y un `NSPredicate` con `BEGINSWITH` porque el texto de episodios incluye un número variable.

---

## Los tres archivos que más te pueden pedir explicar

Si tienes poco tiempo, prioriza estos:

1. **`CharactersViewModel.swift`** — concentra `@MainActor`, Combine, async/await, paginación y
   manejo de errores. Es el más probable.
2. **`RickAndMortyAPIClient.swift`** — generics, manejo de errores, validación HTTP, traducción
   de errores.
3. **`AppAssembly.swift` + `CharacterRepository.swift`** — juntos cuentan toda la historia de la
   arquitectura: el protocolo en el dominio, la implementación en datos, y el registro que los
   ata.

---

[Anterior: 08 - Testing](08-testing.md) | [Siguiente: 10 - Banco de preguntas](10-banco-de-preguntas.md) | [Índice](README.md)
