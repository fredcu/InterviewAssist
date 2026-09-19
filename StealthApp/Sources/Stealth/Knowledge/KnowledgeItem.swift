import Foundation

/// Logical category of interview questions for routing and retrieval.
public enum QuestionType: String, Codable, CaseIterable, Hashable, Sendable {
    case personalExperience
    case behavioural
    case gapBridge
    case hypothetical
    case scenario
    case openEnded
    case factualBackground
}

/// A structured personal evidence record derived from the Matrix.
public struct KnowledgeItem: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let questionTypes: [QuestionType]
    public let topics: [String]
    public let aliases: [String]
    public let evidence: [String]
    public let outcomes: [String]
    public let boundaries: [String]
    public let bridges: [String]
    public let priority: Int

    public init(
        id: String,
        title: String,
        category: String,
        questionTypes: [QuestionType],
        topics: [String],
        aliases: [String],
        evidence: [String],
        outcomes: [String],
        boundaries: [String],
        bridges: [String],
        priority: Int
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.questionTypes = questionTypes
        self.topics = topics
        self.aliases = aliases
        self.evidence = evidence
        self.outcomes = outcomes
        self.boundaries = boundaries
        self.bridges = bridges
        self.priority = priority
    }

    /// True for hard-boundary items, which must never be selectable as Interview Profile
    /// Focus/Support emphasis and must never be scored as a JD role requirement.
    public var isBoundary: Bool {
        category == "boundaries" || id.hasPrefix("boundaries.")
    }
}

/// Root container for bundled knowledge.json.
public struct KnowledgeDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedFrom: String
    public let items: [KnowledgeItem]

    public init(schemaVersion: Int, generatedFrom: String, items: [KnowledgeItem]) {
        self.schemaVersion = schemaVersion
        self.generatedFrom = generatedFrom
        self.items = items
    }
}

/// Compact evidence package returned by local retrieval.
public struct RetrievedKnowledge: Equatable, Sendable {
    public let itemIDs: [String]
    public let evidence: [String]
    public let outcomes: [String]
    public let boundaries: [String]
    public let bridges: [String]

    public init(
        itemIDs: [String],
        evidence: [String],
        outcomes: [String],
        boundaries: [String],
        bridges: [String]
    ) {
        self.itemIDs = itemIDs
        self.evidence = evidence
        self.outcomes = outcomes
        self.boundaries = boundaries
        self.bridges = bridges
    }

    public static let empty = RetrievedKnowledge(
        itemIDs: [],
        evidence: [],
        outcomes: [],
        boundaries: [],
        bridges: []
    )
}
