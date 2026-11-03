import Foundation
import Security

/// Result of a non-interactive Keychain **decryptability** check — this actually attempts to
/// read/decrypt the secret with UI forbidden (`kSecReturnData: true` +
/// `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail`), not merely whether an item exists.
/// Never carries the secret itself.
enum KeychainAvailability: Equatable {
    /// The initial check hasn't resolved yet — distinct from `.missing` so launch code never
    /// mistakes "we haven't looked yet" for "there is no key." Never produced by the CLI probe
    /// modes; only used as `AppCoordinator`'s pre-first-check placeholder.
    case checking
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
        case .checking: return "Checking Keychain access…"
        case .available: return "A key is stored in your macOS Keychain."
        case .missing: return "No API key stored."
        case .interactionRequired: return "API key is stored, but InterviewAssist needs one-time Keychain authorization."
        case .accessDenied: return "API key is stored but Keychain access was denied."
        case .otherError(let status): return "Keychain error \(status)."
        }
    }
}

/// Pure policy for whether launch should auto-open Settings, kept separate from `AppDelegate` so
/// it's testable without spinning up AppKit. Only a genuine first-run/no-key condition should
/// steal focus — `.interactionRequired`/`.accessDenied`/`.otherError` are all "a key exists but
/// something's wrong," and popping Settings for those on every unattended fresh rebuild (where
/// the self-signed identity's cdhash changed and existing trust hasn't carried over) would steal
/// focus during live tests.
enum KeychainLaunchPolicy {
    static func shouldAutoOpenSettings(for availability: KeychainAvailability) -> Bool {
        availability == .missing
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
    private var isRunningUnderXCTest: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func copyMatching(_ query: [String: Any]) -> (status: OSStatus, data: Data?) {
        if isRunningUnderXCTest {
            return (errSecInteractionNotAllowed, nil)
        }
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        return (status, result as? Data)
    }

    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus {
        if isRunningUnderXCTest {
            return errSecInteractionNotAllowed
        }
        return SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
    }

    func add(_ query: [String: Any]) -> OSStatus {
        if isRunningUnderXCTest {
            return errSecInteractionNotAllowed
        }
        return SecItemAdd(query as CFDictionary, nil)
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        if isRunningUnderXCTest {
            return errSecInteractionNotAllowed
        }
        return SecItemDelete(query as CFDictionary)
    }
}

/// Runs an external process and enforces a hard timeout by killing it — the seam that lets
/// `KeychainStore.checkAvailability()` contain the strict decrypt probe (which can hang
/// indefinitely, see `decryptProbeOnce`) in a disposable child process instead of an in-process
/// thread. A blocked thread inside the long-running GUI app can only ever be abandoned, leaking
/// it for the app's whole lifetime on every repeated check; a blocked *process* can be killed
/// outright, leaving nothing behind.
protocol ChildProcessLauncher {
    /// Runs `executablePath` with `arguments`, waiting up to `timeout` and capturing stdout.
    /// Returns `nil` if the process didn't exit in time — after terminating (SIGTERM, escalating
    /// to SIGKILL if it doesn't stop promptly) so no child is left running.
    func run(executablePath: String, arguments: [String], timeout: TimeInterval) -> String?
}

/// Spawns a real child process via `Foundation.Process`.
struct RealChildProcessLauncher: ChildProcessLauncher {
    func run(executablePath: String, arguments: [String], timeout: TimeInterval) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = Pipe() // discarded — never the secret, but keep it off the parent's stderr too.

        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }

        do {
            try process.run()
        } catch {
            DebugLog.log("KEYCHAIN probe child failed to launch: \(error)")
            return nil
        }

        guard done.wait(timeout: .now() + timeout) == .success else {
            process.terminate() // SIGTERM
            if done.wait(timeout: .now() + 0.5) != .success, process.isRunning {
                kill(process.processIdentifier, SIGKILL) // escalate — must never be left running.
                _ = done.wait(timeout: .now() + 0.5)
            }
            return nil
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)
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

    /// The query the strict probe runs. Deliberately requests the real secret data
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

