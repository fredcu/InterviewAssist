import Foundation

/// Result of loading a reference document from persistence.
public struct ReferenceLoadResult: Sendable, Equatable {
    public let document: ReferenceDocument
    public let warning: String?
    public let isWritable: Bool

    public init(document: ReferenceDocument, warning: String? = nil, isWritable: Bool = true) {
        self.document = document
        self.warning = warning
        self.isWritable = isWritable
    }
}

/// Seam for reading and writing reference documents.
public protocol ReferencePersisting: Sendable {
    func load() async -> ReferenceLoadResult
    func save(_ document: ReferenceDocument) async throws
}

/// Actor managing atomic JSON file persistence for references.
public actor ReferencePersistence: ReferencePersisting {
    public let fileURL: URL
    private static let maxReadSizeBytes: UInt64 = 32 * 1024 * 1024 // 32 MiB

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = appSupport
                .appendingPathComponent("InterviewAssist/Knowledge", isDirectory: true)
                .appendingPathComponent("references.json")
        }
    }

    public func load() async -> ReferenceLoadResult {
        let path = fileURL.path
        guard FileManager.default.fileExists(atPath: path) else {
            return ReferenceLoadResult(document: .empty, warning: nil, isWritable: true)
        }

        // Bounded read: check attributes before reading contents
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              let fileSize = attributes[.size] as? UInt64 else {
            return ReferenceLoadResult(
                document: .empty,
                warning: "References file attributes could not be read. Subsystem is read-only.",
                isWritable: false
            )
        }

        if fileSize > Self.maxReadSizeBytes {
            return ReferenceLoadResult(
                document: .empty,
                warning: "References file size (\(fileSize) bytes) exceeds 32 MiB limit. Subsystem is read-only.",
                isWritable: false
            )
        }

        guard let data = try? Data(contentsOf: fileURL) else {
            return ReferenceLoadResult(
                document: .empty,
                warning: "References file could not be read from disk. Subsystem is read-only.",
                isWritable: false
            )
        }

        let document: ReferenceDocument
        do {
            document = try Self.decoder.decode(ReferenceDocument.self, from: data)
        } catch {
            return ReferenceLoadResult(
                document: .empty,
                warning: "References file is malformed (\(error.localizedDescription)). Original file preserved. Subsystem is read-only.",
                isWritable: false
            )
        }

        do {
            try ReferenceValidator.validateDocument(document)
        } catch {
            return ReferenceLoadResult(
                document: .empty,
                warning: "References file failed validation (\(error.localizedDescription)). Original file preserved. Subsystem is read-only.",
                isWritable: false
            )
        }

        return ReferenceLoadResult(document: document, warning: nil, isWritable: true)
    }

    public func save(_ document: ReferenceDocument) async throws {
        // Validate candidate document before touching disk
        try ReferenceValidator.validateDocument(document)

        let data = try Self.encoder.encode(document)
        guard data.count <= Int(Self.maxReadSizeBytes) else {
            throw ReferenceValidationError.documentPayloadTooLarge(bytes: data.count, limit: Int(Self.maxReadSizeBytes))
        }

        let parentDir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        // Atomic write: writes to a temporary file then replaces destination
        try data.write(to: fileURL, options: .atomic)
    }
}

/// In-memory implementation of ReferencePersisting for testing and simulation.
public actor InMemoryReferencePersistence: ReferencePersisting {
    public var document: ReferenceDocument
    public var warning: String?
    public var isWritable: Bool
    public var saveError: (any Error)?
    public private(set) var saveCallCount: Int = 0

    public init(
        document: ReferenceDocument = .empty,
        warning: String? = nil,
        isWritable: Bool = true,
        saveError: (any Error)? = nil
    ) {
        self.document = document
        self.warning = warning
        self.isWritable = isWritable
        self.saveError = saveError
    }

    public func load() async -> ReferenceLoadResult {
        ReferenceLoadResult(document: document, warning: warning, isWritable: isWritable)
    }

    public func save(_ document: ReferenceDocument) async throws {
        saveCallCount += 1
        if let saveError {
            throw saveError
        }
        try ReferenceValidator.validateDocument(document)
        self.document = document
    }
}
