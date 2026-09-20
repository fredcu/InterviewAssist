import Foundation

/// Deterministic identity and naming conventions for promoted references.
public enum ReferencePromotionNaming {
    /// Deterministic runtime item ID for a promoted reference: `verified-reference.<uuid lowercase>`
    public static func runtimeItemID(for referenceID: UUID) -> String {
        "verified-reference.\(referenceID.uuidString.lowercased())"
    }
}

/// Editable draft for verifying a STAR reference.
public struct VerifiedSTARDraft: Equatable, Sendable {
    public var title: String {
        didSet { if title != oldValue { isConfirmed = false } }
    }
    public var situation: String {
        didSet { if situation != oldValue { isConfirmed = false } }
    }
    public var task: String {
        didSet { if task != oldValue { isConfirmed = false } }
    }
    public var action: String {
        didSet { if action != oldValue { isConfirmed = false } }
    }
    public var result: String {
        didSet { if result != oldValue { isConfirmed = false } }
    }
    public var isConfirmed: Bool
    public var candidateFactIDs: [UUID]?

    public init(
        title: String,
        situation: String,
        task: String,
        action: String,
        result: String,
        isConfirmed: Bool = false,
        candidateFactIDs: [UUID]? = nil
    ) {
        self.title = title
        self.situation = situation
        self.task = task
        self.action = action
        self.result = result
        self.isConfirmed = isConfirmed
        self.candidateFactIDs = candidateFactIDs
    }
}

/// Editable draft for verifying an Answer reference.
public struct VerifiedAnswerDraft: Equatable, Sendable {
    public var title: String {
        didSet { if title != oldValue { isConfirmed = false } }
    }
    public var verifiedWording: String {
        didSet { if verifiedWording != oldValue { isConfirmed = false } }
    }
    public var isConfirmed: Bool
    public var candidateFactID: UUID?

    public init(
        title: String,
        verifiedWording: String,
        isConfirmed: Bool = false,
        candidateFactID: UUID? = nil
    ) {
        self.title = title
        self.verifiedWording = verifiedWording
        self.isConfirmed = isConfirmed
        self.candidateFactID = candidateFactID
    }
}

/// Typed verification draft for unverified references.
public enum ReferenceVerificationDraft: Equatable, Sendable {
    case star(VerifiedSTARDraft)
    case answer(VerifiedAnswerDraft)

    public var title: String {
        switch self {
        case .star(let star): return star.title
        case .answer(let answer): return answer.title
        }
    }

    public var isConfirmed: Bool {
        switch self {
        case .star(let star): return star.isConfirmed
        case .answer(let answer): return answer.isConfirmed
        }
    }

    public static func initial(from reference: UnverifiedReference) -> ReferenceVerificationDraft {
        switch reference.kind {
        case .star:
            let star = reference.star
            let initialDraft = VerifiedSTARDraft(
                title: reference.title,
                situation: star?.situation ?? "",
                task: star?.task ?? "",
                action: star?.action ?? "",
                result: star?.result ?? "",
                isConfirmed: false,
                candidateFactIDs: [UUID(), UUID(), UUID(), UUID()]
            )
            return .star(initialDraft)
        case .answer:
            let initialDraft = VerifiedAnswerDraft(
                title: reference.title,
                verifiedWording: reference.referenceAnswer,
                isConfirmed: false,
                candidateFactID: UUID()
            )
            return .answer(initialDraft)
        }
    }
}

/// Result of a reference promotion operation.
public enum ReferencePromotionResult: Equatable {
    case success(promotedItemID: String)
    case statusCleanupNeeded(referenceID: UUID, promotedItemID: String, error: String)
    case alreadyPromoted(promotedItemID: String)
    case failed(String)
}

/// Linkage status of a reference relative to Matrix and KnowledgeStore.
public enum PromotedReferenceLinkState: Equatable {
    case verifiedExists
    case verifiedMissing
    case unverified
}

