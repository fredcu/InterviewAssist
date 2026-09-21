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

/// A structured candidate item preserving incident/story boundaries for semantic selection.
public struct RetrievedExampleCandidate: Equatable, Sendable {
    public let itemID: String
    public let title: String
    public let category: String
    public let evidence: [String]
    public let outcomes: [String]
    public let boundaries: [String]
    public let bridges: [String]

    public init(
        itemID: String,
        title: String,
        category: String,
        evidence: [String],
        outcomes: [String],
        boundaries: [String],
        bridges: [String]
    ) {
        self.itemID = itemID
        self.title = title
        self.category = category
        self.evidence = evidence
        self.outcomes = outcomes
        self.boundaries = boundaries
        self.bridges = bridges
    }

    public init(item: KnowledgeItem) {
        self.itemID = item.id
        self.title = item.title
        self.category = item.category
        self.evidence = item.evidence
        self.outcomes = item.outcomes
        self.boundaries = item.boundaries
        self.bridges = item.bridges
    }
}

/// Identifies the internal decision path that produced a retrieval result.
public enum RetrievalOrigin: Equatable, Sendable {
    case unknown
    case selected
    case groupedBehaviouralFallback
    case groupedPersonalFallback
    case profileFallback
    case reusedPrevious
}

/// Representation-only provenance metadata for retrieved knowledge.
public struct RetrievalProvenance: Equatable, Sendable {
    public let origin: RetrievalOrigin
    public let hasPreciseVerifiedMatch: Bool
    public let hasExplicitBoundaryTrigger: Bool

    public init(
        origin: RetrievalOrigin = .unknown,
        hasPreciseVerifiedMatch: Bool = false,
        hasExplicitBoundaryTrigger: Bool = false
    ) {
        self.origin = origin
        self.hasPreciseVerifiedMatch = hasPreciseVerifiedMatch
        self.hasExplicitBoundaryTrigger = hasExplicitBoundaryTrigger
    }
}

/// Compact evidence package returned by local retrieval.
public struct RetrievedKnowledge: Equatable, Sendable {
    public let itemIDs: [String]
    public let evidence: [String]
    public let outcomes: [String]
    public let boundaries: [String]
    public let bridges: [String]
    /// Ordered non-boundary items selected by normal retrieval. Representation only;
    /// unlike `exampleCandidates`, this does not mean grouped fallback.
    public let selectedItems: [RetrievedExampleCandidate]
    /// Boundaries contributed by dedicated hard-boundary items only.
    public let hardBoundaries: [String]
    /// The single primary event for a precise behavioural answer/follow-up.
    public let primaryBehaviouralItemID: String?
    public let exampleCandidates: [RetrievedExampleCandidate]
    public let previousSpokenAnswer: String?
    public let provenance: RetrievalProvenance

    public init(
        itemIDs: [String],
        evidence: [String],
        outcomes: [String],
        boundaries: [String],
        bridges: [String],
        selectedItems: [RetrievedExampleCandidate] = [],
        hardBoundaries: [String] = [],
        primaryBehaviouralItemID: String? = nil,
        exampleCandidates: [RetrievedExampleCandidate] = [],
        previousSpokenAnswer: String? = nil,
        provenance: RetrievalProvenance = RetrievalProvenance(origin: .unknown, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false)
    ) {
        self.itemIDs = itemIDs
        self.evidence = evidence
        self.outcomes = outcomes
        self.boundaries = boundaries
        self.bridges = bridges
        self.selectedItems = selectedItems
        self.hardBoundaries = hardBoundaries
        self.primaryBehaviouralItemID = primaryBehaviouralItemID
        self.exampleCandidates = exampleCandidates
        self.previousSpokenAnswer = previousSpokenAnswer
        self.provenance = provenance
    }

    public static let empty = RetrievedKnowledge(
        itemIDs: [],
        evidence: [],
        outcomes: [],
        boundaries: [],
        bridges: [],
        selectedItems: [],
        hardBoundaries: [],
        primaryBehaviouralItemID: nil,
        exampleCandidates: [],
        previousSpokenAnswer: nil,
        provenance: RetrievalProvenance(origin: .unknown, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false)
    )
}

/// In-memory state retained from the previous retrieval turn for follow-up continuity.
public struct PreviousRetrievalContext: Equatable, Sendable {
    public let itemIDs: [String]
    public let route: QuestionRoute?
    public let questionText: String
    public let exampleCandidateIDs: [String]
    public let isGroupedCandidates: Bool
    public let boundaryItemIDs: [String]
    public let primaryBehaviouralItemID: String?
    public var completedAnswerText: String?

    public init(
        itemIDs: [String],
        route: QuestionRoute? = nil,
        questionText: String = "",
        exampleCandidateIDs: [String] = [],
        isGroupedCandidates: Bool = false,
        boundaryItemIDs: [String] = [],
        primaryBehaviouralItemID: String? = nil,
        completedAnswerText: String? = nil
    ) {
        self.itemIDs = itemIDs
        self.route = route
        self.questionText = questionText
        self.exampleCandidateIDs = exampleCandidateIDs
        self.isGroupedCandidates = isGroupedCandidates
        self.boundaryItemIDs = boundaryItemIDs
        self.primaryBehaviouralItemID = primaryBehaviouralItemID
        self.completedAnswerText = completedAnswerText
    }
}
