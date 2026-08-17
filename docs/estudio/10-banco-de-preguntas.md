# 10 - Banco de preguntas

[Volver al índice](README.md)

Preguntas con respuesta modelo, escritas para **decirse en voz alta**. Cada una es corta a
propósito: en una entrevista, una respuesta de treinta segundos bien estructurada vale más que
una de tres minutos que se pierde.

La estructura de una buena respuesta es: **definición en una frase → el porqué → un ejemplo
concreto de tu código**. Si te sale eso, ya ganaste.

---

## Contenido

- [Bloque 1: Swift, lenguaje](#bloque-1-swift-lenguaje)
- [Bloque 2: Concurrencia](#bloque-2-concurrencia)
- [Bloque 3: SwiftUI](#bloque-3-swiftui)
- [Bloque 4: Arquitectura](#bloque-4-arquitectura)
- [Bloque 5: Datos y red](#bloque-5-datos-y-red)
- [Bloque 6: Testing](#bloque-6-testing)
- [Bloque 7: Sobre el proyecto](#bloque-7-sobre-el-proyecto)
- [Bloque 8: Preguntas abiertas](#bloque-8-preguntas-abiertas)
- [Autoevaluación](#autoevaluación)
- [Qué preguntar al final](#qué-preguntar-al-final)

---

# Bloque 1: Swift, lenguaje

### ¿Diferencia entre struct y class?

> "Struct es tipo de valor: se copia al asignarse o al pasarse a una función, así que cada quien
> trabaja sobre su propia copia. Class es tipo de referencia: se comparte, todos apuntan a la
> misma instancia en el heap, tiene identidad y la gestiona ARC. Uso struct por defecto para
> modelos de datos, como `Character` en mi dominio, y clase cuando necesito identidad o estado
> compartido, como los ViewModels, que además tienen que ser `ObservableObject`."

**Si insisten:** struct no hereda, no tiene `deinit`, requiere `mutating` para modificarse a sí
mismo, y no pasa por ARC.

### ¿Struct es inmutable?

> "No. Struct significa que no se comparte, no que no se pueda cambiar. Un struct declarado con
> `var` se modifica sin problema. La inmutabilidad la da `let`. Y ahí hay un matiz: `let` en un
> struct congela los datos, pero `let` en una clase solo congela la referencia, así que las
> propiedades del objeto siguen siendo modificables."

### ¿Cuáles son los tipos de referencia en Swift?

> "Solo `class` y `actor`. Las closures también se comportan como referencias. Todo lo demás
> —struct, enum, tuplas, `Int`, `String`, `Array`, `Dictionary`, `Set`— es tipo de valor. Y algo
> que confunde: `Optional` y `Result` son enums, así que son tipos de valor."

### Si `Array` es struct, ¿copiar un arreglo grande es caro?

> "No, por copy-on-write. Los arreglos comparten el buffer al copiarse y solo hacen la copia real
> cuando alguien escribe. Así que asignar un arreglo de mil elementos es una operación barata; el
> costo aparece en la primera modificación."

### ¿Protocolo vs clase abstracta?

> "Un protocolo es un contrato: define qué operaciones existen, sin implementarlas. La diferencia
> práctica con una clase abstracta es que un tipo puede adoptar varios protocolos pero solo puede
> heredar de una clase, y que los protocolos los pueden adoptar structs y enums, no solo clases.
> Swift no tiene clases abstractas como palabra clave: lo que se usa es protocolo más extensión
> de protocolo, que da lo mismo —contrato con implementación por defecto— sin obligar a herencia."

### ¿Qué son los optionals y por qué existen?

> "Un optional representa un valor que puede existir o no. Existen porque Swift movió los null
> pointer exceptions de tiempo de ejecución a tiempo de compilación: si algo puede faltar, el
> tipo está obligado a declararlo con `?` y el compilador no te deja usarlo hasta que manejes el
> caso vacío. Técnicamente es un enum con dos casos, `some` y `none`."

### ¿if let o guard let?

> "Depende de qué significa que falte el valor. `guard let` cuando es un requisito para continuar:
> valido al inicio, salgo si falta, y el resto de la función trabaja con datos garantizados sin
> anidar. `if let` cuando ambos caminos son válidos y quiero manejar los dos. La diferencia
> técnica es el alcance: lo que desenvuelve el `guard` vive en toda la función; lo del `if let`
> solo dentro del bloque."

### ¿Cuándo usarías force unwrap?

> "Evito el force unwrap en producción, porque le quita al compilador la garantía por la que
> existen los optionals: convierte un error manejable en un crash. Lo acepto cuando la ausencia
> sería un error de programación irrecuperable, por ejemplo resolver una dependencia que yo mismo
> registré en el contenedor de DI: si eso falla es que olvidé registrarla, y prefiero que truene
> en desarrollo a que la app siga en un estado inválido. Para lo que venga de red, disco o del
> usuario, siempre `guard let`, `if let` o `??`."

### ¿throws vs do-catch?

> "No son alternativas, son las dos mitades del mismo mecanismo. `throws` marca en la firma que
> una función puede fallar; `do-catch` es donde se atiende ese fallo. Una función `throws` que no
> atrapa el error lo propaga hacia arriba, y eso me permite dejar la decisión en la capa correcta:
> en mi proyecto el repositorio y el caso de uso propagan, y el error se atiende en el ViewModel,
> que es quien sabe qué mensaje mostrarle al usuario."

### ¿Diferencia entre try, try? y try!?

> "`try` propaga el error y exige estar en un contexto que lo maneje. `try?` convierte el
> resultado en optional y descarta el error, y lo uso cuando fallar es aceptable y el motivo no
> importa, por ejemplo una lectura de caché que si falla devuelve arreglo vacío. `try!` asume que
> no puede fallar y truena si falla; tiene el mismo problema que el force unwrap."

### ¿Qué son los generics?

> "Permiten escribir una implementación que funciona con muchos tipos sin renunciar a la
> verificación en compilación. En mi cliente de red tengo una sola función `get<T: Decodable>` que
> hace la petición, valida el status y decodifica; el tipo lo infiere el compilador del sitio de
> llamada, así que no duplico ese código por cada endpoint. La restricción, la parte después de
> los dos puntos, es lo que me permite llamarle métodos a `T`."

### ¿Qué es ARC y qué es un retain cycle?

> "ARC lleva la cuenta de cuántas referencias fuertes apuntan a cada instancia de clase y la
> libera cuando llega a cero. El ciclo de retención es cuando dos objetos se apuntan fuerte
> mutuamente, o cuando un objeto retiene una closure que captura `self`: ninguno llega a cero y se
> fuga la memoria. Se rompe con `weak` o `unowned`. En mi ViewModel uso `[weak self]` en el `sink`
> de la búsqueda justamente por eso: el ViewModel retiene la suscripción y la suscripción
> retendría al ViewModel."

### ¿ARC es garbage collection?

> "No. El garbage collector corre en tiempo de ejecución, en un hilo aparte, y pausa la app. ARC
> es estático: el compilador inserta los retain y release al compilar. Es determinista y sin
> pausas, pero por eso mismo no detecta ciclos por sí solo, y esa detección queda de mi lado."

### ¿weak o unowned?

> "`weak` es optional y se vuelve nil sola cuando el objeto muere; `unowned` no es optional y
> truena si el objeto ya murió. Uso `weak` por defecto y `unowned` solo cuando tengo la garantía
> de que el otro objeto vive más que la closure."

### ¿Qué es una closure y qué es @escaping?

> "Una closure es un bloque de código que se puede guardar, pasar como parámetro y ejecutar
> después, y captura las variables de su entorno. `@escaping` marca que la closure sobrevive a la
> función que la recibió, o sea que se guarda para ejecutarse más tarde. Importa porque una
> closure escaping retiene lo que captura, y ahí es donde nacen los ciclos de retención."

### ¿Qué es una extension y qué no puede hacer?

> "Agrega funcionalidad a un tipo existente sin heredar ni modificar su código, incluso a tipos de
> Apple. No puede agregar propiedades almacenadas, solo calculadas, porque cambiaría el tamaño en
> memoria del tipo; y no puede sobrescribir métodos existentes. En mi proyecto uso extensiones para
> los mappers de DTO a dominio y para agregar comportamiento a las entidades generadas por Core
> Data."

### ¿Qué diferencia hay entre map, compactMap y flatMap?

> "`map` transforma cada elemento y devuelve la misma cantidad. `compactMap` transforma y descarta
> los nil, así que puede devolver menos: lo uso al extraer los IDs de episodio de sus URLs, porque
> la conversión a `Int` devuelve optional y prefiero descartar una URL malformada que meter un nil.
> `flatMap` aplana un arreglo de arreglos en uno solo."

---

# Bloque 2: Concurrencia

### ¿Qué es async/await?

> "Permite escribir código asíncrono de forma secuencial. `await` marca un punto de suspensión: la
> función se pausa y libera el hilo para otro trabajo, y se reanuda cuando el resultado está listo.
> La diferencia clave con bloquear es que el hilo no se queda retenido. Comparado con GCD, evita el
> anidamiento de callbacks y unifica el manejo de errores con el mismo `do-catch` del código
> síncrono."

### ¿await bloquea el hilo?

> "No, lo suspende, que es lo contrario: el hilo queda libre para hacer otra cosa. Bloquear sería
> retenerlo sin usarlo."

### ¿Qué es una condición de carrera?

> "Ocurre cuando varias tareas acceden a un estado mutable compartido y al menos una escribe, de
> modo que el resultado depende del orden de llegada. La causa no es la mutabilidad sola: es la
> combinación de compartir y escribir en paralelo. Swift lo ataca desde el diseño, con tipos de
> valor que eliminan el estado compartido, actors que serializan el acceso y `@MainActor` para el
> estado de interfaz. Donde tengo estado compartido de verdad, como el diccionario de descargas en
> vuelo de mi cargador de imágenes, lo protejo con un lock para que la comprobación y la inserción
> sean atómicas."

### ¿Qué es un actor?

> "Un tipo de referencia que protege su propio estado: el compilador garantiza que solo una tarea a
> la vez pueda tocar sus propiedades. Por eso el acceso desde fuera requiere `await`, porque puede
> haber fila. Es la solución del lenguaje a los data races, verificada en compilación en lugar de
> depender de que yo me acuerde de poner un lock."

### ¿Usaste actors en tu proyecto?

> "No definí actors propios, y fue una decisión. El estado mutable de la app está concentrado en
> los ViewModels, que ya están aislados con `@MainActor`, que es un actor global. Donde sí tengo
> estado compartido fuera de la interfaz, en el cargador de imágenes, lo resolví con `NSLock`
> porque necesitaba acceso síncrono desde el render, y con un actor todo acceso sería asíncrono.
> Si esa clase creciera, convertirla en actor sería el siguiente paso natural."

### ¿Qué es @MainActor?

> "Un actor global que representa el hilo principal. Marco los ViewModels completos con él porque
> publican estado que la vista observa, y cualquier cambio en un `@Published` dispara un redibujo,
> que tiene que ocurrir en el hilo principal. Marcando la clase entera me ahorro envolver cada
> asignación en un salto manual al main queue, y el compilador me lo verifica en compilación en
> lugar de que aparezca como un crash intermitente."

### Si el ViewModel es @MainActor, ¿la petición de red bloquea la interfaz?

> "No. `await` suspende, no bloquea. La descarga la hace `URLSession` en sus propios hilos; el
> ViewModel solo vuelve al hilo principal para asignar el resultado."

### ¿Qué es Sendable?

> "Una marca que indica que un tipo se puede cruzar con seguridad entre contextos de concurrencia.
> Los structs con propiedades `Sendable` lo cumplen automáticamente; las clases con estado mutable
> no. Marco todo mi dominio como `Sendable` porque son justamente los datos que viajan de la capa
> de datos, que corre en fondo, a la presentación, que corre en el actor principal. Cuando una
> clase necesita ser `Sendable` pero su seguridad viene de un mecanismo externo, como la cola de un
> contexto de Core Data o un lock, uso `@unchecked Sendable` y documento por qué."

### ¿Task.cancel() detiene la tarea?

> "No. La cancelación en Swift es cooperativa: `cancel()` solo levanta una bandera que la propia
> tarea tiene que revisar con `Task.isCancelled` o `checkCancellation`. Si el código nunca la
> revisa, la tarea corre hasta el final. Las APIs del sistema como `Task.sleep` sí responden
> automáticamente."

### ¿Diferencia entre Task y Task.detached?

> "`Task` hereda el contexto de quien la crea: actor, prioridad, valores de tarea. Si la creo
> dentro de una vista, hereda el actor principal. `Task.detached` no hereda nada. En mi splash uso
> `detached` a propósito porque decodificar el GIF es trabajo de CPU y si heredara el hilo
> principal congelaría el arranque."

### ¿async/await o Combine?

> "Los uso para cosas distintas. `async/await` para operaciones puntuales que devuelven un
> resultado una vez, como una petición de red. Combine para flujos de valores en el tiempo donde
> necesito operadores: la búsqueda con `debounce`, y la observación de favoritos que tiene que
> reemitir cada vez que cambia la base local. Si empezara hoy, esa segunda parte la haría con
> `AsyncStream`, que es la dirección hacia la que va Apple."

---

# Bloque 3: SwiftUI

### ¿Declarativo vs imperativo?

> "En UIKit describes los pasos para mutar la interfaz y eres responsable de mantenerla sincronizada
> con los datos. En SwiftUI describes cómo se ve la interfaz para un estado dado, y el framework la
> recalcula cuando el estado cambia. La consecuencia práctica es que desaparece toda una clase de
> bugs de sincronización: en mi lista tengo los cuatro estados —cargando, error, vacío y con
> datos— descritos en un solo lugar, y es imposible que dos se muestren a la vez."

### ¿Qué es `some View`?

> "Un tipo opaco: la propiedad devuelve un tipo concreto que conforma `View`, pero no lo expone.
> Existe porque el tipo real de una jerarquía de SwiftUI es una anidación enorme de genéricos que
> nadie escribiría a mano. Y es `some` y no `any` porque SwiftUI necesita conocer el tipo exacto en
> compilación para comparar el árbol entre renders y actualizar solo lo que cambió."

### ¿@StateObject vs @ObservedObject?

> "`@StateObject` es para el objeto que la vista crea y posee: SwiftUI garantiza que se instancie
> una sola vez y sobreviva a las reconstrucciones. `@ObservedObject` es para uno que te pasan desde
> fuera. El error clásico es inicializar con `@ObservedObject`, porque como las vistas son structs
> que SwiftUI recrea constantemente, se construiría un ViewModel nuevo en cada reconstrucción y se
> perdería el estado: la petición se relanzaría y la lista volvería al inicio."

### ¿@State vs @Binding?

> "`@State` es estado local y privado de la vista, siempre de tipo valor. `@Binding` es una
> referencia de lectura y escritura a un estado que vive en otra vista: la hija lo lee y lo
> escribe, pero el dueño es el padre. Se pasa con `$`."

### ¿Por qué las vistas son structs?

> "Porque no son objetos persistentes sino descripciones desechables. SwiftUI las crea, lee el
> `body`, actualiza el árbol de renderizado y las descarta, muchas veces por segundo. Ser structs
> las hace baratísimas de crear. Por eso el estado no puede vivir en propiedades normales: los
> property wrappers lo guardan fuera de la vista, asociado a su posición en el árbol."

### ¿Qué es un property wrapper?

> "Un tipo que envuelve una propiedad y agrega comportamiento al leerla y escribirla. Tiene tres
> caras: el valor envuelto, que es lo que usas normalmente; el valor proyectado, que se accede con
> `$` y en SwiftUI suele ser un `Binding` mientras que en `@Published` es un publisher de Combine; y
> el wrapper en sí, con guion bajo, que es lo que se usa para inicializarlo en el `init`."

### ¿.onAppear o .task?

> "Prefiero `.task` para trabajo asíncrono porque me da cancelación automática: cuando la vista
> desaparece, la tarea se cancela sola. Con `.onAppear { Task { } }` tendría que gestionarlo a mano.
> Además hago los métodos de carga idempotentes con un `guard`, porque `.task` puede dispararse más
> de una vez al volver a una pestaña."

### ¿Por qué el orden de los modificadores importa?

> "Porque cada modificador envuelve la vista anterior en una nueva; no estás configurando un objeto,
> estás construyendo capas. `.padding().background(.red)` pinta el rojo incluyendo el margen;
> `.background(.red).padding()` lo pinta solo detrás del contenido y el margen queda fuera."

### ¿Conoces @Observable?

> "Sí, es la macro de iOS 17 que sustituye a `ObservableObject` más `@Published`. La ventaja
> principal es la granularidad: con `ObservableObject` cualquier cambio invalida toda la vista que
> observa el objeto, mientras que `@Observable` rastrea qué propiedades leyó cada vista y solo
> redibuja lo que de verdad depende de lo que cambió. Mi proyecto usa `ObservableObject` porque la
> observación de favoritos se apoya en publishers de Combine y en `assign(to: &$favorites)`, que se
> integra directamente con `@Published`."

### ¿Cómo se navega en SwiftUI moderno?

> "Con `NavigationStack` y navegación basada en valores: `NavigationLink(value:)` empuja un valor a
> la ruta y `.navigationDestination(for:)` declara qué vista corresponde a cada tipo. La ventaja
> sobre la forma antigua con `destination:` es que la vista destino no se construye hasta que
> navegas —antes se construían todas las de la lista— y que permite navegación programática y deep
> links si guardas la ruta en un `NavigationPath`."

---

# Bloque 4: Arquitectura

### ¿Qué es MVVM y qué arregla de MVC?

> "MVVM separa la vista, que solo pinta, del ViewModel, que prepara el estado y expone las acciones.
> La regla que lo define es que el ViewModel no conoce a la vista: no importa SwiftUI ni UIKit. Eso
> arregla cuatro cosas de MVC. Saca la lógica del controlador, así que desaparece el Massive View
> Controller. La desacopla del framework de UI, así que se puede probar sin simulador. Invierte la
> comunicación: la vista observa un estado en lugar de que el controlador le empuje cambios uno por
> uno. Y encaja naturalmente con SwiftUI, que ya es declarativo."

### ¿Y qué NO arregla MVVM?

> "No dice nada sobre de dónde salen los datos. Si el ViewModel llama directo a `URLSession` y a
> Core Data, solo moví el problema: ahora tengo un Massive ViewModel. Por eso MVVM se combina con
> capas de dominio y datos, que es donde entra Clean Architecture."

### ¿Qué es Clean Architecture?

> "Organiza el código en capas con una regla de dependencia: las dependencias apuntan siempre hacia
> el centro, donde está el dominio. El dominio tiene los modelos, los casos de uso y los protocolos
> de repositorio, y no importa ningún framework. La capa de datos implementa esos protocolos. Eso es
> inversión de dependencias: el contrato lo define la capa de arriba y lo cumple la de abajo."

### Si el dominio no conoce la capa de datos, ¿cómo obtiene datos?

> "El dominio define el contrato y la capa de datos lo implementa. En mi proyecto
> `CharacterRepository` es un protocolo que vive en `Domain/`, y `CharacterRepositoryImpl` está en
> `Data/`. El caso de uso guarda un `CharacterRepository`, nunca la clase concreta. Así la flecha de
> dependencia va de datos hacia dominio, no al revés. Es como un enchufe de pared: la pared define
> la forma y cualquier aparato que la respete funciona."

### ¿MVVM o Clean? ¿Cuál usaste?

> "Los dos, porque no compiten. MVVM organiza la capa de presentación y Clean organiza la aplicación
> completa. El ViewModel de MVVM es la capa de presentación de Clean."

### ¿Qué es inyección de dependencias?

> "Recibir las dependencias desde fuera en lugar de crearlas adentro. La clase declara qué necesita
> en su constructor y quien la construye decide qué darle. Me da desacoplamiento, porque dependo de
> una abstracción; testabilidad, porque puedo meter un doble; y control del ciclo de vida, porque
> quien arma decide si algo es singleton. En las pruebas construyo el ViewModel con el mismo
> constructor de producción, pasándole un repositorio falso en memoria."

### ¿Qué es SOLID?

Ver la respuesta completa y anclada en
[06 - Patrones y SOLID](06-patrones-y-solid.md#cómo-resumir-solid-en-la-entrevista). El punto
clave: **admite que la I es la que menos cumple tu código y explica por qué.**

### ¿Qué es un repositorio?

> "Una capa que abstrae el origen de los datos: quien lo usa pide información sin saber si viene de
> la red, de una base local o de memoria. Es como un bibliotecario: le pides un libro y te lo trae,
> sin decirte de qué estante salió. Su valor concreto es que puedo cambiar la estrategia de datos
> sin tocar la presentación."

### ¿Qué patrones de diseño usaste?

> "Repository para abstraer el origen de datos. Adapter en los mappers de DTO a dominio. Observer,
> en tres formas: `ObservableObject`, Combine y `NotificationCenter`. Strategy en los protocolos de
> repositorio y de API, que hacen las implementaciones intercambiables. Facade en el repositorio,
> que coordina API y Core Data detrás de una interfaz simple. Singleton para el contenedor de DI, el
> stack de Core Data y la caché de imágenes. Factory en las closures de registro de Swinject. Y
> cache-aside en la escritura de cada página que llega de la red."

---

# Bloque 5: Datos y red

### ¿Cómo manejas los errores de red?

> "Defino un enum `APIError` en la capa de datos y traduzco ahí los errores de bajo nivel: un
> `URLError` de sin conexión se convierte en `APIError.noConnection`, para que las capas de arriba
> nunca vean tipos de Foundation. Valido explícitamente el rango 200 a 299, porque `URLSession` no
> lanza error por un 404 o un 500. Y separo el fallo de decodificación del de red, para poder dar
> mensajes distintos. El error se propaga hasta el ViewModel, que es quien decide qué mostrarle al
> usuario."

### ¿URLSession lanza error si recibe un 500?

> "No. Para `URLSession` recibir un 500 es un éxito: la petición se completó. Por eso hay que
> castear a `HTTPURLResponse` y validar el código a mano. Si no lo haces, vas a intentar decodificar
> una página de error como si fuera tu modelo."

### ¿Qué es Codable?

> "`Encodable` más `Decodable`. Permite convertir entre JSON y tipos de Swift automáticamente: si
> los nombres coinciden, el compilador sintetiza la implementación. Cuando no coinciden se usa
> `CodingKeys`, como en mi `EpisodeDTO`, donde la API manda `air_date` y el modelo lo quiere como
> `airDate`. Mis DTOs son solo `Decodable` porque la app nunca escribe a la API."

### ¿Por qué separar DTO de modelo de dominio?

> "Porque son dos contratos distintos: el DTO es la forma del JSON y el modelo es la forma que le
> sirve a mi app. Eso me da dos cosas. Puedo transformar en el mapeo: la API manda las URLs
> completas de los episodios y mi dominio quiere IDs enteros, y manda el status como string y mi
> dominio lo quiere como enum con respaldo a `unknown`. Y me aísla del backend: si cambia el
> contrato de la API, el impacto queda contenido en el DTO y el mapper."

### ¿Core Data es una base de datos?

> "No exactamente. Es un framework de gestión de grafos de objetos que usa SQLite por debajo. La
> diferencia importa porque su modelo mental no es de tablas y filas sino de objetos y relaciones, y
> porque su unidad de trabajo es el contexto, que funciona como un borrador en memoria donde los
> cambios viven hasta que llamas `save()`."

### ¿Cómo manejas la concurrencia en Core Data?

> "Un contexto no es thread-safe: cada uno tiene su propia cola y todo acceso tiene que pasar por
> `perform` o `performAndWait`. Uso dos contextos: el `viewContext` para lecturas y favoritos,
> porque está atado al hilo principal y es lo que observa la interfaz, y uno de fondo para las
> escrituras de caché durante la paginación. Esa separación resolvió un problema concreto: cuando
> las escrituras corrían en el `viewContext`, bloqueaban el hilo principal lo suficiente para que
> las imágenes no terminaran de pintarse hasta que el usuario se movía."

### ¿Cómo implementaste la paginación?

> "El repositorio devuelve un `Page<Character>` con los elementos y una bandera de si hay siguiente
> página, que sale de si `info.next` es nil en la respuesta de la API. El ViewModel guarda el número
> de página, concatena en lugar de reemplazar cuando no es la primera carga, y protege el disparo
> con un guard de tres condiciones para que el scroll rápido no lo lance varias veces. El disparo es
> por prefetch: cuando una fila aparece, si está entre las últimas cinco, se pide la siguiente
> página, así el contenido llega antes de que el usuario toque el final."

### ¿Cómo funciona la biometría?

> "Uso `LocalAuthentication`. Compruebo si hay biometría disponible y elijo la política: solo Face
> ID o Touch ID si la hay, o biometría con respaldo al código del dispositivo si no. El dato
> importante de seguridad es que la app nunca ve la huella ni el rostro: todo el procesamiento
> ocurre en el Secure Enclave y el framework solo devuelve un booleano. Y como es una API de
> callbacks, la envuelvo con `withCheckedContinuation` para exponerla como `async`."

---

# Bloque 6: Testing

### ¿Qué pruebas escribiste?

> "Pruebas unitarias de los ViewModels y de los mappers, y dos pruebas de interfaz de los flujos
> principales. En las unitarias construyo el ViewModel con el mismo constructor de producción pero
> le paso un doble del repositorio en memoria, así que pruebo carga, paginación, manejo de error y
> el toggle de favoritos sin red y sin base de datos. Y puedo forzar escenarios que con la API real
> no controlo, como un error 500."

### ¿Qué es un mock?

> "El término genérico es doble de prueba. Coloquialmente le decimos mock a todo, pero técnicamente
> un stub devuelve respuestas fijas, un spy registra cómo lo llamaron, un mock tiene expectativas y
> falla si no se cumplen, y un fake es una implementación funcional simplificada. El mío es en rigor
> un fake: guarda estado en diccionarios, así que cuando llamo `toggleFavorite` de verdad cambia el
> conjunto de favoritos y puedo verificar el efecto después."

### ¿Qué falta por probar?

> "Lo tengo mapeado. `FavoritesViewModel` necesita que el autenticador biométrico sea un protocolo
> para poder inyectar un doble; hoy es una clase concreta. El store de Core Data ya tiene un
> inicializador `inMemory` justamente para probarse sin tocar disco, así que ahí solo faltan las
> pruebas. Y el cliente de API se probaría con un `URLProtocol` personalizado que devuelva JSON
> fijo. También el `debounce` de la búsqueda, que requeriría inyectar el scheduler en lugar de
> tenerlo fijo a `DispatchQueue.main`."

### ¿Por qué son valiosas las pruebas?

> "No las escribo para demostrar que el código funciona hoy, sino para poder cambiarlo mañana sin
> romperlo. Y hay un efecto secundario que me parece igual de valioso: cuando algo es difícil de
> probar, casi siempre es porque está mal diseñado. La testabilidad es un indicador de acoplamiento."

---

# Bloque 7: Sobre el proyecto

### Explícame la arquitectura de tu app

> "Tres capas con la regla de dependencia hacia el dominio. En `Domain/` están los modelos, nueve
> casos de uso y el protocolo `CharacterRepository`; no importa ningún framework. En `Data/` está la
> implementación de ese protocolo, que coordina el cliente de API con URLSession y async/await, el
> store de Core Data, los DTOs y los mappers. En `Presentation/` están las vistas de SwiftUI y los
> ViewModels marcados `@MainActor`. Swinject cablea todo en `AppAssembly`, que es el único lugar que
> sabe qué implementación concreta va para cada protocolo. La prueba de que la regla se respeta está
> en los imports: mi ViewModel no importa SwiftUI y mi dominio no importa nada de datos."

### Cuéntame un problema técnico que resolviste

Tienes tres buenos. Elige según lo que quieras demostrar:

**Rendimiento y concurrencia:**

> "Las miniaturas de la lista no terminaban de pintarse hasta que el usuario hacía scroll. Tenía dos
> causas. Una, las escrituras de caché en Core Data corrían en el `viewContext`, o sea en el hilo
> principal, y durante la paginación lo bloqueaban lo suficiente para impedir el repintado; lo moví
> a un contexto de fondo con `perform` asíncrono. Dos, la descarga de la imagen estaba atada al
> `.task` de la celda, y como la lista se re-renderiza al paginar, ese `.task` se cancelaba y la
> descarga se abortaba antes de terminar. Lo resolví moviendo la descarga a una tarea no
> estructurada guardada en un diccionario, deduplicada por URL y protegida con un lock: así
> sobrevive a la cancelación de quien la pidió."

**Criterio de producto:**

> "La API de Rick and Morty responde 404 cuando ningún personaje coincide con los filtros. Con el
> manejo genérico, buscar algo inexistente mostraba una pantalla de error, que es una mala
> experiencia porque no hubo ningún error: simplemente no hay resultados. Lo traduje en la capa de
> datos a una respuesta válida con lista vacía, y la interfaz muestra su estado de 'sin resultados'.
> Es un ejemplo de adaptar la semántica del backend a la de mi dominio en la capa donde
> corresponde."

**Detalle de datos:**

> "Al recargar la lista se borraban los favoritos del usuario. La causa era que el upsert de caché
> escribía el personaje completo que venía de la API, y ese objeto no trae la información de
> favorito, así que la sobrescribía con `false`. Lo resolví haciendo que en las actualizaciones el
> campo `isFavorite` no se toque: solo se establece al insertar. Es un bug clásico de caché cuando
> mezclas datos remotos con estado local."

### ¿Qué es lo que más te gusta de tu código?

> "El sistema de caché de imágenes, porque resolvió un problema real de experiencia de usuario con
> una solución que requirió entender bien la concurrencia estructurada: tres niveles de caché,
> deduplicación de descargas por URL, tareas no estructuradas que sobreviven a la cancelación de la
> vista, y verificación de que la URL siga siendo la vigente antes de publicar la imagen para no
> pintar la foto equivocada en una celda reciclada."

### ¿Qué cambiarías?

> "Cuatro cosas. Dividir `CharacterRepository`, que tiene nueve métodos y viola segregación de
> interfaces. Convertir `BiometricAuthenticator` en protocolo para poder probar el ViewModel de
> favoritos. Usar `AsyncStream` en lugar de `AnyPublisher` para que el dominio no importe Combine. Y
> en el mapa, cargar las dos páginas en paralelo con `async let` en vez de secuencialmente."

### ¿Por qué SwiftUI y no UIKit?

> "SwiftUI reduce mucho el código y elimina la categoría de bugs de sincronización entre datos e
> interfaz, además de dar previews en vivo. UIKit sigue siendo más maduro y da control más fino en
> casos específicos. En la práctica no son excluyentes: este proyecto es SwiftUI y donde el
> framework no llegaba, el GIF animado del splash, bajé a UIKit con `UIViewRepresentable`."

---

# Bloque 8: Preguntas abiertas

Estas no son técnicas pero se preguntan siempre, y llegar sin respuesta preparada cuesta caro.

### ¿Cómo te mantienes actualizado?

Prepara una respuesta concreta: la WWDC, algún boletín o blog que sí leas, documentación de
Apple. **Menciona algo específico que hayas aprendido recientemente**, porque es lo que hace
creíble la respuesta.

### ¿Cómo trabajas en equipo? ¿Qué haces en una revisión de código?

Habla de revisar por legibilidad y por diseño, no solo por bugs; de dejar comentarios que
expliquen el porqué y no solo el qué; y de preguntar antes de asumir que algo está mal.

### ¿Qué haces cuando no sabes algo?

La peor respuesta es "lo busco en internet" a secas. Mejor: leer la documentación oficial
primero, reproducir el problema en aislamiento, y preguntar al equipo cuando ya se acotó el
problema en lugar de al primer bloqueo.

### Si no sabes la respuesta a algo técnico

**No inventes.** Los entrevistadores detectan el bluff y ahí sí se cierra la puerta. La forma
correcta:

> "No lo he usado en producción. Lo que sí sé es que [lo que sí sepas relacionado]. ¿Es algo que
> usan mucho en el equipo?"

Eso demuestra honestidad, marca el límite con precisión y convierte la pregunta en conversación.
Es mucho mejor que quedarse callado o inventar.

---

# Autoevaluación

Contesta en voz alta, cronometrando. **Menos de 45 segundos cada una.** Si no sale, vuelve a la
sección correspondiente.

**Nivel 1 (tienen que salir en 15 segundos):**

1. Struct vs class, en una frase.
2. ¿Qué es un optional y por qué existe?
3. ¿Qué es un protocolo?
4. ¿Qué hace `@MainActor`?
5. `@StateObject` vs `@ObservedObject`.
6. ¿Qué es una condición de carrera?

**Nivel 2 (30 segundos):**

7. ¿Qué arregla MVVM de MVC?
8. ¿Cuál es la regla de dependencia de Clean Architecture?
9. ¿Qué es inyección de dependencias y qué te da?
10. ¿Qué es ARC y qué es un retain cycle?
11. ¿Para qué sirven los generics? Da un ejemplo de tu código.
12. ¿Por qué las vistas de SwiftUI son structs?

**Nivel 3 (45 segundos, son las que separan):**

13. Recórreme el flujo desde que se abre la app hasta que aparece la lista.
14. ¿Qué principio de SOLID no cumple tu código y por qué?
15. Cuéntame un problema técnico que resolviste.
16. ¿Por qué el dominio importa Combine si no debería?
17. ¿Tu uso del `DIContainer` en las vistas es inyección de dependencias o Service Locator?
18. ¿Qué cambiarías de tu proyecto si lo hicieras hoy?

Las de nivel 3 son las que deciden la entrevista. Ninguna se contesta de memoria: se contestan
entendiendo. Si alguna no sale, ese es tu tema de estudio.

---

# Qué preguntar al final

Cuando digan "¿tienes alguna pregunta?", **no digas que no**. Es parte de la evaluación.

Buenas:

- ¿Cómo está organizado el equipo de iOS y cómo se reparten el trabajo?
- ¿Qué arquitectura usan en sus apps y por qué llegaron a ella?
- ¿Cómo es el proceso de revisión de código y de liberación?
- ¿Qué tanto de la base de código es SwiftUI y qué tanto sigue en UIKit?
- ¿Cuál es el reto técnico más grande que tiene el equipo ahora mismo?
- ¿Cómo se ve el éxito en este puesto a los tres y a los seis meses?

Evita empezar por sueldo y prestaciones: eso se habla cuando ya hay interés mutuo.

---

[Anterior: 09 - Recorrido del código](09-recorrido-del-codigo.md) | [Índice](README.md)