/// Service coordinating promotion of confirmed references into verified Matrix knowledge.
@MainActor
public final class ReferencePromotionService {
    private let referenceStore: ReferenceStore
    private let matrixStore: MatrixStore
    private let knowledgeStore: KnowledgeStore
    private let isLiveRunning: () -> Bool

    public init(
        referenceStore: ReferenceStore,
        matrixStore: MatrixStore,
        knowledgeStore: KnowledgeStore,
        isLiveRunning: @escaping () -> Bool = { false }
    ) {
        self.referenceStore = referenceStore
        self.matrixStore = matrixStore
        self.knowledgeStore = knowledgeStore
        self.isLiveRunning = isLiveRunning
    }

    /// Evaluates the linkage state of a reference against current Matrix and KnowledgeStore items.
    public static func linkState(
        for reference: UnverifiedReference,
        matrix: EditableMatrixDocument?,
        knowledgeStore: KnowledgeStore?
    ) -> PromotedReferenceLinkState {
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        let inMatrix = matrix?.runtimeItems.contains(where: { $0.id == stableID }) ?? false
        let inKnowledge = knowledgeStore?.items.contains(where: { $0.id == stableID }) ?? false

        if reference.status == .promoted {
            if reference.promotedKnowledgeItemID == stableID && inMatrix && inKnowledge {
                return .verifiedExists
            } else {
                return .verifiedMissing
            }
        }
        return .unverified
    }

    /// Determines if promotion is currently blocked and returns a user-facing explanation if so.
    public static func verifyBlockedReason(
        isLiveRunning: Bool,
        matrixStore: MatrixStore?,
        isReferenceBusy: Bool,
        isPromoting: Bool,
        isWritable: Bool
    ) -> String? {
        if isLiveRunning {
            return "Stop listening before verifying a Reference."
        }
        if let matrixStore {
            if !matrixStore.isMatrixReady {
                return "Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference."
            }
            if !matrixStore.isEditorClean {
                return "Save or discard the current Verified Facts edit before verifying a Reference."
            }
            if matrixStore.isMutating {
                return "Matrix is currently busy with another operation."
            }
        }
        if isReferenceBusy || isPromoting {
            return "Updating references…"
        }
        if !isWritable {
            return "Reference storage is read-only."
        }
        return nil
    }

