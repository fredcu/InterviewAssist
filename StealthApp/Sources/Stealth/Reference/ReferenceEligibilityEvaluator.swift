import Foundation

/// Decision outcome indicating whether a question is eligible for unverified reference generation.
public struct ReferenceEligibility: Equatable, Sendable {
    public let kind: ReferenceKind
    public let gapReason: ReferenceGapReason

    public init(kind: ReferenceKind, gapReason: ReferenceGapReason) {
        self.kind = kind
        self.gapReason = gapReason
    }
}

/// Pure deterministic evaluator for reference generation eligibility.
///
/// Implements the frozen ordered knowledge-gap policy without changing Retriever semantics.
public enum ReferenceEligibilityEvaluator {
    public static func evaluate(
        question: AssembledQuestion,
        route: QuestionRoute,
        retrieved: RetrievedKnowledge,
        knowledgeAvailable: Bool
    ) -> ReferenceEligibility? {
        // 1. Knowledge unavailable -> no generation
        guard knowledgeAvailable else { return nil }

        // 2. Empty question -> no generation
        let trimmedQuestion = question.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuestion.isEmpty else { return nil }

        // 3. Provenance unknown -> no generation
        guard retrieved.provenance.origin != .unknown else { return nil }

        // 4. Primary gapBridge OR secondary gapBridge OR explicit boundary trigger -> no generation
        if route.primary == .gapBridge || route.secondary.contains(.gapBridge) || retrieved.provenance.hasExplicitBoundaryTrigger {
            return nil
        }

        // 5. Provenance reusedPrevious -> no generation
        if retrieved.provenance.origin == .reusedPrevious {
            return nil
        }

        // 6. Primary openEnded or factualBackground -> no generation
        if route.primary == .openEnded || route.primary == .factualBackground {
            return nil
        }

        // 7. Has precise verified match -> no generation
        if retrieved.provenance.hasPreciseVerifiedMatch {
            return nil
        }

        // 8. Primary behavioural:
        //    - groupedBehaviouralFallback -> STAR + groupedBehaviouralFallback
        //    - profileFallback -> STAR + profileFallback
        //    - otherwise -> STAR + noPreciseBehaviouralMatch
        if route.primary == .behavioural {
            switch retrieved.provenance.origin {
            case .groupedBehaviouralFallback:
                return ReferenceEligibility(kind: .star, gapReason: .groupedBehaviouralFallback)
            case .profileFallback:
                return ReferenceEligibility(kind: .star, gapReason: .profileFallback)
            default:
                return ReferenceEligibility(kind: .star, gapReason: .noPreciseBehaviouralMatch)
            }
        }

        // 9. Primary personalExperience:
        //    - groupedPersonalFallback -> Answer + groupedPersonalFallback
        //    - profileFallback -> Answer + profileFallback
        //    - otherwise -> Answer + noPrecisePersonalMatch
        if route.primary == .personalExperience {
            switch retrieved.provenance.origin {
            case .groupedPersonalFallback:
                return ReferenceEligibility(kind: .answer, gapReason: .groupedPersonalFallback)
            case .profileFallback:
                return ReferenceEligibility(kind: .answer, gapReason: .profileFallback)
            default:
                return ReferenceEligibility(kind: .answer, gapReason: .noPrecisePersonalMatch)
            }
        }

        // 10. Primary hypothetical -> Answer + unsupportedHypothetical
        if route.primary == .hypothetical {
            return ReferenceEligibility(kind: .answer, gapReason: .unsupportedHypothetical)
        }

        // 11. Primary scenario -> Answer + unsupportedScenario
        if route.primary == .scenario {
            return ReferenceEligibility(kind: .answer, gapReason: .unsupportedScenario)
        }

        return nil
    }
}
