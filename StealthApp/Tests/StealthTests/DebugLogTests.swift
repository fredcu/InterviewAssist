import XCTest
@testable import Stealth

/// The debug log must not grow without bound: a log left behind by earlier runs is moved to
/// `stealth.log.1` (one backup, no date folders) when it is over the limit. Everything here uses a
/// temp URL — the real `~/Library/Logs/Stealth` is never touched.
final class DebugLogTests: XCTestCase {
    private func tempLog() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("debuglog-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("stealth.log")
    }

    private func size(of url: URL) throws -> Int {
        try XCTUnwrap(FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
    }

    func testOverTheLimitIsMovedAsideAndTheLogStartsSmallAgain() throws {
        let url = tempLog()
        let old = String(repeating: "x", count: 4_096)
        try old.write(to: url, atomically: true, encoding: .utf8)

        XCTAssertTrue(DebugLog.rotateIfNeeded(at: url, limit: 1_024))

        let backup = url.appendingPathExtension("1")
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), old, "the old log is kept, whole")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path),
                       "the rotated file is gone, so the next write starts a new log")

        // The next write recreates the log at nothing like the rotated size.
        let fresh = "[00:00:00.000] AUDIO pcm buffer #1 — 960 bytes @ 24000.0Hz\n"
        try fresh.write(to: url, atomically: true, encoding: .utf8)
        XCTAssertLessThan(try size(of: url), 1_024)
        XCTAssertGreaterThan(try size(of: backup), try size(of: url))
    }

    func testOnlyOneBackupIsKept() throws {
        let url = tempLog()
        try String(repeating: "a", count: 2_048).write(to: url, atomically: true, encoding: .utf8)
        XCTAssertTrue(DebugLog.rotateIfNeeded(at: url, limit: 1_024))

        let backup = url.appendingPathExtension("1")
        try String(repeating: "b", count: 2_048).write(to: url, atomically: true, encoding: .utf8)
        XCTAssertTrue(DebugLog.rotateIfNeeded(at: url, limit: 1_024))

        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8),
                       String(repeating: "b", count: 2_048), "the new backup replaces the previous one")
        let siblings = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        XCTAssertEqual(siblings.sorted(), ["stealth.log.1"], "no second backup and no dated files")
    }

    func testUnderTheLimitIsLeftAlone() throws {
        let url = tempLog()
        let small = "[00:00:00.000] APP started\n"
        try small.write(to: url, atomically: true, encoding: .utf8)

        XCTAssertFalse(DebugLog.rotateIfNeeded(at: url, limit: 1_024))

        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), small)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.appendingPathExtension("1").path))
    }

    func testExactlyTheLimitIsLeftAlone() throws {
        let url = tempLog()
        try String(repeating: "x", count: 1_024).write(to: url, atomically: true, encoding: .utf8)

        XCTAssertFalse(DebugLog.rotateIfNeeded(at: url, limit: 1_024), "only larger than the limit rotates")
        XCTAssertEqual(try size(of: url), 1_024)
    }

    func testMissingFileRotatesNothing() {
        let url = tempLog()
        XCTAssertFalse(DebugLog.rotateIfNeeded(at: url, limit: 0))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.appendingPathExtension("1").path))
    }

    func testProductionLimitIsFiveMegabytes() {
        XCTAssertEqual(DebugLog.maxBytes, 5 * 1_024 * 1_024)
    }
}
