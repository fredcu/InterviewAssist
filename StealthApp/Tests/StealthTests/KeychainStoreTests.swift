import XCTest
import LocalAuthentication
import Security
@testable import Stealth

/// `mapAvailability`/`nonInteractiveAvailabilityQuery` are pure — no Keychain access — so these
/// tests never touch the real login Keychain and never handle a real API key.
final class KeychainStoreTests: XCTestCase {
    func testSuccessMapsToAvailable() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecSuccess), .available)
    }

    func testItemNotFoundMapsToMissing() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecItemNotFound), .missing)
    }

    func testInteractionNotAllowedMapsToInteractionRequired() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecInteractionNotAllowed), .interactionRequired)
    }

    func testAuthFailedMapsToInteractionRequired() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecAuthFailed), .interactionRequired)
    }

    func testOtherStatusMapsToOtherError() {
        XCTAssertEqual(KeychainStore.mapAvailability(errSecParam), .otherError(errSecParam))
    }

    func testNonInteractiveQueryRequestsNoInteraction() throws {
        let query = KeychainStore.nonInteractiveAvailabilityQuery()
        let context = try XCTUnwrap(query[kSecUseAuthenticationContext as String] as? LAContext)
        XCTAssertTrue(context.interactionNotAllowed, "the preflight query must never be able to trigger an authentication dialog")
    }

    func testNonInteractiveQueryTargetsTheAPIKeyItemOnlyAndNeverRequestsTheSecretData() {
        let query = KeychainStore.nonInteractiveAvailabilityQuery()
        XCTAssertEqual(query[kSecAttrService as String] as? String, Config.keychainService)
        XCTAssertEqual(query[kSecAttrAccount as String] as? String, Config.keychainAccount)
        XCTAssertEqual(query[kSecReturnData as String] as? Bool, false, "the preflight must never fetch the secret bytes, only whether they're readable")
    }
}
