import Foundation

/// Window construction. Pure: it copies the last `limit` lines and keeps their order and speaker
/// marks, so a caller cannot hand the rules a window that silently drops a turn or reorders it.
enum ShadowWindow {
    static func tail(_ lines: [ShadowLine], limit: Int = StyleRules.windowLimit) -> [ShadowLine] {
        guard lines.count > limit else { return lines }
        return Array(lines.suffix(limit))
    }
}

/// Per-line evidence. It holds counts and booleans only, never the matched phrase or the line text,
/// so nothing downstream of extraction can leak a quotation.
struct ShadowLineFeatures: Equatable {
    let lineID: String
    let formalMarkerCount: Int
    let isBrief: Bool
    let isPlain: Bool

    /// A terse question that also uses formal wording supports `formal` and `brief-reviewer-like`
    /// with the same line, which is the prototype's only internally contradictory single-line state.
    var isDualSignal: Bool { isBrief && formalMarkerCount > 0 }
}

/// The Phase 1 Shadow style estimator.
///
/// Pure and deterministic: same window plus same conditions always produce the same outcome, and the
/// function touches no file, no network, no clock, no profile, no transcript store and no credential.
/// It is deliberately not wired into the app, `AppCoordinator`, `ReplySuggester.suggest` or the
/// Phase 0 harness.
enum StyleEstimator {
    static func estimate(window: [ShadowLine], conditions: ShadowConditions) -> ShadowStyleOutcome {
        if let rejection = validate(window: window, conditions: conditions) {
            return .rejected(reason: rejection)
        }

        let interviewerLines = window.filter { $0.speaker == .them }
        guard !interviewerLines.isEmpty else {
            return .abstain(sufficiency: .insufficient, reason: .noInterviewerLine, cues: [])
        }

        let features = interviewerLines.map(features(of:))
        let formalLines = features.filter { $0.formalMarkerCount > 0 && !$0.isBrief }
        let briefLines = features.filter { $0.isBrief && $0.formalMarkerCount == 0 }
        let dualLines = features.filter(\.isDualSignal)
        let plainLines = features.filter(\.isPlain)
        let markerTotal = features.reduce(0) { $0 + $1.formalMarkerCount }

        let formalIDs = cueIDs(formalLines)
        let briefIDs = cueIDs(briefLines)
        let dualIDs = cueIDs(dualLines)

        // 1. Review finding F2: `mixed` means the registers vary *across turns*, so it needs a formal
        //    line and a terse line that each stand on their own. Dual lines may be present too, and
        //    their ids are reported under the cue they support, but they cannot create variation:
        //    `style-varies-across-turns` names only the standalone formal and terse lines.
        if !formalLines.isEmpty && !briefLines.isEmpty {
            let formalCueIDs = cueIDs(formalLines + dualLines)
            let briefCueIDs = cueIDs(briefLines + dualLines)
            return .estimate(
                label: .mixed,
                cues: [
                    cue(.formalMarker, formalCueIDs),
                    cue(.briefUtterance, briefCueIDs),
                    cue(.styleVariesAcrossTurns, formalIDs + briefIDs),
                ])
        }

        // 2. A line that is both terse and formally worded supports two labels at once and cannot be
        //    read as either. One such line also cannot evidence cross-turn variation, so the window
        //    abstains as ambiguous instead of being reported as `mixed`.
        if !dualLines.isEmpty {
            return .abstain(
                sufficiency: .ambiguous,
                reason: .conflictingCues,
                cues: [cue(.formalMarker, dualIDs), cue(.briefUtterance, dualIDs)])
        }

        // 3. A single register, with enough of it to call.
        if markerTotal >= StyleRules.formalMarkersForEstimate {
            return .estimate(label: .formal, cues: [cue(.formalMarker, formalIDs)])
        }
        if briefLines.count >= StyleRules.briefLinesForEstimate {
            return .estimate(label: .briefReviewerLike, cues: [cue(.briefUtterance, briefIDs)])
        }
        // `neutral` is a positive label: it needs several ordinary questions and no formal marker on
        // any question line. Partial evidence never falls back to it.
        if markerTotal == 0 && plainLines.count >= StyleRules.plainLinesForNeutral {
            return .estimate(label: .neutral, cues: [cue(.plainRegister, cueIDs(plainLines))])
        }

        // 4. Not enough evidence: name what was seen so the abstention is auditable.
        if markerTotal > 0 {
            return .abstain(
                sufficiency: .insufficient, reason: .weakFormalEvidence,
                cues: [cue(.formalMarker, formalIDs)])
        }
        if !briefLines.isEmpty {
            return .abstain(
                sufficiency: .insufficient, reason: .singleBriefUtterance,
                cues: [cue(.briefUtterance, briefIDs)])
        }
        return .abstain(
            sufficiency: .insufficient, reason: .insufficientPlainEvidence,
            cues: plainLines.isEmpty ? [] : [cue(.plainRegister, cueIDs(plainLines))])
    }

