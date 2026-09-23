import XCTest
@testable import Stealth

/// Real-process tests for `RealChildProcessLauncher` — proves the timeout/kill containment that
/// makes `KeychainStore.checkAvailability()` safe to call from the long-running GUI app even
/// though the underlying strict Keychain probe can hang indefinitely (Finding B). Uses `/bin/sleep`
/// and `/bin/echo` as disposable stand-ins; never touches the Keychain or the real app binary.
final class ChildProcessLauncherTests: XCTestCase {
    func testSuccessfulChildReturnsItsOutput() {
        let launcher = RealChildProcessLauncher()
        let result = launcher.run(executablePath: "/bin/echo", arguments: ["hello"], timeout: 2.0)
        XCTAssertEqual(result?.trimmingCharacters(in: .whitespacesAndNewlines), "hello")
    }

    func testTimeoutReturnsNilPromptly() {
        let launcher = RealChildProcessLauncher()
        let start = Date()
        let result = launcher.run(executablePath: "/bin/sleep", arguments: ["30"], timeout: 0.3)
        XCTAssertNil(result)
        XCTAssertLessThan(Date().timeIntervalSince(start), 2.0,
                           "must return promptly after killing the child, never wait out the child's own runtime")
    }

    /// The stress test Finding B explicitly requires: repeated timeouts must not leave blocked
    /// work behind — here, that means no lingering `sleep` child processes once each call returns.
    func testRepeatedTimeoutsLeaveNoLingeringChildProcesses() {
        let launcher = RealChildProcessLauncher()
        // A distinctive sleep duration (not used by any other test/process on a dev machine) so
        // the `pgrep` check below can't accidentally match an unrelated process.
        let distinctiveSeconds = "424242"
        for _ in 0..<5 {
            _ = launcher.run(executablePath: "/bin/sleep", arguments: [distinctiveSeconds], timeout: 0.2)
        }
        Thread.sleep(forTimeInterval: 0.5) // let the OS finish reaping.

        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/sh")
        ps.arguments = ["-c", "pgrep -f 'sleep \(distinctiveSeconds)' | wc -l | tr -d ' '"]
        let pipe = Pipe()
        ps.standardOutput = pipe
        try? ps.run()
        ps.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let remaining = Int(String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? -1
        XCTAssertEqual(remaining, 0, "repeated timeouts must not leave lingering child sleep processes")
    }

    func testMissingExecutableReturnsNilWithoutHanging() {
        let launcher = RealChildProcessLauncher()
        let result = launcher.run(executablePath: "/no/such/executable", arguments: [], timeout: 2.0)
        XCTAssertNil(result)
    }
}
