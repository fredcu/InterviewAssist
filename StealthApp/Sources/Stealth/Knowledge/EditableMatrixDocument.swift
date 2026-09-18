import Foundation

/// Which payload array a `MatrixFact` compiles into on a `KnowledgeItem`.
public enum KnowledgePayloadKind: String, Codable, CaseIterable, Sendable {
    case evidence
    case boundary
    case outcome
    case bridge
}

/// One runtime knowledge item's metadata, maintained by the Knowledge Manager.
/// Payload arrays (evidence/outcomes/boundaries/bridges) are not stored here —
/// they are derived from `MatrixFact.itemIDs` by `MatrixCompiler`.
public struct MatrixRuntimeItem: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var category: String
    public var questionTypes: [QuestionType]
    public var topics: [String]
    public var aliases: [String]
    public var priority: Int

    public init(
        id: String,
        title: String,
        category: String,
        questionTypes: [QuestionType],
        topics: [String],
        aliases: [String],
        priority: Int
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.questionTypes = questionTypes
        self.topics = topics
        self.aliases = aliases
        self.priority = priority
    }
}

/// One user-entered, verified fact targeting one or more runtime items.
public struct MatrixFact: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public var kind: KnowledgePayloadKind
    public var itemIDs: [String]
    public var isEnabled: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        text: String,
        kind: KnowledgePayloadKind,
        itemIDs: [String],
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.kind = kind
        self.itemIDs = itemIDs
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// The editable Matrix source of truth (`matrix.json`). Separate from
/// `KnowledgeDocument`, which is the compiled runtime retrieval structure.
public struct EditableMatrixDocument: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var runtimeItems: [MatrixRuntimeItem]
    public var facts: [MatrixFact]

    public init(
        schemaVersion: Int = EditableMatrixDocument.currentSchemaVersion,
        runtimeItems: [MatrixRuntimeItem] = [],
        facts: [MatrixFact] = []
    ) {
        self.schemaVersion = schemaVersion
        self.runtimeItems = runtimeItems
        self.facts = facts
    }
}

public extension EditableMatrixDocument {
    /// Converts a bundled/runtime `KnowledgeDocument` into an editable Matrix.
    ///
    /// Merge rule: when the exact same normalized text and payload kind occur under more
    /// than one runtime item, they collapse into a single `MatrixFact` with multiple
    /// `itemIDs` (in stable runtime-item order — the order items are visited below).
    /// No semantic similarity, embeddings, or LLM involvement — exact-text merge only.
    static func bootstrap(from document: KnowledgeDocument) -> EditableMatrixDocument {
        let runtimeItems = document.items.map { item in
            MatrixRuntimeItem(
                id: item.id,
                title: item.title,
                category: item.category,
                questionTypes: item.questionTypes,
                topics: item.topics,
                aliases: item.aliases,
                priority: item.priority
            )
        }

        var facts: [MatrixFact] = []
        var factIndexByKey: [String: Int] = [:]
        let now = Date()

        func merge(texts: [String], kind: KnowledgePayloadKind, itemID: String) {
            for text in texts {
                let key = "\(kind.rawValue)|\(MatrixCompiler.normalizeFactText(text))"
                if let idx = factIndexByKey[key] {
                    if !facts[idx].itemIDs.contains(itemID) {
                        facts[idx].itemIDs.append(itemID)
                    }
                } else {
                    factIndexByKey[key] = facts.count
                    facts.append(MatrixFact(text: text, kind: kind, itemIDs: [itemID], createdAt: now, updatedAt: now))
                }
            }
        }

        for item in document.items {
            merge(texts: item.evidence, kind: .evidence, itemID: item.id)
            merge(texts: item.outcomes, kind: .outcome, itemID: item.id)
            merge(texts: item.boundaries, kind: .boundary, itemID: item.id)
            merge(texts: item.bridges, kind: .bridge, itemID: item.id)
        }

        return EditableMatrixDocument(
            schemaVersion: EditableMatrixDocument.currentSchemaVersion,
            runtimeItems: runtimeItems,
            facts: facts
        )
    }
}
