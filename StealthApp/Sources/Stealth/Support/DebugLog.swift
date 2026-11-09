import Foundation

/// Dead-simple file logger so we can diagnose the running app from the terminal.
/// Writes to ~/Library/Logs/Stealth/stealth.log. Cheap, append-only, thread-safe enough.
///
/// A log left behind by earlier runs grows without bound, so it is rotated once per run: if
/// `stealth.log` is larger than `maxBytes` when the first line is written, it is moved to
/// `stealth.log.1` (replacing the previous backup) and a fresh `stealth.log` starts.
enum DebugLog {
    private static let url: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Stealth", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("stealth.log")
    }()

    /// Rotate past this size. One backup only — no dated files, no growth per run.
    static let maxBytes = 5 * 1_024 * 1_024

    private static let queue = DispatchQueue(label: "com.stealth.debuglog")
    /// Rotation is a start-of-run concern; the check runs once, before the first write.
    /// Only touched on `queue`.
    private static var checkedRotation = false

    /// Moves `url` to `<name>.1` (replacing an older backup) when it is larger than `limit`.
    /// Returns whether it rotated. Free of app state and takes an explicit URL, so a test can drive
    /// it against a temp file instead of the real log.
    @discardableResult
    static func rotateIfNeeded(at url: URL, limit: Int = maxBytes) -> Bool {
        let fm = FileManager.default
        guard let attributes = try? fm.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? Int,
              size > limit
        else { return false }
        let backup = url.appendingPathExtension("1")
        do {
            try? fm.removeItem(at: backup)
            try fm.moveItem(at: url, to: backup)
            return true
        } catch {
            return false
        }
    }

    static func log(_ message: String) {
        queue.async {
            if !checkedRotation {
                checkedRotation = true
                rotateIfNeeded(at: url)
            }
            let line = "[\(timestamp())] \(message)\n"
            guard let data = line.data(using: .utf8) else { return }
            if let handle = try? FileHandle(forWritingTo: url) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: Date())
    }
}
