# 04 - Arquitectura

[Volver al índice](README.md)

---

## Contenido

- [1. Para qué sirve una arquitectura](#1-para-qué-sirve-una-arquitectura)
- [2. MVC](#2-mvc)
- [3. MVVM](#3-mvvm)
- [4. Otras: MVP y VIPER](#4-otras-mvp-y-viper)
- [5. Clean Architecture](#5-clean-architecture)
- [6. MVVM + Clean juntos](#6-mvvm--clean-juntos)
- [7. Las capas de este proyecto](#7-las-capas-de-este-proyecto)
- [8. Flujo de datos completo, de punta a punta](#8-flujo-de-datos-completo-de-punta-a-punta)
- [9. Trade-offs honestos](#9-trade-offs-honestos)
- [10. Nota sobre cómo presentarlo](#10-nota-sobre-cómo-presentarlo)

---

## 1. Para qué sirve una arquitectura

### El problema real

Una app sin arquitectura empieza rápido y se vuelve imposible. Los síntomas concretos:

- Un archivo de 2000 líneas que hace red, formato, navegación y lógica de negocio.
- Cambiar de Core Data a otra base implica tocar cuarenta archivos.
- No puedes probar nada sin arrancar la app entera y pegarle a la red real.
- Dos personas no pueden trabajar en la misma pantalla sin pisarse.

### Qué resuelve

Una arquitectura es un acuerdo sobre **quién puede saber de quién**. Eso es todo. Lo que
compras con ese acuerdo:

| Beneficio | Qué significa en la práctica |
| --- | --- |
| Separación de responsabilidades | cada clase tiene una sola razón para cambiar |
| Testabilidad | puedes probar la lógica sin interfaz ni red |
| Independencia de frameworks | cambiar Core Data o URLSession no toca la lógica |
| Escalabilidad | agregar una pantalla no implica entender toda la app |
| Trabajo en equipo | los límites entre capas son límites entre personas |

### La frase corta

> "Una arquitectura es un conjunto de reglas sobre qué puede depender de qué. Su valor no es
> estético: es que reduce el costo de cambiar cosas y hace la lógica de negocio verificable de
> forma aislada."

---

## 2. MVC

### Qué es

**Model - View - Controller.** El patrón clásico de Apple en UIKit.

- **Model**: los datos y la lógica de negocio.
- **View**: lo que se ve.
- **Controller**: el intermediario, coordina los dos.

### Cómo se supone que funciona

```
Vista  <---->  Controller  <---->  Modelo
```

El usuario toca la vista, la vista avisa al controller, el controller pide datos al modelo, y
el controller actualiza la vista.

### El problema real: Massive View Controller

En la práctica, en iOS el `UIViewController` termina absorbiendo todo:

- El ciclo de vida de la vista (`viewDidLoad`, `viewWillAppear`).
- Los delegates de la tabla (`UITableViewDataSource`, `UITableViewDelegate`).
- La navegación.
- Las llamadas de red.
- El formateo de datos para mostrar.
- La lógica de negocio, porque "era lo más rápido".

Resultado: archivos de miles de líneas, imposibles de probar (porque están casados con
`UIKit`) e imposibles de reutilizar.

Hay un segundo problema más sutil: en iOS **la vista y el controller están fusionados**. El
`UIViewController` tiene su `view` adentro y su ciclo de vida. Así que la separación
View/Controller que promete MVC en teoría, en iOS nunca fue real.

### Cómo se dice en voz alta

> "MVC separa datos, presentación y coordinación, pero en iOS tiene dos problemas conocidos.
> Primero, la vista y el controlador están fusionados en el `UIViewController`, así que la
> separación que promete el patrón nunca es real. Segundo, y como consecuencia, el controlador
> termina absorbiendo ciclo de vida, delegates, navegación, red y lógica de negocio: es el
> Massive View Controller. El síntoma que más duele es que esa lógica queda acoplada a UIKit,
> así que no se puede probar sin levantar la interfaz."

---

## 3. MVVM

### Qué es

**Model - View - ViewModel.**

- **Model**: los datos.
- **View**: solo pinta y capta eventos. No tiene lógica.
- **ViewModel**: prepara el estado que la vista va a mostrar y expone las acciones que puede
  ejecutar. **No conoce a la vista.**

### La regla que lo define todo

**El ViewModel no importa UIKit ni SwiftUI. No tiene referencia a la vista.**

Esa sola regla es la que hace que MVVM funcione, porque implica que el ViewModel se puede
instanciar y probar en un test unitario, sin pantalla.

La comunicación es al revés de lo que uno esperaría:

```
Vista  --(llama métodos)-->  ViewModel
Vista  <--(observa estado)--  ViewModel
```

La vista **observa** al ViewModel. El ViewModel solo publica estado y no sabe quién lo está
mirando.

### Qué arregla MVVM respecto a MVC

Esta es literalmente una pregunta de entrevista. Vale la pena tenerla en cuatro puntos:

1. **Saca la lógica de presentación del controlador**, así que desaparece el Massive View
   Controller.
2. **Desacopla esa lógica del framework de UI**: el ViewModel es Swift puro y se prueba sin
   simulador.
3. **Invierte la comunicación**: en vez de que el controlador empuje cambios a la vista uno por
   uno, la vista observa un estado. Se acaban los bugs de "se me olvidó actualizar la etiqueta".
4. **Encaja naturalmente con SwiftUI**, que ya es declarativo y basado en observación de
   estado. `ObservableObject` + `@Published` es MVVM de fábrica.

### Lo que MVVM NO arregla

Sé honesto en esto, porque es lo que distingue una respuesta memorizada de una entendida:

> "MVVM saca la lógica de presentación del controlador, pero no dice nada sobre de dónde salen
> los datos. Si el ViewModel llama directo a `URLSession` y a Core Data, lo único que hice fue
> mover el problema: ahora tengo un Massive ViewModel. Por eso MVVM se combina con capas de
> dominio y datos, que es donde entra Clean Architecture."

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:1
import Foundation
import Combine
```

Este detalle es demostrable y contundente: **el ViewModel no importa SwiftUI**. Solo
`Foundation` y `Combine`. Eso prueba que no conoce la vista.

```swift
// RickAndMorty/Presentation/CharactersView.swift:59
ForEach(viewModel.characters) { character in ... }
```

La vista solo lee estado publicado y llama métodos:

```swift
// RickAndMorty/Presentation/CharactersView.swift:45
.task { await viewModel.onAppearLoad() }
```

Cero lógica en la vista. Si el `body` de una vista tuviera un `if` que decide reglas de
negocio, eso sería una violación de MVVM.

---

## 4. Otras: MVP y VIPER

Vale la pena tenerlas en una frase cada una, por si preguntan.

### MVP (Model - View - Presenter)

Igual que MVVM, pero el **Presenter sí tiene una referencia a la vista** (a través de un
protocolo) y le empuja los cambios llamándole métodos: `view?.mostrarCargando()`.

Diferencia con MVVM: en MVP el presenter **empuja**; en MVVM la vista **observa**. MVVM encaja
mejor con frameworks reactivos y declarativos; MVP es más natural en frameworks imperativos.

### VIPER (View - Interactor - Presenter - Entity - Router)

Descompone aún más: agrega el **Interactor** (lógica de negocio, equivalente al caso de uso) y
el **Router** (navegación, que en MVVM suele quedar mal resuelta).

Es muy verboso: una pantalla simple puede requerir cinco archivos y varios protocolos. Se
justifica en apps muy grandes con muchos equipos; en apps medianas suele ser sobreingeniería.

### Cómo se dice en voz alta

> "MVP y MVVM resuelven lo mismo, la diferencia es la dirección: en MVP el presenter tiene
> referencia a la vista y le empuja cambios; en MVVM la vista observa un estado y el ViewModel
> no sabe quién lo mira. Por eso MVVM encaja mejor con SwiftUI, que ya es declarativo. VIPER va
> más lejos y separa también la lógica de negocio en un interactor y la navegación en un router;
> la ventaja es la separación estricta y la desventaja es la cantidad de archivos y protocolos
> por pantalla, así que lo veo justificado en apps grandes con varios equipos."

---

## 5. Clean Architecture

### Qué es

Una forma de organizar el código en **capas concéntricas**, con una sola regla:

> **La regla de dependencia: las dependencias apuntan siempre hacia adentro.**

Lo de adentro es lo estable (las reglas de negocio); lo de afuera es lo volátil (frameworks,
bases de datos, interfaz). Lo de adentro **nunca** sabe de lo de afuera.

### Las capas

```
        +---------------------------------------+
        |     Presentación (vistas, ViewModels) |   <- volátil
        |   +-------------------------------+   |
        |   |     Dominio                   |   |   <- estable
        |   |   modelos, casos de uso,      |   |
        |   |   protocolos de repositorio   |   |
        |   +-------------------------------+   |
        |         Datos (API, base local)       |   <- volátil
        +---------------------------------------+
```

- **Dominio (el centro)**: modelos de negocio, casos de uso y **protocolos** de repositorio.
  No importa ningún framework. No sabe que existe SwiftUI, ni URLSession, ni Core Data.
- **Datos**: implementa los protocolos del dominio. Aquí sí viven URLSession, Core Data, los
  DTOs y los mappers.
- **Presentación**: vistas y ViewModels. Consume casos de uso.

### La pregunta obvia y su respuesta

**"Si el dominio no puede saber de la capa de datos, ¿cómo obtiene datos?"**

Ahí está el truco central, y hay que poder explicarlo:

El dominio **define el contrato** (`protocol CharacterRepository`) y la capa de datos **lo
implementa** (`CharacterRepositoryImpl`). Así, la flecha de dependencia va de datos hacia
dominio, no al revés.

Eso se llama **inversión de dependencias**: en lugar de que la capa de arriba dependa de los
detalles de la de abajo, ambas dependen de una abstracción, y esa abstracción **le pertenece a
la capa de arriba**.

La imagen: es como un enchufe de pared. La pared define la forma del enchufe. Cualquier
aparato que respete esa forma sirve. La pared no sabe si vas a conectar una lámpara o una
licuadora, y no le importa.

### Los casos de uso

Un caso de uso representa **una acción del negocio**: "obtener personajes", "marcar favorito".
Es la unidad de lógica de negocio.

Ventajas:
- El nombre del archivo **documenta lo que la app hace**. Abres `UseCases.swift` y sabes de
  qué es capaz la aplicación.
- Es reutilizable: `GetCharactersUseCase` lo usan `CharactersViewModel` y `MapViewModel`.
- Es la unidad natural de prueba.

### Cómo se dice en voz alta

> "Clean Architecture organiza el código en capas con una regla de dependencia: las
> dependencias siempre apuntan hacia el centro, donde está el dominio. El dominio contiene los
> modelos, los casos de uso y los protocolos de repositorio, y no importa ningún framework: no
> sabe que existe SwiftUI ni Core Data. La capa de datos implementa esos protocolos. Eso es
> inversión de dependencias: el contrato lo define la capa de arriba y lo cumple la de abajo, y
> por eso puedo cambiar la fuente de datos, o meter un doble en las pruebas, sin tocar una sola
> línea de lógica de negocio."

---

## 6. MVVM + Clean juntos

No son alternativas. **Resuelven problemas distintos y se combinan.**

- **MVVM** organiza la **capa de presentación**: separa la vista de la lógica de presentación.
- **Clean** organiza **toda la app**: define qué capas hay y quién depende de quién.

MVVM es la respuesta a "¿cómo estructuro una pantalla?". Clean es la respuesta a "¿cómo
estructuro la aplicación?". El ViewModel de MVVM **es** la capa de presentación de Clean.

### La frase para la entrevista

> "MVVM y Clean no compiten: MVVM organiza la capa de presentación y Clean organiza la
> aplicación completa. En mi proyecto el ViewModel es la pieza de MVVM, y vive dentro de la
> capa de presentación de Clean; consume casos de uso del dominio, que dependen de un protocolo
> de repositorio implementado en la capa de datos. Sin Clean, MVVM degeneraría en un ViewModel
> gigante que hace red y persistencia."

---

## 7. Las capas de este proyecto

### El mapa

```
RickAndMorty/
├── Domain/                    <- el centro. Sin frameworks.
│   ├── Models.swift              Character, Episode, CharacterStatus, Page<Item>
│   ├── CharacterRepository.swift EL protocolo
│   └── UseCases.swift            9 casos de uso
│
├── Data/                      <- implementa lo que el dominio pide
│   ├── CharacterRepositoryImpl.swift  implementa CharacterRepository
│   ├── RickAndMortyAPIClient.swift    URLSession + APIError
│   ├── CoreDataCharacterStore.swift   persistencia local
│   ├── DTOs.swift                     lo que manda la API, tal cual
│   ├── Mappers.swift                  DTO -> dominio
│   └── BiometricAuthenticator.swift   Face ID / Touch ID
│
├── Presentation/              <- MVVM vive aquí
│   ├── CharactersView.swift + CharactersViewModel.swift
│   ├── CharacterDetailView.swift + CharacterDetailViewModel.swift
│   ├── FavoritesView.swift + FavoritesViewModel.swift
│   ├── CharactersMapView.swift + MapViewModel.swift
│   ├── SplashView.swift
│   └── SimulatedLocation.swift
│
├── DI/                        <- cablea todo junto
│   ├── AppAssembly.swift         qué implementación va para qué protocolo
│   └── DIContainer.swift         punto de acceso
│
└── Core/                      <- utilidades transversales
    ├── CachedAsyncImage.swift    caché de imágenes
    ├── GIFImage.swift            decodificación y reproducción de GIF
    └── AppLogger.swift           logging por categorías
```

### La prueba de que la regla se cumple

Esto es lo mejor que puedes hacer en una entrevista: no afirmar que respetas la regla,
**demostrarlo con los imports**.

| Archivo | Imports | Qué prueba |
| --- | --- | --- |
| `Domain/Models.swift` | `Foundation` | el dominio no conoce ningún framework de UI ni de datos |
| `Domain/UseCases.swift` | `Foundation`, `Combine` | los casos de uso no saben de red ni de base de datos |
| `Presentation/CharactersViewModel.swift` | `Foundation`, `Combine` | el ViewModel no importa SwiftUI: no conoce la vista |
| `Data/CharacterRepositoryImpl.swift` | `Foundation`, `Combine`, `os` | los detalles de infraestructura viven aquí |

Y el punto más fuerte:

```swift
// RickAndMorty/Domain/UseCases.swift:4
struct GetCharactersUseCase: Sendable {
    let repository: CharacterRepository      // <- el PROTOCOLO
}
```

El caso de uso guarda un `CharacterRepository`, **no** un `CharacterRepositoryImpl`. Ese es
literalmente el punto donde se invierte la dependencia. Si ahí dijera `CharacterRepositoryImpl`,
toda la arquitectura sería decorativa.

### Una observación honesta sobre `Combine` en el dominio

`Domain/CharacterRepository.swift` importa `Combine` para poder declarar
`func observeFavorites() -> AnyPublisher<[Character], Never>`.

Un purista diría que eso es una filtración: el dominio está conociendo un framework de Apple.
Vale la pena tener la respuesta preparada, porque es justo el tipo de detalle que un
entrevistador senior busca:

> "Es una concesión consciente. El dominio importa Combine solo para el tipo de retorno del
> observador de favoritos. La alternativa purista sería definir mi propia abstracción de flujo
> y adaptarla en la capa de datos, o usar `AsyncStream`, que es parte del lenguaje y no de un
> framework, y que hoy sería mi preferencia. Lo dejé así porque `AnyPublisher` se integra
> directo con `assign(to: &$favorites)` en el ViewModel y la alternativa agregaba una capa de
> adaptación sin beneficio real al tamaño de esta app. Pero sí, es el punto donde la pureza
> cedió ante la practicidad."

Esa respuesta vale muchísimo. Reconocer un trade-off y explicar el criterio es exactamente lo
que se espera de un senior.

---

## 8. Flujo de datos completo, de punta a punta

Esta es **la pregunta más probable de todas**: "explícame qué pasa desde que el usuario abre la
app hasta que ve la lista". Hay que poder recorrerla sin dudar.

### El recorrido, paso a paso

```
1.  RickAndMortyApp.swift:4          @main, arranca la app
2.  ContentView.swift:8              ZStack: splash encima del TabView
3.  CharactersView.swift:7           init() -> resuelve GetCharactersUseCase del DIContainer
4.  CharactersView.swift:45          .task { await viewModel.onAppearLoad() }
5.  CharactersViewModel.swift:42     guard characters.isEmpty  -> loadFirstPage()
6.  CharactersViewModel.swift:47     nextPage = 1, isLoading = true -> fetch(reset: true)
7.  CharactersViewModel.swift:84     try await getCharacters(page:name:status:species:)
8.  UseCases.swift:7                 callAsFunction -> repository.getCharacters(...)
                                     [ aquí es solo el PROTOCOLO ]
9.  CharacterRepositoryImpl.swift:16 la implementación real
10. RickAndMortyAPIClient.swift:36   arma la URL con URLComponents + query items
11. RickAndMortyAPIClient.swift:75   try await session.data(from: url)
12. RickAndMortyAPIClient.swift:79   valida el status HTTP (200..<300)
13. RickAndMortyAPIClient.swift:85   JSONDecoder().decode(T.self) -> CharactersResponseDTO
14. CharacterRepositoryImpl.swift:18 response.results.map { $0.toDomain() }
15. Mappers.swift:4                  DTO -> Character (modelo de dominio)
16. CharacterRepositoryImpl.swift:19 store.upsert(items) -> cachea en Core Data (en fondo)
17. CharacterRepositoryImpl.swift:21 devuelve Page<Character>
18. CharactersViewModel.swift:92     characters = result.items   [ @Published + @MainActor ]
19. CharactersViewModel.swift:95     ImageLoader.prefetch(...) calienta la caché de imágenes
20. SwiftUI                          objectWillChange -> recalcula el body
21. CharactersView.swift:58          List { ForEach(viewModel.characters) }
```

### El recorrido, en palabras

> "La vista de personajes, al aparecer, dispara un `.task` que llama a `onAppearLoad` en el
> ViewModel. El ViewModel valida con un guard que no haya datos ni una carga en curso, marca
> `isLoading` y ejecuta el caso de uso `GetCharactersUseCase`. Ese caso de uso solo conoce el
> protocolo `CharacterRepository`, así que la llamada aterriza en `CharacterRepositoryImpl`, que
> es la implementación registrada en el contenedor de Swinject. El repositorio le pide los datos
> al cliente de API, que arma la URL con los filtros, hace la petición con `URLSession` usando
> async/await, valida el código HTTP y decodifica el JSON a DTOs. De vuelta en el repositorio,
> los DTOs se mapean a modelos de dominio y, en paralelo, se cachean en Core Data en un contexto
> de fondo para no bloquear el hilo principal. El repositorio devuelve un `Page<Character>` con
> los elementos y la bandera de si hay más páginas. El ViewModel asigna eso a su propiedad
> `@Published`, y como la clase está marcada `@MainActor` la asignación ocurre en el hilo
> principal; eso dispara `objectWillChange` y SwiftUI recalcula el `body`. La vista solo lee el
> arreglo y lo pinta."

### El detalle que impresiona

En el paso 16, `store.upsert(items)` **no se espera**. Es intencional:

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:19
store.upsert(items)                                   // no lleva await
return Page(items: items, page: page, hasNextPage: ...)
```

Y por dentro corre en un contexto de fondo:

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:21
context.perform { [self] in ... }
```

> "El cacheo en Core Data no bloquea el retorno. El usuario ve los personajes en cuanto llegan
> de la red; el guardado local ocurre en un contexto de fondo de Core Data. Esto lo cambié a
> propósito: cuando las escrituras corrían en el `viewContext`, la paginación bloqueaba el hilo
> principal lo suficiente para que las miniaturas no terminaran de pintarse hasta que el usuario
> se movía."

### El flujo de favoritos (el reactivo)

Este es distinto y también hay que saberlo, porque muestra un segundo patrón:

```
1.  CharacterDetailView.swift:59     el usuario toca la estrella
2.  CharacterDetailViewModel.swift:54 toggleFavoriteUseCase(character)
3.  UseCases.swift:60                repository.toggleFavorite(character)
4.  CharacterRepositoryImpl.swift:52 store.toggleFavorite(character)
5.  CoreDataCharacterStore.swift:68  existing.isFavorite.toggle() + save()
6.  ---> el save() emite .NSManagedObjectContextDidSave
7.  CoreDataCharacterStore.swift:51  el publisher de NotificationCenter lo capta
8.  CoreDataCharacterStore.swift:53  vuelve a leer favoritos y los emite
9.  FavoritesViewModel.swift:40      .assign(to: &$favorites)
10. FavoritesView.swift:39           la lista se repinta sola
```

> "El flujo de favoritos es reactivo en lugar de imperativo. Cuando se marca un favorito desde
> el detalle, se escribe en Core Data; el guardado dispara una notificación del contexto que un
> publisher de Combine convierte en una nueva emisión de la lista de favoritos. El ViewModel de
> favoritos está suscrito con `assign`, así que la pantalla de favoritos se actualiza sola sin
> que nadie le avise explícitamente y sin refrescar al volver a la pestaña. Es el equivalente a
> lo que da un Flow observable sobre la base de datos."

---

## 9. Trade-offs honestos

Un entrevistador senior valora más que reconozcas los costos que que vendas la arquitectura
como perfecta. Estas respuestas te ponen por encima de quien solo la memorizó.

### "¿No es sobreingeniería para una app de esta escala?"

> "Para una app de tres pantallas, sí, es más estructura de la que estrictamente se necesita.
> Tengo nueve casos de uso que en su mayoría solo delegan al repositorio, y eso es indirección
> real. Lo asumo por tres razones. Una, los casos de uso documentan lo que la app hace: abres
> `UseCases.swift` y ves las capacidades del sistema. Dos, la testabilidad es concreta, no
> teórica: pruebo los ViewModels con un doble del repositorio, sin red. Tres, el punto de una
> arquitectura es el costo de crecer, no el tamaño de hoy. Dicho eso, en un proyecto real
> discutiría con el equipo si vale la pena tener casos de uso que solo hacen passthrough, o si
> conviene que el ViewModel consuma el repositorio directamente para las operaciones triviales."

### "¿Cuál es el costo?"

> "Más archivos, más indirección, y una curva de entrada más lenta para alguien nuevo. Para
> agregar un campo al modelo hay que tocar el DTO, el mapper, el modelo de dominio y la entidad
> de Core Data. A cambio, cambiar de fuente de datos o meter un caché nuevo no toca la lógica de
> negocio."

### "¿Qué cambiarías si lo hicieras hoy?"

Ten dos o tres listas. Es una pregunta muy frecuente y quedarse callado es lo peor.

> "Tres cosas. Primero, `AsyncStream` en lugar de `AnyPublisher` para la observación de
> favoritos, para que el dominio no importe Combine. Segundo, evaluar la macro `@Observable` de
> iOS 17 en los ViewModels, que da observación más granular que `ObservableObject`. Tercero, en
> el mapa cargo dos páginas en secuencia y con `async let` las bajaría en paralelo. Y una cuarta
> si hay tiempo: el detalle actualiza el estado de favorito consultando el repositorio después
> de alternarlo; podría suscribirse al mismo publisher que usa la pantalla de favoritos y
> quedaría consistente por diseño."

---

## 10. Nota sobre cómo presentarlo

Este proyecto se desarrolló como examen técnico, y **la arquitectura (MVVM + Clean, la
separación en capas, la inyección de dependencias con Swinject, la persistencia local) era un
requisito explícito del enunciado**, no una elección libre.

Eso conviene decirlo con precisión, porque juega a favor si se dice bien:

- **No decir**: "yo elegí Clean Architecture porque me gusta". Suena a que no sabes cuándo
  aplicarla.
- **Sí decir**: "el examen pedía MVVM con Clean Architecture, y yo lo implementé de esta forma
  por estas razones".

La distinción importante es **requisito vs decisión de implementación**. El requisito era la
arquitectura; las decisiones de implementación fueron tuyas, y ahí es donde se demuestra
criterio:

| Requisito del enunciado | Decisión de implementación (tuya) |
| --- | --- |
| MVVM + Clean | separar `Page<Item>` como tipo genérico de dominio |
| Inyección de dependencias | usar `Assembly` de Swinject y scope de contenedor para los singletons |
| Persistencia local | escrituras de caché en contexto de fondo para no bloquear el scroll |
| Consumir la API | traducir el 404 de "sin resultados" a una lista vacía en vez de a un error |
| Listado con paginación | prefetch cinco filas antes del final, más caché de imágenes deduplicada |
| Favoritos | exponerlos como publisher para que la lista se actualice sola |

Cuando te pregunten por la arquitectura, contesta el requisito. Cuando puedas, **desvía hacia
la columna derecha**: ahí es donde está tu criterio, y es lo que un entrevistador está
buscando medir.

---

[Anterior: 03 - SwiftUI](03-swiftui.md) | [Siguiente: 05 - Inyección de dependencias](05-inyeccion-dependencias.md) | [Índice](README.md)
