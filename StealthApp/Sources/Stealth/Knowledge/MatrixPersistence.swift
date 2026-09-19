import Foundation

/// Reads/writes the editable Matrix and generated runtime knowledge under
/// `~/Library/Application Support/InterviewAssist/Knowledge/`. Never touches the
/// signed app bundle. Injectable base directory for tests.
public final class MatrixPersistence {
    public enum PersistenceError: Error, LocalizedError {
        case bundledKnowledgeMissing

        public var errorDescription: String? {
            switch self {
            case .bundledKnowledgeMissing:
                return "Bundled knowledge.json not found."
            }
        }
    }

    private let baseDirectory: URL
    private let bundle: Bundle

    /// Test seam for `persistGeneration`'s two staged replacements. Defaults to
    /// `FileManager.replaceItemAt`; tests override it to inject a failure between the
    /// two replacements without needing real disk-permission tricks.
    var replaceItem: (_ originalItemURL: URL, _ newItemURL: URL) throws -> Void = { original, new in
        _ = try FileManager.default.replaceItemAt(original, withItemAt: new)
    }

    public var matrixURL: URL { baseDirectory.appendingPathComponent("matrix.json") }
    public var knowledgeURL: URL { baseDirectory.appendingPathComponent("knowledge.json") }

    public init(baseDirectory: URL? = nil, bundle: Bundle = .main) {
        self.bundle = bundle
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.baseDirectory = appSupport.appendingPathComponent("InterviewAssist/Knowledge", isDirectory: true)
        }
    }

    /// Loads the local `matrix.json` if present; otherwise bootstraps one from the
    /// bundled `knowledge.json`, persists it, and compiles + writes a matching local
    /// `knowledge.json` so the runtime store's local copy is available immediately.
    public func loadOrBootstrapMatrix() throws -> EditableMatrixDocument {
        try ensureDirectoryExists()

        if FileManager.default.fileExists(atPath: matrixURL.path) {
            let data = try Data(contentsOf: matrixURL)
            return try Self.decoder.decode(EditableMatrixDocument.self, from: data)
        }

        let bundledData = try loadBundledKnowledgeData()
        let bundledDocument = try Self.decoder.decode(KnowledgeDocument.self, from: bundledData)
        let matrix = EditableMatrixDocument.bootstrap(from: bundledDocument)

        try saveMatrix(matrix)
        let compiled = try MatrixCompiler().compile(matrix)
        try writeRuntimeKnowledge(compiled)

        // Re-read what was actually persisted (e.g. sub-millisecond Date precision is
        // lost on ISO8601 round-trip) so this return value matches a later reload exactly.
        return try Self.decoder.decode(EditableMatrixDocument.self, from: Data(contentsOf: matrixURL))
    }

    public func saveMatrix(_ matrix: EditableMatrixDocument) throws {
        try ensureDirectoryExists()
        let data = try Self.encoder.encode(matrix)
        try data.write(to: matrixURL, options: .atomic)
    }

    public func writeRuntimeKnowledge(_ document: KnowledgeDocument) throws {
        try ensureDirectoryExists()
        let data = try Self.encoder.encode(document)
        try data.write(to: knowledgeURL, options: .atomic)
    }

    /// Persists `matrix.json` and `knowledge.json` as one generation: both are encoded
    /// and validated up front, then staged and swapped in with `knowledge.json` first.
    /// If the second swap (matrix.json) fails, `knowledge.json` is rolled back to its
    /// previous contents so the two files never describe different generations — a
    /// reported success means both files on disk describe the same generation; a thrown
    /// error means both files are exactly as they were before the call.
    public func persistGeneration(matrix: EditableMatrixDocument, document: KnowledgeDocument) throws {
        try ensureDirectoryExists()

        let matrixData = try Self.encoder.encode(matrix)
        let knowledgeData = try Self.encoder.encode(document)
        // Round-trip-decode before touching disk: never let a half-broken payload
        // near the live files.
        _ = try Self.decoder.decode(KnowledgeDocument.self, from: knowledgeData)

        let previousKnowledgeData = try? Data(contentsOf: knowledgeURL)

        let matrixTmp = matrixURL.appendingPathExtension("tmp")
        let knowledgeTmp = knowledgeURL.appendingPathExtension("tmp")
        try matrixData.write(to: matrixTmp, options: .atomic)
        try knowledgeData.write(to: knowledgeTmp, options: .atomic)

        do {
            try replaceItem(knowledgeURL, knowledgeTmp)
        } catch {
            try? FileManager.default.removeItem(at: matrixTmp)
            try? FileManager.default.removeItem(at: knowledgeTmp)
            throw error
        }

        do {
            try replaceItem(matrixURL, matrixTmp)
        } catch {
            // knowledge.json already swapped in — restore it so the pair stays consistent
            // with the still-old matrix.json rather than leaking the new generation.
            if let previousKnowledgeData {
                try? previousKnowledgeData.write(to: knowledgeURL, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: knowledgeURL)
            }
            try? FileManager.default.removeItem(at: matrixTmp)
            throw error
        }
    }

    private func ensureDirectoryExists() throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    private func loadBundledKnowledgeData() throws -> Data {
        guard let url = bundle.url(forResource: "knowledge", withExtension: "json")
            ?? bundle.url(forResource: "knowledge", withExtension: "json", subdirectory: "Knowledge") else {
            throw PersistenceError.bundledKnowledgeMissing
        }
        return try Data(contentsOf: url)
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
