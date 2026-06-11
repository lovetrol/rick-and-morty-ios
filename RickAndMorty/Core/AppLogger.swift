import os

/// Logging estructurado por categorías usando el sistema unificado de Apple (os.Logger).
enum AppLog {
    private static let subsystem = "FallenScript.RickAndMorty"

    static let network = Logger(subsystem: subsystem, category: "network")
    static let data = Logger(subsystem: subsystem, category: "data")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let ui = Logger(subsystem: subsystem, category: "ui")
}
