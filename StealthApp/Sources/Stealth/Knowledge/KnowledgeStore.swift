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

    public init(bundle: Bundle = .main) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        loadFromBundle(bundle: bundle)
    }

    public init(jsonData: Data) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        load(from: jsonData)
    }

    public init(fileURL: URL) {
        self.items = []
        self.index = KnowledgeIndex()
        self.state = .failed("Uninitialized")
        do {
            let data = try Data(contentsOf: fileURL)
            load(from: data)
        } catch {
            let reason = "Cannot read knowledge file: \(error.localizedDescription)"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
        }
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
            load(from: data)
        } catch {
            let reason = "Failed to load knowledge.json: \(error.localizedDescription)"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
        }
    }

    private func load(from data: Data) {
        let startTime = DispatchTime.now()

        let decoder = JSONDecoder()
        let doc: KnowledgeDocument
        do {
            doc = try decoder.decode(KnowledgeDocument.self, from: data)
        } catch {
            let reason = "JSON decode error: \(error.localizedDescription)"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
            return
        }

        guard doc.schemaVersion == Self.currentSchemaVersion else {
            let reason = "Unsupported schemaVersion \(doc.schemaVersion) (expected \(Self.currentSchemaVersion))"
            self.state = .failed(reason)
            InterviewDiagnostics.logKnowledgeFailed(reason: reason)
            return
        }

        // Validate unique IDs
        var seenIDs = Set<String>()
        var byID = [String: KnowledgeItem]()
        var topicToIDs = [String: Set<String>]()
        var categoryToIDs = [String: Set<String>]()
        var tokenToIDs = [String: Set<String>]()

        for item in doc.items {
            if seenIDs.contains(item.id) {
                let reason = "Duplicate item ID: \(item.id)"
                self.state = .failed(reason)
                InterviewDiagnostics.logKnowledgeFailed(reason: reason)
                return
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

        self.items = doc.items
        self.index = KnowledgeIndex(
            byID: byID,
            topicToIDs: topicToIDs,
            categoryToIDs: categoryToIDs,
            tokenToIDs: tokenToIDs
        )
        self.state = .ready(itemCount: doc.items.count)

        let endTime = DispatchTime.now()
        let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

        let categoriesCount = Set(doc.items.map { $0.category }).count
        InterviewDiagnostics.logKnowledgeLoaded(itemCount: doc.items.count, categoryCount: categoriesCount, durationMs: durationMs)
    }
}
