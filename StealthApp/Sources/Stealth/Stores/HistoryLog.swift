import Foundation

/// One file per listening session (Start → Stop): `history/yyyyMMdd-HHmmss.jsonl`, one JSON event per line.
/// Events: session, line, zh, reply, reply_zh, skip, reply_failed, stop. Every event carries a local time `t`.
/// The file is created at the first event, so a Start with no speech leaves nothing behind.
@MainActor
final class HistoryLog {
    private let directory: URL
    private var file: URL?
    private var mode = ""

    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        return f
    }()

    init(directory: URL = AppFolder.root.appendingPathComponent("history")) {
        self.directory = directory
    }

    func beginSession(mode: String) {
        let name = DateFormatter()
        name.dateFormat = "yyyyMMdd-HHmmss"
        file = directory.appendingPathComponent("\(name.string(from: Date())).jsonl")
        self.mode = mode
    }

    func endSession() {
        if let file, FileManager.default.fileExists(atPath: file.path) { record(["type": "stop"]) }
        file = nil
    }

    /// No-op outside a session.
    func record(_ event: [String: Any]) {
        guard let file else { return }
        let fm = FileManager.default
        if !fm.fileExists(atPath: file.path) {
            try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
            append(["type": "session", "mode": mode], to: file)
        }
        append(event, to: file)
    }

    private func append(_ event: [String: Any], to url: URL) {
        var event = event
        event["t"] = Self.clock.string(from: Date())
        guard var data = try? JSONSerialization.data(withJSONObject: event, options: [.sortedKeys, .withoutEscapingSlashes])
        else { return }
        data.append(0x0A)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
