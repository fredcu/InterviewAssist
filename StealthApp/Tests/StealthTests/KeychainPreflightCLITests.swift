import XCTest
import Security
@testable import Stealth

/// `outputLine(for:)`/`exitCode(for:)` are pure — no process exit, no Keychain access.
final class KeychainPreflightCLITests: XCTestCase {
    func testOutputLines() {
        XCTAssertEqual(KeychainPreflightCLI.outputLine(for: .available), "KEYCHAIN_READY")
        XCTAssertEqual(KeychainPreflightCLI.outputLine(for: .missing), "KEYCHAIN_MISSING")
        XCTAssertEqual(KeychainPreflightCLI.outputLine(for: .interactionRequired), "KEYCHAIN_INTERACTION_REQUIRED")
        XCTAssertEqual(KeychainPreflightCLI.outputLine(for: .accessDenied), "KEYCHAIN_ACCESS_DENIED")
        XCTAssertEqual(KeychainPreflightCLI.outputLine(for: .otherError(errSecParam)), "KEYCHAIN_ERROR:\(errSecParam)")
    }

    func testExitCodes() {
        XCTAssertEqual(KeychainPreflightCLI.exitCode(for: .available), 0)
        XCTAssertEqual(KeychainPreflightCLI.exitCode(for: .missing), 1)
        XCTAssertEqual(KeychainPreflightCLI.exitCode(for: .interactionRequired), 2)
        XCTAssertEqual(KeychainPreflightCLI.exitCode(for: .accessDenied), 3)
        XCTAssertEqual(KeychainPreflightCLI.exitCode(for: .otherError(errSecParam)), 4)
    }

    func testFlagLiteral() {
        XCTAssertEqual(KeychainPreflightCLI.flag, "--keychain-preflight")
    }
}
