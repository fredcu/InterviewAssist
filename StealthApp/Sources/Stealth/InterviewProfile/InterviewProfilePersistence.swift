import Foundation

/// Reads/writes `interview-profiles.json` under
/// `~/Library/Application Support/InterviewAssist/Profiles/`. Independent of
/// `MatrixPersistence` — saving/activating a profile never touches matrix.json/knowledge.json.
/// Never throws on load: a missing or malformed file safely becomes an empty document so a
/// corrupt profile file can never stop InterviewAssist from launching.
public final class InterviewProfilePersistence {
    private let fileURL: URL

    public init(baseDirectory: URL? = nil) {
        if let baseDirectory {
            self.fileURL = baseDirectory.appendingPathComponent("interview-profiles.json")
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = appSupport.appendingPathComponent("InterviewAssist/Profiles/interview-profiles.json")
        }
    }

    public func load() -> InterviewProfileDocument {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return InterviewProfileDocument()
        }
        guard let data = try? Data(contentsOf: fileURL) else {
            InterviewDiagnostics.logProfileLoadFailed(reason: "Cannot read interview-profiles.json")
            return InterviewProfileDocument()
        }
        guard let doc = try? Self.decoder.decode(InterviewProfileDocument.self, from: data) else {
            InterviewDiagnostics.logProfileLoadFailed(reason: "JSON decode error")
            return InterviewProfileDocument()
        }
        guard doc.schemaVersion == InterviewProfileDocument.currentSchemaVersion else {
            InterviewDiagnostics.logProfileLoadFailed(reason: "Unsupported schemaVersion \(doc.schemaVersion)")
            return InterviewProfileDocument()
        }

        var seenIDs = Set<UUID>()
        for profile in doc.profiles {
            if seenIDs.contains(profile.id) {
                InterviewDiagnostics.logProfileLoadFailed(reason: "Duplicate profile ID")
                return InterviewProfileDocument()
            }
            seenIDs.insert(profile.id)
        }

        var normalizedDoc = doc
        if let activeID = doc.activeProfileID, !seenIDs.contains(activeID) {
            InterviewDiagnostics.logProfileLoadFailed(reason: "activeProfileID does not resolve to a stored profile; clearing")
            normalizedDoc.activeProfileID = nil
        }
        return normalizedDoc
    }

    public func save(_ document: InterviewProfileDocument) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try Self.encoder.encode(document)
        try data.write(to: fileURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
