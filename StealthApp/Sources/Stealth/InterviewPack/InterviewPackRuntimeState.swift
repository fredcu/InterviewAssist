import Foundation

/// The prepared parent block a live conversation is currently inside. STAR is never a family:
/// STARs are supporting evidence and are not selected on their own.
public enum InterviewPackFamilyRef: Codable, Sendable, Equatable, Hashable {
    case question(String)   // Q01...
    case broad(String)      // B01...
}

public enum InterviewPackMatchKind: String, Codable, Sendable, Equatable {
    /// A Q block under `## Questions`.
    case question
    /// A B block under `## Broad Questions`.
    case broadQuestion
    /// An explicit follow-up of the current parent block.
    case followUp
    /// A generic probe ("Why?") answered from the current parent block.
    case contextualFollowUp
}

/// Conversational pack state carried between interviewer turns. Pure value; the retriever
/// proposes the next state and the caller decides whether to adopt it.
public struct InterviewPackRuntimeState: Codable, Sendable, Equatable {
    public var activePackID: UUID?
    public var currentFamily: InterviewPackFamilyRef?
    public var lastMatchedItemID: String?
    public var lastMatchKind: InterviewPackMatchKind?

    public init(
        activePackID: UUID? = nil,
        currentFamily: InterviewPackFamilyRef? = nil,
        lastMatchedItemID: String? = nil,
        lastMatchKind: InterviewPackMatchKind? = nil
    ) {
        self.activePackID = activePackID
        self.currentFamily = currentFamily
        self.lastMatchedItemID = lastMatchedItemID
        self.lastMatchKind = lastMatchKind
    }

    /// State for `packID`: unchanged if it is already the active pack, otherwise a fresh
    /// state (a different pack's family/last item must never leak across).
    public func forPack(_ packID: UUID?) -> InterviewPackRuntimeState {
        packID == activePackID ? self : InterviewPackRuntimeState(activePackID: packID)
    }

    /// State after answering from `candidate`: its parent becomes (or stays) the family.
    public func applying(_ candidate: InterviewPackCandidate) -> InterviewPackRuntimeState {
        InterviewPackRuntimeState(
            activePackID: activePackID,
            currentFamily: candidate.family,
            lastMatchedItemID: candidate.itemID,
            lastMatchKind: candidate.kind
        )
    }

    /// State after a miss: an old family is not reused as context for an unrelated turn.
    public func cleared() -> InterviewPackRuntimeState {
        InterviewPackRuntimeState(activePackID: activePackID)
    }
}
