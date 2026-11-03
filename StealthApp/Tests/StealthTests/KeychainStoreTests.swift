import XCTest
import Security
@testable import Stealth

/// A programmable `KeychainClient` — every test below runs against this, never the real login
/// Keychain, and never handles a real API key.
final class FakeKeychainClient: KeychainClient {
    var copyMatchingResult: (status: OSStatus, data: Data?) = (errSecItemNotFound, nil)
    var updateStatus: OSStatus = errSecItemNotFound
    var addStatus: OSStatus = errSecSuccess
    var deleteStatus: OSStatus = errSecSuccess

    private(set) var copyMatchingQueries: [[String: Any]] = []
    private(set) var updateCalls: [(query: [String: Any], attributes: [String: Any])] = []
    private(set) var addQueries: [[String: Any]] = []
    private(set) var deleteQueries: [[String: Any]] = []

    func copyMatching(_ query: [String: Any]) -> (status: OSStatus, data: Data?) {
        copyMatchingQueries.append(query)
        return copyMatchingResult
    }

    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus {
        updateCalls.append((query, attributes))
        return updateStatus
    }

    func add(_ query: [String: Any]) -> OSStatus {
        addQueries.append(query)
        return addStatus
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        deleteQueries.append(query)
        return deleteStatus
    }
}

/// A programmable `ChildProcessLauncher` — tests exercise `checkAvailability()`'s child-spawning
/// contract without ever spawning a real process.
final class FakeChildProcessLauncher: ChildProcessLauncher {
    /// The line the "child" reports, or `nil` to simulate a timeout (child killed, no output).
    var outputToReturn: String? = "KEYCHAIN_READY"
    private(set) var runCount = 0
    private(set) var lastExecutablePath: String?
    private(set) var lastArguments: [String]?
    private(set) var lastTimeout: TimeInterval?

    func run(executablePath: String, arguments: [String], timeout: TimeInterval) -> String? {
        runCount += 1
        lastExecutablePath = executablePath
        lastArguments = arguments
        lastTimeout = timeout
        return outputToReturn
    }
}

final class KeychainStoreTests: XCTestCase {
    // MARK: - Pure status mapping

