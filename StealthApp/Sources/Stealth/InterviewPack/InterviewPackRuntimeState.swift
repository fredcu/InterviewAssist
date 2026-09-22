import Foundation

/// The prepared "family" a live conversation is currently inside. Continuity is tracked per
/// family rather than per primary question, because a STAR can be answered directly (e.g. the
/// Reserve automation STAR) and has its own prepared follow-ups.
public enum InterviewPackFamilyRef: Codable, Sendable, Equatable, Hashable {
    case question(String)   // Q01...
    case story(String)      // STAR 1 / Reserve STAR...
}

public enum InterviewPackMatchKind: String, Codable, Sendable, Equatable {
    case primaryQuestion
    case questionFollowUp
    case quickAnswer
    case story
    case storyFollowUp
    case contextualFollowUp
    case broad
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

    /// State after answering from `candidate`. Also the helper Phase 3 uses to adopt the one
    /// candidate chosen from an unresolved PACK_BROAD set.
    public func applying(_ candidate: InterviewPackCandidate) -> InterviewPackRuntimeState {
        var next = self
        next.lastMatchedItemID = candidate.itemID
        next.lastMatchKind = candidate.kind
        switch candidate.kind {
        case .quickAnswer:
            next.currentFamily = nil
        case .contextualFollowUp:
            break // family unchanged
        case .primaryQuestion, .questionFollowUp, .story, .storyFollowUp, .broad:
            next.currentFamily = candidate.family
        }
        return next
    }

    /// State after a turn that resolved to no prepared item (miss or unresolved broad): the
    /// old family is not reused as answer context for an unrelated new topic.
    public func cleared(kind: InterviewPackMatchKind?) -> InterviewPackRuntimeState {
        InterviewPackRuntimeState(activePackID: activePackID, currentFamily: nil, lastMatchedItemID: nil, lastMatchKind: kind)
    }
}