    /// Coordinates one promotion attempt: validates draft, guards, compiles candidate Matrix,
    /// prevalidates with KnowledgeStore, persists both files, applies hot reload, and marks reference promoted.
    public func promote(
        referenceID: UUID,
        draft: ReferenceVerificationDraft
    ) async -> ReferencePromotionResult {
        // 1. Resolve still-existing Reference
        guard let reference = referenceStore.reference(for: referenceID) else {
            return .failed("Reference not found.")
        }

        guard matrixStore.isMatrixReady else {
            return .failed("Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference.")
        }

        let stableID = ReferencePromotionNaming.runtimeItemID(for: referenceID)

        // 2. Handle already-promoted Reference
        if reference.status == .promoted {
            let inMatrix = matrixStore.matrix.runtimeItems.contains(where: { $0.id == stableID })
            let inKnowledge = knowledgeStore.items.contains(where: { $0.id == stableID })
            if reference.promotedKnowledgeItemID == stableID && inMatrix && inKnowledge {
                return .alreadyPromoted(promotedItemID: stableID)
            } else if !inMatrix || !inKnowledge {
                return .failed("Verified item missing.")
            } else {
                return .failed("Promoted reference has inconsistent linkage ID.")
            }
        }

        // 3. Require unverified status
        guard reference.status == .unverified else {
            return .failed("Only unverified references can be promoted.")
        }

        // 4. Validate confirmation
        guard draft.isConfirmed else {
            return .failed("Verification confirmation is required.")
        }

        guard referenceStore.isWritable else {
            return .failed("Reference storage is read-only.")
        }
        guard !referenceStore.isBusy else {
            return .failed("Updating references…")
        }

        // 5. Validate edited fields/bounds/distinct STAR evidence
        let trimmedTitle = ReferenceValidator.normalizeFieldText(draft.title)
        guard !trimmedTitle.isEmpty else {
            return .failed("Title is required.")
        }
        guard trimmedTitle.count <= ReferenceValidator.maxTitleChars else {
            return .failed("Title exceeds maximum length of \(ReferenceValidator.maxTitleChars) characters.")
        }

        let candidateItem: MatrixRuntimeItem
        let candidateFacts: [MatrixFact]

        let normalizedTitlePhrase = TextNormalizer.normalize(trimmedTitle)
        guard !normalizedTitlePhrase.isEmpty else {
            return .failed("Normalized title phrase cannot be empty.")
        }
        let topics = [normalizedTitlePhrase]

        switch draft {
        case .star(let starDraft):
            guard reference.kind == .star else {
                return .failed("Reference kind mismatch: expected STAR reference.")
            }

            let sit = MatrixCompiler.normalizeFactText(starDraft.situation)
            let task = MatrixCompiler.normalizeFactText(starDraft.task)
            let act = MatrixCompiler.normalizeFactText(starDraft.action)
            let res = MatrixCompiler.normalizeFactText(starDraft.result)

            guard !sit.isEmpty else { return .failed("Situation is required.") }
            guard sit.count <= ReferenceValidator.maxSTARFieldChars else {
                return .failed("Situation exceeds maximum length of \(ReferenceValidator.maxSTARFieldChars) characters.")
            }

            guard !task.isEmpty else { return .failed("Task is required.") }
            guard task.count <= ReferenceValidator.maxSTARFieldChars else {
                return .failed("Task exceeds maximum length of \(ReferenceValidator.maxSTARFieldChars) characters.")
            }

            guard !act.isEmpty else { return .failed("Action is required.") }
            guard act.count <= ReferenceValidator.maxSTARFieldChars else {
                return .failed("Action exceeds maximum length of \(ReferenceValidator.maxSTARFieldChars) characters.")
            }

            guard !res.isEmpty else { return .failed("Result is required.") }
            guard res.count <= ReferenceValidator.maxSTARFieldChars else {
                return .failed("Result exceeds maximum length of \(ReferenceValidator.maxSTARFieldChars) characters.")
            }

            // Pairwise distinct evidence check
            guard sit != task && sit != act && task != act else {
                return .failed("Situation, Task, and Action must be pairwise distinct.")
            }

            candidateItem = MatrixRuntimeItem(
                id: stableID,
                title: trimmedTitle,
                category: "behavioural",
                questionTypes: [.behavioural, .personalExperience],
                topics: topics,
                aliases: [],
                priority: 50
            )

            let factIDs = (starDraft.candidateFactIDs?.count == 4) ? starDraft.candidateFactIDs! : [UUID(), UUID(), UUID(), UUID()]
            let now = Date()
            candidateFacts = [
                MatrixFact(id: factIDs[0], text: sit, kind: .evidence, itemIDs: [stableID], isEnabled: true, createdAt: now, updatedAt: now),
                MatrixFact(id: factIDs[1], text: task, kind: .evidence, itemIDs: [stableID], isEnabled: true, createdAt: now, updatedAt: now),
                MatrixFact(id: factIDs[2], text: act, kind: .evidence, itemIDs: [stableID], isEnabled: true, createdAt: now, updatedAt: now),
                MatrixFact(id: factIDs[3], text: res, kind: .outcome, itemIDs: [stableID], isEnabled: true, createdAt: now, updatedAt: now)
            ]

        case .answer(let answerDraft):
            guard reference.kind == .answer else {
                return .failed("Reference kind mismatch: expected Answer reference.")
            }

            let wording = MatrixCompiler.normalizeFactText(answerDraft.verifiedWording)
            guard !wording.isEmpty else { return .failed("Verified wording is required.") }
            guard wording.count <= ReferenceValidator.maxAnswerChars else {
                return .failed("Verified wording exceeds maximum length of \(ReferenceValidator.maxAnswerChars) characters.")
            }

            candidateItem = MatrixRuntimeItem(
                id: stableID,
                title: trimmedTitle,
                category: "verified-reference",
                questionTypes: [.personalExperience, .hypothetical, .scenario],
                topics: topics,
                aliases: [],
                priority: 50
            )

            let factID = answerDraft.candidateFactID ?? UUID()
            let now = Date()
            candidateFacts = [
                MatrixFact(id: factID, text: wording, kind: .evidence, itemIDs: [stableID], isEnabled: true, createdAt: now, updatedAt: now)
            ]
        }

        // 6. Reject active Live session
        guard !isLiveRunning() else {
            return .failed("Stop listening before verifying a Reference.")
        }

        // 7. Reject dirty Matrix/editor
        guard matrixStore.isEditorClean else {
            return .failed("Save or discard the current Verified Facts edit before verifying a Reference.")
        }

        // 8. Reject Matrix mutation busy state
        guard !matrixStore.isMutating else {
            return .failed("Matrix is currently busy with another operation.")
        }

        // 9. Collision check Matrix and KnowledgeStore
        if matrixStore.matrix.runtimeItems.contains(where: { $0.id == stableID }) ||
           knowledgeStore.items.contains(where: { $0.id == stableID }) {
            return .failed("Runtime item '\(stableID)' already exists.")
        }

        // 10-14. MatrixStore promotion: compile candidate, prevalidate KnowledgeStore, persist, apply reload
        do {
            try matrixStore.promoteReference(candidateItem: candidateItem, candidateFacts: candidateFacts)
        } catch {
            return .failed(error.localizedDescription)
        }

        // 15. Verified runtime knowledge is active! Now update ReferenceStore status
        let updated = await referenceStore.markPromoted(id: referenceID, promotedKnowledgeItemID: stableID)
        if updated {
            return .success(promotedItemID: stableID)
        } else {
            // Status-cleanup repair state: Matrix truth is kept; Reference status write failed
            let err = referenceStore.lastError ?? "Failed to update reference status in storage."
            return .statusCleanupNeeded(referenceID: referenceID, promotedItemID: stableID, error: err)
        }
    }

