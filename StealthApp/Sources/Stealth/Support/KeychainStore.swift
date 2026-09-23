import Foundation
import Security

/// Result of a non-interactive Keychain **decryptability** check — this actually attempts to
/// read/decrypt the secret with UI forbidden (`kSecReturnData: true` +
/// `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail`), not merely whether an item exists.
/// Never carries the secret itself.
enum KeychainAvailability: Equatable {
    /// The secret was successfully decrypted/read without presenting authentication UI.
    case available
    /// No item is stored yet (first run, or after Settings > Clear).
    case missing
    /// UI would have been required to decrypt the secret, but was forbidden (`errSecInteractionNotAllowed`)
    /// — a one-time interactive `authorizeExisting()` should resolve this.
    case interactionRequired
    /// Authentication/access was actively denied (`errSecAuthFailed`) rather than merely blocked
    /// on UI — not necessarily solved by a retry; do not claim it will be.
    case accessDenied
    /// Any other `OSStatus` — surfaced for logging/diagnostics, not for secret content.
    case otherError(OSStatus)

    /// Non-secret, user-facing status text.
    var userMessage: String {
        switch self {
        case .available: return "A key is stored in your macOS Keychain."
        case .missing: return "No API key stored."
        case .interactionRequired: return "API key is stored, but InterviewAssist needs one-time Keychain authorization."
        case .accessDenied: return "API key is stored but Keychain access was denied."
        case .otherError(let status): return "Keychain error \(status)."
        }
    }
}

/// Result of `KeychainStore.save(_:)` — lets callers show success only when the write actually
/// succeeded, rather than assuming it did.
enum KeychainSaveResult: Equatable {
    case success
    case failure(OSStatus)
}

/// Seam over the underlying `Security.framework` calls, so status-mapping/business logic is
/// testable without touching the real login Keychain. `query`/`attributes` are the same
/// dictionaries `KeychainStore` would pass directly to the real `SecItem*` calls.
protocol KeychainClient {
    /// Returns the raw status and, on success, the requested data (only when `kSecReturnData`
    /// was requested in `query`).
    func copyMatching(_ query: [String: Any]) -> (status: OSStatus, data: Data?)
    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus
    func add(_ query: [String: Any]) -> OSStatus
    func delete(_ query: [String: Any]) -> OSStatus
}

/// The real Keychain, via `Security.framework`.
struct SystemKeychainClient: KeychainClient {
    func copyMatching(_ query: [String: Any]) -> (status: OSStatus, data: Data?) {
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        return (status, result as? Data)
    }

    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus {
        SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
    }

    func add(_ query: [String: Any]) -> OSStatus {
        SecItemAdd(query as CFDictionary, nil)
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        SecItemDelete(query as CFDictionary)
    }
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
        case errSecInteractionNotAllowed: return .interactionRequired
        case errSecAuthFailed: return .accessDenied
        default: return .otherError(status)
        }
    }

    /// The query `checkAvailability()` runs. Deliberately requests the real secret data
    /// (`kSecReturnData: true`) — proving *decryptability*, not just that the item exists — while
    /// `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail` is Apple's documented SecItem
    /// control that fails the call instead of presenting UI when interaction would be needed.
    static func nonInteractiveReadQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUIFail,
        ]
    }

    /// How long `checkAvailability()` waits for the underlying `SecItemCopyMatching` call before
    /// treating it as a hang. Empirically, on this machine/OS a `kSecReturnData: true` +
    /// `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail` query can **hang indefinitely**
    /// instead of failing fast with `errSecInteractionNotAllowed` — reproduced with a small
    /// standalone binary signed with the same `Stealth Local Signing` identity, and independent
    /// of whether `kSecUseAuthenticationUIFail` or the newer `LAContext.interactionNotAllowed` is
    /// used (both hang identically). A plain existence check (`kSecReturnData: false`) never
    /// hangs. So this preflight enforces its own hard timeout rather than trusting the OS call to
    /// return promptly, and treats a timeout as `.interactionRequired` — the safe, conservative
    /// reading of "we couldn't get a fast, definitive answer, so don't claim READY."
    static let nonInteractiveReadTimeout: TimeInterval = 3.0

    /// Checks whether the API key can actually be decrypted right now **without** presenting any
    /// authentication UI. The returned data (when present) is read only to prove decryptability
    /// and is discarded immediately — never converted to a String, returned, logged, or persisted.
    /// Guaranteed to return within `nonInteractiveReadTimeout`, so it's safe to call from an
    /// unattended preflight or at app construction — it can never block the caller indefinitely,
    /// even if the underlying OS call itself does.
    static func checkAvailability(
        client: KeychainClient = SystemKeychainClient(),
        timeout: TimeInterval = nonInteractiveReadTimeout
    ) -> KeychainAvailability {
        let semaphore = DispatchSemaphore(value: 0)
        var captured: (status: OSStatus, data: Data?) = (errSecInteractionNotAllowed, nil)
        DispatchQueue.global(qos: .userInitiated).async {
            captured = client.copyMatching(nonInteractiveReadQuery())
            semaphore.signal()
        }
        guard semaphore.wait(timeout: .now() + timeout) == .success else {
            DebugLog.log("KEYCHAIN preflight TIMEOUT after \(timeout)s — treating as interactionRequired")
            return .interactionRequired
        }
        _ = captured.data // proves decryptability; deliberately unused beyond this — never logged/returned.
        let availability = mapAvailability(captured.status)
        DebugLog.log("KEYCHAIN preflight status=\(captured.status) (\(statusName(captured.status))) result=\(availability)")
        return availability
    }

    /// One normal **interactive** read (macOS may present its native "Allow access" dialog if
    /// needed) purely to re-authorize the existing item for the current app identity, followed by
    /// a non-interactive re-check. The key itself is never inspected or returned — only whether
    /// the item became decryptable. Call only from an explicit user action (e.g. a Settings
    /// button), never automatically at launch.
    static func authorizeExisting(client: KeychainClient = SystemKeychainClient()) -> KeychainAvailability {
        _ = load(client: client) // may present UI; result intentionally discarded.
        return checkAvailability(client: client)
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

    static func save(_ key: String, client: KeychainClient = SystemKeychainClient()) -> KeychainSaveResult {
        let data = Data(key.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
        ]
        // Update the existing item in place when one exists, so a failed write can never leave
        // Fred with neither the old nor the new key. Only a genuinely new item goes through add.
        let updateStatus = client.update(query, attributes: [kSecValueData as String: data])
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            let addStatus = client.add(addQuery)
            DebugLog.log("KEYCHAIN save(add) status=\(addStatus) (\(statusName(addStatus)))")
            return addStatus == errSecSuccess ? .success : .failure(addStatus)
        }
        DebugLog.log("KEYCHAIN save(update) status=\(updateStatus) (\(statusName(updateStatus)))")
        return updateStatus == errSecSuccess ? .success : .failure(updateStatus)
    }

    /// Normal interactive-capable read — used by `RealtimeClient`/`ReferenceGenerator` during an
    /// explicit user action, where macOS presenting its native dialog (if ever needed) is
    /// contextually expected, unlike at app construction.
    static func load(client: KeychainClient = SystemKeychainClient()) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        let (status, data) = client.copyMatching(query)
        guard status == errSecSuccess,
              let data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty
        else { return nil }
        return key
    }

    static func clear(client: KeychainClient = SystemKeychainClient()) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
        ]
        _ = client.delete(query)
    }
}
