import XCTest
@testable import Stealth

@MainActor
final class HistoryLogTests: XCTestCase {
    private func tempDir() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("history-\(UUID().uuidString)")
    }

    private func events(in dir: URL) throws -> [[String: Any]] {
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 1)
        let text = try String(contentsOf: try XCTUnwrap(files.first), encoding: .utf8)
        return try text.split(separator: "\n").map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])
        }
    }

    func testSessionWritesHeaderThenEventsAsJSONLines() throws {
        let dir = tempDir()
        let log = HistoryLog(directory: dir)
        log.beginSession(mode: "Standard")
        log.record(["type": "line", "speaker": "Them", "text": "Which ERP systems have you used?"])
        log.record(["type": "zh", "state": "final", "text": "你用过哪些 ERP 系统?"])
        log.endSession()

        let all = try events(in: dir)
        XCTAssertEqual(all.map { $0["type"] as? String }, ["session", "line", "zh", "stop"])
        XCTAssertEqual(all[0]["mode"] as? String, "Standard")
        XCTAssertEqual(all[2]["text"] as? String, "你用过哪些 ERP 系统?")
        XCTAssertNotNil(all[1]["t"])
    }

    func testNothingIsWrittenOutsideASession() {
        let dir = tempDir()
        let log = HistoryLog(directory: dir)
        log.record(["type": "line", "text": "before start"])
        log.beginSession(mode: "Phone")
        log.endSession()
        log.record(["type": "line", "text": "after stop"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.path))
    }
}
