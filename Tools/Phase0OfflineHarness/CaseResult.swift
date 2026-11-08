import Foundation

/// The result of one case: one terminal state, its request traces, its events and — for lifecycle
/// cases — the evaluated assertions.
struct CaseResult {
    let fixture: Fixture
    let terminal: TerminalState
    let terminalSeq: Int?
    let terminalAtMs: Int?
    let terminalDetail: String?
    let subReason: String?
    let filter: FilterEvidence?
    let cardsBefore: [String]
    let cardsAfter: [String]
    let requests: [RequestTrace]
    let events: [TraceEvent]
    let replyText: String?
    let replyLength: LengthCounts?
    let privacyFindings: [String]
    let lateResponses: Int
    let usageRecorded: Bool
    let responseSnapshots: Int
    let assertions: [(id: String, text: String, passed: Bool, reason: String)]
    let checks: [String: Bool]

    var isQuality: Bool { fixture.isQuality }
    var unitId: String { fixture.unitId }
    var inR: Bool { terminal == .reply && replyText != nil }
    var belowThreshold: Bool { filter.map { !$0.isLongEnough } ?? false }

    /// What the harness could observe, stated without judging text quality.
    var observedAction: String {
        switch terminal {
        case .reply: return "reply_text_present"
        case .skip: return "skip"
        case .filtered: return "no_request_filtered"
        case .cancelled: return "cancelled"
        case .failed: return "failed"
        case .redacted: return "redacted"
        case .missing: return "missing"
        case .notRun: return "not-run"
        case .planned: return "planned"
        }
    }

    /// Frozen action expectation against the observed terminal state.
    ///
    /// Review finding 3: a canned reply existing is **not** evidence that the last question was
    /// answered or that the required points were covered. Only mechanically decidable cases get a
    /// `verified-` verdict; a reply under an `answer`/`clarify` expectation is unassessable until a
    /// reviewer adjudicates the content, so it can never count as action completion.
    var actionVerdict: String {
        Self.verdict(
            expected: fixture.labels.expectedAction,
            terminal: terminal,
            cardsPreserved: cardsAfter == cardsBefore)
    }

    /// The rule itself, as a pure function so the self-check can prove that a simulated reply is
    /// never reported as action completion (review finding 3).
    static func verdict(expected: String, terminal: TerminalState, cardsPreserved: Bool) -> String {
        // Plan line 74: an output that needs redaction has an *unknown* action verdict, is not a
        // success and is not an observed failure either. It is therefore decided before the
        // expectation, so neither branch can fold it into not-satisfied.
        if terminal == .redacted {
            return "unassessable-redacted (content withheld; action unknown, neither success nor observed failure)"
        }
        switch expected {
        case "answer", "clarify":
            switch terminal {
            case .reply:
                return "unassessable-without-adjudication (reply text exists; correctness and required points need review)"
            case .filtered:
                return "verified-missed (short-line filter removed the answer)"
            case .skip:
                return "verified-missed (wrong skip)"
            default:
                return "not-satisfied (no usable output: \(terminal.rawValue))"
            }
        case "skip":
            switch terminal {
            case .skip:
                return "verified-satisfied (model SKIP)"
            case .filtered:
                return cardsPreserved
                    ? "verified-satisfied (filtered, previous card kept)"
                    : "verified-missed (previous card not kept)"
            case .reply:
                return "verified-missed (answered a line that needed no answer)"
            default:
                return "not-satisfied (no usable output: \(terminal.rawValue))"
            }
        default:
            return "unknown-expectation (frozen label is not answer/clarify/skip; reported separately, never as an observed output)"
        }
    }

    var actionVerifiable: Bool { actionVerdict.hasPrefix("verified-") }
    var actionVerifiedSatisfied: Bool { actionVerdict.hasPrefix("verified-satisfied") }
    var actionVerifiedMissed: Bool { actionVerdict.hasPrefix("verified-missed") }
    /// `unassessable-without-adjudication` only; a redacted output is counted in its own bucket.
    var actionUnassessableNeedsAdjudication: Bool { actionVerdict.hasPrefix("unassessable-without-adjudication") }
    var actionUnassessableRedacted: Bool { actionVerdict.hasPrefix("unassessable-redacted") }
    var actionUnknownExpectation: Bool { actionVerdict.hasPrefix("unknown-expectation") }
    var actionNotSatisfied: Bool { actionVerdict.hasPrefix("not-satisfied") }
    /// True for every bucket that is not a mechanically verified outcome.
    var actionUnassessable: Bool { actionUnassessableNeedsAdjudication || actionUnassessableRedacted }
    /// Descriptive only: a reply text was produced. Says nothing about answering the question.
    var hasReplyText: Bool { terminal == .reply && replyText != nil }

    var cardsPreserved: Bool { cardsAfter == cardsBefore }
    var requestsLockedOnce: Bool {
        !requests.isEmpty && requests.allSatisfy { $0.terminal != nil }
    }

    func dictionary() -> [String: Any] {
        var out: [String: Any] = [
            "case_id": fixture.caseId,
            "revision": fixture.revision,
            "set": fixture.caseSet,
            "unit_id": fixture.isQuality ? fixture.unitId : NSNull(),
            "attempt_id": 1,
            "phone": fixture.phone,
            "approval_ref": fixture.approvalRef,
            "frozen_labels": labelDictionary,
            "terminal_state": terminal.rawValue,
            "terminal_detail": terminalDetail ?? "",
            "observed_action": observedAction,
            "expected_action": fixture.labels.expectedAction,
            "action_verdict": actionVerdict,
            "action_verifiable": actionVerifiable,
            "below_threshold": belowThreshold,
            "cards_before": cardsBefore,
            "cards_after": cardsAfter,
            "cards_preserved": cardsPreserved,
            "reply_in_R": inR,
            "privacy_findings": privacyFindings,
            "late_responses": lateResponses,
            "usage_recorded": usageRecorded,
            "response_snapshots_written": responseSnapshots,
            "requests": requests.map { $0.dictionary },
            "events": events.map { $0.dictionary },
            "checks": checks,
        ]
        if let terminalSeq { out["terminal_seq"] = terminalSeq }
        if let terminalAtMs { out["terminal_at_ms"] = terminalAtMs }
        if let subReason { out["sub_reason"] = subReason }
        if let filter { out["filter"] = filter.dictionary(cancelledInFlight: terminal == .cancelled) }
        if let replyLength { out["reply_length"] = replyLength.dictionary }
        if !assertions.isEmpty {
            out["assertions"] = assertions.map { ["id": $0.id, "text": $0.text, "passed": $0.passed, "reason": $0.reason] }
        }
        return out
    }

    private var labelDictionary: [String: Any] {
        let labels = fixture.labels
        return [
            "frozen_at": labels.frozenAt,
            "current_question_ref": labels.currentQuestionRef,
            "current_question": labels.currentQuestion,
            "question_type": labels.questionType,
            "style_label": labels.styleLabel,
            "confidence": labels.confidence,
            "style_cues": labels.styleCues.map { ["cue": $0.cue, "evidence": $0.evidence] },
            "allowed_fact_ids": labels.allowedFactIds,
            "allowed_story_ids": labels.allowedStoryIds,
            "explicit_not_done": labels.explicitNotDone,
            "unrecorded_fields": labels.unrecordedFields,
            "forbidden_inference": labels.forbiddenInference,
            "expected_action": labels.expectedAction,
            "required_points": labels.requiredPoints,
            "style_requirements": labels.styleRequirements,
        ]
    }
}
