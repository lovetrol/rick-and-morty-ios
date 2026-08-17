# 01 - Fundamentos de Swift

[Volver al índice](README.md)

---

## Contenido

- [1. Tipos de valor y tipos de referencia (struct vs class)](#1-tipos-de-valor-y-tipos-de-referencia-struct-vs-class)
- [2. let vs var](#2-let-vs-var)
- [3. Optionals](#3-optionals)
- [4. Enums](#4-enums)
- [5. Protocolos](#5-protocolos)
- [6. Extensions](#6-extensions)
- [7. Closures](#7-closures)
- [8. ARC y ciclos de retención](#8-arc-y-ciclos-de-retención)
- [9. Generics](#9-generics)
- [10. Manejo de errores](#10-manejo-de-errores)
- [11. Niveles de acceso](#11-niveles-de-acceso)
- [12. final, static y class](#12-final-static-y-class)
- [13. Protocolos de la librería estándar](#13-protocolos-de-la-librería-estándar)
- [14. Propiedades: almacenadas, calculadas, lazy y observadores](#14-propiedades-almacenadas-calculadas-lazy-y-observadores)
- [15. Funciones de orden superior](#15-funciones-de-orden-superior)
- [16. callAsFunction](#16-callasfunction)

---

## 1. Tipos de valor y tipos de referencia (struct vs class)

### Qué es

Un **tipo de valor** se copia cuando lo asignas o lo pasas a una función. Un **tipo de
referencia** no se copia: se comparte, y todos apuntan al mismo objeto en memoria.

### Analogía

Imagina un dato guardado en dos formas distintas.

**Struct = un papelito con el dato escrito.** Si te doy una copia del papelito y tú tachas
y escribes otra cosa, mi papelito sigue igual. Somos dos papelitos independientes.

**Class = un papelito con la dirección de una casa.** Si te doy la dirección y tú vas y
pintas la sala de rojo, cuando yo llegue a *mi* dirección voy a ver la sala roja. Es la
misma casa.

### Código mínimo

```swift
struct PuntoValor { var x = 0 }
class  PuntoRef   { var x = 0 }

var a = PuntoValor()
var b = a          // COPIA
b.x = 99
print(a.x)         // 0    a ni se enteró

let c = PuntoRef()
let d = c          // MISMA referencia
d.x = 99
print(c.x)         // 99   c sí cambió
```

### La matriz completa de let y var

Esta tabla es la que confunde a todo el mundo. Son dos preguntas distintas:

- `let` vs `var` responde: **¿puedo modificarlo?**
- struct vs class responde: **cuando lo modifico, ¿quién más se entera?**

```swift
struct S { var x = 0 }
class  C { var x = 0 }

var s1 = S();  s1.x = 5   // OK. Y nadie más se entera.
let s2 = S();  s2.x = 5   // ERROR de compilación.
var c1 = C();  c1.x = 5   // OK. Y todos los que apunten ahí lo ven.
let c2 = C();  c2.x = 5   // OK. La casa sigue abierta.
```

**La regla que resuelve las cuatro:** `let` siempre congela el papelito.
Con struct, el papelito **son** los datos, así que congela los datos.
Con class, el papelito es **solo la dirección**, así que congela la dirección, y
la casa queda abierta para modificarse por dentro.

Lo que `let` prohíbe en una clase es esto:

```swift
let c2 = C()
c2 = C()          // ERROR. Estás cambiando la dirección escrita en el papelito.
c2.x = 5          // OK.    Estás entrando a la casa y moviendo un mueble.
```

### Otras diferencias

| | struct | class |
| --- | --- | --- |
| Semántica | valor (se copia) | referencia (se comparte) |
| Herencia | no hereda de otro struct | sí puede heredar |
| Memoria | normalmente en el stack | siempre en el heap |
| Gestión de memoria | no necesita ARC | ARC cuenta referencias |
| `deinit` | no tiene | sí tiene |
| Comparación de identidad (`===`) | no aplica | sí aplica |
| Inicializador | Swift genera uno gratis con todas las propiedades | hay que escribirlo |
| Mutar propiedades desde un método | requiere `mutating` | no requiere nada |
| Seguridad en concurrencia | alta, cada hilo tiene su copia | baja, hay que sincronizar |

### Qué es `mutating`

Un método de un struct que cambia sus propias propiedades tiene que marcarse `mutating`,
porque técnicamente está **reemplazando el struct completo** por uno nuevo.

```swift
struct Contador {
    var valor = 0
    mutating func incrementar() { valor += 1 }
}
```

Una clase no lo necesita: como es una referencia, entrar a modificarse a sí misma no
reemplaza nada.

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:3
struct Character: Identifiable, Equatable, Hashable, Sendable {
    let id: Int
    let name: String
    ...
}
```

`Character` es struct **a propósito**. Es un modelo de dominio: datos puros que viajan de
la capa de datos a la vista. Al ser struct, cuando el ViewModel se lo pasa a la vista no
hay riesgo de que alguien lo modifique por debajo y provoque un estado inconsistente.
Además todas sus propiedades son `let`, así que es un modelo inmutable.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:5
@MainActor
final class CharactersViewModel: ObservableObject { ... }
```

El ViewModel es clase **también a propósito**: necesita ser compartido (la vista lo observa),
necesita tener identidad y tiene que conformar `ObservableObject`, que exige un tipo de
referencia.

### Cómo se dice en voz alta

> "Un struct es un tipo de valor: se copia al asignarse o al pasarse a una función, así que
> cada quien trabaja sobre su propia copia y nadie modifica lo tuyo sin que te enteres.
> Una clase es un tipo de referencia: se comparte, todos apuntan a la misma instancia en el
> heap, tiene identidad y la gestiona ARC. Yo uso struct por defecto para modelos de datos
> —como `Character` en el dominio— y clase cuando necesito identidad o estado compartido,
> como los ViewModels, que además tienen que ser `ObservableObject`."

### Las trampas

**Trampa 1: "struct significa inmutable".** No. Struct significa **que no se comparte**. Un
struct declarado con `var` se modifica sin problema. La inmutabilidad la da `let`, no el struct.

**Trampa 2: "copiar un array grande debe ser carísimo".** No, por **copy-on-write**. `Array`,
`String`, `Dictionary` y `Set` son structs, pero por dentro comparten el buffer hasta que
alguien escribe. Solo en ese momento se hace la copia real.

```swift
var a = [1, 2, 3]
var b = a        // NO copió nada todavía, comparten buffer
b.append(4)      // AQUÍ sí copia, porque b escribió
```

**Trampa 3: la copia de un struct es superficial (shallow).** Si un struct contiene una clase,
lo que se copia es la referencia, no el objeto.

```swift
class Motor { var hp = 100 }
struct Coche { var motor = Motor() }

var c1 = Coche()
var c2 = c1              // se copió el struct...
c2.motor.hp = 500        // ...pero el motor es la MISMA instancia
print(c1.motor.hp)       // 500
```

**Trampa 4: "¿qué es reference type en Swift?"** Solo hay dos: **`class` y `actor`**.
(Las closures también se comportan como referencias.) Todo lo demás —`struct`, `enum`,
tuplas, `Int`, `String`, `Array`, `Dictionary`, `Set`, `Optional`, `Result`— es tipo de valor.

---

## 2. let vs var

### Qué es

`let` declara una constante: una vez asignada, no se puede reasignar.
`var` declara una variable: se puede reasignar.

### Código mínimo

```swift
let nombre = "Martin"
nombre = "Otro"          // ERROR

var edad = 30
edad = 31                // OK
```

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:3
struct Character: ... {
    let id: Int
    let name: String
    ...
}
```

Todo `let`: un `Character` que sale del repositorio no puede ser alterado por la vista.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:14
@Published private(set) var endReached = false
```

`var` porque el ViewModel sí necesita cambiarlo, pero `private(set)` para que
**solo el ViewModel lo escriba** y la vista únicamente lo lea.

### Cómo se dice en voz alta

> "Declaro todo con `let` por defecto y solo lo cambio a `var` cuando de verdad necesito
> reasignarlo. Eso le da al compilador más información para optimizar, y sobre todo hace
> explícito qué parte del estado puede cambiar. Cuando algo tiene que ser mutable pero solo
> desde adentro, uso `private(set) var`."

### La trampa

`let` en una clase no vuelve inmutable el objeto, solo la referencia. Ver la matriz
de la sección anterior.

---

## 3. Optionals

### Qué es

Un tipo que dice: "aquí puede haber un valor, o puede no haber nada". Ese "nada" es `nil`.

### Por qué existe

En otros lenguajes cualquier objeto podía ser nulo sin avisar, y el crash aparecía en
producción con el usuario adentro (el clásico null pointer exception). Swift movió ese
problema de **tiempo de ejecución** a **tiempo de compilación**: si algo puede faltar, el
tipo está obligado a declararlo con `?`, y el compilador no te deja usarlo hasta que manejes
el caso vacío.

### Analogía

Un optional es un **sobre cerrado**. Puede traer una carta o estar vacío. No puedes leer la
carta sin abrir el sobre. Abrirlo se llama **desenvolver** (*unwrap*).

### Dato que suena a senior

`String?` es azúcar sintáctica de un enum de la librería estándar:

```swift
enum Optional<Wrapped> {
    case none              // nil
    case some(Wrapped)     // hay valor
}
```

Por eso `String?` es exactamente `Optional<String>`. Y como es un enum, **es tipo de valor**.

### Las cinco formas de desenvolver

**1. `if let` — si trae algo, úsalo aquí adentro.**

```swift
if let apodo {                    // Swift 5.7+: no hace falta repetir el nombre
    print("Hola \(apodo)")        // aquí apodo ya es String, no String?
}
```

**2. `guard let` — si no trae nada, me salgo.**

```swift
func saludar(apodo: String?) {
    guard let apodo else { return }
    print("Hola \(apodo)")        // vive en TODA la función a partir de aquí
}
```

**3. `??` — nil coalescing, valor de respaldo.**

```swift
let mostrar = apodo ?? "Invitado"
```

**4. `?.` — optional chaining.**

```swift
let largo = apodo?.count          // Int?  (nil si apodo era nil)
```

**5. `!` — force unwrap. Truena si está vacío.**

```swift
let seguro = apodo!
```

### if let vs guard let

| | `if let` | `guard let` |
| --- | --- | --- |
| La variable vive | solo dentro del bloque | en todo el resto de la función |
| Sirve para | manejar los dos casos | salir temprano si falta algo |
| El bloque contrario | opcional | obligatorio, y debe salir (`return`, `throw`, `continue`) |

`guard` evita la pirámide de anidamiento: en vez de cinco `if let` encajados, cinco `guard`
planos al inicio y el resto de la función en un solo nivel.

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:72
guard let url else { throw APIError.invalidURL }
```

Salida temprana clásica: si la URL no se pudo construir, no tiene caso seguir.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:43
guard characters.isEmpty, !isLoading else { return }
```

Un `guard` con dos condiciones: solo carga si la lista está vacía **y** no hay una carga
en curso. Esto evita disparar la petición dos veces.

```swift
// RickAndMorty/Data/Mappers.swift:8
status: CharacterStatus(rawValue: status.lowercased()) ?? .unknown
```

`init(rawValue:)` de un enum devuelve optional. Si la API manda un estado desconocido, en
vez de tronar cae en `.unknown`. Es defensa contra cambios del backend.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:88
status: statusFilter?.rawValue
```

Optional chaining: si no hay filtro de estado, manda `nil` y la API ignora el parámetro.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:99
errorMessage = (error as? APIError)?.message ?? "Ocurrio un error inesperado"
```

Tres cosas en una línea: `as?` intenta el casteo (devuelve optional), `?.` accede solo si
funcionó, y `??` pone un mensaje genérico si no. Nunca truena.

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:143
name: name ?? "",
```

Core Data devuelve `String?` en sus atributos, así que al mapear a dominio se aterriza cada
uno con un valor por defecto.

### Cómo se dice en voz alta

> "Los optionals hacen explícita en el sistema de tipos la posibilidad de que un valor no
> exista. Es la forma en que Swift previene en tiempo de compilación los null pointer
> exceptions que otros lenguajes solo descubren en tiempo de ejecución. Uso `guard let`
> cuando el valor es un requisito para continuar, porque me deja salir temprano y trabajar
> el resto de la función con datos garantizados; `if let` cuando ambos caminos son válidos;
> y `??` cuando tengo un valor por defecto razonable."

### Sobre el force unwrap

> "Evito el force unwrap en producción, porque le quita al compilador justo la garantía por
> la que existen los optionals: convierte un error manejable en un crash. Lo acepto solo
> cuando la ausencia sería un error de programación irrecuperable, por ejemplo resolver una
> dependencia que yo mismo registré en el contenedor de DI. Para lo que venga de red, disco
> o del usuario, uso `guard let`, `if let` o `??`."

En este proyecto los `!` que hay están justo en ese caso permitido:

```swift
// RickAndMorty/DI/AppAssembly.swift:23
api: resolver.resolve(RickAndMortyAPI.self)!,
```

Si esa dependencia no resuelve es porque olvidé registrarla: es un error mío, de
configuración, y es preferible que truene en desarrollo a que la app siga en un estado
inválido.

### Las trampas

**Trampa 1:** `nil` no es lo mismo que `0` ni que `""`. `""` es un valor (un string vacío);
`nil` es la ausencia de valor.

**Trampa 2:** un optional puede contener otro optional (`String??`). Un `if let`
desenvuelve una sola capa.

**Trampa 3:** `try!` y `as!` comparten exactamente el mismo problema que `!`: apagan la red
de seguridad.

**Trampa 4:** el implicitly unwrapped optional (`String!`) es un optional que se
auto-desenvuelve al usarse. Aparece en `@IBOutlet` de UIKit y en código puenteado desde
Objective-C. No conviene escribirlo a mano.

---

## 4. Enums

### Qué es

Un tipo que enumera un conjunto **cerrado y finito** de casos posibles.

### Analogía

Un semáforo. No existe un cuarto color. Si tu tipo es "semáforo", el compilador sabe que
solo hay tres estados y puede verificar que los manejes todos.

### Código mínimo

```swift
enum Estado {
    case cargando
    case exito
    case error
}
```

### Raw values

Un enum puede respaldarse en un tipo primitivo. Eso le da `rawValue` y un
`init?(rawValue:)` que devuelve optional.

```swift
enum CharacterStatus: String {
    case alive     // rawValue == "alive"
    case dead
    case unknown
}

CharacterStatus(rawValue: "alive")   // Optional(.alive)
CharacterStatus(rawValue: "xyz")     // nil
```

### Valores asociados

Cada caso puede cargar datos distintos. Esto es lo que hace a los enums de Swift mucho más
potentes que los de otros lenguajes.

```swift
enum APIError {
    case invalidURL
    case requestFailed(Int)    // este caso trae el código HTTP
}
```

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:16
enum CharacterStatus: String, Sendable, Hashable, CaseIterable {
    case alive
    case dead
    case unknown

    var label: String {
        switch self {
        case .alive: return "Vivo"
        case .dead: return "Muerto"
        case .unknown: return "Desconocido"
        }
    }
}
```

Tres cosas que vale la pena poder defender:

- **`: String`** para que el `rawValue` sea el que manda la API y se pueda mapear directo.
- **`CaseIterable`** genera `allCases` automáticamente. Por eso el picker de filtros puede
  hacer `ForEach(CharacterStatus.allCases, ...)` en `CharactersView.swift:202` sin
  mantener una lista a mano.
- **`var label`** es una propiedad calculada dentro del enum: mantiene la traducción a
  español pegada al modelo, en un solo lugar.

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:4
enum APIError: LocalizedError {
    case invalidURL
    case requestFailed(Int)
    case noConnection
    case decoding
}
```

Enum con valor asociado (`requestFailed` carga el código HTTP) usado como tipo de error.

```swift
// RickAndMorty/Presentation/SimulatedLocation.swift:4
enum SimulatedLocation {
    static func coordinate(for characterId: Int) -> CLLocationCoordinate2D { ... }
}
```

Aquí el enum se usa **sin ningún caso**, solo como espacio de nombres para funciones
estáticas. Es un truco idiomático: un enum sin casos **no se puede instanciar**, lo que deja
claro que es un contenedor de utilidades y no un objeto. Lo mismo pasa con
`AppLog` en `Core/AppLogger.swift:4` y `GIFDecoder` en `Core/GIFImage.swift:7`.

### Cómo se dice en voz alta

> "Un enum modela un conjunto cerrado de estados. Su ventaja frente a usar strings o enteros
> sueltos es que el compilador verifica exhaustividad: si agrego un caso nuevo, todos los
> `switch` que no lo contemplan dejan de compilar, así que el error aparece en compilación y
> no en producción. En Swift además pueden llevar valores asociados, lo que permite modelar
> estados que cargan información distinta, como mi `APIError`, donde `requestFailed` trae el
> código HTTP."

### Las trampas

**Trampa 1: "¿enum es tipo de valor o de referencia?"** Tipo de **valor**.

**Trampa 2:** el `switch` sobre un enum tiene que ser exhaustivo. Poner `default` "por si
acaso" es un antipatrón: rompe justo la garantía por la que usas enum, porque al agregar
un caso nuevo el compilador ya no te avisa.

**Trampa 3:** `init?(rawValue:)` es fallible (devuelve optional), por eso siempre lleva
`??` de respaldo al mapear desde la red.

---

## 5. Protocolos

### Qué es

Un contrato: una lista de propiedades y funciones que un tipo se compromete a tener. Define
**qué** se puede hacer, no **cómo**.

### Analogía

El menú de un restaurante. El menú dice "hay enchiladas". No dice quién las cocina ni con
qué receta. Puedes cambiar al cocinero completo y, mientras el menú se respete, quien pide
no se entera.

Ahí, el **protocolo es el menú** y la **implementación es la cocina**.

### Código mínimo

```swift
protocol Saludador {
    func saludar() -> String
}

struct EnEspanol: Saludador {
    func saludar() -> String { "Hola" }
}

struct EnIngles: Saludador {
    func saludar() -> String { "Hello" }
}

func imprimir(_ s: Saludador) { print(s.saludar()) }   // no le importa cuál sea
```

### Protocolo vs clase abstracta

Esta comparación es pregunta frecuente de entrevista.

| | Protocolo | Clase abstracta (otros lenguajes) |
| --- | --- | --- |
| Cuántos puedes adoptar | varios a la vez | una sola (herencia simple) |
| Quién puede adoptarlo | struct, enum, class, actor | solo clases |
| Estado almacenado | no puede tener propiedades almacenadas | sí |
| Implementación por defecto | sí, con `extension` | sí |
| Relación | "se comporta como" | "es un" |

Swift **no tiene clases abstractas** como palabra clave. Lo que se usa en su lugar es
protocolo + extensión de protocolo, que da lo mismo (contrato + implementación por defecto)
sin obligar a herencia.

### Extensiones de protocolo

Un protocolo puede traer implementación por defecto. Quien lo adopte la hereda gratis, y
puede sobrescribirla si quiere.

```swift
protocol Saludador {
    func saludar() -> String
}

extension Saludador {
    func saludar() -> String { "Hola por defecto" }
}

struct Simple: Saludador {}       // ya funciona, no implementó nada
```

Esto es la base de lo que se llama **programación orientada a protocolos**: en vez de una
jerarquía de herencia vertical, se componen capacidades horizontalmente.

### En este proyecto

```swift
// RickAndMorty/Domain/CharacterRepository.swift:4
protocol CharacterRepository: Sendable {
    func getCharacters(page: Int, name: String?, status: String?, species: String?) async throws -> Page<Character>
    func getCharacter(id: Int) async throws -> Character
    func getEpisodes(ids: [Int]) async throws -> [Episode]
    func favorites() -> [Character]
    func observeFavorites() -> AnyPublisher<[Character], Never>
    ...
}
```

Este es **el protocolo más importante del proyecto**. Vive en el dominio y define qué se
puede pedir sobre personajes, sin decir de dónde salen.

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:5
final class CharacterRepositoryImpl: CharacterRepository { ... }
```

La implementación vive en la capa de datos y **sí** sabe de API, Core Data y mappers.

El punto clave: los casos de uso del dominio dependen del **protocolo**, nunca de la clase
concreta.

```swift
// RickAndMorty/Domain/UseCases.swift:4
struct GetCharactersUseCase: Sendable {
    let repository: CharacterRepository       // el protocolo, no CharacterRepositoryImpl
    ...
}
```

Eso es lo que permite que en las pruebas se meta un doble sin tocar nada de producción:

```swift
// RickAndMortyTests/RickAndMortyTests.swift:7
final class MockCharacterRepository: CharacterRepository, @unchecked Sendable { ... }
```

Y hay un segundo protocolo, para la capa de red:

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:22
protocol RickAndMortyAPI: Sendable {
    func getCharacters(...) async throws -> CharactersResponseDTO
    ...
}
```

Con eso, `CharacterRepositoryImpl` tampoco depende de `URLSession` directamente: depende de
un protocolo que podría implementar un cliente falso.

### Cómo se dice en voz alta

> "Un protocolo es un contrato: define qué operaciones existen sin decir cómo se
> implementan. En este proyecto `CharacterRepository` vive en el dominio y declara qué se
> puede pedir sobre personajes; `CharacterRepositoryImpl` vive en datos y decide si eso sale
> de la API o de Core Data. El dominio no conoce a la implementación, solo al protocolo,
> y eso es exactamente la inversión de dependencias: la capa de arriba define el contrato y
> la de abajo lo cumple. En la práctica me da dos cosas: puedo cambiar la fuente de datos sin
> tocar la lógica de negocio, y puedo probar los ViewModels con un doble en memoria sin
> pegarle a la red."

### Las trampas

**Trampa 1: "¿protocolo o clase base?"** Si necesitas compartir **estado almacenado** entre
tipos relacionados, clase base. Si necesitas compartir **capacidades** entre tipos no
relacionados, protocolo. Por defecto, protocolo.

**Trampa 2: `associatedtype`.** Un protocolo con `associatedtype` (o con `Self` en su
firma) no se puede usar como tipo suelto sin `some` o `any`. Es lo que antes daba el error
"can only be used as a generic constraint".

**Trampa 3: `any` vs `some`.** `any CharacterRepository` es un contenedor dinámico (se
resuelve en tiempo de ejecución, tiene un pequeño costo). `some CharacterRepository` es un
tipo concreto que el compilador conoce pero no revela (se resuelve en compilación, sin costo).

---

## 6. Extensions

### Qué es

Agregar funcionalidad a un tipo que ya existe, sin heredar de él ni modificar su código
original.

### Analogía

Ponerle un accesorio a un coche que ya compraste. No rehiciste el coche ni fabricaste uno
nuevo: le agregaste algo desde afuera.

### Código mínimo

```swift
extension Int {
    var esPar: Bool { self % 2 == 0 }
}

4.esPar     // true
```

Funciona incluso sobre tipos de Apple, cuyo código fuente no tienes.

### En este proyecto

```swift
// RickAndMorty/Data/Mappers.swift:3
extension CharacterDTO {
    func toDomain() -> Character { ... }
}
```

Aquí la extensión cumple un papel arquitectónico: la conversión de DTO a modelo de dominio
vive en su propio archivo, sin ensuciar la definición del DTO ni la del modelo.

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:136
extension CDCharacter {
    func toDomain() -> Character { ... }
}
```

Igual, pero para la entidad de Core Data, que es una clase generada automáticamente y que no
conviene editar a mano.

```swift
// RickAndMorty/Presentation/CharactersView.swift:171
private extension Character {
    static var placeholder: Character { ... }
}
```

Extensión marcada `private`: el placeholder para el esqueleto de carga solo existe dentro de
ese archivo. No contamina el modelo de dominio con algo que es puramente de presentación.

### Cómo se dice en voz alta

> "Las extensiones me sirven para dos cosas. Una, organizar: separo la responsabilidad de
> mapear DTO a dominio en su propio archivo en lugar de meterla en el modelo. Dos, agregar
> comportamiento a tipos que no controlo, como las entidades generadas por Core Data. Y
> cuando lo que agrego solo tiene sentido en un archivo, marco la extensión `private` para
> no filtrar detalles de presentación al dominio."

### Las trampas

**Trampa 1:** una extensión **no puede** agregar propiedades almacenadas, solo calculadas.
La razón es que cambiaría el tamaño en memoria del tipo.

**Trampa 2:** una extensión no puede sobrescribir un método existente (para eso está la
herencia). Puede agregar nuevos, y puede dar implementación por defecto a un protocolo.

**Trampa 3:** un `init` en una extensión de un struct **no** te quita el inicializador
generado automáticamente. En el tipo original sí te lo quitaría. Es un truco útil.

---

## 7. Closures

### Qué es

Un bloque de código que se puede guardar en una variable, pasar como parámetro y ejecutar
después. Es una función sin nombre.

El nombre viene de que **cierra sobre** (captura) las variables de su entorno.

### Analogía

Una instrucción en un papelito que le dejas a alguien: "cuando llegue el paquete, haz esto".
No se ejecuta ahora, se guarda para después. Y el papelito puede mencionar cosas de tu casa
que siguen existiendo porque el papelito las está reteniendo.

### Código mínimo

```swift
let saludar: (String) -> String = { nombre in "Hola \(nombre)" }
print(saludar("Martin"))
```

### Sintaxis abreviada

Swift permite acortar mucho. Estas cuatro líneas hacen lo mismo:

```swift
numeros.map({ (n: Int) -> Int in return n * 2 })
numeros.map({ n in n * 2 })
numeros.map { $0 * 2 }
numeros.map(duplicar)
```

Cuando la closure es el último parámetro se saca de los paréntesis: eso es el
**trailing closure**, y es lo que hace que SwiftUI se vea como se ve.

### Escaping y non-escaping

- **Non-escaping** (por defecto): la closure se ejecuta y termina antes de que la función
  retorne. No se guarda.
- **`@escaping`**: la closure se guarda para ejecutarse después, fuera de la vida de la
  función. Es el caso de los callbacks asíncronos.

Importa porque una closure `@escaping` **retiene** lo que captura mientras exista, y ahí es
donde nacen los ciclos de retención.

### Capture list y [weak self]

Por defecto una closure captura `self` de forma **fuerte**. Si el objeto también guarda la
closure, se retienen mutuamente y ninguno se libera: fuga de memoria.

```swift
.sink { [weak self] _ in            // captura débil: no incrementa el contador
    Task { await self?.loadFirstPage() }
}
```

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

Caso de libro. El ViewModel guarda la suscripción en `cancellables`; la suscripción guarda
la closure; la closure captura `self`. Si esa captura fuera fuerte, el ViewModel nunca se
liberaría. `[weak self]` corta el ciclo, y por eso adentro se usa `self?.` (opcional, porque
`self` pudo haberse liberado ya).

```swift
// RickAndMorty/Core/CachedAsyncImage.swift:55
let task = Task<UIImage?, Never> { [weak self] in
    await self?.download(url) ?? nil
}
```

Lo mismo en el cargador de imágenes: la Task vive más que el ciclo de la vista, así que
captura débil.

```swift
// RickAndMorty/Presentation/CharactersView.swift:38
onApply: { Task { await viewModel.applyFilters() } },
```

Closure pasada como parámetro a una vista hija: la vista de filtros no sabe qué hace
"aplicar", solo lo ejecuta. Es un callback.

### Cómo se dice en voz alta

> "Una closure es un bloque de código que se puede guardar y ejecutar después, y captura las
> variables de su entorno. Cuando la closure sobrevive a la función que la creó
> —una closure `@escaping`, como el `sink` de un publisher— captura `self` de forma fuerte
> por defecto. Si el objeto también retiene la suscripción, se forma un ciclo de retención y
> ninguno de los dos se libera. Por eso en el observador de búsqueda de mi ViewModel uso
> `[weak self]`: rompe el ciclo, y adentro accedo con `self?` porque el objeto podría haberse
> liberado."

### Las trampas

**Trampa 1: "¿cuándo NO necesito `[weak self]`?"** Cuando la closure es non-escaping (no se
guarda), o cuando se ejecuta una vez y termina sin que el objeto la retenga. Poner
`[weak self]` en todos lados también es un antipatrón: puede hacer que un trabajo legítimo
se cancele solo.

**Trampa 2: `[unowned self]`.** Igual que `weak` pero no es optional, y **truena** si el
objeto ya murió. Solo cuando tienes la certeza absoluta de que `self` vive más que la closure.

**Trampa 3: las closures son tipos de referencia.** Se asignan por referencia, no se copian.

---

## 8. ARC y ciclos de retención

### Qué es

**ARC** (Automatic Reference Counting) es cómo Swift libera memoria: cada objeto de clase
lleva un contador de cuántas referencias fuertes lo apuntan. Cuando llega a cero, se libera.

### Analogía

Un cuarto con luz automática. Cada persona que entra suma uno al contador; cada persona que
sale resta uno. Cuando el contador llega a cero, la luz se apaga sola.

El ciclo de retención es que **dos personas se están deteniendo mutuamente adentro** y
ninguna sale: la luz nunca se apaga aunque ya nadie las necesite.

### Las tres formas de referencia

| | Suma al contador | Es optional | Si el objeto muere |
| --- | --- | --- | --- |
| `strong` (por defecto) | sí | no necesariamente | no puede morir mientras la tengas |
| `weak` | no | siempre `var` optional | se vuelve `nil` sola |
| `unowned` | no | no es optional | queda colgando; usarla truena |

### Código mínimo del ciclo

```swift
class Persona { var tarjeta: Tarjeta? }
class Tarjeta { var dueno: Persona? }        // fuerte hacia arriba: CICLO

var p: Persona? = Persona()
p?.tarjeta = Tarjeta()
p?.tarjeta?.dueno = p
p = nil                                       // ninguno de los dos se libera
```

La solución es que **una de las dos flechas sea débil**:

```swift
class Tarjeta { weak var dueno: Persona? }
```

Regla práctica: la referencia "hacia abajo" (padre a hijo) es fuerte; la referencia "hacia
arriba" (hijo a padre) es débil.

### En este proyecto

`[weak self]` en `CharactersViewModel.swift:32` y en `CachedAsyncImage.swift:55`, explicados
en la sección de closures.

Vale la pena notar que **ARC solo aplica a tipos de referencia**. Todos los structs de este
proyecto (`Character`, `Episode`, `Page`, los DTOs, los casos de uso) no pasan por ARC: se
copian y se destruyen con su alcance.

### Cómo se dice en voz alta

> "ARC lleva la cuenta de cuántas referencias fuertes apuntan a cada instancia de clase, y
> la libera cuando el contador llega a cero. El problema clásico es el ciclo de retención:
> dos objetos que se apuntan fuerte, o un objeto que retiene una closure que a su vez captura
> `self`. Ninguno llega a cero y se fuga la memoria. Se rompe declarando una de las dos
> referencias `weak` o `unowned`. `weak` es optional y se vuelve nil sola; `unowned` no es
> optional y truena si el objeto ya murió, así que solo la uso cuando tengo la garantía de
> que el otro objeto vive más."

### Las trampas

**Trampa 1: "¿ARC es garbage collection?"** No. El garbage collector corre en tiempo de
ejecución, en un hilo aparte, y pausa la app. ARC es **estático**: el compilador inserta los
retain y release al compilar. Es determinista y no tiene pausas, pero por eso mismo no
detecta ciclos solo.

**Trampa 2:** ARC no aplica a structs ni enums.

**Trampa 3:** el ciclo más común en el mundo real no es entre dos clases, es
**objeto → closure → self**. Es el que hay que saber explicar.

---

## 9. Generics

### Qué es

Escribir código que funciona con **cualquier tipo**, sin perder la seguridad de tipos.

### Analogía

Una caja de mudanza. La caja es la misma sin importar qué le metas. Pero una vez que le
pegas la etiqueta "libros", ya no puedes meterle platos: la caja es genérica, la caja
etiquetada es específica.

La `T` entre los `< >` es esa etiqueta, y se rellena en el momento de usarla.

### Código mínimo

```swift
func primero<T>(_ lista: [T]) -> T? {
    lista.first
}

primero([1, 2, 3])          // Int?
primero(["a", "b"])         // String?
```

Sin generics tendrías que escribir la misma función una vez por cada tipo, o devolver `Any`
y perder la información de tipo.

### Restricciones

`<T: Decodable>` significa "cualquier tipo, siempre que sea decodificable". Sin la
restricción no podrías llamarle métodos a `T`, porque el compilador no sabría qué tiene.

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:38
struct Page<Item: Sendable>: Sendable {
    let items: [Item]
    let page: Int
    let hasNextPage: Bool
}
```

Un tipo genérico. Hoy se usa como `Page<Character>`, pero si mañana hay que paginar
episodios o ubicaciones, la estructura de paginación ya sirve sin duplicar nada. La
restricción `: Sendable` obliga a que el contenido sea seguro de cruzar entre hilos.

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:71
private func get<T: Decodable>(_ url: URL?) async throws -> T {
    ...
    return try JSONDecoder().decode(T.self, from: data)
}
```

Esta es la joya del cliente de red. **Una sola función** hace la petición, valida el código
HTTP, maneja errores y decodifica, y sirve para cualquier respuesta. El tipo concreto lo
deduce el compilador del lado izquierdo de la asignación:

```swift
// RickAndMortyAPIClient.swift:64
let single: EpisodeDTO = try await get(URL(string: "\(baseURL)/episode/\(ids[0])"))
```

Ahí `T` vale `EpisodeDTO` porque así se declaró la variable. Eso se llama **inferencia por
el tipo de retorno**.

```swift
// RickAndMorty/DI/DIContainer.swift:12
func resolve<Service>(_ type: Service.Type) -> Service {
    guard let service = assembler.resolver.resolve(type) else {
        fatalError("No se pudo resolver la dependencia: \(type)")
    }
    return service
}
```

Genérico sin restricción, que recibe el metatipo (`Service.Type`) y devuelve la instancia ya
tipada. Por eso en las vistas se puede escribir
`DIContainer.shared.resolve(GetCharactersUseCase.self)` y obtener directamente un
`GetCharactersUseCase`, sin castear.

### Cómo se dice en voz alta

> "Los generics me dejan escribir una implementación que funciona con muchos tipos sin
> renunciar a la verificación en compilación. En mi cliente de red tengo una sola función
> `get<T: Decodable>` que hace la petición, valida el status y decodifica; el tipo de
> retorno lo infiere el compilador del sitio de llamada, así que no repito ese código para
> personajes y para episodios. Y en el dominio tengo `Page<Item>`, que modela la paginación
> una sola vez para cualquier tipo de contenido. La restricción, la parte después de los dos
> puntos, es lo que me permite llamarle métodos a `T`: si no le dijera que es `Decodable`, el
> compilador no me dejaría decodificarlo."

### Las trampas

**Trampa 1: "¿generics o `Any`?"** `Any` borra el tipo y te obliga a castear en tiempo de
ejecución, con riesgo de crash. Los generics conservan el tipo y el compilador lo verifica.

**Trampa 2: `where`.** Sirve para restricciones más finas:
`func f<T>(_ x: [T]) where T: Equatable`.

**Trampa 3:** un protocolo con `associatedtype` es la forma "protocolar" del mismo problema.
`Collection` tiene `Element` como associatedtype.

---

## 10. Manejo de errores

### Qué es

El mecanismo con el que una función avisa que algo salió mal, y quien la llama decide qué
hacer.

### Analogía

Un mesero que regresa de la cocina y dice "no hay". No se cae el restaurante: te avisa y tú
decides si pides otra cosa o te vas. `throws` es el aviso; `do-catch` es tu decisión.

### Las piezas

1. El error es cualquier tipo que conforme `Error`. Normalmente un `enum`.
2. La función se marca `throws` y usa `throw` para lanzar.
3. Quien la llama la invoca con `try`, dentro de un `do-catch`.

```swift
enum MiError: Error { case algoFallo }

func puedeFallar() throws -> String {
    throw MiError.algoFallo
}

do {
    let r = try puedeFallar()
} catch {
    print(error)     // `error` existe implícitamente dentro del catch
}
```

### throws vs do-catch

Esta es una pregunta que confunde porque suena a comparación y no lo es. Son **los dos lados
del mismo mecanismo**:

- **`throws`** marca una función que *puede* fallar. Es la firma, la advertencia.
- **`do-catch`** es donde *se atiende* ese fallo.

Una función `throws` que no atrapa el error simplemente lo **propaga** hacia arriba, y el
que la llamó decide. Eso permite dejar la decisión en la capa correcta.

### Las tres variantes de try

| | Qué hace | Cuándo |
| --- | --- | --- |
| `try` | propaga el error; requiere `throws` o `do-catch` | el caso normal |
| `try?` | convierte el resultado en optional; el error se descarta | cuando fallar es aceptable y da igual por qué |
| `try!` | asume que no falla; **truena** si falla | casi nunca |

### En este proyecto

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:4
enum APIError: LocalizedError {
    case invalidURL
    case requestFailed(Int)
    case noConnection
    case decoding

    var message: String { ... }
    var errorDescription: String? { message }
}
```

Un enum de errores tipado, conformando `LocalizedError` para que el sistema pueda mostrar
una descripción. `requestFailed(Int)` lleva el código HTTP como valor asociado.

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:71
private func get<T: Decodable>(_ url: URL?) async throws -> T {
    guard let url else { throw APIError.invalidURL }
    do {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw APIError.requestFailed(-1) }
        guard (200..<300).contains(http.statusCode) else { throw APIError.requestFailed(http.statusCode) }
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

Vale la pena poder explicar esto completo, porque tiene tres decisiones defendibles:

- **`catch` con patrón de tipo** (`catch let error as APIError`): re-lanza los errores que ya
  son del dominio de la app, sin volver a envolverlos.
- **`catch ... where`**: atrapa un `URLError` específico (sin internet) y lo **traduce** a un
  error propio, `APIError.noConnection`. Eso evita que un tipo de Foundation se filtre a las
  capas de arriba.
- **`do-catch` anidado**: separa el fallo de red del fallo de decodificación, para poder dar
  un mensaje distinto.

```swift
// RickAndMorty/Data/RickAndMortyAPIClient.swift:46
} catch APIError.requestFailed(404) {
    return CharactersResponseDTO(info: PageInfoDTO(count: 0, pages: 0, next: nil, prev: nil), results: [])
}
```

`catch` sobre un **caso concreto con su valor asociado**. La API de Rick and Morty responde
404 cuando ningún personaje coincide con el filtro; eso no es un error, es una lista vacía,
así que se traduce a una respuesta válida.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:97
} catch {
    if reset { characters = [] }
    errorMessage = (error as? APIError)?.message ?? "Ocurrio un error inesperado"
}
```

El error se atiende hasta el ViewModel, que es la capa que sabe **qué mostrarle al usuario**.
El repositorio y el caso de uso solo lo propagan.

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:40
let entities = (try? viewContext.fetch(request)) ?? []
```

`try?` con `??`: si la lectura de Core Data falla, se devuelve un arreglo vacío. Aquí es
aceptable porque una lectura fallida de caché no debe tumbar la pantalla.

### Cómo se dice en voz alta

> "En Swift el manejo de errores es explícito en la firma: una función que puede fallar se
> marca `throws`, y quien la llama tiene que usar `try`, ya sea propagándolo o atendiéndolo en
> un `do-catch`. No son alternativas, son las dos mitades del mismo mecanismo. En mi capa de
> red defino un enum `APIError` y traduzco ahí los errores de bajo nivel, por ejemplo un
> `URLError` de sin conexión se convierte en `APIError.noConnection`, para que las capas de
> arriba nunca vean tipos de Foundation. El repositorio y el caso de uso solo propagan; el
> error se atiende en el ViewModel, que es quien sabe qué mensaje mostrarle al usuario."

### Las trampas

**Trampa 1: "¿Swift tiene excepciones?"** No en el sentido de Java o C++. No hay stack
unwinding ni try/catch de excepciones. `throws` es parte del **tipo de la función** y el
compilador te obliga a manejarlo. Es más parecido a devolver un `Result`.

**Trampa 2: `Result<Success, Failure>`.** Es la forma de valor del mismo concepto: en vez de
lanzar, devuelves un enum con `.success` o `.failure`. Se usa cuando el error tiene que viajar
como dato, por ejemplo en callbacks. Con async/await se necesita mucho menos.

**Trampa 3: `defer`.** Un bloque que se ejecuta al salir del alcance pase lo que pase,
incluso si se lanzó un error. Sirve para limpiar recursos.

**Trampa 4: `rethrows`.** Una función que solo lanza si la closure que recibió lanza.
`map` es `rethrows`.

---

## 11. Niveles de acceso

### Qué es

Quién puede ver y usar cada cosa.

| Nivel | Alcance |
| --- | --- |
| `open` | fuera del módulo, y se puede heredar/sobrescribir |
| `public` | fuera del módulo, pero no se puede heredar |
| `internal` | todo el módulo (es el **valor por defecto**) |
| `fileprivate` | solo dentro del archivo |
| `private` | solo dentro del tipo (y sus extensiones en el mismo archivo) |

### En este proyecto

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:14
@Published private(set) var endReached = false
```

`private(set)` es la variante más útil: **lectura pública, escritura privada**. La vista
puede leer `endReached` para decidir qué pinta el pie de lista, pero no puede escribirlo.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:16
private let getCharacters: GetCharactersUseCase
private var nextPage = 1
private var cancellables = Set<AnyCancellable>()
```

Todo el estado interno del ViewModel es privado. Lo único que se expone es lo que la vista
necesita observar (`@Published`) y los métodos que puede invocar.

```swift
// RickAndMorty/Presentation/CharactersView.swift:153
private struct InlineSpinner: View { ... }

// RickAndMorty/Presentation/CharactersView.swift:189
private struct CharacterFiltersView: View { ... }
```

Vistas auxiliares marcadas `private` a nivel de archivo: son detalles de implementación de
esa pantalla y no deben usarse desde otro lado.

```swift
// RickAndMorty/DI/DIContainer.swift:8
private init() { assembler = Assembler([AppAssembly()]) }
```

Inicializador privado. Es la forma de **forzar el singleton**: nadie fuera de la clase puede
crear otro `DIContainer`, solo se puede usar `DIContainer.shared`.

### Cómo se dice en voz alta

> "Expongo lo mínimo. El estado interno de un ViewModel va `private`, y cuando algo tiene que
> leerse desde la vista pero solo escribirse desde adentro uso `private(set)`, como en mi
> bandera `endReached`. Las vistas auxiliares que solo tienen sentido dentro de una pantalla
> las marco `private` a nivel de archivo, para que la superficie pública del módulo sea
> exactamente lo que quiero que otros usen."

### La trampa

El valor por defecto es `internal`, **no** `public`. Y `private` en Swift sí es visible
desde las extensiones del mismo tipo en el mismo archivo, cosa que cambió en Swift 4.

---

## 12. final, static y class

### `final`

Impide heredar de una clase o sobrescribir un método. Además permite al compilador hacer
**static dispatch** en vez de buscar el método en la tabla virtual, lo que es más rápido.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:5
final class CharactersViewModel: ObservableObject { ... }
```

Todas las clases del proyecto son `final`. Es una buena práctica por defecto: si no diseñaste
la clase para ser heredada, ciérrala.

### `static` vs `class`

Ambas declaran un miembro de tipo (pertenece al tipo, no a la instancia).

- `static`: no se puede sobrescribir en una subclase.
- `class`: sí se puede sobrescribir. Solo existe en clases.

```swift
// RickAndMorty/Core/AppLogger.swift:7
static let network = Logger(subsystem: subsystem, category: "network")
```

### La trampa

`static let` dentro de un tipo es **lazy y thread-safe** por definición del lenguaje: se
inicializa la primera vez que se usa, una sola vez, aunque varios hilos lleguen al mismo
tiempo. Por eso es la forma idiomática del singleton en Swift:

```swift
// RickAndMorty/DI/DIContainer.swift:4
static let shared = DIContainer()
```

---

## 13. Protocolos de la librería estándar

Estos aparecen constantemente y hay que saber para qué sirve cada uno.

| Protocolo | Qué exige | Para qué sirve |
| --- | --- | --- |
| `Equatable` | `==` | comparar dos valores por contenido |
| `Hashable` | `hash(into:)` + `Equatable` | ser llave de diccionario o elemento de `Set` |
| `Identifiable` | una propiedad `id` | que SwiftUI sepa qué fila es cuál en un `ForEach` |
| `Comparable` | `<` | ordenar |
| `Codable` | `Encodable` + `Decodable` | convertir a/desde JSON |
| `CaseIterable` | nada, la genera el compilador | tener `allCases` en un enum |
| `Sendable` | nada, es una marca | poder cruzar límites de concurrencia con seguridad |

Swift **sintetiza** `Equatable`, `Hashable` y `Codable` automáticamente si todas las
propiedades del tipo ya lo conforman. Por eso basta con escribirlo en la declaración.

### En este proyecto

```swift
// RickAndMorty/Domain/Models.swift:3
struct Character: Identifiable, Equatable, Hashable, Sendable { ... }
```

Los cuatro están puestos por razones concretas:

- **`Identifiable`**: `ForEach(viewModel.characters)` en `CharactersView.swift:59` funciona
  sin pasarle `id:` porque el tipo ya tiene `id`.
- **`Hashable`**: `NavigationLink(value: character)` y `.navigationDestination(for: Character.self)`
  requieren que el valor sea hashable para meterlo en la ruta de navegación.
- **`Equatable`**: permite comparar y es requisito de `Hashable`.
- **`Sendable`**: garantiza que es seguro cruzarlo entre contextos de concurrencia.

```swift
// RickAndMorty/Data/DTOs.swift:15
struct CharacterDTO: Decodable { ... }
```

Solo `Decodable`, no `Codable`. La app **nunca envía** datos a la API, solo los recibe, así
que no hace falta la mitad de codificación. Es una decisión pequeña pero defendible.

```swift
// RickAndMorty/Data/DTOs.swift:39
enum CodingKeys: String, CodingKey {
    case id, name, episode
    case airDate = "air_date"
}
```

`CodingKeys` mapea nombres del JSON a nombres de Swift. La API manda `air_date` en snake_case
y el modelo lo quiere como `airDate` en camelCase.

### La trampa

Hay dos formas de resolver el snake_case: `CodingKeys` a mano, o
`decoder.keyDecodingStrategy = .convertFromSnakeCase` de forma global. `CodingKeys` es más
explícito y más fácil de leer cuando solo hay una o dos llaves distintas; la estrategia global
conviene cuando **toda** la API viene en snake_case.

---

## 14. Propiedades: almacenadas, calculadas, lazy y observadores

### Almacenada vs calculada

- **Almacenada**: ocupa memoria, guarda un valor.
- **Calculada**: no ocupa memoria, se recalcula cada vez que se lee.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:38
var hasActiveFilters: Bool {
    statusFilter != nil || !speciesFilter.isEmpty
}
```

Propiedad calculada. No hay una variable `hasActiveFilters` guardada en ningún lado: cada vez
que la vista la lee, se evalúa la expresión. Eso garantiza que **nunca puede quedar
desincronizada** con los filtros reales, que es justo el bug que tendrías si la guardaras.

```swift
// RickAndMorty/Domain/Models.swift:21
var label: String {
    switch self {
    case .alive: return "Vivo"
    ...
    }
}
```

Otra calculada, esta vez dentro de un enum.

```swift
// RickAndMorty/Presentation/CharacterDetailView.swift:17
private var character: Character { viewModel.character }
```

Calculada usada como atajo de lectura, para no escribir `viewModel.character` treinta veces
en el `body`.

### lazy

Una propiedad almacenada que **no se inicializa hasta la primera vez que se usa**. Sirve
cuando crearla es caro y puede que no se necesite.

```swift
lazy var pesada = calcularAlgoCaro()
```

Solo funciona con `var` (porque el valor se asigna después de la inicialización).

### Observadores: willSet y didSet

Se ejecutan antes y después de que la propiedad cambie.

```swift
var nombre: String = "" {
    willSet { print("va a cambiar a \(newValue)") }
    didSet  { print("cambió de \(oldValue)") }
}
```

### La trampa

`didSet` **no se dispara** cuando la propiedad se asigna dentro del `init`. Es una fuente
clásica de bugs.

---

## 15. Funciones de orden superior

Funciones que reciben otra función como parámetro. Reemplazan la mayoría de los bucles.

| Función | Qué hace |
| --- | --- |
| `map` | transforma cada elemento; devuelve la misma cantidad |
| `compactMap` | transforma y **descarta los nil**; puede devolver menos |
| `flatMap` | aplana un arreglo de arreglos en uno solo |
| `filter` | conserva los que cumplen la condición |
| `reduce` | combina todos en un solo valor |
| `first(where:)` | el primero que cumple; devuelve optional |
| `contains(where:)` | ¿alguno cumple? devuelve `Bool` |
| `sorted(by:)` | ordena |

### En este proyecto

```swift
// RickAndMorty/Data/CharacterRepositoryImpl.swift:18
let items = response.results.map { $0.toDomain() }
```

Transforma el arreglo de DTOs en un arreglo de modelos de dominio. Una línea en lugar de un
bucle con `append`.

```swift
// RickAndMorty/Data/Mappers.swift:15
episodeIds: episode.compactMap { urlString in
    Int(urlString.split(separator: "/").last.map(String.init) ?? "")
}
```

`compactMap` porque `Int(...)` devuelve optional: si una URL viniera malformada, ese elemento
simplemente no entra al arreglo, en lugar de meter un `nil` o tronar.

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:78
guard characters.suffix(5).contains(where: { $0.id == current.id }) else { return }
```

`suffix(5)` toma los últimos cinco y `contains(where:)` pregunta si el personaje que acaba de
aparecer en pantalla es uno de ellos. Así se dispara la siguiente página **antes** de llegar
al final (prefetch).

```swift
// RickAndMorty/Presentation/CharacterDetailView.swift:102
let watched = viewModel.episodes.filter { $0.watched }.count
```

Cuenta cuántos episodios están marcados como vistos, para la barra de progreso.

```swift
// RickAndMortyTests/RickAndMortyTests.swift:30
charactersById.values.filter { favoriteIds.contains($0.id) }
```

```swift
// RickAndMorty/Data/CoreDataCharacterStore.swift:124
entity.episodeIds = character.episodeIds.map(String.init).joined(separator: ",")
```

`map(String.init)` pasa el inicializador como si fuera una función. Es la forma corta de
`map { String($0) }`.

### La trampa

`map` sobre un **optional** es distinto de `map` sobre un arreglo: aplica la transformación
solo si hay valor, y devuelve optional.

```swift
let n: Int? = 5
let doble = n.map { $0 * 2 }     // Optional(10)
```

En `Mappers.swift:15` se usan las dos cosas en la misma expresión, y por eso esa línea
confunde: `.last` devuelve un optional, `.map(String.init)` lo transforma solo si existe, y
el `?? ""` aterriza el caso vacío.

---

## 16. callAsFunction

### Qué es

Un método especial que permite **invocar una instancia como si fuera una función**.

### Código mínimo

```swift
struct Duplicador {
    func callAsFunction(_ n: Int) -> Int { n * 2 }
}

let duplicar = Duplicador()
duplicar(5)          // 10   -- se llama la instancia directamente
```

### En este proyecto

Todos los casos de uso lo implementan:

```swift
// RickAndMorty/Domain/UseCases.swift:4
struct GetCharactersUseCase: Sendable {
    let repository: CharacterRepository

    func callAsFunction(page: Int, name: String? = nil, status: String? = nil, species: String? = nil) async throws -> Page<Character> {
        try await repository.getCharacters(page: page, name: name, status: status, species: species)
    }
}
```

Por eso en el ViewModel se lee así de limpio:

```swift
// RickAndMorty/Presentation/CharactersViewModel.swift:84
let result = try await getCharacters(page: nextPage, name: ..., status: ..., species: ...)
```

En vez de `getCharacters.execute(page:...)`. El caso de uso **se lee como el verbo que es**.

### Cómo se dice en voz alta

> "Mis casos de uso implementan `callAsFunction`, que permite invocar la instancia como si
> fuera una función. Es un detalle de legibilidad: en el ViewModel escribo
> `try await getCharacters(page: 1)` en lugar de `getCharacters.execute(page: 1)`. El caso de
> uso representa una sola acción, así que se lee mejor como verbo. Además, como son structs
> que solo guardan el repositorio, no tienen estado propio y son baratos de crear."

---

[Siguiente: 02 - Concurrencia](02-concurrencia.md) | [Volver al índice](README.md)
