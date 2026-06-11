import LocalAuthentication
import os

/// Autenticación biométrica (Face ID / Touch ID) con respaldo al código del dispositivo.
final class BiometricAuthenticator: @unchecked Sendable {
    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "Usar código"

        var error: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        AppLog.security.info("Solicitando autenticación biométrica")
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(policy, localizedReason: reason) { success, evalError in
                if success {
                    AppLog.security.info("Autenticación biométrica exitosa")
                } else {
                    AppLog.security.error("Autenticación fallida: \(evalError?.localizedDescription ?? "desconocido", privacy: .public)")
                }
                continuation.resume(returning: success)
            }
        }
    }
}