    func testSuccessMapsToAvailable() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecSuccess), .available)
    }

    func testItemNotFoundMapsToMissing() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecItemNotFound), .missing)
    }

    func testInteractionNotAllowedMapsToInteractionRequired() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecInteractionNotAllowed), .interactionRequired)
    }

    /// Finding D: `errSecAuthFailed` means access was actively denied, not merely blocked on UI —
    /// it must not be conflated with `interactionRequired`.
    func testAuthFailedMapsToAccessDeniedNotInteractionRequired() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecAuthFailed), .accessDenied)
    }

    func testOtherStatusMapsToOtherError() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecParam), .otherError(errSecParam))
    }

    // MARK: - Non-interactive read query shape

    func testNonInteractiveQueryRequestsNoUI() {
        let query = KeychainStore.nonInteractiveReadQuery()
        XCTAssertEqual((query[kSecUseAuthenticationUI as String] as! CFString), kSecUseAuthenticationUIFail,
                        "kSecUseAuthenticationUI: kSecUseAuthenticationUIFail is Apple's documented no-UI SecItem control")
    }

    /// Finding A: the preflight must actually attempt to decrypt the secret (kSecReturnData:
    /// true), not merely check the item exists — otherwise it can return READY while a real
    /// data-returning read still needs UI.
    func testNonInteractiveQueryRequestsTheActualSecretData() {
        let query = KeychainStore.nonInteractiveReadQuery()
        XCTAssertEqual(query[kSecReturnData as String] as? Bool, true)
    }

    func testNonInteractiveQueryTargetsTheAPIKeyItemWithMatchLimitOne() {
        let query = KeychainStore.nonInteractiveReadQuery()
        XCTAssertEqual(query[kSecAttrService as String] as? String, Config.keychainService)
        XCTAssertEqual(query[kSecAttrAccount as String] as? String, Config.keychainAccount)
        XCTAssertEqual((query[kSecMatchLimit as String] as! CFString), kSecMatchLimitOne)
        XCTAssertEqual((query[kSecClass as String] as! CFString), kSecClassGenericPassword)
    }

    // MARK: - decryptProbeOnce() — the raw single query, never leaks the returned secret

    func testDecryptProbeOnceDiscardsReturnedDataAndReportsAvailable() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecSuccess, Data("super-secret-should-never-leak".utf8))
        XCTAssertEqual(KeychainStore.decryptProbeOnce(client: client), .available)
    }

    func testDecryptProbeOnceMissingItem() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecItemNotFound, nil)
        XCTAssertEqual(KeychainStore.decryptProbeOnce(client: client), .missing)
    }

    func testDecryptProbeOnceInteractionRequired() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecInteractionNotAllowed, nil)
        XCTAssertEqual(KeychainStore.decryptProbeOnce(client: client), .interactionRequired)
    }

    func testDecryptProbeOnceAccessDenied() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecAuthFailed, nil)
        XCTAssertEqual(KeychainStore.decryptProbeOnce(client: client), .accessDenied)
    }

    // MARK: - checkAvailability() — the timeout-contained, child-process-spawning parent

    func testCheckAvailabilitySpawnsTheProbeChildFlag() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_READY"
        _ = KeychainStore.checkAvailability(launcher: launcher)
        XCTAssertEqual(launcher.runCount, 1)
        XCTAssertEqual(launcher.lastArguments, [KeychainPreflightCLI.childFlag])
    }

    func testCheckAvailabilityMapsChildReadyOutput() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_READY"
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .available)
    }

    func testCheckAvailabilityMapsChildMissingOutput() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_MISSING"
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .missing)
    }

    func testCheckAvailabilityMapsChildInteractionRequiredOutput() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_INTERACTION_REQUIRED"
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .interactionRequired)
    }

    func testCheckAvailabilityMapsChildAccessDeniedOutput() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_ACCESS_DENIED"
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .accessDenied)
    }

    func testCheckAvailabilityMapsChildErrorOutput() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_ERROR:\(errSecParam)"
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .otherError(errSecParam))
    }

    /// Finding B: a timed-out (killed) child must be treated as `.interactionRequired`, the safe
    /// conservative reading — never `.available`, never left blocked in this process.
    func testCheckAvailabilityTimeoutMapsToInteractionRequired() {
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = nil // simulates the launcher killing a hung child.
        XCTAssertEqual(KeychainStore.checkAvailability(launcher: launcher), .interactionRequired)
    }

    func testCheckAvailabilityPassesTheConfiguredTimeoutThrough() {
        let launcher = FakeChildProcessLauncher()
        _ = KeychainStore.checkAvailability(launcher: launcher, timeout: 7.5)
        XCTAssertEqual(launcher.lastTimeout, 7.5)
    }

    // MARK: - save() status mapping (Finding E)

    func testSaveUpdatesExistingItemAndReportsSuccess() {
        let client = FakeKeychainClient()
        client.updateStatus = errSecSuccess
        XCTAssertEqual(KeychainStore.save("new-key", client: client), .success)
        XCTAssertEqual(client.updateCalls.count, 1)
        XCTAssertTrue(client.addQueries.isEmpty, "an existing item must be updated in place, never delete+add")
    }

    func testSaveAddsWhenNoExistingItemAndReportsSuccess() {
        let client = FakeKeychainClient()
        client.updateStatus = errSecItemNotFound
        client.addStatus = errSecSuccess
        XCTAssertEqual(KeychainStore.save("first-key", client: client), .success)
        XCTAssertEqual(client.addQueries.count, 1)
    }

    func testSaveReportsUpdateFailure() {
        let client = FakeKeychainClient()
        client.updateStatus = errSecAuthFailed
        XCTAssertEqual(KeychainStore.save("new-key", client: client), .failure(errSecAuthFailed))
    }

    func testSaveReportsAddFailureAfterItemNotFound() {
        let client = FakeKeychainClient()
        client.updateStatus = errSecItemNotFound
        client.addStatus = errSecAuthFailed
        XCTAssertEqual(KeychainStore.save("first-key", client: client), .failure(errSecAuthFailed))
    }

    // MARK: - authorizeExisting() — Finding E: authorize-only path never touches String

    func testAuthorizeExistingPerformsInteractiveReadThenRechecksViaChild() {
        let client = FakeKeychainClient()
        // Interactive read succeeds (would have shown UI on the real Keychain); the recheck goes
        // through the child-process probe, independently of the interactive client's result.
        client.copyMatchingResult = (errSecSuccess, Data("key".utf8))
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_READY"
        XCTAssertEqual(KeychainStore.authorizeExisting(client: client, launcher: launcher), .available)
        XCTAssertEqual(client.copyMatchingQueries.count, 1, "exactly one interactive read")
        XCTAssertEqual(launcher.runCount, 1, "exactly one non-interactive recheck via the child probe")
    }

    func testAuthorizeExistingInteractiveReadRequestsDataButNothingElseTouchesIt() {
        // The authorize-only path exists solely to establish trust; it must read Data (so a real
        // decrypt round-trip actually happens) but this test's fake never lets that Data escape
        // as a String anywhere in KeychainStore — there is no API on `authorizeExisting` that
        // could return it.
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecSuccess, Data("key-material".utf8))
        let launcher = FakeChildProcessLauncher()
        _ = KeychainStore.authorizeExisting(client: client, launcher: launcher)
        let query = client.copyMatchingQueries[0]
        XCTAssertEqual(query[kSecReturnData as String] as? Bool, true)
    }

    func testAuthorizeExistingReportsInteractionRequiredIfStillBlocked() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecInteractionNotAllowed, nil)
        let launcher = FakeChildProcessLauncher()
        launcher.outputToReturn = "KEYCHAIN_INTERACTION_REQUIRED"
        XCTAssertEqual(KeychainStore.authorizeExisting(client: client, launcher: launcher), .interactionRequired)
    }

    // MARK: - userMessage never exposes the secret

    func testUserMessagesAreSafeAndDistinct() {
        XCTAssertEqual(KeychainAvailability.checking.userMessage, "Checking Keychain access…")
        XCTAssertEqual(KeychainAvailability.missing.userMessage, "No API key stored.")
        XCTAssertTrue(KeychainAvailability.interactionRequired.userMessage.contains("authorization"))
        XCTAssertTrue(KeychainAvailability.accessDenied.userMessage.contains("denied"))
        XCTAssertTrue(KeychainAvailability.otherError(errSecParam).userMessage.contains("\(errSecParam)"))
    }

    /// Finding C: "not checked yet" must never be conflated with "no key stored" — they're
    /// different states with different correct UI behavior (see `AppCoordinatorKeychainStateTests`).
    func testCheckingIsDistinctFromMissing() {
        XCTAssertNotEqual(KeychainAvailability.checking, KeychainAvailability.missing)
    }

    // MARK: - KeychainLaunchPolicy (final-closure Finding A)

    /// Only genuine first-run/no-key should auto-open Settings and steal focus at launch.
    func testShouldAutoOpenSettingsOnlyForMissing() {
        XCTAssertTrue(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .missing))
        XCTAssertFalse(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .checking))
        XCTAssertFalse(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .available))
        XCTAssertFalse(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .interactionRequired))
        XCTAssertFalse(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .accessDenied))
        XCTAssertFalse(KeychainLaunchPolicy.shouldAutoOpenSettings(for: .otherError(errSecParam)))
    }

    // MARK: - XCTest guard

    func testSystemKeychainClientUnderXCTestReturnsInteractionNotAllowed() {
        let client = SystemKeychainClient()
        let (status, data) = client.copyMatching(["kSecClass": "test"])
        XCTAssertEqual(status, errSecInteractionNotAllowed)
        XCTAssertNil(data)
        XCTAssertEqual(client.update([:], attributes: [:]), errSecInteractionNotAllowed)
        XCTAssertEqual(client.add([:]), errSecInteractionNotAllowed)
        XCTAssertEqual(client.delete([:]), errSecInteractionNotAllowed)
    }
}
