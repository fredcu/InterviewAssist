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
