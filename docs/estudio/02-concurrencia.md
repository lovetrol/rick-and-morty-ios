# 02 - Concurrencia

[Volver al índice](README.md)

---

## Contenido

- [1. El problema de fondo](#1-el-problema-de-fondo)
- [2. async / await](#2-async--await)
- [3. Task](#3-task)
- [4. Cancelación](#4-cancelación)
- [5. Concurrencia estructurada: async let y TaskGroup](#5-concurrencia-estructurada-async-let-y-taskgroup)
- [6. Condiciones de carrera](#6-condiciones-de-carrera)
- [7. Actors](#7-actors)
- [8. @MainActor](#8-mainactor)
- [9. Sendable](#9-sendable)
- [10. Puentes hacia el mundo viejo: continuations](#10-puentes-hacia-el-mundo-viejo-continuations)
- [11. Combine](#11-combine)
- [12. async/await vs Combine](#12-asyncawait-vs-combine)

---

## 1. El problema de fondo

### La regla que explica todo

Una app de iOS tiene un hilo especial, **el hilo principal (main thread)**, y es el único que
puede tocar la interfaz. Ese hilo también es el que responde a los toques del usuario y
redibuja la pantalla ~60 veces por segundo.

Si le pones un trabajo lento (una petición de red, una lectura de disco), el hilo se queda
ocupado y **la app se congela**: no responde toques, no anima, nada. Si tarda demasiado, el
sistema la mata.

De ahí salen las dos reglas de oro:

1. **El trabajo pesado va fuera del hilo principal.**
2. **La actualización de la interfaz va en el hilo principal.**

Toda la concurrencia en iOS existe para cumplir esas dos cosas al mismo tiempo.

### Concurrencia vs paralelismo

- **Concurrencia**: varias tareas *en progreso* al mismo tiempo, aunque se vayan turnando en
  un solo núcleo.
- **Paralelismo**: varias tareas *ejecutándose* literalmente al mismo tiempo, en núcleos
  distintos.

Analogía: un cocinero que mientras hierve la pasta pica la cebolla está siendo **concurrente**.
Dos cocineros trabajando a la vez es **paralelismo**.

### Cómo se hacía antes

Antes de async/await se usaba **GCD** (Grand Central Dispatch) con closures anidadas:

```swift
DispatchQueue.global().async {
    // trabajo pesado
    DispatchQueue.main.async {
        // actualizar UI
    }
}
```

El problema es que con tres o cuatro pasos encadenados se vuelve la "pirámide de la muerte"
(*callback hell*), el manejo de errores queda disperso y es fácil olvidar volver al hilo
principal. Vale la pena mencionarlo en entrevista, porque explica **por qué** llegó
async/await.

---

## 2. async / await

### Qué es

`async` marca una función que puede **suspenderse** a la mitad. `await` es el punto donde se
suspende, liberando el hilo para que haga otra cosa mientras tanto.

### Analogía

Pides una pizza por teléfono y **cuelgas**. No te quedas parado con la bocina en la oreja
treinta minutos: sigues con tu vida y cuando suena el timbre retomas. `await` es colgar el
teléfono. El hilo se va a hacer otra cosa y regresa cuando llega la respuesta.

Lo importante: **suspender no es bloquear**. Bloquear sería quedarte con la bocina en la
oreja, ocupando el hilo sin hacer nada.

### Código mínimo

```swift
func traerDatos() async throws -> String {
    let (data, _) = try await URLSession.shared.data(from: url)
    return String(decoding: data, as: UTF8.self)
}
```

Se lee de arriba abajo, como código secuencial, pero no bloquea nada.

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:75
let (data, response) = try await session.data(from: url)
```

La llamada de red. `try` porque puede fallar, `await` porque puede suspenderse.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:82
private func fetch(reset: Bool) async {
    do {
        let result = try await getCharacters(page: nextPage, ...)
        nextPage += 1
        characters = reset ? result.items : characters + result.items
    } catch {
        errorMessage = ...
    }
    isLoading = false
    isLoadingMore = false
}
```

Todo el flujo se lee lineal: pide, espera, asigna. Sin closures anidadas y con un solo
`do-catch` para todo.

### Cómo se dice en voz alta

> "`async/await` permite escribir código asíncrono de forma secuencial. `await` marca un
> punto de suspensión: la función se pausa y libera el hilo para otro trabajo, y se reanuda
> cuando el resultado está listo. La diferencia clave con bloquear es que el hilo no se queda
> retenido. Comparado con GCD, evita el anidamiento de callbacks y unifica el manejo de
> errores, porque puedo usar el mismo `do-catch` de código síncrono."

### Las trampas

**Trampa 1: "¿`await` bloquea el hilo?"** No. Lo **suspende**, que es lo contrario: el hilo
queda libre.

**Trampa 2:** una función `async` solo se puede llamar desde otro contexto `async`, o desde
una `Task`. Es lo que se llama el "color" de la función.

**Trampa 3:** después de un `await` **no tienes garantía de seguir en el mismo hilo**. Por
eso importa `@MainActor`.

---

## 3. Task

### Qué es

Una `Task` es la unidad de trabajo asíncrono. Es el puente entre el mundo síncrono y el
mundo `async`.

```swift
Button("Cargar") {
    Task { await viewModel.loadFirstPage() }    // el botón es síncrono, la carga no
}
```

### Task vs Task.detached

- **`Task { }`**: hereda el contexto de quien la creó (actor, prioridad, valores de tarea).
  Si la creas dentro de un `@MainActor`, corre en el hilo principal.
- **`Task.detached { }`**: **no hereda nada**. Arranca limpia, fuera de cualquier actor.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:19
.onSubmit(of: .search) {
    Task { await viewModel.search() }
}
```

Puente clásico: el callback de SwiftUI es síncrono, el método del ViewModel es `async`.

```swift
// RickAndMorty/Presentation/SplashView.swift:44
firstFrame = await Task.detached(priority: .userInitiated) {
    GIFDecoder.firstFrame(from: data)
}.value
```

Aquí `detached` está **bien elegido y hay que saber defenderlo**: `SplashView` es una vista,
o sea contexto `@MainActor`. Decodificar un GIF es trabajo de CPU puro y pesado. Si se hiciera
con `Task { }` heredaría el hilo principal y **congelaría la pantalla justo al arrancar**.
`Task.detached` lo saca del actor principal para que se decodifique en segundo plano.

Por eso además el decodificador está marcado `nonisolated`:

```swift
// RickAndMorty/Core/GIFImage.swift:7
nonisolated enum GIFDecoder { ... }
```

`nonisolated` significa "esto no pertenece a ningún actor, se puede llamar desde donde sea".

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

Esta es la parte más interesante del proyecto en cuanto a concurrencia, y da para una
respuesta larga y buena en entrevista. Hay dos ideas:

- **La Task es no estructurada**: se guarda en un diccionario y vive por su cuenta, no atada
  a la vista que la pidió. Por eso cuando la lista se re-renderiza al paginar y cancela el
  `.task` de las celdas, **la descarga no se cancela**: conserva su progreso y termina.
- **Deduplicación por URL**: si diez celdas piden la misma imagen, se crea **una sola**
  descarga y todas esperan la misma Task. `Task<UIImage?, Never>` significa que devuelve
  `UIImage?` y **nunca lanza error** (`Never`).

### Cómo se dice en voz alta

> "`Task` es la unidad de trabajo asíncrono y el puente desde código síncrono, por ejemplo
> desde la acción de un botón en SwiftUI. `Task { }` hereda el contexto de quien la crea, así
> que dentro de una vista hereda el actor principal; `Task.detached` no hereda nada. En mi
> splash uso `detached` a propósito, porque decodificar el GIF es trabajo de CPU y si heredara
> el hilo principal congelaría el arranque. En el cargador de imágenes uso Tasks no
> estructuradas guardadas en un diccionario, para que la descarga sobreviva a la cancelación
> del `.task` de la celda y para deduplicar peticiones de la misma URL."

---

## 4. Cancelación

### Qué es

En Swift la cancelación es **cooperativa**: nadie mata tu tarea a la fuerza. Se le pone una
bandera y la tarea tiene que revisarla y decidir salirse.

### Cómo se revisa

```swift
if Task.isCancelled { return }          // revisar y salir
try Task.checkCancellation()            // revisar y lanzar CancellationError
```

`Task.sleep` y las APIs de sistema **sí** responden a la cancelación automáticamente.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:94
.task {
    while !Task.isCancelled && !viewModel.endReached {
        await viewModel.loadNextPage()
        try? await Task.sleep(nanoseconds: 400_000_000)
    }
}
```

Bucle de paginación en el pie de lista. El `.task` de SwiftUI **se cancela solo** cuando la
vista desaparece, así que al salir el pie de pantalla el bucle se detiene. La condición
`!Task.isCancelled` es lo que lo hace cooperativo.

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:120
task?.cancel()
```

Al cambiar la URL de la celda, se cancela la carga anterior antes de empezar la nueva.

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:134
if let loaded = await ImageLoader.shared.image(for: url) {
    guard let self, self.currentURL == url else { return }
    self.image = loaded
}
```

Detalle fino: aun cuando la descarga termina, se verifica que **la URL siga siendo la misma**
antes de publicar la imagen. Si la celda se reusó para otro personaje mientras tanto, el
resultado viejo se descarta. Sin esa guarda tendrías la foto equivocada en la fila.

### Cómo se dice en voz alta

> "La cancelación en Swift es cooperativa: marcar una tarea como cancelada no la mata, le
> levanta una bandera que la propia tarea tiene que revisar con `Task.isCancelled` o
> `checkCancellation`. En mi lista uso el `.task` de SwiftUI, que se cancela automáticamente
> cuando la vista se va, y adentro reviso la bandera en el bucle de paginación. En el cargador
> de imágenes, además de cancelar la carga anterior al cambiar de URL, verifico al terminar
> que la URL siga siendo la vigente antes de publicar, para no pintar una imagen que ya no
> corresponde a esa celda."

### La trampa

**"¿Task.cancel() detiene la tarea?"** No. Solo levanta la bandera. Si tu código nunca la
revisa, la tarea corre hasta el final. Es la respuesta que distingue a quien lo entendió.

---

## 5. Concurrencia estructurada: async let y TaskGroup

### Qué es

Lanzar varias cosas **en paralelo** y esperarlas juntas, con el compilador garantizando que
ninguna sobreviva al alcance donde nació.

### async let

```swift
async let a = traerA()      // arranca ya
async let b = traerB()      // arranca ya, en paralelo
let (x, y) = try await (a, b)   // espera las dos aquí
```

Se usa cuando sabes de antemano **cuántas** cosas vas a pedir.

### TaskGroup

```swift
let resultados = try await withThrowingTaskGroup(of: Character.self) { group in
    for id in ids {
        group.addTask { try await repo.getCharacter(id: id) }
    }
    var out: [Character] = []
    for try await c in group { out.append(c) }
    return out
}
```

Se usa cuando la cantidad es dinámica.

### En este proyecto

```swift
// RickAndMorty/Presentation/MapViewModel.swift:22
let first = try await getCharacters(page: 1)
all = first.items
if first.hasNextPage {
    let second = try await getCharacters(page: 2)
    all += second.items
}
```

Aquí las dos páginas se piden **en secuencia**, y esto es una mejora honesta que vale la pena
mencionar en entrevista, porque muestra criterio:

> "Aquí pido dos páginas secuencialmente porque la segunda depende de saber si existe
> (`hasNextPage`). Si asumiera que siempre hay dos, podría usar `async let` y bajarlas en
> paralelo, cortando el tiempo de carga casi a la mitad. Es una optimización que tengo
> identificada."

---

## 6. Condiciones de carrera

### Qué es

Dos o más tareas acceden al **mismo estado mutable** al mismo tiempo, y al menos una escribe.
El resultado depende de quién llegue primero, así que el comportamiento es impredecible.

Cuando eso pasa sobre memoria compartida se llama **data race** y es comportamiento
indefinido: puede dar un valor incorrecto, corromper una estructura o tronar.

### Analogía

Dos personas editando la misma hoja de papel al mismo tiempo. Una lee "saldo: 100", la otra
lee "saldo: 100", una escribe 150, la otra escribe 120. Se perdió una operación. Nadie hizo
nada mal por separado: el problema es que compartieron sin coordinarse.

### La cadena causal que hay que decir

**compartir estado mutable → escribir al mismo tiempo → condición de carrera**

Fíjate que el problema no es "las clases se pueden modificar". El problema es **compartir**.
Por eso los tipos de valor ayudan tanto: cada quien tiene su copia, no hay nada que competir.

### Cómo se resuelve

| Herramienta | Cómo funciona |
| --- | --- |
| Tipos de valor | no hay estado compartido, cada quien copia |
| `actor` | serializa el acceso al estado del actor |
| `@MainActor` | fuerza que todo pase por el hilo principal |
| `NSLock` / semáforo | bloqueo manual: solo uno adentro a la vez |
| Cola serial de GCD | una fila, un turno a la vez |

### En este proyecto

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:17
private let lock = NSLock()
private var inFlight: [URL: Task<UIImage?, Never>] = [:]

// línea 53
lock.withLock {
    if let existing = inFlight[url] { return existing }
    ...
}
```

Caso real de condición de carrera evitada. `inFlight` es un diccionario mutable compartido, y
lo tocan muchas celdas desde muchas tareas a la vez. Sin el candado, dos celdas podrían
comprobar "no hay descarga" al mismo tiempo y crear dos descargas duplicadas, o peor, corromper
el diccionario. `withLock` hace que la comprobación y la inserción sean **una sola operación
atómica**.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:70
guard !isLoadingMore, !isLoading, !endReached else { return }
```

Protección de una condición de carrera **lógica**: sin esa guarda, el scroll rápido podría
disparar `loadNextPage` varias veces y duplicar filas en la lista. Como el ViewModel es
`@MainActor`, la guarda es suficiente: no hay dos hilos entrando a la vez.

### Cómo se dice en voz alta

> "Una condición de carrera ocurre cuando varias tareas acceden a un estado mutable
> compartido y al menos una escribe, de modo que el resultado depende del orden de llegada.
> La causa no es la mutabilidad por sí sola, es la combinación de compartir y escribir en
> paralelo. Swift lo ataca desde el diseño: los tipos de valor eliminan el estado compartido,
> los actors serializan el acceso, y `@MainActor` garantiza que el estado de interfaz se toque
> solo desde el hilo principal. Donde tengo estado compartido de verdad, como el diccionario
> de descargas en vuelo del cargador de imágenes, lo protejo con un `NSLock` para que la
> comprobación y la inserción sean atómicas."

---

## 7. Actors

### Qué es

Un tipo de referencia que **protege su propio estado**: solo una tarea a la vez puede entrar a
tocar sus propiedades. El compilador lo garantiza.

### Analogía

Una ventanilla de banco con fila. Adentro solo cabe una persona. No importa cuánta gente
llegue al mismo tiempo, el cajero atiende de uno en uno, así que la cuenta nunca queda a
medias.

### Código mínimo

```swift
actor Contador {
    private var valor = 0
    func incrementar() { valor += 1 }
    func leer() -> Int { valor }
}

let c = Contador()
await c.incrementar()      // await: puede haber fila
```

Todo acceso desde fuera del actor requiere `await`, porque puede que tengas que esperar turno.
Adentro del actor no hace falta.

### actor vs class

| | class | actor |
| --- | --- | --- |
| Tipo | referencia | referencia |
| Herencia | sí | no |
| Acceso a su estado | libre, sin protección | serializado por el compilador |
| Desde fuera | directo | con `await` |

Un actor **es** un tipo de referencia, igual que una clase. Es la respuesta correcta a
"¿cuáles son los tipos de referencia en Swift?": `class` y `actor`.

### En este proyecto

Este proyecto no define actors propios, y eso es defendible:

> "No definí actors personalizados porque el estado mutable de la app está concentrado en los
> ViewModels, que ya están aislados con `@MainActor`, que es un actor global. Donde sí tengo
> estado compartido fuera de la interfaz, en el cargador de imágenes, lo resolví con `NSLock`
> porque necesitaba acceso síncrono desde `cachedImage(for:)`, que se lee durante el render y
> no puede ser `await`. Si esa clase creciera, convertirla en actor sería el siguiente paso
> natural."

Esa respuesta vale más que decir "sí uso actors", porque muestra que sabes **cuándo no**.

### La trampa

**Reentrancia.** Un actor garantiza que no haya dos accesos simultáneos, pero **sí** permite
que un método se suspenda en un `await` y que mientras tanto entre otra llamada. Así que el
estado puede haber cambiado al reanudarse. Los actors resuelven los data races, no toda la
lógica de concurrencia.

---

## 8. @MainActor

### Qué es

Un actor global que representa el hilo principal. Marcar algo con `@MainActor` garantiza que
se ejecute ahí.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:4
@MainActor
final class CharactersViewModel: ObservableObject { ... }
```

Los cuatro ViewModels lo tienen: `CharactersViewModel`, `CharacterDetailViewModel`,
`FavoritesViewModel`, `MapViewModel`. También `RemoteImageModel` en
`Core/CachedAsyncImage.swift:111`.

Y esta es la razón técnica que hay que poder decir:

Un `@Published` que cambia dispara un redibujo de la vista. Redibujar **tiene que pasar en el
hilo principal**. Si el `fetch` termina en un hilo de fondo y asigna
`characters = result.items` desde ahí, estás tocando la interfaz desde fuera del hilo
principal: comportamiento indefinido, y en Xcode salta el *Main Thread Checker*.

Al marcar la clase completa `@MainActor`, **todos** sus métodos y propiedades quedan
garantizados en el hilo principal, sin tener que envolver cada asignación en
`DispatchQueue.main.async`.

```swift
// RickAndMortyTests/RickAndMortyTests.swift:78
@MainActor
func testLoadFirstPagePopulatesCharacters() async { ... }
```

Las pruebas también tienen que marcarse `@MainActor` para poder tocar el ViewModel. Es una
consecuencia directa: el aislamiento se propaga.

### Cómo se dice en voz alta

> "`@MainActor` es un actor global que representa el hilo principal. Marco los ViewModels
> completos con él porque publican estado que la vista observa, y cualquier cambio en un
> `@Published` dispara un redibujo, que tiene que ocurrir en el hilo principal. Marcando la
> clase entera me ahorro envolver cada asignación en un salto manual al main queue, y además
> el compilador me lo verifica en tiempo de compilación en lugar de que aparezca como un
> crash intermitente en tiempo de ejecución. El trabajo pesado sigue saliendo del hilo
> principal, porque `await` suspende sin bloquear: lo que se garantiza en el main es la
> actualización del estado, no la espera."

### La trampa

La pregunta buena es: "si el ViewModel es `@MainActor`, ¿la petición de red bloquea la
interfaz?" **No.** `await` suspende, no bloquea. La descarga la hace `URLSession` en sus
propios hilos; el ViewModel solo vuelve al hilo principal para asignar el resultado.

---

## 9. Sendable

### Qué es

Una marca que le dice al compilador: "este tipo es seguro de pasar entre contextos de
concurrencia distintos".

### Quién lo cumple automáticamente

- Structs y enums cuyas propiedades sean todas `Sendable`.
- Tipos inmutables (`let` en todo).
- Actors (por definición).

Una clase con estado mutable **no** es `Sendable`, porque cualquiera podría modificarla desde
otro hilo.

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:3
struct Character: Identifiable, Equatable, Hashable, Sendable { ... }

// RickAndMorty/Domain/Models.swift:38
struct Page<Item: Sendable>: Sendable { ... }

// RickAndMorty/Domain/CharacterRepository.swift:4
protocol CharacterRepository: Sendable { ... }

// RickAndMorty/Domain/UseCases.swift:4
struct GetCharactersUseCase: Sendable { ... }
```

Todo el dominio está marcado `Sendable`. Tiene sentido: son los datos que cruzan de la capa de
datos (que corre en hilos de fondo) a la de presentación (`@MainActor`).

### @unchecked Sendable

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:8
final class CoreDataCharacterStore: @unchecked Sendable { ... }

// RickAndMorty/Core/CachedAsyncImage.swift:12
final class ImageLoader: @unchecked Sendable { ... }
```

`@unchecked` significa: **"yo garantizo que es seguro, no lo verifiques"**. Es una promesa
manual al compilador, y hay que poder justificarla:

> "Marco estas clases `@unchecked Sendable` porque tienen estado mutable que el compilador no
> puede verificar solo, pero la seguridad está garantizada por otro mecanismo. En
> `CoreDataCharacterStore` todo acceso pasa por `context.perform` o `performAndWait`, que es
> el modelo de concurrencia de Core Data: cada contexto tiene su propia cola y serializa sus
> accesos. En `ImageLoader` el diccionario mutable está protegido por un `NSLock`. En ambos
> casos el `@unchecked` documenta que la sincronización existe pero es externa al sistema de
> tipos."

Eso es exactamente el tipo de respuesta que separa a un senior: no es "le puse `@unchecked`
para que compilara", es "le puse `@unchecked` porque la garantía la da Core Data / el lock".

### Cómo se dice en voz alta

> "`Sendable` es una marca de protocolo que indica que un tipo se puede cruzar con seguridad
> entre contextos de concurrencia. Los structs con propiedades `Sendable` lo cumplen solos;
> las clases con estado mutable no. Marco todo mi dominio como `Sendable` porque son
> justamente los datos que viajan de la capa de datos, que corre en fondo, a la presentación,
> que corre en el actor principal. Cuando una clase necesita ser `Sendable` pero su seguridad
> viene de un mecanismo externo, como la cola de un contexto de Core Data o un lock, uso
> `@unchecked Sendable` y documento por qué."

---

## 10. Puentes hacia el mundo viejo: continuations

### Qué es

Una forma de convertir una API vieja de callbacks en una función `async`.

### Código

```swift
func loQueSea() async -> Bool {
    await withCheckedContinuation { continuation in
        apiVieja { resultado in
            continuation.resume(returning: resultado)
        }
    }
}
```

La continuation "pausa" la función `async` y guarda el punto donde iba; cuando el callback
llega, `resume` la reanuda con el valor.

### En este proyecto

```swift
// RickAndMorty/Data/BiometricAuthenticator.swift:16
return await withCheckedContinuation { continuation in
    context.evaluatePolicy(policy, localizedReason: reason) { success, evalError in
        ...
        continuation.resume(returning: success)
    }
}
```

`LocalAuthentication` es una API de Apple basada en callbacks, no tiene versión `async`. La
continuation la envuelve para que el resto de la app pueda usar
`await biometric.authenticate(reason:)` como cualquier otra función asíncrona.

Esa es la respuesta a "cómo integrarías una librería vieja con async/await".

### La trampa

`checked` vs `unsafe`: `withCheckedContinuation` verifica en tiempo de ejecución que llames
`resume` **exactamente una vez**. Si no la llamas, la tarea se queda colgada para siempre. Si
la llamas dos veces, truena. `withUnsafeContinuation` no verifica y es un poco más rápida.
En producción se usa la `checked`.

---

## 11. Combine

### Qué es

El framework reactivo de Apple: modela valores que **cambian a lo largo del tiempo** como un
flujo al que te suscribes.

### Analogía

Suscribirte a un canal de YouTube. No preguntas cada rato si hay video nuevo: te suscribes y
te avisan. `sink` es apretar el botón de suscripción.

### Las tres piezas

| Pieza | Qué es |
| --- | --- |
| **Publisher** | emite valores a lo largo del tiempo |
| **Operador** | transforma el flujo (`map`, `filter`, `debounce`, ...) |
| **Subscriber** | recibe los valores (`sink`, `assign`) |

Y `AnyCancellable`: el "recibo" de la suscripción. Mientras lo conserves, la suscripción vive;
si se libera, se cancela sola. Por eso se guardan en un `Set<AnyCancellable>`.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:27
private func observeSearch() {
    $query
        .dropFirst()
        .debounce(for: .milliseconds(400), scheduler: DispatchQueue.main)
        .removeDuplicates()
        .sink { [weak self] _ in
            Task { await self?.loadFirstPage() }
        }
        .store(in: &cancellables)
}
```

Esta cadena es un ejemplo excelente para entrevista, porque **cada operador tiene una razón**:

- **`$query`**: el `$` da acceso al *projected value* de `@Published`, que es un publisher.
  `query` es el `String`; `$query` es "el flujo de todos los valores que ha tenido `query`".
- **`.dropFirst()`**: ignora el valor inicial. Sin esto, la app dispararía una búsqueda vacía
  apenas se crea el ViewModel.
- **`.debounce(400ms)`**: espera a que el usuario deje de teclear 400 milisegundos antes de
  emitir. Sin esto, escribir "Rick" lanzaría cuatro peticiones de red, una por letra.
- **`.removeDuplicates()`**: si el texto acaba igual que antes, no vuelve a buscar.
- **`.sink { [weak self] ... }`**: el suscriptor. `[weak self]` para no crear un ciclo de
  retención.
- **`.store(in: &cancellables)`**: guarda el recibo. Sin esta línea el `AnyCancellable` se
  liberaría al terminar la función y **la suscripción moriría de inmediato**. Es el error
  número uno con Combine.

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

Aquí Combine se usa para convertir Core Data en algo observable:

- **`Just`** emite un solo valor y termina: el estado actual de favoritos.
- **`Deferred`** retrasa la creación hasta que alguien se suscriba, para que lea el valor
  fresco y no uno capturado al construir el publisher.
- **`NotificationCenter.publisher`** escucha cada guardado del contexto.
- **`merge`** une los dos: "el estado actual, y además cada actualización".
- **`receive(on: DispatchQueue.main)`** garantiza que los valores lleguen en el hilo principal,
  porque quien se suscribe es un ViewModel `@MainActor`.
- **`eraseToAnyPublisher()`** borra el tipo concreto —que sería una cadena larguísima de
  genéricos— y expone solo `AnyPublisher<[Character], Never>`. Eso es **encapsulación**: el
  dominio no debe conocer que por dentro hay un `Merge<Deferred<Just<...>>, ...>`.

`Never` como tipo de error significa que este publisher **nunca falla**.

```swift
// RickAndMorty/Presentation/FavoritesViewModel.swift:38
observeFavorites()
    .receive(on: DispatchQueue.main)
    .assign(to: &$favorites)
```

`assign(to: &$favorites)` conecta el publisher directamente a una propiedad `@Published`. Esta
variante con `&$` **gestiona la cancelación sola**, por eso aquí no hace falta guardar un
`AnyCancellable`.

### Cómo se dice en voz alta

> "Combine modela valores que cambian en el tiempo como flujos a los que te suscribes. Lo uso
> en dos lugares. Uno, la búsqueda en vivo: tomo el publisher de la propiedad `@Published`
> `query`, le aplico `debounce` de 400 milisegundos y `removeDuplicates`, y así una petición
> por pausa de escritura en lugar de una por tecla. Dos, la observación de favoritos: convierto
> las notificaciones de guardado de Core Data en un publisher, lo combino con el estado inicial
> y lo expongo como `AnyPublisher`, de modo que la lista de favoritos se actualiza sola cuando
> se marca un favorito desde cualquier pantalla, sin que la vista tenga que refrescar a mano."

### Las trampas

**Trampa 1:** si no guardas el `AnyCancellable`, la suscripción muere de inmediato. Es el bug
clásico de "mi sink no se ejecuta".

**Trampa 2: `sink` vs `assign`.** `sink` ejecuta código; `assign` escribe directo en una
propiedad. `assign(to:on:)` con `on:` **retiene fuerte** el objeto y puede causar ciclos;
`assign(to: &$prop)` no.

**Trampa 3: `eraseToAnyPublisher()`** no es opcional en una API pública: sin él estarías
exponiendo el tipo interno completo de la cadena de operadores.

---

## 12. async/await vs Combine

Pregunta muy probable, porque este proyecto usa los dos.

| | async/await | Combine |
| --- | --- | --- |
| Modelo | un valor, una vez | muchos valores, en el tiempo |
| Lectura | secuencial, de arriba abajo | declarativa, en cadena |
| Errores | `try` / `do-catch` | tipo de error en la firma del publisher |
| Cancelación | integrada (`Task`) | manual (`AnyCancellable`) |
| Estado de Apple | el camino a futuro | mantenido, pero sin evolución activa |

### Cómo se dice en voz alta

> "Los uso para cosas distintas y creo que esa es la clave. `async/await` para operaciones
> puntuales que devuelven un resultado una vez, como una petición de red: se lee secuencial y
> el manejo de errores es el mismo que en código síncrono. Combine para flujos de valores en el
> tiempo, donde necesito operadores: la búsqueda con `debounce`, y la observación de favoritos
> que tiene que reemitir cada vez que cambia la base local. Si empezara hoy de cero, esa
> segunda parte la podría hacer con `AsyncStream` o con la macro `@Observable`, que es la
> dirección hacia la que va Apple, pero Combine sigue siendo la opción madura y la que integra
> mejor con `ObservableObject`."

---

[Anterior: 01 - Fundamentos de Swift](01-swift-fundamentos.md) | [Siguiente: 03 - SwiftUI](03-swiftui.md) | [Índice](README.md)
