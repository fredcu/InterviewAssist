import Foundation

/// A load outcome plus an optional nonfatal warning describing why the document came back
/// empty or normalized, so a caller (the store, then the UI) can surface it instead of it
/// living only in DebugLog.
public struct InterviewProfileLoadResult: Sendable {
    public let document: InterviewProfileDocument
    public let warning: String?

    public init(document: InterviewProfileDocument, warning: String? = nil) {
        self.document = document
        self.warning = warning
    }
}

/// Seam allowing `InterviewProfileStore` to be tested against a persistence layer that
/// fails on demand, so save/activate/delete rollback behavior can be verified without
/// touching disk failure modes directly.
public protocol InterviewProfilePersisting {
    func loadWithWarning() -> InterviewProfileLoadResult
    func save(_ document: InterviewProfileDocument) throws
}

/// Reads/writes `interview-profiles.json` under
/// `~/Library/Application Support/InterviewAssist/Profiles/`. Independent of
/// `MatrixPersistence` — saving/activating a profile never touches matrix.json/knowledge.json.
/// Never throws on load: a missing or malformed file safely becomes an empty document so a
/// corrupt profile file can never stop InterviewAssist from launching.
public final class InterviewProfilePersistence: InterviewProfilePersisting {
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
        loadWithWarning().document
    }

    public func loadWithWarning() -> InterviewProfileLoadResult {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return InterviewProfileLoadResult(document: InterviewProfileDocument())
        }
        guard let data = try? Data(contentsOf: fileURL) else {
            let reason = "Cannot read interview-profiles.json"
            InterviewDiagnostics.logProfileLoadFailed(reason: reason)
            return InterviewProfileLoadResult(document: InterviewProfileDocument(), warning: "Interview profiles could not be loaded: \(reason)")
        }
        guard let doc = try? Self.decoder.decode(InterviewProfileDocument.self, from: data) else {
            let reason = "JSON decode error"
            InterviewDiagnostics.logProfileLoadFailed(reason: reason)
            return InterviewProfileLoadResult(document: InterviewProfileDocument(), warning: "Interview profiles could not be loaded: \(reason)")
        }
        guard doc.schemaVersion == InterviewProfileDocument.currentSchemaVersion else {
            let reason = "Unsupported schemaVersion \(doc.schemaVersion)"
            InterviewDiagnostics.logProfileLoadFailed(reason: reason)
            return InterviewProfileLoadResult(document: InterviewProfileDocument(), warning: "Interview profiles could not be loaded: \(reason)")
        }

        // A hand-edited or older file can be structurally valid JSON yet still carry
        // over-limit fields (e.g. a JD past maxJobDescriptionLength) — enforce the same
        // limits here that InterviewProfileStore.save() enforces on the write path, so a
        // corrupt-by-content file can never smuggle an oversized prompt-time payload in.
        var seenIDs = Set<UUID>()
        var normalizedProfiles = [InterviewProfile]()
        for profile in doc.profiles {
            if seenIDs.contains(profile.id) {
                let reason = "Duplicate profile ID"
                InterviewDiagnostics.logProfileLoadFailed(reason: reason)
                return InterviewProfileLoadResult(document: InterviewProfileDocument(), warning: "Interview profiles could not be loaded: \(reason)")
            }
            seenIDs.insert(profile.id)

            guard let validated = try? profile.validated() else {
                let reason = "Persisted profile exceeds a declared storage limit"
                InterviewDiagnostics.logProfileLoadFailed(reason: reason)
                return InterviewProfileLoadResult(document: InterviewProfileDocument(), warning: "Interview profiles could not be loaded: a saved profile has invalid data.")
            }
            // No live KnowledgeItem/boundary metadata is available here, so this only
            // resolves the Focus-wins-over-Support conflict — boundary-ID filtering and
            // stale-item detection stay with the store/UI, which have that metadata.
            normalizedProfiles.append(validated.normalized(boundaryItemIDs: []))
        }

        var activeProfileID = doc.activeProfileID
        var warning: String?
        if let activeID = activeProfileID, !seenIDs.contains(activeID) {
            let reason = "activeProfileID does not resolve to a stored profile; clearing"
            InterviewDiagnostics.logProfileLoadFailed(reason: reason)
            activeProfileID = nil
            warning = "Active interview profile could not be found and was cleared."
        }
        let normalizedDoc = InterviewProfileDocument(activeProfileID: activeProfileID, profiles: normalizedProfiles)
        return InterviewProfileLoadResult(document: normalizedDoc, warning: warning)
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
