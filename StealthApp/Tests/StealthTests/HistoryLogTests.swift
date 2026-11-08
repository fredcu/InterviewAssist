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
        return try readEvents(from: try XCTUnwrap(files.first))
    }

    /// Reads one JSONL file directly (a directory may hold more than one session file).
    private func readEvents(from file: URL) throws -> [[String: Any]] {
        let text = try String(contentsOf: file, encoding: .utf8)
        return try text.split(separator: "\n").map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])
        }
    }

    private func sessionFiles(in dir: URL) throws -> [URL] {
        try FileManager.default
            .contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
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

    func testResultFromAnEndedSessionIsDroppedInsteadOfMisfiled() throws {
        let dir = tempDir()
        let log = HistoryLog(directory: dir)
        let paste = log.beginSession(mode: "Paste")
        XCTAssertTrue(log.hasSession)
        log.record(["type": "line", "id": "a", "text": "pasted"], session: paste)
        log.endSession()
        XCTAssertFalse(log.hasSession)

        let audio = log.beginSession(mode: "Standard")
        XCTAssertNotEqual(paste, audio, "every session gets its own token")
        // A paste translation that finishes after Start must not be written into the audio session.
        log.record(["type": "zh", "id": "a", "state": "final", "text": "迟到的翻译"], session: paste)
        log.record(["type": "line", "id": "b", "text": "spoken"], session: audio)
        log.endSession()

        let types = try sessionFiles(in: dir)
            .flatMap { try readEvents(from: $0) }
            .compactMap { $0["type"] as? String }
        XCTAssertEqual(types.filter { $0 == "zh" }.count, 0)
        XCTAssertEqual(types.filter { $0 == "line" }.count, 2)
    }

    func testSecondSessionInTheSameSecondGetsItsOwnFileAndHeader() throws {
        let dir = tempDir()
        let log = HistoryLog(directory: dir)
        log.beginSession(mode: "Paste")
        log.record(["type": "line", "text": "pasted"])
        log.endSession()
        log.beginSession(mode: "Standard")
        log.record(["type": "line", "text": "spoken"])
        log.endSession()

        let files = try sessionFiles(in: dir)
        XCTAssertEqual(files.count, 2, "a second session in the same second must not reuse the first file")
        let modes = try files.map { file -> String in
            let header = try XCTUnwrap(try readEvents(from: file).first)
            XCTAssertEqual(header["type"] as? String, "session")
            return try XCTUnwrap(header["mode"] as? String)
        }
        XCTAssertEqual(Set(modes), ["Paste", "Standard"], "each file must start with its own session header")
    }
}