    // MARK: - Extraction

    /// Review finding F1: only a question-form interviewer line carries evidence. A terse
    /// acknowledgement ("Got it.") contributes nothing, and neither does a polite non-question
    /// ("Thank you."), so such a line can neither reach the formal threshold nor block `neutral`.
    static func features(of line: ShadowLine) -> ShadowLineFeatures {
        let isQuestion = ShadowTextScan.isQuestion(line.text)
        let markers = isQuestion ? ShadowTextScan.formalMarkerCount(line.text) : 0
        let isBrief = isQuestion && ShadowTextScan.isBrief(line.text)
        let isPlain = isQuestion && !isBrief && markers == 0
            && ShadowTextScan.isLongEnoughForPlain(line.text)
        return ShadowLineFeatures(
            lineID: line.lineID, formalMarkerCount: markers, isBrief: isBrief, isPlain: isPlain)
    }

    private static func cueIDs(_ features: [ShadowLineFeatures]) -> [String] {
        Array(Set(features.map(\.lineID))).sorted()
    }

    private static func cue(_ code: StyleCueCode, _ lineIDs: [String]) -> ShadowCue {
        ShadowCue(code: code, lineIDs: Array(Set(lineIDs)).sorted())
    }

    // MARK: - Validation

    /// Invalid input is rejected, never estimated: an unknown or unusable window must not be guessed
    /// into `neutral`. Checks run in a fixed order so a fixture with several faults fails the same way
    /// every time.
    static func validate(window: [ShadowLine], conditions: ShadowConditions) -> ShadowReason? {
        if window.isEmpty { return .emptyWindow }
        if window.count > StyleRules.windowLimit { return .windowExceedsLimit }

        var seen = Set<String>()
        for line in window {
            if line.lineID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .blankLineID }
            if !isOpaqueLineID(line.lineID) { return .nonOpaqueLineID }
            if !seen.insert(line.lineID).inserted { return .duplicateLineID }
            if line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .blankLineText }
        }

        return languageMatches(window: window, language: conditions.language) ? nil : .conditionMismatch
    }

    /// A fixture-local id: ASCII, starts with a letter, at most 32 characters, no separators, spaces,
    /// dots or non-ASCII. That keeps a source App row id, a path or a free-form label out of the
    /// window, and keeps every id usable as one token in a report line.
    static func isOpaqueLineID(_ id: String) -> Bool {
        guard let first = id.unicodeScalars.first, id.count <= 32 else { return false }
        let firstValue = first.value
        let startsWithLetter = (firstValue >= 0x41 && firstValue <= 0x5A)
            || (firstValue >= 0x61 && firstValue <= 0x7A)
        guard startsWithLetter else { return false }
        return id.unicodeScalars.allSatisfy { scalar in
            let value = scalar.value
            let isDigit = value >= 0x30 && value <= 0x39
            let isUpper = value >= 0x41 && value <= 0x5A
            let isLower = value >= 0x61 && value <= 0x7A
            return isDigit || isUpper || isLower || value == 0x2D || value == 0x5F
        }
    }

    /// The declared language tag must match the scripts actually present. `.chinese` tolerates Latin
    /// loanwords; `.english` forbids CJK; `.mixed` requires both.
    static func languageMatches(window: [ShadowLine], language: ShadowLanguage) -> Bool {
        let hasCJK = window.contains { ShadowTextScan.containsCJK($0.text) }
        let hasLatin = window.contains { ShadowTextScan.containsLatinLetter($0.text) }
        switch language {
        case .english: return hasLatin && !hasCJK
        case .chinese: return hasCJK
        case .mixed: return hasCJK && hasLatin
        }
    }
}
