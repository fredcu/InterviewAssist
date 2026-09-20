import Foundation

/// State of the structured knowledge store in RAM.
public enum KnowledgeState: Equatable, Sendable {
    case ready(itemCount: Int)
    case failed(String)
}

/// In-memory index of knowledge items for sub-millisecond retrieval.
public struct KnowledgeIndex: Sendable {
    public let byID: [String: KnowledgeItem]
    public let topicToIDs: [String: Set<String>]
    public let categoryToIDs: [String: Set<String>]
    public let tokenToIDs: [String: Set<String>]

    public init(
        byID: [String: KnowledgeItem] = [:],
        topicToIDs: [String: Set<String>] = [:],
        categoryToIDs: [String: Set<String>] = [:],
        tokenToIDs: [String: Set<String>] = [:]
    ) {
        self.byID = byID
        self.topicToIDs = topicToIDs
        self.categoryToIDs = categoryToIDs
        self.tokenToIDs = tokenToIDs
    }
}

/// Loads and indexes structured knowledge once at application startup into RAM.
public final class KnowledgeStore: @unchecked Sendable {
    public static let currentSchemaVersion = 1

    public private(set) var state: KnowledgeState
    public private(set) var items: [KnowledgeItem]
    public private(set) var index: KnowledgeIndex

    public enum ReloadError: Error, LocalizedError {
        case invalid(String)

        public var errorDescription: String? {
            if case .invalid(let reason) = self { return reason }
            return nil
        }
    }

    public struct PreparedReload: Sendable {
        fileprivate let result: LoadedResult

        public var itemCount: Int {
            result.items.count
        }
    }

    fileprivate struct LoadedResult: Sendable {
        let items: [KnowledgeItem]
        let index: KnowledgeIndex
        let durationMs: Double
        let categoriesCount: Int
    }

    private struct ValidationFailure: Error {
        let reason: String
    }

