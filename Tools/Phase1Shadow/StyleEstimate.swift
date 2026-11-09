import Foundation

/// Inputs and outputs of the Phase 1 Shadow style estimator.
///
/// Everything here is a plain value type. The estimator receives the window and the condition tags
/// as explicit arguments and returns one of three outcomes; it never reads a profile, a transcript
/// store, a reply card, a credential or a config value, and it performs no I/O at all.

/// One committed conversation line, taken from a frozen synthetic fixture.
///
/// `lineID` is fixture-local and opaque: the estimator echoes it back only so a report can name the
/// lines behind a cue. It is never a source App row id and carries no mapping to one.
struct ShadowLine: Equatable {
    let lineID: String
    let speaker: ShadowSpeaker
    let text: String
}

/// Speaker marks are kept exactly as the window carries them; nothing is inferred from casing.
enum ShadowSpeaker: String, CaseIterable {
    case you = "You"
    case them = "Them"
}

/// Condition tags travel with the window as explicit values, mirroring the design's requirement that
/// window construction, language and Phone conditions be frozen and validated rather than inherited
/// from `Config`. The rules do not branch on `phone`; it is carried so the tag is explicit and its
/// insensitivity is asserted.
struct ShadowConditions: Equatable {
    let language: ShadowLanguage
    let phone: Bool
}

enum ShadowLanguage: String, CaseIterable {
    case english
    case chinese
    case mixed
}

/// The four expression-style labels this prototype may estimate.
///
/// They describe the wording register of the frozen lines. They are not a claim about who the
/// interviewer is, and `neutral` is an expression label rather than a failure or missing material.
enum StyleLabel: String, CaseIterable {
    case neutral
    case formal
    case briefReviewerLike = "brief-reviewer-like"
    case mixed
}

/// The complete cue vocabulary. Only these codes may leave the estimator, so no matched phrase, no
/// quoted line and no free-text rationale can be carried out with an estimate.
enum StyleCueCode: String, CaseIterable {
    case formalMarker = "formal-marker"
    case briefUtterance = "brief-utterance"
    case plainRegister = "plain-register"
    /// Names only the lines that stand alone in each register. A line that is both terse and formally
    /// worded supports two labels at once, so it is never reported as evidence of variation.
    case styleVariesAcrossTurns = "style-varies-across-turns"
}

/// A cue code plus the fixture-local ids of the lines that produced it, sorted and de-duplicated.
struct ShadowCue: Equatable {
    let code: StyleCueCode
    let lineIDs: [String]
}

/// How much the window's cues support a label.
///
/// `clear` exists only on `ShadowStyleOutcome.estimate`; an abstention is either `ambiguous` (the
/// evidence supports two labels at once) or `insufficient` (there is not enough of it).
enum ShadowSufficiency: String, CaseIterable {
    case clear
    case ambiguous
    case insufficient
}

/// The machine-readable reason an outcome is an abstention or a rejection. There is deliberately no
/// free-text reason field.
enum ShadowReason: String, CaseIterable {
    // Abstentions.
    case conflictingCues = "conflicting-cues"
    case noInterviewerLine = "no-interviewer-line"
    case weakFormalEvidence = "weak-formal-evidence"
    case singleBriefUtterance = "single-brief-utterance"
    case insufficientPlainEvidence = "insufficient-plain-evidence"
    // Rejections: invalid input never becomes an estimate, so it can never be guessed as `neutral`.
    case emptyWindow = "empty-window"
    case windowExceedsLimit = "window-exceeds-limit"
    case blankLineID = "blank-line-id"
    case duplicateLineID = "duplicate-line-id"
    case nonOpaqueLineID = "non-opaque-line-id"
    case blankLineText = "blank-line-text"
    case conditionMismatch = "condition-mismatch"
}

/// The estimator's only output type.
///
/// The shape itself enforces the design's rule that only a `clear` cue set may produce a definite
/// style: `estimate` carries no sufficiency field, and an abstention cannot carry a label.
enum ShadowStyleOutcome: Equatable {
    case estimate(label: StyleLabel, cues: [ShadowCue])
    case abstain(sufficiency: ShadowSufficiency, reason: ShadowReason, cues: [ShadowCue])
    case rejected(reason: ShadowReason)

    /// `clear` for an estimate, the stored value for an abstention, `nil` for a rejected input,
    /// which is not an evidence state at all.
    var sufficiency: ShadowSufficiency? {
        switch self {
        case .estimate: return .clear
        case let .abstain(sufficiency, _, _): return sufficiency
        case .rejected: return nil
        }
    }

    /// The estimated label, or `nil` when the outcome abstains or rejects. An abstention can never be
    /// read as `neutral`.
    var estimatedLabel: StyleLabel? {
        if case let .estimate(label, _) = self { return label }
        return nil
    }

    var cues: [ShadowCue] {
        switch self {
        case let .estimate(_, cues): return cues
        case let .abstain(_, _, cues): return cues
        case .rejected: return []
        }
    }

    var reasonCode: ShadowReason? {
        switch self {
        case .estimate: return nil
        case let .abstain(_, reason, _): return reason
        case let .rejected(reason): return reason
        }
    }

    /// One-line, machine-comparable rendering for the self-check and for a reviewer's evidence.
    ///
    /// It contains label names, reason codes, cue codes and fixture-local line ids only — never input
    /// text, a matched phrase or an identity judgement.
    func render() -> String {
        switch self {
        case let .estimate(label, cues):
            return "estimate label=\(label.rawValue) sufficiency=\(ShadowSufficiency.clear.rawValue) cues=\(ShadowStyleOutcome.render(cues))"
        case let .abstain(sufficiency, reason, cues):
            return "abstain sufficiency=\(sufficiency.rawValue) reason=\(reason.rawValue) cues=\(ShadowStyleOutcome.render(cues))"
        case let .rejected(reason):
            return "rejected reason=\(reason.rawValue)"
        }
    }

    static func render(_ cues: [ShadowCue]) -> String {
        guard !cues.isEmpty else { return "none" }
        return cues
            .map { "\($0.code.rawValue)[\($0.lineIDs.joined(separator: "|"))]" }
            .joined(separator: ",")
    }
}
