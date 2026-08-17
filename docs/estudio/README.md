# Guía de estudio - Swift / SwiftUI sobre este proyecto

Notas de estudio construidas sobre el código real de esta app. La idea es que cada concepto
del lenguaje no se quede en teoría: se explica desde cero, con una analogía, con código
mínimo y después se señala **dónde vive exactamente en este repositorio**.

## Cómo está armada cada explicación

Todos los conceptos siguen la misma plantilla, para poder repasar rápido:

1. **Qué es** — una sola frase, sin adornos.
2. **Analogía** — una imagen concreta para no memorizar, sino entender.
3. **Código mínimo** — el ejemplo más pequeño que demuestra el concepto.
4. **En este proyecto** — el archivo y la línea donde ya se está usando.
5. **Cómo se dice en voz alta** — la frase lista para responder en una entrevista.
6. **La trampa** — el matiz que separa a quien lo memorizó de quien lo entendió.

## Índice

| Archivo | Contenido |
| --- | --- |
| [01 - Fundamentos de Swift](01-swift-fundamentos.md) | struct vs class, optionals, enums, protocolos, extensions, closures, ARC, generics, manejo de errores |
| [02 - Concurrencia](02-concurrencia.md) | async/await, Task, cancelación, actors, `@MainActor`, `Sendable`, condiciones de carrera, Combine |
| [03 - SwiftUI](03-swiftui.md) | declarativo vs imperativo, `some View`, property wrappers, ciclo de vida, navegación |
| [04 - Arquitectura](04-arquitectura.md) | MVC, MVVM, Clean Architecture, regla de dependencia, flujo de datos completo |
| [05 - Inyección de dependencias](05-inyeccion-dependencias.md) | qué es, por qué, Swinject, scopes, alternativas |
| [06 - Patrones y SOLID](06-patrones-y-solid.md) | los patrones que ya usa este código y los cinco principios |
| [07 - Red y persistencia](07-red-y-persistencia.md) | URLSession, Codable, DTO y mapper, Core Data, contextos |
| [08 - Testing](08-testing.md) | pruebas unitarias, dobles de prueba, pruebas de interfaz |
| [09 - Recorrido del código](09-recorrido-del-codigo.md) | archivo por archivo, qué hace y qué pueden preguntar de él |
| [10 - Banco de preguntas](10-banco-de-preguntas.md) | preguntas frecuentes con respuesta modelo |

## Ruta sugerida

**Si hay poco tiempo (una tarde):**

1. [Fundamentos de Swift](01-swift-fundamentos.md) completo. Es de donde salen la mayoría de las preguntas de definición.
2. [Arquitectura](04-arquitectura.md), sección "MVC vs MVVM vs Clean".
3. [Banco de preguntas](10-banco-de-preguntas.md), leyendo cada respuesta en voz alta.

**Si hay tiempo (varios días):**

Del 01 al 08 en orden, y al terminar cada bloque abrir el
[recorrido del código](09-recorrido-del-codigo.md) para ver los conceptos aplicados.
El banco de preguntas al final, como simulacro.

## Regla para estudiar esto

No sirve leerlo. Sirve **cerrarlo y explicarlo en voz alta**. Si al explicar sale
una frase tipo "es como... o sea... lo que hace es...", ese concepto todavía no está.
Se vuelve a la sección y se repite.

Un concepto está dominado cuando se puede explicar **sin usar la palabra que se está definiendo**.
