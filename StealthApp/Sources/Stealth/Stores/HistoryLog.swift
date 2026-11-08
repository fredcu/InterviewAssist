import Foundation

/// One file per session: `history/yyyyMMdd-HHmmss.jsonl`, one JSON event per line. A session is a
/// Start → Stop listening run (`Standard` / `Phone`), or a `Paste` run for pasted text submitted
/// while nothing is listening.
/// Events: session, line, zh, reply, reply_zh, skip, reply_failed, stop. Every event carries a local time `t`.
/// The file is created at the first event, so a Start with no speech leaves nothing behind.
@MainActor
final class HistoryLog {
    private let directory: URL
    private var file: URL?
    private var mode = ""

    /// Identifies the open session, and only ever increments. Asynchronous work (a translation or a
    /// reply) captures it so its result can be filed under the session that produced it — or dropped
    /// once that session has ended — instead of landing in a session started later.
    private(set) var session = 0

    /// True while a session is open, whatever started it. The file itself only appears at the first
    /// event, so an opened session with nothing to record leaves nothing behind.
    var hasSession: Bool { file != nil }

    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        return f
    }()

    init(directory: URL = AppFolder.root.appendingPathComponent("history")) {
        self.directory = directory
    }

    /// Opens a new session and returns its token, for `record(_:session:)` from asynchronous work.
    @discardableResult
    func beginSession(mode: String) -> Int {
        let name = DateFormatter()
        name.dateFormat = "yyyyMMdd-HHmmss"
        let stem = name.string(from: Date())
        var url = directory.appendingPathComponent("\(stem).jsonl")
        // Two sessions inside one second (Stop then Start, or Paste then Start) must not append the
        // second session into the first session's file, which would leave it without its own header.
        var duplicate = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = directory.appendingPathComponent("\(stem)-\(duplicate).jsonl")
            duplicate += 1
        }
        file = url
        self.mode = mode
        session += 1
        return session
    }

    func endSession() {
        if let file, FileManager.default.fileExists(atPath: file.path) { record(["type": "stop"]) }
        file = nil
    }

    /// Records into the currently open session. No-op outside a session.
    func record(_ event: [String: Any]) {
        record(event, session: session)
    }

    /// Records an asynchronous result (`zh`, `reply`, `reply_zh`, …) only while the session that
    /// asked for it is still the open one. A result that arrives after its session ended is dropped
    /// rather than misfiled into the next session's file, so every event's `id` still resolves
    /// inside the file that holds its `line`.
    func record(_ event: [String: Any], session: Int) {
        guard file != nil, session == self.session else { return }
        write(event)
    }

    private func write(_ event: [String: Any]) {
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
