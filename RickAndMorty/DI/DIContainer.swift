import Swinject

final class DIContainer: @unchecked Sendable {
    static let shared = DIContainer()

    private let assembler: Assembler

    private init() {
        assembler = Assembler([AppAssembly()])
    }

    func resolve<Service>(_ type: Service.Type) -> Service {
        guard let service = assembler.resolver.resolve(type) else {
            fatalError("No se pudo resolver la dependencia: \(type)")
        }
        return service
    }
}
