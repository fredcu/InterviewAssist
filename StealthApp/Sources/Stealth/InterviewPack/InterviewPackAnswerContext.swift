import Foundation

/// Everything the answer model sees on a pack hit — deliberately not `RetrievedKnowledge`, so no
/// Matrix story, profile Focus/Support item or Unverified Reference can ride along.
public struct InterviewPackPromptContext: Sendable, Equatable {
    public let packID: UUID
    public let matchKind: InterviewPackMatchKind
    /// `Q13` / `B01` — the selected parent block.
    public let parentID: String
    public let parentTitle: String
    public let broadType: InterviewPackBroadType?
    /// The parent block's prepared answer.
    public let preparedAnswer: String
    /// The exact prepared follow-up on an explicit follow-up hit.
    public let followUp: InterviewPackFollowUp?
    /// The parent's prepared follow-ups, only for a contextual probe ("Why?").
    public let parentFollowUps: [InterviewPackFollowUp]
    /// The STAR named by the block's Primary evidence, if any. Supporting truth only.
    public let linkedStory: InterviewPackStory?
    /// The pack's `Do Not Overclaim` lines.
    public let packBoundaries: [String]
    /// VERIFIED hard-boundary lines triggered by the turn (`KnowledgeRetriever.boundaryGuard`).
    public let verifiedBoundaries: [String]
    /// The pack's timing guidance — presentation only, never evidence.
    public let timingGuidance: [String]

    /// Context for `candidate` (a retriever hit in `pack`), or `nil` if it names no block.
    public init?(pack: InterviewPack, candidate: InterviewPackCandidate, verifiedBoundaries: [String]) {
        let parentID: String
        switch candidate.family { case .question(let id), .broad(let id): parentID = id }
        guard let block = (pack.questions + pack.broadQuestions).first(where: { $0.id == parentID }) else { return nil }

        self.packID = pack.id
        self.matchKind = candidate.kind
        self.parentID = parentID
        self.parentTitle = block.title
        self.broadType = block.broadType
        self.preparedAnswer = block.answer
        self.followUp = candidate.kind == .followUp ? block.followUps.first { $0.id == candidate.itemID } : nil
        self.parentFollowUps = candidate.kind == .contextualFollowUp ? block.followUps : []
        self.linkedStory = pack.primaryEvidenceStory(for: block)
        self.packBoundaries = pack.globalBoundaries
        self.verifiedBoundaries = verifiedBoundaries
        self.timingGuidance = pack.timingGuidance
        if candidate.kind == .followUp && followUp == nil { return nil }
    }
}

/// What a PACK_MISS falls back to. Decided from the existing VERIFIED Matrix retrieval — no new search.
public enum InterviewPackMissFallback: String, Sendable, Equatable {
    /// The existing Matrix path answers (verified example, or professional/general reasoning).
    case verified
    /// The turn asks for Fred's own past experience and the Matrix has no usable real example:
    /// a private, clearly-badged sample story he can adapt.
    case aiReferenceUnverified

    public static func decide(route: QuestionRoute, retrieved: RetrievedKnowledge) -> Self {
        guard route.primary == .behavioural || route.primary == .personalExperience else { return .verified }
        // A confirmed no-direct-experience area (explicit VERIFIED boundary trigger or a named
        // system/gap route) gets the boundary-safe bridge answer, never a fictional past event.
        if retrieved.provenance.hasExplicitBoundaryTrigger || route.primary == .gapBridge || route.secondary.contains(.gapBridge) {
            return .verified
        }
        return hasUsableVerifiedExample(retrieved) ? .verified : .aiReferenceUnverified
    }

    /// A real event-level match: a selected behavioural primary, a precise verified match,
    /// candidates from genuine lexical selection, or a continued previous verified answer.
    /// The grouped behavioural/personal pools and the profile fallback are built only when
    /// nothing matched, so they never count.
    public static func hasUsableVerifiedExample(_ retrieved: RetrievedKnowledge) -> Bool {
        if retrieved.primaryBehaviouralItemID != nil || retrieved.provenance.hasPreciseVerifiedMatch { return true }
        switch retrieved.provenance.origin {
        case .selected: return !retrieved.exampleCandidates.isEmpty
        case .reusedPrevious: return true
        case .groupedBehaviouralFallback, .groupedPersonalFallback, .profileFallback, .unknown: return false
        }
    }
}
