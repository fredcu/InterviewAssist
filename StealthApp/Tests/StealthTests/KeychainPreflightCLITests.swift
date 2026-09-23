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

    func testChildFlagLiteralIsDistinctFromPublicFlag() {
        XCTAssertEqual(KeychainPreflightCLI.childFlag, "--keychain-probe-child")
        XCTAssertNotEqual(KeychainPreflightCLI.childFlag, KeychainPreflightCLI.flag)
    }

    // MARK: - availability(forOutputLine:) — how the parent decodes its child's stdout

    func testAvailabilityForOutputLineRoundTripsEveryKnownLine() {
        let cases: [KeychainAvailability] = [.available, .missing, .interactionRequired, .accessDenied, .otherError(errSecParam)]
        for availability in cases {
            let line = KeychainPreflightCLI.outputLine(for: availability)
            XCTAssertEqual(KeychainPreflightCLI.availability(forOutputLine: line), availability)
        }
    }

    func testAvailabilityForGarbledOutputLineIsConservativeOtherError() {
        XCTAssertEqual(KeychainPreflightCLI.availability(forOutputLine: "garbage"), .otherError(-1))
        XCTAssertEqual(KeychainPreflightCLI.availability(forOutputLine: ""), .otherError(-1))
        XCTAssertEqual(KeychainPreflightCLI.availability(forOutputLine: "KEYCHAIN_ERROR:not-a-number"), .otherError(-1))
    }
}
