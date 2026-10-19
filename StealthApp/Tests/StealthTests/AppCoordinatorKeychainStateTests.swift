import XCTest
@testable import Stealth

/// Finding C: "not checked yet" must never be reported as "missing" — a fresh rebuild whose
/// strict probe hasn't resolved must not make the app steal focus into Settings or say "No API
/// key stored" when a valid key is actually there.
@MainActor
final class AppCoordinatorKeychainStateTests: XCTestCase {
    func testConstructionLeavesKeychainStateAsCheckingNotMissing() {
        let coordinator = AppCoordinator()

        XCTAssertEqual(coordinator.keychainAvailability, .checking,
                        "construction must never resolve the real Keychain state synchronously or default to .missing")
        XCTAssertFalse(coordinator.hasAPIKey, "hasAPIKey must be false while still checking, same as while genuinely missing")
        XCTAssertNotEqual(coordinator.keychainAvailability.userMessage, KeychainAvailability.missing.userMessage,
                           "the checking placeholder must not read as \"No API key stored\" to the user")
    }
}