    /// Local precedence: Application Support (user-generated) then bundle, then safe failure.
    public init(bundle: Bundle = .main, localKnowledgeURL: URL? = KnowledgeStore.defaultLocalKnowledgeURL()) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        loadWithLocalPrecedence(bundle: bundle, localKnowledgeURL: localKnowledgeURL)
    }

    public static func defaultLocalKnowledgeURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport.appendingPathComponent("InterviewAssist/Knowledge/knowledge.json")
    }

    public init(jsonData: Data) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        load(from: jsonData, source: "data")
    }

    public init(fileURL: URL) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        do {
            let data = try Data(contentsOf: fileURL)
            load(from: data, source: "file")
        } catch {
            let reason = "Cannot read knowledge file: \(error.localizedDescription)"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
        }
    }

    /// Tries local (Application Support) knowledge first, falling back to the bundle on
    /// missing/invalid local data. Never crashes — worst case is `.failed`.
    private func loadWithLocalPrecedence(bundle: Bundle, localKnowledgeURL: URL?) {
        if let localURL = localKnowledgeURL, FileManager.default.fileExists(atPath: localURL.path) {
            if let data = try? Data(contentsOf: localURL) {
                switch validate(data: data) {
                case .success(let result):
                    apply(result, source: "local")
                    return
                case .failure(let failure):
                    InterviewDiagnostics.logKnowledgeLocalInvalidFallback(reason: failure.reason)
                }
            } else {
                InterviewDiagnostics.logKnowledgeLocalInvalidFallback(reason: "Cannot read local knowledge.json")
            }
        }
        loadFromBundle(bundle: bundle)
    }

    private func loadFromBundle(bundle: Bundle) {
        // Look in top-level resource bundle or subdirectory "Knowledge"
        let url = bundle.url(forResource: "knowledge", withExtension: "json")
            ?? bundle.url(forResource: "knowledge", withExtension: "json", subdirectory: "Knowledge")

        guard let fileURL = url else {
            let reason = "knowledge.json not found in bundle"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            load(from: data, source: "bundle")
        } catch {
            let reason = "Failed to load knowledge.json: \(error.localizedDescription)"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
        }
    }

    private func load(from data: Data, source: String) {
        switch validate(data: data) {
        case .success(let result):
            apply(result, source: source)
        case .failure(let failure):
            self.state = .failed(failure.reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: failure.reason)
        }
    }

    /// Prevalidates and prepares indexes from a `KnowledgeDocument` without mutating live state.
    /// Throws `ReloadError.invalid` if validation fails.
    public func prepareReload(from document: KnowledgeDocument) throws -> PreparedReload {
        switch validate(document: document) {
        case .success(let result):
            return PreparedReload(result: result)
        case .failure(let failure):
            throw ReloadError.invalid(failure.reason)
        }
    }

    /// Nonthrowing application of an already validated and prepared reload.
    public func applyPreparedReload(_ prepared: PreparedReload, source: String = "generated") {
        apply(prepared.result, source: source)
    }

    /// Rebuilds and validates all indexes from a freshly generated `KnowledgeDocument`,
    /// then swaps in the new state only if validation succeeds — the currently active
    /// knowledge is never cleared on failure. Used after Knowledge Manager "Generate JSON".
    public func reload(from document: KnowledgeDocument) throws {
        let prepared = try prepareReload(from: document)
        applyPreparedReload(prepared, source: "generated")
    }

    private func validate(data: Data) -> Result<LoadedResult, ValidationFailure> {
        let decoder = JSONDecoder()
        let doc: KnowledgeDocument
        do {
            doc = try decoder.decode(KnowledgeDocument.self, from: data)
        } catch {
            return .failure(ValidationFailure(reason: "JSON decode error: \(error.localizedDescription)"))
        }
        return validate(document: doc)
    }

    private func validate(document doc: KnowledgeDocument) -> Result<LoadedResult, ValidationFailure> {
        let startTime = DispatchTime.now()

        guard doc.schemaVersion == Self.currentSchemaVersion else {
            return .failure(ValidationFailure(reason: "Unsupported schemaVersion \(doc.schemaVersion) (expected \(Self.currentSchemaVersion))"))
        }

        // Validate unique IDs
        var seenIDs = Set<String>()
        var byID = [String: KnowledgeItem]()
        var topicToIDs = [String: Set<String>]()
        var categoryToIDs = [String: Set<String>]()
        var tokenToIDs = [String: Set<String>]()

        for item in doc.items {
            if seenIDs.contains(item.id) {
                return .failure(ValidationFailure(reason: "Duplicate item ID: \(item.id)"))
            }
            seenIDs.insert(item.id)
            byID[item.id] = item

            // Category index
            let normCat = TextNormalizer.normalize(item.category)
            categoryToIDs[normCat, default: []].insert(item.id)

            // Topics index
            for topic in item.topics {
                let normTopic = TextNormalizer.normalize(topic)
                topicToIDs[normTopic, default: []].insert(item.id)
            }

            // Title and alias tokens
            var indexedText = item.title + " " + item.aliases.joined(separator: " ")
            for evidence in item.evidence {
                indexedText += " " + evidence
            }
            let tokens = Set(TextNormalizer.tokenize(indexedText))
            for token in tokens {
                tokenToIDs[token, default: []].insert(item.id)
            }
        }

        let endTime = DispatchTime.now()
        let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0
        let categoriesCount = Set(doc.items.map { $0.category }).count

        let index = KnowledgeIndex(
            byID: byID,
            topicToIDs: topicToIDs,
            categoryToIDs: categoryToIDs,
            tokenToIDs: tokenToIDs
        )
        return .success(LoadedResult(items: doc.items, index: index, durationMs: durationMs, categoriesCount: categoriesCount))
    }

    private func apply(_ result: LoadedResult, source: String) {
        self.items = result.items
        self.index = result.index
        self.state = .ready(itemCount: result.items.count)
        InterviewDiagnostics.logKnowledgeLoaded(
            source: source,
            itemCount: result.items.count,
            categoryCount: result.categoriesCount,
            durationMs: result.durationMs
        )
    }
}