    /// Retries updating ReferenceStore promotion status for a reference whose verified Matrix item already exists.
    public func retryStatusUpdate(referenceID: UUID) async -> ReferencePromotionResult {
        let stableID = ReferencePromotionNaming.runtimeItemID(for: referenceID)
        guard let reference = referenceStore.reference(for: referenceID) else {
            return .failed("Reference not found.")
        }
        if reference.status == .promoted {
            guard reference.promotedKnowledgeItemID == stableID else {
                return .failed("Promoted reference has inconsistent linkage ID.")
            }
            guard matrixStore.matrix.runtimeItems.contains(where: { $0.id == stableID }) &&
                  knowledgeStore.items.contains(where: { $0.id == stableID }) else {
                return .failed("Verified item missing.")
            }
            return .alreadyPromoted(promotedItemID: stableID)
        }
        guard matrixStore.matrix.runtimeItems.contains(where: { $0.id == stableID }) &&
              knowledgeStore.items.contains(where: { $0.id == stableID }) else {
            return .failed("Cannot repair status: verified item is missing from Matrix or KnowledgeStore.")
        }

        let updated = await referenceStore.markPromoted(id: referenceID, promotedKnowledgeItemID: stableID)
        if updated {
            return .success(promotedItemID: stableID)
        } else {
            let err = referenceStore.lastError ?? "Failed to update reference status in storage."
            return .statusCleanupNeeded(referenceID: referenceID, promotedItemID: stableID, error: err)
        }
    }
}
