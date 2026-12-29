import Foundation
import LocalAuthentication
import CryptoKit
import Security

// MARK: - Trava local do app (login local)
//
// IMPORTANTE: isto é uma trava LOCAL do aparelho — Face ID/Touch ID ou
// PIN definido pelo usuário, com hash guardado no Keychain. Não existe
// conta em servidor nem backend: os dados continuam só neste aparelho
// Backup é por arquivo JSON exportado pelo usuário (Drive/OneDrive).

enum KeychainStore {
    private static let service = "dev.juniorferreira.controlefinanceiro"

    static func set(_ value: String, for key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum AppLock {
    private static let pinHashKey = "pinHash"
    private static let pinSaltKey = "pinSalt"

    static var hasPIN: Bool { KeychainStore.get(pinHashKey) != nil }

    static func setPIN(_ pin: String) {
        let salt = UUID().uuidString
        KeychainStore.set(salt, for: pinSaltKey)
        KeychainStore.set(hash(pin: pin, salt: salt), for: pinHashKey)
    }

    static func removePIN() {
        KeychainStore.remove(pinHashKey)
        KeychainStore.remove(pinSaltKey)
    }

    static func verifyPIN(_ pin: String) -> Bool {
        guard let salt = KeychainStore.get(pinSaltKey),
              let stored = KeychainStore.get(pinHashKey) else { return false }
        return hash(pin: pin, salt: salt) == stored
    }

    private static func hash(pin: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + pin).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Nome do recurso biométrico disponível ("Face ID", "Touch ID") ou nil.
    static var biometryName: String? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                        error: &error) else { return nil }
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return nil
        }
    }

    /// Pede Face ID/Touch ID (com fallback para a senha do aparelho).
    static func authenticateWithBiometrics() async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "Usar senha do aparelho"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return false
        }
        do {
            return try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Desbloquear o Controle Financeiro")
        } catch {
            return false
        }
    }
}
