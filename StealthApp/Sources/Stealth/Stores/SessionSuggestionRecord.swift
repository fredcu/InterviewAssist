import Foundation

/// Persisted answer provenance for one successful suggestion, archived into `SessionRecord`.
/// Archival only — never re-entered as evidence (see `SessionSuggestionSource`).
enum SessionSuggestionSource: String, Codable, Equatable {
    /// Q/B hit answered from the Active Interview Pack alone.
    case preparedPack
    /// PACK_MISS (or no active Pack, historically) answered from VERIFIED Matrix / professional reasoning.
    case matrixFallback
    /// Historical/decode-only since Hotfix 1.2: no coordinator Live path archives a new record
    /// with this source anymore. Kept only so sessions saved before the fix still decode and
    /// display their `AI REFERENCE — UNVERIFIED` label correctly in History.
    case aiReferenceUnverified
    /// Reply with no active Interview Pack (legacy Matrix/Profile path).
    case legacyOrGeneral
    case recap
    case followUp

    /// User-facing History label. `aiReferenceUnverified` must stay visually distinct — see
    /// `docs/INTERVIEW_PACK_DESIGN.md` §13.
    var label: String {
        switch self {
        case .preparedPack: return "Prepared Pack"
        case .matrixFallback: return "Verified Matrix"
        case .aiReferenceUnverified: return "AI REFERENCE — UNVERIFIED"
        case .legacyOrGeneral: return "Legacy / General"
        case .recap: return "Recap"
        case .followUp: return "Follow-up"
        }
    }

    /// Maps the live-answer `SuggestionSource` badge state to its archival counterpart.
    /// `.none` covers both a Reply with no active Pack and any non-Reply mode's runtime default,
    /// so callers pass the mode-derived source (`.recap`/`.followUp`) directly instead.
    init(replySource: SuggestionSource) {
        switch replySource {
        case .preparedPack: self = .preparedPack
        case .matrixFallback: self = .matrixFallback
        case .aiReferenceUnverified: self = .aiReferenceUnverified
        case .none: self = .legacyOrGeneral
        }
    }
}

/// One successful generated suggestion, archived with the session for History review.
/// Never persisted from partial, failed, cancelled, or empty completions.
struct SessionSuggestionRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let at: Date
    let mode: SuggestionMode
    let source: SessionSuggestionSource
    let interviewerQuestion: String?
    let answer: String
    /// Selected Q/B/follow-up ID (`Q03`, `Q08.F04`, `B02`) on a `preparedPack` record only.
    let packItemID: String?
}

/// Human-useful Active Interview Pack identity, snapshotted once at session start. Deliberately
/// excludes Markdown content, Q/B/Matrix text, and prompt text — see `docs/INTERVIEW_PACK_DESIGN.md`.
struct SessionInterviewSnapshot: Codable, Equatable {
    let company: String?
    let roleTitle: String?
    let sourceFileName: String
    let packID: UUID?

    init(company: String?, roleTitle: String?, sourceFileName: String, packID: UUID?) {
        self.company = company
        self.roleTitle = roleTitle
        self.sourceFileName = sourceFileName
        self.packID = packID
    }

    init(pack: InterviewPack) {
        self.company = pack.company
        self.roleTitle = pack.roleTitle
        self.sourceFileName = pack.sourceFileName
        self.packID = pack.id
    }
}

// `SuggestionMode` is a raw-value enum → free `Codable` conformance (see `Speaker` in SessionRecord.swift).
extension SuggestionMode: Codable {}
