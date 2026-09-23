import Foundation
import LocalAuthentication
import Security

/// Result of a non-interactive Keychain availability check. Never carries the secret itself.
enum KeychainAvailability: Equatable {
    /// The item exists and is readable without presenting authentication UI.
    case available
    /// No item is stored yet (first run, or after Settings > Clear).
    case missing
    /// The item exists but reading it would require an authentication prompt — the caller
    /// (an old code-signing identity's Keychain ACL grant, or a still-locked keychain) needs
    /// one interactive `KeychainStore.load()` before unattended automation can proceed.
    case interactionRequired
    /// Any other `OSStatus` — surfaced for logging/diagnostics, not for secret content.
    case otherError(OSStatus)
}

/// Thin wrapper over the macOS Keychain for the single OpenAI API key.
/// No key is ever written to disk in plaintext or to a .env file.
enum KeychainStore {
    /// Pure mapping from `OSStatus` to `KeychainAvailability` — no Keychain access, so it's
    /// directly unit-testable without touching the real login Keychain.
    static func mapAvailability(_ status: OSStatus) -> KeychainAvailability {
        switch status {
        case errSecSuccess: return .available
        case errSecItemNotFound: return .missing
        case errSecInteractionNotAllowed, errSecAuthFailed: return .interactionRequired
        default: return .otherError(status)
        }
    }

    /// The query `checkAvailability()` runs — separated out so its shape (in particular, the
    /// non-interactive `LAContext`) is independently testable. `LAContext.interactionNotAllowed`
    /// is the current, non-deprecated replacement for `kSecUseAuthenticationUIFail` on macOS 14+.
    static func nonInteractiveAvailabilityQuery() -> [String: Any] {
        let context = LAContext()
        context.interactionNotAllowed = true
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
            kSecReturnData as String: false,
            kSecUseAuthenticationContext as String: context,
        ]
    }

    /// Checks whether the API key can be read right now **without** presenting any
    /// authentication UI. Never returns or logs the secret. Safe to call from an unattended
    /// preflight (e.g. before starting an automated live test) or at app construction, since it
    /// can never block on or trigger a hidden dialog.
    static func checkAvailability() -> KeychainAvailability {
        var result: AnyObject?
        let status = SecItemCopyMatching(nonInteractiveAvailabilityQuery() as CFDictionary, &result)
        let availability = mapAvailability(status)
        DebugLog.log("KEYCHAIN preflight status=\(status) (\(statusName(status))) result=\(availability)")
        return availability
    }

    /// Safe-to-log status name — never the secret, only the numeric `OSStatus` and its symbol.
    private static func statusName(_ status: OSStatus) -> String {
        switch status {
        case errSecSuccess: return "errSecSuccess"
        case errSecItemNotFound: return "errSecItemNotFound"
        case errSecInteractionNotAllowed: return "errSecInteractionNotAllowed"
        case errSecAuthFailed: return "errSecAuthFailed"
        default: return "OSStatus(\(status))"
        }
    }

    static func save(_ key: String) {
        let data = Data(key.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
        ]
        // Update the existing item in place when one exists, so a failed write can never leave
        // Fred with neither the old nor the new key. Only a genuinely new item goes through add.
        let updateStatus = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            DebugLog.log("KEYCHAIN save(add) status=\(addStatus) (\(statusName(addStatus)))")
        } else {
            DebugLog.log("KEYCHAIN save(update) status=\(updateStatus) (\(statusName(updateStatus)))")
        }
    }

    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty
        else { return nil }
        return key
    }

    static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
