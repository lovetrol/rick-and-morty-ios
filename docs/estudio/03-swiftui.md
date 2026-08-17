# 03 - SwiftUI

[Volver al índice](README.md)

---

## Contenido

- [1. Declarativo vs imperativo](#1-declarativo-vs-imperativo)
- [2. El protocolo View y some View](#2-el-protocolo-view-y-some-view)
- [3. Las vistas son structs desechables](#3-las-vistas-son-structs-desechables)
- [4. Property wrappers](#4-property-wrappers)
- [5. @StateObject vs @ObservedObject](#5-stateobject-vs-observedobject)
- [6. ObservableObject y @Published](#6-observableobject-y-published)
- [7. Ciclo de vida de una vista](#7-ciclo-de-vida-de-una-vista)
- [8. ViewBuilder](#8-viewbuilder)
- [9. Navegación](#9-navegación)
- [10. Layout y modificadores](#10-layout-y-modificadores)
- [11. List, ForEach e identidad](#11-list-foreach-e-identidad)
- [12. Interoperar con UIKit](#12-interoperar-con-uikit)
- [13. Accesibilidad](#13-accesibilidad)
- [14. SwiftUI vs UIKit](#14-swiftui-vs-uikit)

---

## 1. Declarativo vs imperativo

### Qué es

- **Imperativo** (UIKit): describes **los pasos** para llegar al resultado. "Crea la etiqueta,
  ponle este texto, agrégala a la vista, y cuando cambie el dato acuérdate de actualizarla".
- **Declarativo** (SwiftUI): describes **el resultado** en función del estado. "La pantalla es
  esta etiqueta con este texto". Cuando el estado cambia, el framework recalcula la pantalla.

### Analogía

Imperativo es dictarle el camino a un taxista calle por calle. Declarativo es decirle la
dirección y que él se encargue. Si hay tráfico, el taxista recalcula; tú no tienes que
acordarte de replanear la ruta.

En SwiftUI **tú nunca actualizas la interfaz a mano**. Actualizas el estado, y la interfaz es
una consecuencia.

### La fórmula que resume SwiftUI

```
Vista = f(Estado)
```

La vista es una **función pura del estado**. Mismo estado, misma pantalla, siempre.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:50
@ViewBuilder
private var content: some View {
    if viewModel.isLoading && viewModel.characters.isEmpty {
        skeletonList
    } else if let error = viewModel.errorMessage, viewModel.characters.isEmpty {
        ContentUnavailableView("Error", systemImage: "exclamationmark.triangle", description: Text(error))
    } else if viewModel.characters.isEmpty {
        ContentUnavailableView("Sin resultados", systemImage: "magnifyingglass")
    } else {
        List { ... }
    }
}
```

Este bloque es la definición de declarativo. No hay ningún `mostrarSpinner()` ni
`ocultarError()`. Están **descritos los cuatro estados posibles** de la pantalla —cargando,
error, vacío, con datos— y SwiftUI decide cuál pintar según el estado del ViewModel.

En UIKit lo equivalente serían cuatro vistas con `isHidden` y la responsabilidad manual de
que solo una esté visible a la vez, que es exactamente donde aparecen los bugs de "se quedó
el spinner encima".

### Cómo se dice en voz alta

> "En UIKit describes los pasos para mutar la interfaz y eres responsable de mantenerla
> sincronizada con los datos. En SwiftUI describes cómo se ve la interfaz para un estado dado,
> y el framework se encarga de recalcularla cuando el estado cambia. La consecuencia práctica
> es que desaparece toda una clase de bugs de sincronización: en mi lista de personajes tengo
> los cuatro estados —cargando, error, vacío y con datos— descritos en un solo lugar, y es
> imposible que dos se muestren a la vez."

---

## 2. El protocolo View y some View

### Qué es

Todo lo que se pinta en SwiftUI conforma el protocolo `View`, que exige una sola cosa: una
propiedad `body`.

```swift
struct MiVista: View {
    var body: some View {
        Text("Hola")
    }
}
```

### Qué significa `some View`

`some View` es un **tipo opaco** (*opaque return type*). Significa: "devuelvo **un** tipo
concreto que conforma `View`, siempre el mismo, pero no te voy a decir cuál".

### Por qué existe

El tipo real de una vista de SwiftUI es monstruoso. Un `VStack` con tres cosas adentro es
literalmente algo así:

```
VStack<TupleView<(Text, Image, HStack<TupleView<(Text, Spacer)>>)>>
```

Nadie va a escribir eso. `some View` deja que el compilador lo calcule y lo oculte.

### some vs any

| | `some View` | `any View` |
| --- | --- | --- |
| Cuándo se resuelve | en compilación | en ejecución |
| Cuántos tipos | uno solo, fijo | puede variar |
| Rendimiento | sin costo | pequeño costo de indirección |
| SwiftUI puede optimizar | sí, conoce el tipo | no |

SwiftUI usa `some` porque necesita conocer el tipo exacto para comparar el árbol de vistas
entre renders y actualizar solo lo que cambió.

### Cómo se dice en voz alta

> "`some View` es un tipo opaco: la función devuelve un tipo concreto que conforma `View`,
> pero no lo expone. Existe porque el tipo real de una jerarquía de vistas en SwiftUI es una
> anidación enorme de genéricos que nadie escribiría a mano. Y es `some` y no `any` porque
> SwiftUI necesita conocer el tipo exacto en compilación para comparar el árbol entre renders
> y actualizar solo lo que cambió; con `any` perdería esa información y el costo se pagaría en
> ejecución."

---

## 3. Las vistas son structs desechables

Este punto es el que más cuesta y el que más se pregunta.

### La idea

Una vista de SwiftUI **no es** un objeto que vive en pantalla, como un `UIView`. Es un
**struct ligero y desechable**: una descripción de lo que debería verse. SwiftUI lo crea, lee
su `body`, construye/actualiza el árbol real y **lo tira**. Puede recrearlo decenas de veces
por segundo.

### La consecuencia

Si la vista se destruye y se recrea constantemente, **no puede guardar estado en propiedades
normales**. Esa es la razón de que existan los property wrappers: `@State`, `@StateObject` y
compañía guardan el valor **fuera** del struct, en un almacenamiento que SwiftUI mantiene
asociado a la posición de esa vista en el árbol, y se lo vuelve a inyectar cada vez que la
recrea.

```swift
struct Contador: View {
    var n = 0                 // se pierde en cada render
    @State private var m = 0  // sobrevive: SwiftUI lo guarda aparte
    ...
}
```

### Cómo se dice en voz alta

> "Las vistas en SwiftUI son structs desechables, no objetos persistentes como en UIKit.
> SwiftUI las crea, lee el `body`, actualiza el árbol de renderizado y las descarta, y puede
> hacerlo muchas veces por segundo. Por eso el estado no puede vivir en propiedades normales
> del struct: los property wrappers como `@State` y `@StateObject` guardan el valor fuera de
> la vista, asociado a su posición en el árbol, y SwiftUI se lo reinyecta en cada
> reconstrucción."

---

## 4. Property wrappers

### Qué es un property wrapper

Un tipo que envuelve una propiedad y agrega comportamiento al leerla y escribirla. Se escribe
con `@`. Cada uno tiene tres caras:

- `nombre` — el valor envuelto (*wrapped value*).
- `$nombre` — el valor proyectado (*projected value*): en SwiftUI suele ser un `Binding`; en
  `@Published` es un publisher de Combine.
- `_nombre` — el wrapper en sí. Solo se usa en el `init`.

### La tabla completa

| Wrapper | Para qué | Quién es dueño del dato | Tipo de dato |
| --- | --- | --- | --- |
| `@State` | estado simple y local de una vista | la vista | valor (struct, Bool, Int...) |
| `@Binding` | referencia de lectura/escritura a un estado de otra vista | **otra** vista | valor |
| `@StateObject` | crear y poseer un objeto observable | la vista | clase `ObservableObject` |
| `@ObservedObject` | observar un objeto que te pasaron | **otro** | clase `ObservableObject` |
| `@EnvironmentObject` | objeto compartido inyectado por un ancestro | un ancestro | clase `ObservableObject` |
| `@Environment` | leer un valor del entorno del sistema | el sistema | cualquiera |
| `@Published` | (dentro del ViewModel) avisar que algo cambió | el ViewModel | cualquiera |
| `@AppStorage` | leer/escribir `UserDefaults` | el sistema | valor |
| `@FocusState` | control del foco de teclado | la vista | valor |

### @State

Estado local, privado, de tipo valor. Siempre `private`.

```swift
// RickAndMorty/Presentation/CharactersView.swift:5
@State private var showFilters = false

// RickAndMorty/Presentation/CharactersMapView.swift:6
@State private var selectedCharacterId: Int?

// RickAndMorty/ContentView.swift:5
@State private var showSplash = true

// RickAndMorty/Presentation/SplashView.swift:14
@State private var firstFrame: UIImage?
@State private var animated: UIImage?
```

Fíjate qué tienen en común: **son estado de interfaz pura**. Si el filtro está abierto, qué
marcador está seleccionado, si el splash sigue visible. Nada de eso pertenece al ViewModel
porque no es lógica de negocio, es estado visual de esa pantalla.

Esa distinción es una respuesta de entrevista por sí sola:

> "Uso `@State` para estado efímero de interfaz que no le importa a nadie fuera de la vista,
> como si una hoja está presentada. Todo lo que sea lógica o datos de negocio vive en el
> ViewModel."

### @Binding

Una conexión de dos vías con un `@State` que vive en otra vista. La vista hija no es dueña del
dato: lo lee y lo escribe, pero el dueño es el padre.

```swift
// RickAndMorty/Presentation/CharactersView.swift:190
private struct CharacterFiltersView: View {
    @Binding var status: CharacterStatus?
    @Binding var species: String
    ...
}
```

Y se le pasa con `$`:

```swift
// RickAndMorty/Presentation/CharactersView.swift:35
CharacterFiltersView(
    status: $viewModel.statusFilter,
    species: $viewModel.speciesFilter,
    ...
)
```

Aquí el `$` viene del `@Published` del ViewModel, y SwiftUI lo convierte en `Binding`. Cuando
el usuario cambia el picker, el valor sube al ViewModel sin ninguna línea de código de
sincronización.

```swift
// RickAndMorty/Presentation/CharactersView.swift:17
.searchable(text: $viewModel.query, prompt: "Buscar por nombre")
```

El campo de búsqueda escribe directo en `viewModel.query`, y eso es lo que dispara la cadena
de Combine con `debounce`.

### @Environment

Lee valores que el sistema o un ancestro pusieron en el entorno.

```swift
// RickAndMorty/Presentation/CharactersView.swift:194
@Environment(\.dismiss) private var dismiss
```

`dismiss` es una acción que cierra la hoja actual. No hay que pasarla a mano por la jerarquía.

```swift
// RickAndMorty/Presentation/CharacterDetailView.swift:5
@Environment(\.verticalSizeClass) private var verticalSizeClass
```

Con esto la vista de detalle sabe si el dispositivo está en horizontal (`.compact`) y
reacomoda la imagen al lado de los datos en lugar de arriba. Adaptabilidad sin código
específico de dispositivo:

```swift
// RickAndMorty/Presentation/CharacterDetailView.swift:22
if verticalSizeClass == .compact {
    HStack(alignment: .top, spacing: 16) { imagen; infoColumn }
} else {
    imagen
    infoColumn
}
```

---

## 5. @StateObject vs @ObservedObject

Esta es **la pregunta clásica de SwiftUI**. Hay que saberla perfecto.

### La diferencia en una frase

**`@StateObject` crea y posee el objeto: sobrevive a los redibujos.
`@ObservedObject` solo lo observa: si la vista se recrea, se pierde.**

### El bug que explica todo

```swift
struct Mala: View {
    @ObservedObject var vm = MiViewModel()   // BUG
    ...
}
```

Como la vista es un struct desechable que SwiftUI recrea muchas veces, esa línea **construye
un ViewModel nuevo en cada reconstrucción**. Resultado: la petición de red se relanza sola,
el estado se reinicia, la lista parpadea y vuelve al inicio. Es un bug real y difícil de
diagnosticar.

```swift
struct Buena: View {
    @StateObject private var vm = MiViewModel()   // correcto
    ...
}
```

`@StateObject` garantiza que el objeto se crea **una sola vez** por posición en el árbol, y
sobrevive a todas las reconstrucciones.

### La regla

- **Yo lo creo → `@StateObject`.**
- **Me lo pasaron → `@ObservedObject`.**

### En este proyecto

Las cuatro pantallas con ViewModel usan `@StateObject`, que es lo correcto porque cada una
**crea** el suyo:

```swift
// RickAndMorty/Presentation/CharactersView.swift:4
@StateObject private var viewModel: CharactersViewModel

init() {
    _viewModel = StateObject(wrappedValue: CharactersViewModel(
        getCharacters: DIContainer.shared.resolve(GetCharactersUseCase.self)
    ))
}
```

Aquí hay un detalle que vale oro explicar bien.

**¿Por qué `_viewModel` con guion bajo?** Porque no se está asignando el ViewModel, se está
asignando **el wrapper completo**. `_viewModel` es el `StateObject` en sí. Es la única forma
de inicializar un `@StateObject` con una dependencia inyectada desde fuera, porque un
`@StateObject` no se puede asignar después.

**¿Por qué `wrappedValue:` y no directamente?** Porque `StateObject(wrappedValue:)` recibe una
**autoclosure**: el ViewModel no se construye en ese momento, se construye solo la primera vez
que SwiftUI lo necesita. Por eso el `init()` de la vista puede ejecutarse muchas veces sin que
se creen ViewModels de más.

Ese matiz —"el `init` de la vista corre muchas veces, pero el ViewModel se crea una"— es una
respuesta de nivel senior.

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:90
@StateObject private var model = RemoteImageModel()
```

Mismo caso en la celda de imagen: el modelo tiene que sobrevivir a los re-renders de la fila,
si no la descarga se reiniciaría en cada scroll. De hecho el comentario del archivo lo dice:
esa fue exactamente la corrección al bug de "la imagen no carga hasta que me muevo".

### Cómo se dice en voz alta

> "`@StateObject` es para el objeto que la vista crea y posee: SwiftUI garantiza que se
> instancie una sola vez por posición en el árbol y que sobreviva a las reconstrucciones de la
> vista. `@ObservedObject` es para un objeto que te pasan desde fuera; la vista lo observa pero
> no lo posee. El error clásico es inicializar con `@ObservedObject`, porque como las vistas
> son structs que SwiftUI recrea constantemente, se construiría un ViewModel nuevo en cada
> reconstrucción y se perdería el estado. En mis pantallas uso `@StateObject` inicializándolo
> en el `init` con `_viewModel = StateObject(wrappedValue:)`, que además recibe una autoclosure,
> así que aunque el `init` de la vista corra muchas veces el ViewModel se construye una sola."

### La trampa moderna: @Observable

Desde iOS 17 existe la macro `@Observable`, que sustituye a `ObservableObject` + `@Published`
+ `@StateObject`:

```swift
@Observable
final class MiViewModel {
    var characters: [Character] = []      // sin @Published
}

struct MiVista: View {
    @State private var vm = MiViewModel()  // sin @StateObject
}
```

Ventajas: menos ceremonia, y sobre todo **granularidad**: con `ObservableObject` cualquier
cambio en cualquier `@Published` redibuja toda la vista que lo observa; con `@Observable`
SwiftUI rastrea qué propiedades leyó cada vista y solo redibuja las que de verdad dependen de
lo que cambió.

Buena respuesta si te preguntan por qué este proyecto no lo usa:

> "El proyecto usa `ObservableObject` con Combine porque la observación de favoritos se apoya
> en publishers y en `assign(to: &$favorites)`, que se integra directamente con `@Published`.
> Conozco `@Observable` de iOS 17 y sé que da observación más granular, porque rastrea qué
> propiedades lee cada vista en lugar de invalidar la vista completa. Migrar sería directo en
> los ViewModels que solo publican estado; el de favoritos requeriría cambiar el publisher por
> un `AsyncStream`."

---

## 6. ObservableObject y @Published

### Qué es

`ObservableObject` es un protocolo (de Combine) que hace que una **clase** pueda notificar
cambios. `@Published` marca qué propiedades disparan esa notificación.

Por dentro, `ObservableObject` tiene un publisher llamado `objectWillChange`, y `@Published`
lo dispara automáticamente **justo antes** de que el valor cambie.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:4
@MainActor
final class CharactersViewModel: ObservableObject {
    @Published var characters: [Character] = []
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?
    @Published var query: String = ""
    @Published var statusFilter: CharacterStatus?
    @Published var speciesFilter: String = ""
    @Published private(set) var endReached = false
```

Vale la pena poder justificar cada uno:

- `characters`, `isLoading`, `errorMessage`: estado que la vista pinta directamente.
- `query`, `statusFilter`, `speciesFilter`: entrada del usuario, en dos vías. Se escriben
  desde la vista vía `Binding` y se leen desde el ViewModel.
- `isLoadingMore`: separado de `isLoading` a propósito, porque la carga inicial muestra
  esqueleto y la paginación muestra un spinner en el pie. Son dos estados visuales distintos.
- `endReached`: `private(set)` porque solo el ViewModel decide cuándo se acabaron las páginas.

### La trampa

**`@Published` dispara `objectWillChange`, que invalida la vista COMPLETA** que observa ese
objeto, sin importar qué propiedad cambió. Por eso una clase con veinte `@Published` puede
provocar redibujos innecesarios. Es exactamente el problema que resuelve `@Observable`.

---

## 7. Ciclo de vida de una vista

### Los modificadores

| Modificador | Cuándo corre | Notas |
| --- | --- | --- |
| `.onAppear` | al aparecer | síncrono |
| `.onDisappear` | al desaparecer | síncrono |
| `.task { }` | al aparecer | **asíncrono, y se cancela solo al desaparecer** |
| `.task(id:)` | al aparecer y cada vez que cambia `id` | cancela la anterior |
| `.onChange(of:)` | cuando el valor cambia | |
| `.refreshable` | al hacer pull to refresh | asíncrono |

**`.task` es la que hay que preferir** para trabajo asíncrono, porque la cancelación viene
gratis: si el usuario sale de la pantalla antes de que termine la petición, la tarea se cancela
sola. Con `.onAppear { Task { ... } }` tendrías que gestionarlo a mano.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:45
.task { await viewModel.onAppearLoad() }
```

Y el método correspondiente tiene la guarda que evita recargar:

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:42
func onAppearLoad() async {
    guard characters.isEmpty, !isLoading else { return }
    await loadFirstPage()
}
```

Esto es importante: el `.task` puede dispararse más de una vez (por ejemplo al volver a la
pestaña). La guarda hace la operación **idempotente**: si ya hay datos, no vuelve a pedir.

```swift
// RickAndMorty/Presentation/CharactersView.swift:63
NavigationLink(value: character) { CharacterRow(character: character) }
    .task {
        await viewModel.loadNextPageIfNeeded(current: character)
    }
```

`.task` a nivel de fila. Cada celda, al aparecer, le avisa al ViewModel; el ViewModel decide si
está entre las últimas cinco y hay que pedir la siguiente página.

```swift
// RickAndMorty/Presentation/CharactersView.swift:70
.refreshable { await viewModel.loadFirstPage() }
```

Pull to refresh en una línea.

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:102
.onChange(of: url, initial: true) { _, newURL in
    model.load(newURL)
}
```

`initial: true` hace que también corra la primera vez, no solo cuando el valor cambie. Es lo
que dispara la carga inicial de la imagen.

### Cómo se dice en voz alta

> "Prefiero `.task` sobre `.onAppear` para trabajo asíncrono porque me da cancelación
> automática: cuando la vista desaparece, la tarea se cancela sola, así que si el usuario sale
> antes de que termine la petición no se queda trabajo huérfano. Además hago los métodos de
> carga idempotentes con un `guard`, porque `.task` puede dispararse más de una vez al volver
> a una pestaña y no quiero repetir la petición si ya tengo datos."

---

## 8. ViewBuilder

### Qué es

El atributo que permite escribir varias vistas seguidas dentro de un bloque, y usar `if` /
`switch` ahí adentro. Es lo que hace que la sintaxis de SwiftUI se sienta como un lenguaje
de plantillas.

Técnicamente es un *result builder*: transforma el bloque en una sola vista compuesta
(`TupleView`, `_ConditionalContent`, etc.).

### Cuándo hay que ponerlo a mano

`body` ya es `@ViewBuilder` implícitamente. Pero si extraes una propiedad calculada que
devuelve vistas distintas según una condición, **tienes que marcarla**, porque si no el
compilador exige un solo tipo de retorno.

```swift
// RickAndMorty/Presentation/CharactersView.swift:49
@ViewBuilder
private var content: some View {
    if ... { skeletonList }
    else if ... { ContentUnavailableView(...) }
    else { List { ... } }
}
```

Sin `@ViewBuilder`, esa propiedad no compila: `skeletonList`, `ContentUnavailableView` y
`List` son tipos distintos.

Otros en el proyecto:

```swift
// RickAndMorty/Presentation/CharactersView.swift:77
@ViewBuilder private var listFooter: some View

// RickAndMorty/Presentation/CharacterDetailView.swift:70
@ViewBuilder private var infoColumn: some View

// RickAndMorty/Presentation/FavoritesView.swift:29
@ViewBuilder private var favoritesList: some View
```

### La técnica de descomponer

Fíjate en el patrón: `CharactersView` no tiene un `body` gigante. Tiene un `body` corto que
compone `content`, y `content` compone `skeletonList` y `listFooter`. Es la forma idiomática
de mantener las vistas legibles, y además ayuda al compilador (los `body` enormes disparan el
error de "the compiler is unable to type-check this expression in reasonable time").

### La trampa

Un `ViewBuilder` soporta un número limitado de vistas seguidas (10). Si necesitas más, hay que
agrupar en `Group` o extraer subvistas. En la práctica, si llegas a 10 ya deberías extraer.

---

## 9. Navegación

### NavigationStack basada en valores

La forma moderna (iOS 16+) separa **el dato** de **la vista destino**:

```swift
NavigationLink(value: character) { CharacterRow(character: character) }
...
.navigationDestination(for: Character.self) { character in
    CharacterDetailView(character: character)
}
```

`NavigationLink(value:)` empuja un **valor** a la ruta; `.navigationDestination(for:)` declara
qué vista corresponde a cada tipo de valor. Requiere que el valor sea `Hashable`, y por eso
`Character` conforma `Hashable` en `Models.swift:3`.

### Por qué es mejor que la forma vieja

La forma antigua, `NavigationLink(destination:)`, **construía la vista destino de inmediato**,
aunque el usuario nunca tocara la fila. En una lista de cien elementos eso son cien vistas
de detalle construidas de más. Con la forma basada en valores, el destino se construye solo
al navegar.

Además permite navegación programática: si guardas la ruta en un
`@State private var path = NavigationPath()`, puedes empujar y sacar pantallas desde código,
o restaurar un deep link completo.

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:42
.navigationDestination(for: Character.self) { character in
    CharacterDetailView(character: character)
}
```

Está declarado en las tres pantallas que navegan a detalle: `CharactersView.swift:42`,
`FavoritesView.swift:23` y `CharactersMapView.swift:40`. Cada `NavigationStack` necesita el
suyo, porque el destino se registra en el stack, no globalmente.

### Sheets

```swift
// RickAndMorty/Presentation/CharactersView.swift:34
.sheet(isPresented: $showFilters) {
    CharacterFiltersView(...)
}
```

Presentación modal atada a un `@State` booleano. Se cierra desde dentro con
`@Environment(\.dismiss)`.

### La trampa

Poner un `NavigationStack` dentro de otro. Cada pantalla del `TabView` tiene el suyo, que es
lo correcto; pero anidar dentro de una pantalla ya envuelta rompe la barra de navegación y
duplica títulos.

---

## 10. Layout y modificadores

### Los tres contenedores base

- `VStack` — vertical
- `HStack` — horizontal
- `ZStack` — en capas, uno encima de otro

```swift
// RickAndMorty/ContentView.swift:8
ZStack {
    MainTabView()
    if showSplash {
        SplashView { ... }
            .transition(.opacity)
            .zIndex(1)
    }
}
```

El splash se pinta **encima** de la app con `ZStack` y `zIndex(1)`, y al terminar se funde con
`.transition(.opacity)` dentro de un `withAnimation`. Así la app ya está montada por debajo
cuando el splash desaparece: no hay salto ni pantalla en blanco.

### El orden de los modificadores importa

Esto es pregunta de entrevista y sorprende a mucha gente.

```swift
Text("Hola").padding().background(.red)   // el rojo INCLUYE el padding
Text("Hola").background(.red).padding()   // el rojo solo cubre el texto
```

La razón es que cada modificador **envuelve** la vista anterior en una nueva. No estás
configurando un objeto, estás construyendo capas. `.padding()` crea una vista con margen y
`.background()` pinta detrás de lo que recibió.

### GeometryReader

Da acceso al tamaño disponible. Se usa cuando necesitas calcular medidas.

```swift
// RickAndMorty/Presentation/SplashView.swift:18
GeometryReader { geo in
    ...
    let maxW = geo.size.width * widthFraction
    let maxH = geo.size.height * widthFraction
    let w = min(maxW, maxH * aspect)
    let h = w / aspect
    GIFPlayerView(image: display, contentMode: .scaleAspectFit).frame(width: w, height: h)
}
```

Cálculo para que el GIF quepa en cualquier orientación conservando su proporción: se limita
por ancho **y** por alto, y gana la restricción menor.

Ojo: `GeometryReader` ocupa todo el espacio disponible y no se ajusta a su contenido, por eso
suele necesitar un `.frame` explícito. Se usa solo cuando hace falta de verdad.

### frame

```swift
.frame(width: 56, height: 56)                    // tamaño fijo
.frame(maxWidth: .infinity)                      // ocupa todo el ancho disponible
.frame(maxWidth: .infinity, maxHeight: .infinity) // ocupa todo
```

`.frame(maxWidth: .infinity)` sobre un `Label` dentro de un botón es el truco para que el
botón ocupe el ancho completo (`CharacterDetailView.swift:44`).

---

## 11. List, ForEach e identidad

### La identidad es lo que importa

SwiftUI necesita saber **qué fila es cuál** entre dos renders para poder animar inserciones,
mover celdas y no recrear todo.

```swift
// RickAndMorty/Presentation/CharactersView.swift:59
ForEach(viewModel.characters) { character in ... }
```

No lleva `id:` porque `Character` conforma `Identifiable` y ya tiene `id`. Si no lo
conformara, habría que escribir `ForEach(characters, id: \.id)`.

```swift
// RickAndMorty/Presentation/CharactersView.swift:116
List(0..<8, id: \.self) { _ in ... }
```

Para el esqueleto se usa `id: \.self` porque son enteros sueltos, cada uno es su propio
identificador.

### La trampa: usar el índice como id

```swift
ForEach(0..<items.count, id: \.self) { i in Text(items[i].name) }   // MAL
```

Si se inserta un elemento al principio, todos los índices se recorren y SwiftUI cree que
**todas** las filas cambiaron. Se pierden las animaciones y el estado interno de las celdas se
mezcla. Siempre hay que usar un identificador estable del dato.

### El pie de lista de este proyecto

```swift
// RickAndMorty/Presentation/CharactersView.swift:77
@ViewBuilder
private var listFooter: some View {
    if !viewModel.endReached {
        HStack { InlineSpinner(); Text("Cargando más personajes…") }
            .task {
                while !Task.isCancelled && !viewModel.endReached {
                    await viewModel.loadNextPage()
                    try? await Task.sleep(nanoseconds: 400_000_000)
                }
            }
    } else {
        Text("No hay más personajes")
    }
}
```

Es una solución con criterio y se puede defender bien:

> "El pie de lista cumple dos funciones. Visualmente, mientras queden páginas siempre muestra
> el indicador de carga, no solo durante la descarga en curso, para que el usuario nunca crea
> que llegó al final por error; cuando ya no hay más, lo cambia por un mensaje explícito.
> Funcionalmente, mientras el pie está en pantalla sigue pidiendo la siguiente página aunque
> el usuario se quede quieto, con una pausa de 400 milisegundos entre intentos, y el bucle es
> cooperativo: revisa `Task.isCancelled`, y el `.task` de SwiftUI se cancela solo cuando el pie
> sale de pantalla."

### Estados vacíos

```swift
ContentUnavailableView("Sin resultados", systemImage: "magnifyingglass")
```

Componente nativo (iOS 17+) para estados vacíos y de error. Usarlo en lugar de un `Text`
suelto es un detalle de calidad: da el aspecto estándar del sistema gratis.

### Redacted

```swift
// RickAndMorty/Presentation/CharactersView.swift:115
List(0..<8, id: \.self) { _ in
    CharacterRow(character: .placeholder)
        .redacted(reason: .placeholder)
}
.disabled(true)
```

Esqueleto de carga: se pintan ocho filas reales con datos falsos y `.redacted` las muestra
atenuadas. Es mejor que un spinner centrado porque **anticipa la estructura** de lo que va a
llegar, y la transición al contenido real no cambia el layout. `.disabled(true)` evita que
alguien toque una fila falsa.

---

## 12. Interoperar con UIKit

### Qué es

Cuando SwiftUI no tiene algo, se envuelve el componente de UIKit con `UIViewRepresentable`
(o `UIViewControllerRepresentable`).

### En este proyecto

```swift
// RickAndMorty/Core/GIFImage.swift:68
struct GIFPlayerView: UIViewRepresentable {
    let image: UIImage
    var contentMode: UIView.ContentMode = .scaleAspectFit

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = contentMode
        view.image = image
        view.startAnimating()
        ...
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.contentMode = contentMode
        if uiView.image !== image { uiView.image = image }
        if !uiView.isAnimating { uiView.startAnimating() }
    }
}
```

El protocolo pide dos métodos:

- **`makeUIView`**: se llama **una vez**, crea la vista de UIKit.
- **`updateUIView`**: se llama cada vez que cambia el estado de SwiftUI, para sincronizar.

Y hay un detalle fino que vale la pena señalar: en la línea 88 se usa `!==` (identidad de
referencia), no `!=`. Comparar dos `UIImage` por igualdad sería costoso; comparar si son
literalmente el mismo objeto es instantáneo. Es un uso legítimo del operador de identidad, que
solo existe para tipos de referencia.

### Por qué existe aquí

SwiftUI no reproduce GIFs animados de forma nativa. La solución fue decodificar el GIF con
`ImageIO` (sin dependencias externas) y reproducirlo en un `UIImageView`, que sí sabe animar
un `UIImage` con múltiples fotogramas.

### Cómo se dice en voz alta

> "Cuando SwiftUI no cubre algo, uso `UIViewRepresentable` para envolver el componente de
> UIKit. En este proyecto lo necesité para el GIF del splash, porque SwiftUI no anima GIFs
> nativamente: decodifico los fotogramas con ImageIO y los reproduzco en un `UIImageView`
> envuelto. El protocolo pide `makeUIView`, que corre una vez, y `updateUIView`, que sincroniza
> el estado de SwiftUI con la vista de UIKit en cada cambio."

---

## 13. Accesibilidad

Este proyecto tiene accesibilidad trabajada, y es un punto a favor que casi nadie menciona en
entrevista.

```swift
// RickAndMorty/Presentation/CharactersView.swift:146
.accessibilityElement(children: .ignore)
.accessibilityLabel("\(character.name). \(character.species), \(character.status.label)")
.accessibilityHint("Toca para ver el detalle")
```

- **`.accessibilityElement(children: .ignore)`** fusiona la fila en un solo elemento. Sin esto,
  VoiceOver leería la imagen, el nombre y la especie como tres cosas separadas.
- **`.accessibilityLabel`** dicta la frase completa y natural.
- **`.accessibilityHint`** explica qué pasa al tocar.
- **`.accessibilityHidden(true)`** en las imágenes decorativas
  (`CharactersView.swift:135`), porque la información ya está en el label de la fila.
- **`.accessibilityValue`** en los episodios (`CharacterDetailView.swift:140`) para comunicar
  el estado visto / no visto.

### Cómo se dice en voz alta

> "Traté la accesibilidad como parte del trabajo, no como un extra. Las filas las agrupo con
> `accessibilityElement(children: .ignore)` y les doy un label completo, para que VoiceOver lea
> una frase natural en lugar de tres fragmentos sueltos; las imágenes decorativas las oculto
> porque su información ya está en el label; y en los episodios uso `accessibilityValue` para
> comunicar el estado de visto. También los estados de carga tienen label, para que quien usa
> VoiceOver sepa que algo está pasando."

---

## 14. SwiftUI vs UIKit

| | UIKit | SwiftUI |
| --- | --- | --- |
| Paradigma | imperativo | declarativo |
| Antigüedad | 2008, maduro | 2019, en evolución |
| Vistas | clases (`UIView`), persistentes | structs, desechables |
| Layout | Auto Layout / frames | stacks y modificadores |
| Estado | manual, tú sincronizas | automático, la vista deriva del estado |
| Multiplataforma | iOS | iOS, macOS, watchOS, tvOS, visionOS |
| Control fino | total | limitado en casos raros |
| Previews | no | sí, en vivo |

### Cómo se dice en voz alta

> "SwiftUI reduce muchísimo el código y elimina toda una categoría de bugs de sincronización
> entre datos e interfaz, además de darte previews en vivo y multiplataforma. UIKit sigue
> siendo más maduro y da control más fino en casos específicos, sobre todo en animaciones
> complejas o componentes muy personalizados. En la práctica no son excluyentes: este proyecto
> es SwiftUI y donde el framework no llegaba, el GIF animado del splash, bajé a UIKit con
> `UIViewRepresentable`. Esa interoperabilidad es lo que hace viable adoptar SwiftUI en
> proyectos reales."

---

[Anterior: 02 - Concurrencia](02-concurrencia.md) | [Siguiente: 04 - Arquitectura](04-arquitectura.md) | [Índice](README.md)
