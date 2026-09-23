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

    // MARK: - checkAvailability() never leaks the returned secret

    func testCheckAvailabilityDiscardsReturnedDataAndReportsAvailable() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecSuccess, Data("super-secret-should-never-leak".utf8))
        XCTAssertEqual(KeychainStore.checkAvailability(client: client), .available)
    }

    func testCheckAvailabilityMissingItem() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecItemNotFound, nil)
        XCTAssertEqual(KeychainStore.checkAvailability(client: client), .missing)
    }

    func testCheckAvailabilityInteractionRequired() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecInteractionNotAllowed, nil)
        XCTAssertEqual(KeychainStore.checkAvailability(client: client), .interactionRequired)
    }

    func testCheckAvailabilityAccessDenied() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecAuthFailed, nil)
        XCTAssertEqual(KeychainStore.checkAvailability(client: client), .accessDenied)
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

    // MARK: - authorizeExisting()

    func testAuthorizeExistingPerformsInteractiveReadThenRechecksNonInteractively() {
        let client = FakeKeychainClient()
        // Interactive load() succeeds (would have shown UI on the real Keychain); the
        // non-interactive re-check afterward must independently reflect the current state.
        client.copyMatchingResult = (errSecSuccess, Data("key".utf8))
        XCTAssertEqual(KeychainStore.authorizeExisting(client: client), .available)
        XCTAssertGreaterThanOrEqual(client.copyMatchingQueries.count, 2, "one interactive load + one non-interactive re-check")
    }

    func testAuthorizeExistingReportsInteractionRequiredIfStillBlocked() {
        let client = FakeKeychainClient()
        client.copyMatchingResult = (errSecInteractionNotAllowed, nil)
        XCTAssertEqual(KeychainStore.authorizeExisting(client: client), .interactionRequired)
    }

    // MARK: - userMessage never exposes the secret

    func testUserMessagesAreSafeAndDistinct() {
        XCTAssertEqual(KeychainAvailability.missing.userMessage, "No API key stored.")
        XCTAssertTrue(KeychainAvailability.interactionRequired.userMessage.contains("authorization"))
        XCTAssertTrue(KeychainAvailability.accessDenied.userMessage.contains("denied"))
        XCTAssertTrue(KeychainAvailability.otherError(errSecParam).userMessage.contains("\(errSecParam)"))
    }
}