    /// How long `checkAvailability()` waits for its child probe before killing it and treating
    /// the result as a hang. Empirically, on this machine/OS a `kSecReturnData: true` +
    /// `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail` query can **hang indefinitely**
    /// instead of failing fast with `errSecInteractionNotAllowed` for a caller identity (CDHash)
    /// the Keychain's partition-ID ACL hasn't seen before — see
    /// `docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md` §10/§11 for the root-cause investigation.
    static let nonInteractiveReadTimeout: TimeInterval = 3.0

    /// The single strict no-UI decrypt attempt — **may hang indefinitely** on this project's
    /// Keychain configuration. Safe to call ONLY as the short-lived `--keychain-probe-child`
    /// process, whose parent (`checkAvailability()`) enforces the timeout by killing the process
    /// outright. Never call this directly from the long-running GUI app. The returned data (when
    /// present) is read only to prove decryptability and is discarded immediately — never
    /// converted to a String, returned, logged, or persisted.
    static func decryptProbeOnce(client: KeychainClient = SystemKeychainClient()) -> KeychainAvailability {
        let (status, data) = client.copyMatching(nonInteractiveReadQuery())
        _ = data // proves decryptability; deliberately unused beyond this — never logged/returned.
        let availability = mapAvailability(status)
        DebugLog.log("KEYCHAIN probe-child status=\(status) (\(statusName(status))) result=\(availability)")
        return availability
    }

    /// Checks whether the API key can actually be decrypted right now **without** presenting any
    /// authentication UI — by spawning a short-lived copy of this exact signed binary
    /// (`--keychain-probe-child`) to run `decryptProbeOnce()`, and killing it if it doesn't
    /// return within `timeout`. Guaranteed to return within `timeout` plus a small kill grace
    /// period, and guaranteed never to leave a blocked worker inside the calling process even if
    /// the underlying OS call itself hangs — safe to call from an unattended preflight or from
    /// app launch.
    static func checkAvailability(
        launcher: ChildProcessLauncher = RealChildProcessLauncher(),
        timeout: TimeInterval = nonInteractiveReadTimeout
    ) -> KeychainAvailability {
        guard let executablePath = Bundle.main.executableURL?.path else {
            DebugLog.log("KEYCHAIN preflight: no bundle executable path — cannot spawn probe child")
            return .otherError(-1)
        }
        guard let output = launcher.run(
            executablePath: executablePath,
            arguments: [KeychainPreflightCLI.childFlag],
            timeout: timeout
        ) else {
            DebugLog.log("KEYCHAIN preflight child TIMEOUT after \(timeout)s — child killed, no leaked worker")
            return .interactionRequired
        }
        let line = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let availability = KeychainPreflightCLI.availability(forOutputLine: line)
        DebugLog.log("KEYCHAIN preflight child result line=\"\(line)\" -> \(availability)")
        return availability
    }

    /// One normal **interactive** read (macOS may present its native "Allow access" dialog if
    /// needed) purely to re-authorize the existing item for the current app identity. Reads only
    /// `Data` and discards it immediately — this path exists only to establish trust, not to
    /// obtain the key, so it never converts the secret to a `String`.
    private static func authorizeRead(client: KeychainClient) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Config.keychainService,
            kSecAttrAccount as String: Config.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        let (status, data) = client.copyMatching(query)
        _ = data // discarded immediately; this authorization-only path never touches String.
        return status
    }

    /// Interactive-capable warm-up followed by a non-interactive re-check. Only safe to call from
    /// an explicit user action (e.g. a Settings button) — **never** from unattended automation,
    /// since macOS may present its native dialog. Call `checkAvailability()` directly for the
    /// unattended, always-fail-fast path.
    static func authorizeExisting(
        client: KeychainClient = SystemKeychainClient(),
        launcher: ChildProcessLauncher = RealChildProcessLauncher(),
        timeout: TimeInterval = nonInteractiveReadTimeout
    ) -> KeychainAvailability {
        _ = authorizeRead(client: client) // may present UI; result intentionally discarded.
        return checkAvailability(launcher: launcher, timeout: timeout)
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
