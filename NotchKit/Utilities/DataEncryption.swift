import CryptoKit
import Foundation
import Security

/// Provides symmetric encryption for sensitive SwiftData fields
/// using a key stored in the macOS Keychain.
enum DataEncryption {

    private static let keychainService = "com.notchkit.encryption"
    private static let keychainAccount = "data-key"

    /// Retrieve or generate the encryption key from the Keychain.
    static var key: SymmetricKey {
        if let existing = loadKeyFromKeychain() {
            return existing
        }
        let newKey = SymmetricKey(size: .bits256)
        saveKeyToKeychain(newKey)
        return newKey
    }

    /// Encrypt a string. Returns a base64-encoded sealed box.
    static func encrypt(_ plaintext: String) -> String? {
        guard let data = plaintext.data(using: .utf8) else { return nil }
        guard let sealed = try? AES.GCM.seal(data, using: key) else { return nil }
        return sealed.combined?.base64EncodedString()
    }

    /// Decrypt a base64-encoded sealed box back to a string.
    static func decrypt(_ ciphertext: String) -> String? {
        guard let combined = Data(base64Encoded: ciphertext) else { return nil }
        guard let box = try? AES.GCM.SealedBox(combined: combined),
              let data = try? AES.GCM.open(box, using: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    // MARK: - Keychain

    private static func loadKeyFromKeychain() -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return SymmetricKey(data: data)
    }

    private static func saveKeyToKeychain(_ key: SymmetricKey) {
        let keyData = key.withUnsafeBytes { Data($0) }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        SecItemDelete(query as CFDictionary)  // Remove existing if any
        SecItemAdd(query as CFDictionary, nil)
    }
}
