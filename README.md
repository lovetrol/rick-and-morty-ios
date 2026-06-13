# Rick and Morty - iOS

Aplicación iOS nativa que consume la API pública de Rick and Morty para explorar personajes, consultar su detalle, gestionar favoritos, llevar registro de episodios vistos y visualizar ubicaciones en un mapa.

Desarrollada como parte de un examen técnico para el rol de Desarrollador Móvil Senior.

## Tabla de contenido

- [Características](#características)
- [Capturas de pantalla](#capturas-de-pantalla)
- [Arquitectura](#arquitectura)
- [Tecnologías](#tecnologías)
- [Requisitos previos](#requisitos-previos)
- [Cómo ejecutar el proyecto](#cómo-ejecutar-el-proyecto)
- [Pruebas](#pruebas)
- [API](#api)
- [Estructura del proyecto](#estructura-del-proyecto)

## Características

- Listado de personajes con paginación (scroll infinito).
- Filtros por estado, especie y nombre, con barra de búsqueda.
- Pull to refresh e indicadores de carga, estado vacío y error.
- Detalle del personaje: imagen, género, especie, estado y ubicación.
- Lista de episodios en los que aparece cada personaje (nombre y número).
- Marcar personajes como favoritos y episodios como vistos.
- Pantalla de favoritos protegida con autenticación biométrica (Face ID o Touch ID).
- Mapa interactivo con la ubicación simulada de cada personaje.

## Capturas de pantalla

| Splash | Listado | Filtros | Detalle |
| --- | --- | --- | --- |
| ![Splash](docs/screenshots/splash.png) | ![Listado de personajes](docs/screenshots/listado.png) | ![Filtros y búsqueda](docs/screenshots/filtros.png) | ![Detalle del personaje](docs/screenshots/detalle.png) |

| Biometría | Favoritos | Mapa |
| --- | --- | --- |
| ![Acceso biométrico](docs/screenshots/biometria.png) | ![Favoritos](docs/screenshots/favoritos.png) | ![Mapa de ubicaciones](docs/screenshots/mapa.png) |

## Arquitectura

El proyecto sigue el patrón MVVM junto con una arquitectura limpia, apoyándose en Combine y async/await:

- Capa de dominio: modelos de negocio y casos de uso.
- Capa de datos: repositorios, servicio de red, persistencia con Core Data, DTOs y mappers.
- Capa de presentación: vistas en SwiftUI y ViewModels.

## Tecnologías

- Lenguaje: Swift
- Interfaz: SwiftUI
- Concurrencia: async/await y Combine
- Inyección de dependencias: Swinject
- Persistencia local: Core Data
- Mapas: MapKit
- Gestor de dependencias: Swift Package Manager
- Pruebas: XCTest (unitarias y de interfaz)

## Requisitos previos

- macOS reciente
- Xcode 26 o superior (el proyecto se compila con el SDK de iOS 26 y Swift reciente)
- Simulador o dispositivo con iOS 26 o superior (deployment target del proyecto)
- Dependencia vía Swift Package Manager: Swinject (Xcode la resuelve al abrir el proyecto)

## Cómo ejecutar el proyecto

1. Clonar el repositorio:

   ```bash
   git clone git@github.com:lovetrol/rick-and-morty-ios.git
   ```

2. Abrir `RickAndMorty.xcodeproj` en Xcode.
3. Esperar a que se resuelvan las dependencias de Swift Package Manager.
4. Seleccionar un simulador (por ejemplo, iPhone 15).
5. Ejecutar con Cmd+R.

## Pruebas

Desde Xcode: Product > Test (Cmd+U).

Desde la terminal:

```bash
xcodebuild test -project RickAndMorty.xcodeproj -scheme RickAndMorty -destination 'platform=iOS Simulator,name=iPhone 15'
```

## API

Este proyecto consume la API pública de Rick and Morty:

- Sitio: https://rickandmortyapi.com/
- Documentación: https://rickandmortyapi.com/documentation

## Estructura del proyecto

El código se organiza por capas, separando responsabilidades:

- `Domain/`: modelos de negocio, protocolos de repositorio y casos de uso.
- `Data/`: cliente de red (URLSession async/await), persistencia con Core Data, DTOs y mappers.
- `Presentation/`: vistas SwiftUI y ViewModels (`@MainActor`, Combine).
- `Core/`: utilidades compartidas (caché de imágenes y reproducción del GIF del splash).
- `DI/`: configuración de inyección de dependencias con Swinject.
