import Dispatch
import Foundation

/// Offline measurement entry for the Phase 1 Shadow prototype.
///
/// This file adds *measurement*, not a rule: `StyleRules`, `StyleEstimator`, `StyleEstimate` and
/// `StyleShadowSelfCheck` are untouched, the window is still the frozen tail, and every unit still goes
/// through `StyleEstimator.estimate`. What it adds is the bookkeeping the preregistration describes —
/// one terminal state per planned unit, the M1–M9 descriptive metrics, and a per-unit monotonic
/// duration.
///
/// It reads two paths read-only (the strict fixture and an independent label manifest), writes only to
/// stdout, creates no directory, opens no socket and calls no model. Nothing it prints carries input
/// text: a line holds opaque ids, closed label/reason/cue codes, counts, terminal names and durations.
///
/// The label fields and the metric renderings are an **implementation interface proposal**. They are
/// not an approved format for real evaluation material, and running this entry on evaluation data
/// still needs the owner's separate written approval.
enum Phase1Measure {
    /// The seven terminal states of the frozen plan. Every planned unit ends in exactly one of them, so
    /// the ledger can never be short a unit.
    enum Terminal: String, CaseIterable {
        /// A valid definite estimate.
        case estimate
        /// A valid abstention.
        case abstain
        /// The unit produced no usable result: the estimator rejected the window, the trigger was
        /// trimmed out of it, or a record broke the whitelist. On synthetic material that is a fixture
        /// or window-construction defect (preregistration §4 and §7), not a candidate failure.
        case failed
        /// Reserved. This entry never produces it: cancelling a batch is a run-time decision that has
        /// not been approved.
        case cancelled
        /// Reserved. This entry never produces it: redaction is a run-time privacy decision (§7).
        case redacted
        /// Planned but never dispatched, because an earlier unit stopped the batch.
        case notRun = "not-run"
        /// Dispatched but no valid evidence could be paired with it (a backwards clock).
        case missing
    }

    /// The monotonic source of the duration. It is injected so the self-check can prove that a
    /// backwards clock is detected instead of being reported as a duration.
    struct Clock {
        let now: () -> UInt64

        /// Nanoseconds from a monotonic uptime clock: never the wall clock, never a whole-batch total.
        static let monotonic = Clock(now: { DispatchTime.now().uptimeNanoseconds })
    }

    /// One planned unit and its single terminal state.
    struct UnitMeasure: Equatable {
        let index: Int
        let caseID: String
        let attemptID: String
        let revision: String
        let stratum: String
        let language: ShadowLanguage
        let terminal: Terminal
        let expected: Phase1LabelManifest.ExpectedAction
        let target: Phase1LabelManifest.TargetStyle
        /// The human sufficiency of the frozen label: `clear`, `ambiguous` or `insufficient`.
        let humanSufficiency: ShadowSufficiency
        let label: StyleLabel?
        let sufficiency: ShadowSufficiency?
        let reason: ShadowReason?
        let cues: [ShadowCue]
        /// Microseconds from dispatch to the end of record verification, for a unit that has one.
        let microseconds: UInt64?

        /// M1's per-unit predicate: a `clear` target is satisfied only by an estimate of that exact
        /// label, a `not-estimable` target only by an abstention. Every other terminal fails it.
        var satisfiesExpectation: Bool {
            Phase1Measure.satisfies(terminal: terminal, label: label, expected: expected)
        }

        func with(microseconds: UInt64?) -> UnitMeasure {
            UnitMeasure(
                index: index, caseID: caseID, attemptID: attemptID, revision: revision,
                stratum: stratum, language: language, terminal: terminal, expected: expected,
                target: target, humanSufficiency: humanSufficiency, label: label,
                sufficiency: sufficiency, reason: reason, cues: cues, microseconds: microseconds)
        }
    }

    /// The whole batch: every planned unit, its terminal, and the stop that ended it, if any.
    struct Report {
        let planned: Int
        let units: [UnitMeasure]
        let stop: Phase1FixtureRun.Stop?

        var stopped: Bool { stop != nil }

        /// Repeated `(case_id, attempt_id)` keys. T7 requires none; the runner refuses a fixture that
        /// has one, so this can only be non-zero if the ledger itself is broken.
        var duplicates: Int {
            var seen = Set<String>()
            var repeated = 0
            for unit in units where !seen.insert("\(unit.caseID)/\(unit.attemptID)").inserted {
                repeated += 1
            }
            return repeated
        }

        /// T7's accounting: one terminal per planned unit and no repeated unit.
        var ledgerHolds: Bool { units.count == planned && duplicates == 0 }
    }

    /// The M1 predicate, shared by the ledger and the printed line so the two can never disagree.
    static func satisfies(
        terminal: Terminal, label: StyleLabel?, expected: Phase1LabelManifest.ExpectedAction
    ) -> Bool {
        switch (terminal, expected) {
        case let (.estimate, .estimate(target)):
            return label == target
        case (.abstain, .abstain):
            return true
        default:
            return false
        }
    }

    // MARK: - Rendering

    /// A unit's printed line, its ledger row, and whether the line passed the whitelist.
    struct Rendered {
        let line: String
        let unit: UnitMeasure
        let whitelisted: Bool

        func with(microseconds: UInt64?) -> Rendered {
            Rendered(line: line, unit: unit.with(microseconds: microseconds), whitelisted: whitelisted)
        }
    }

    /// One line per unit: identity and condition tokens, the frozen expectation, the terminal state and
    /// the estimator's own rendering. Values are opaque ids, closed enum names, counts or cue codes.
    ///
    /// The duration is deliberately *not* in the line: it cannot be known before the line it belongs to
    /// has been measured, so `commit` appends it after the whitelist check as an integer.
    static func rendered(
        index: Int,
        revision: String,
        unit: Phase1FixtureRun.ShadowFixture.Unit,
        entry: Phase1LabelManifest.Entry,
        terminal: Terminal,
        outcome: ShadowStyleOutcome?,
        microseconds: UInt64?,
        window: [ShadowLine]
    ) -> Rendered {
        let label = outcome?.estimatedLabel
        let cues = outcome?.cues ?? []
        let row = UnitMeasure(
            index: index, caseID: unit.caseID, attemptID: unit.attemptID, revision: revision,
            stratum: unit.stratum, language: unit.language, terminal: terminal,
            expected: entry.expected, target: entry.target, humanSufficiency: entry.sufficiency,
            label: label, sufficiency: outcome?.sufficiency, reason: outcome?.reasonCode, cues: cues,
            microseconds: microseconds)
        let line = [
            "PHASE1_MEASURE_UNIT",
            "index=\(index)",
            "case_id=\(unit.caseID)",
            "attempt_id=\(unit.attemptID)",
            "revision=\(revision)",
            "stratum=\(unit.stratum)",
            "language=\(unit.language.rawValue)",
            "terminal=\(terminal.rawValue)",
            "expected=\(entry.expected.rawValue)",
            "target=\(entry.target.rawValue)",
            "label_suff=\(entry.sufficiency.rawValue)",
            "label=\(label?.rawValue ?? "none")",
            "suff=\(outcome?.sufficiency?.rawValue ?? "none")",
            "reason=\(outcome?.reasonCode?.rawValue ?? "none")",
            "cues=\(ShadowStyleOutcome.render(cues))",
            "matched=\(row.satisfiesExpectation ? "yes" : "no")",
        ].joined(separator: " ")
        let interviewerIDs = Set(window.filter { $0.speaker == .them }.map(\.lineID))
        let allowed = isWhitelisted(
            line, texts: unit.window.map(\.text), interviewerIDs: interviewerIDs, cues: cues)
        return Rendered(line: line, unit: row, whitelisted: allowed)
    }

    /// The line whitelist, checked in memory before anything reaches stdout: a closed head, a closed
    /// key vocabulary, cues that name only interviewer lines of this window (sorted, unique), and no
    /// fixture text of four characters or more anywhere in the line.
    static func isWhitelisted(
        _ line: String, texts: [String], interviewerIDs: Set<String>, cues: [ShadowCue]
    ) -> Bool {
        let allowedKeys: Set<String> = [
            "index", "case_id", "attempt_id", "revision", "stratum", "language", "terminal",
            "expected", "target", "label_suff", "label", "suff", "reason", "cues", "matched", "us",
        ]
        let tokens = line.split(separator: " ").map(String.init)
        guard tokens.first == "PHASE1_MEASURE_UNIT" else { return false }
        for token in tokens.dropFirst() {
            guard let separator = token.firstIndex(of: "=") else { return false }
            guard allowedKeys.contains(String(token[token.startIndex..<separator])) else {
                return false
            }
        }
        let cuesAreSound = cues.allSatisfy { cue in
            !cue.lineIDs.isEmpty
                && cue.lineIDs == cue.lineIDs.sorted()
                && Set(cue.lineIDs).count == cue.lineIDs.count
                && cue.lineIDs.allSatisfy { interviewerIDs.contains($0) }
        }
        guard cuesAreSound else { return false }
        return !texts.contains { $0.count >= 4 && line.contains($0) }
    }

    /// Prints a rendered line when it passed the whitelist, and returns the ledger row either way. The
    /// duration is appended here, after the check, because it cannot be part of its own measurement.
    static func commit(_ rendered: Rendered, emit: (String) -> Void) -> UnitMeasure {
        if rendered.whitelisted {
            let duration = rendered.unit.microseconds.map(String.init) ?? "none"
            emit("\(rendered.line) us=\(duration)")
        }
        return rendered.unit
    }

    // MARK: - Execution

    /// Runs the planned units in fixture order and returns the whole ledger.
    ///
    /// The batch stops at the first unit that breaks an evidence rule: a trigger trimmed out of the
    /// window, an estimator rejection, a record outside the whitelist, or a clock that went backwards.
    /// The stopping unit keeps the terminal its failure earns, every later planned unit is recorded
    /// `not-run`, and the stop is *returned* rather than thrown so the accounting can still be printed.
    static func run(
        fixture: Phase1FixtureRun.ShadowFixture,
        entries: [Phase1LabelManifest.Entry],
        clock: Clock = .monotonic,
        emit: (String) -> Void
    ) -> Report {
        var rows: [UnitMeasure] = []
        var stop: Phase1FixtureRun.Stop?

        for (offset, unit) in fixture.units.enumerated() {
            let index = offset + 1
            let entry = entries[offset]

            // Everything after a stop is planned but never dispatched; it still needs a terminal.
            guard stop == nil else {
                rows.append(
                    commit(
                        rendered(
                            index: index, revision: fixture.revision, unit: unit, entry: entry,
                            terminal: .notRun, outcome: nil, microseconds: nil, window: []),
                        emit: emit))
                continue
            }

            let start = clock.now()
            let window = ShadowWindow.tail(
                unit.window.map {
                    ShadowLine(lineID: $0.lineID, speaker: $0.speaker, text: $0.text)
                })

            guard window.contains(where: { $0.lineID == unit.triggerLineID }) else {
                stop = Phase1FixtureRun.Stop(
                    code: .unitTriggerNotInWindow, unitIndex: index,
                    field: "units[\(offset)].trigger_line_id")
                rows.append(
                    commit(
                        rendered(
                            index: index, revision: fixture.revision, unit: unit, entry: entry,
                            terminal: .failed, outcome: nil, microseconds: nil, window: window),
                        emit: emit))
                continue
            }

            let outcome = StyleEstimator.estimate(
                window: window,
                conditions: ShadowConditions(language: unit.language, phone: unit.phone))

            if case let .rejected(reason) = outcome {
                stop = Phase1FixtureRun.Stop(
                    code: .unitWindowRejected, unitIndex: index, estimatorReason: reason)
                rows.append(
                    commit(
                        rendered(
                            index: index, revision: fixture.revision, unit: unit, entry: entry,
                            terminal: .failed, outcome: outcome, microseconds: nil, window: window),
                        emit: emit))
                continue
            }

            let terminal: Terminal = outcome.estimatedLabel == nil ? .abstain : .estimate
            let verified = rendered(
                index: index, revision: fixture.revision, unit: unit, entry: entry,
                terminal: terminal, outcome: outcome, microseconds: nil, window: window)
            guard verified.whitelisted else {
                // The offending record is never printed: only a failed line built from closed tokens.
                stop = Phase1FixtureRun.Stop(code: .recordNotWhitelisted, unitIndex: index)
                rows.append(
                    commit(
                        rendered(
                            index: index, revision: fixture.revision, unit: unit, entry: entry,
                            terminal: .failed, outcome: nil, microseconds: nil, window: window),
                        emit: emit))
                continue
            }

            let end = clock.now()
            guard end >= start else {
                // Dispatch and verification cannot be paired, so the unit holds no valid evidence and
                // M9 must not be reported off a broken clock.
                stop = Phase1FixtureRun.Stop(code: .clockNonMonotonic, unitIndex: index)
                rows.append(
                    commit(
                        rendered(
                            index: index, revision: fixture.revision, unit: unit, entry: entry,
                            terminal: .missing, outcome: outcome, microseconds: nil, window: window),
                        emit: emit))
                continue
            }

            rows.append(commit(verified.with(microseconds: (end - start) / 1_000), emit: emit))
        }

        return Report(planned: fixture.units.count, units: rows, stop: stop)
    }

    // MARK: - Metrics

    /// A descriptive count and its denominator. The frozen plan forbids reporting 0% or 100% when the
    /// denominator is zero, so `text` is `N/A` there.
    struct Ratio: Equatable {
        let numerator: Int
        let denominator: Int
        var text: String { denominator == 0 ? "N/A" : "\(numerator)/\(denominator)" }
    }

    /// One M6 row: a human target against the candidate's output columns.
    struct ConfusionRow: Equatable {
        let target: String
        let counts: [Int]
        var coverage: Int { counts.reduce(0, +) }
    }

    /// One M7 cell: a primary stratum and a language, with its raw count.
    struct CellRow: Equatable {
        let stratum: String
        let language: String
        let count: Int
    }

    /// One M8 row: an abstention reason, split by the human sufficiency.
    struct ReasonRow: Equatable {
        let reason: String
        let clear: Int
        let ambiguous: Int
        let insufficient: Int
    }

    /// The M6 columns, in report order: the four styles, then every non-estimate terminal. No terminal
    /// state is hidden, so the table cannot be read as "every unit produced a label".
    static let confusionColumns = [
        "neutral", "formal", "brief-reviewer-like", "mixed",
        "abstain", "failed", "cancelled", "redacted", "not-run", "missing",
    ]

    /// The M6 rows, in report order: the four targets plus the `not-estimable` state.
    static let confusionRows = [
        "neutral", "formal", "brief-reviewer-like", "mixed", Phase1LabelManifest.notEstimable,
    ]

    static let abstentionReasons: [ShadowReason] = [
        .conflictingCues, .noInterviewerLine, .weakFormalEvidence, .singleBriefUtterance,
        .insufficientPlainEvidence,
    ]

    struct Metrics {
        let planned: Int
        let m1: Ratio
        let m2: Ratio
        let m3: Ratio
        let m4: Ratio
        let m5: Ratio
        let m6: [ConfusionRow]
        let m7: [CellRow]
        let m8: [ReasonRow]
        let m9Valid: Int
        let m9Missing: Int
        let m9Median: UInt64?
        let m9P95: UInt64?
    }

    /// The M6 column a unit's output lands in.
    static func column(_ unit: UnitMeasure) -> String {
        switch unit.terminal {
        case .estimate:
            // An estimate without a label is unrepresentable through `StyleEstimator`; if one ever
            // appeared it is booked `failed` here rather than invented as a style.
            return unit.label?.rawValue ?? Terminal.failed.rawValue
        case .abstain:
            return Terminal.abstain.rawValue
        default:
            return unit.terminal.rawValue
        }
    }

    /// M1–M8 over the whole ledger, plus the M9 sample. Denominators count *planned* units, so a
    /// `failed` or `not-run` clear case still lowers coverage instead of disappearing.
    static func metrics(_ report: Report) -> Metrics {
        let units = report.units
        let clear = units.filter { $0.humanSufficiency == .clear }
        let nonClear = units.filter { $0.humanSufficiency != .clear }

        let m6 = confusionRows.map { target -> ConfusionRow in
            var counts = [Int](repeating: 0, count: confusionColumns.count)
            for unit in units where unit.target.rawValue == target {
                if let index = confusionColumns.firstIndex(of: column(unit)) {
                    counts[index] += 1
                }
            }
            return ConfusionRow(target: target, counts: counts)
        }

        var m7: [CellRow] = []
        for stratum in Phase1FixtureRun.approvedStrata {
            for language in ShadowLanguage.allCases {
                let count = units.filter { $0.stratum == stratum && $0.language == language }
                    .count
                m7.append(CellRow(stratum: stratum, language: language.rawValue, count: count))
            }
        }

        let m8 = abstentionReasons.map { reason -> ReasonRow in
            let matched = units.filter { $0.terminal == .abstain && $0.reason == reason }
            return ReasonRow(
                reason: reason.rawValue,
                clear: matched.filter { $0.humanSufficiency == .clear }.count,
                ambiguous: matched.filter { $0.humanSufficiency == .ambiguous }.count,
                insufficient: matched.filter { $0.humanSufficiency == .insufficient }.count)
        }

        // A duration exists only for a unit that produced valid evidence; `failed`, `not-run` and
        // `missing` are reported as absent samples instead of being filled with zeros.
        let durations = units
            .filter { $0.terminal == .estimate || $0.terminal == .abstain }
            .compactMap(\.microseconds)

        return Metrics(
            planned: report.planned,
            m1: Ratio(
                numerator: units.filter { $0.satisfiesExpectation }.count,
                denominator: report.planned),
            m2: Ratio(
                numerator: clear.filter { $0.satisfiesExpectation }.count,
                denominator: clear.count),
            m3: Ratio(
                numerator: clear.filter { $0.terminal == .estimate }.count,
                denominator: clear.count),
            m4: Ratio(
                numerator: nonClear.filter { $0.terminal == .abstain }.count,
                denominator: nonClear.count),
            m5: Ratio(
                numerator: clear.filter { $0.terminal == .abstain }.count,
                denominator: clear.count),
            m6: m6,
            m7: m7,
            m8: m8,
            m9Valid: durations.count,
            m9Missing: report.planned - durations.count,
            m9Median: median(durations),
            m9P95: p95(durations))
    }

    /// The median of the valid durations: the middle value, or the integer mean of the two middle
    /// values for an even sample. `nil` when there is no valid sample, which renders as `N/A`.
    static func median(_ values: [UInt64]) -> UInt64? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        guard sorted.count % 2 == 0 else { return sorted[middle] }
        return sorted[middle - 1] / 2 + sorted[middle] / 2
    }

    /// The 95th percentile by nearest rank: the smallest observed value whose rank reaches
    /// `ceil(0.95 n)`. No interpolation, so the number is a duration that actually occurred.
    static func p95(_ values: [UInt64]) -> UInt64? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let rank = (95 * sorted.count + 99) / 100
        return sorted[min(sorted.count - 1, max(0, rank - 1))]
    }

    // MARK: - Report

    /// The closing lines. The accounting is always printed; the metrics are printed only for a
    /// complete batch, because a ratio over a stopped batch would be read as a result.
    static func render(_ report: Report) -> [String] {
        let lines = summary(report)
        guard lines.allSatisfy(isAllowedSummaryLine) else {
            return [Phase1FixtureRun.Stop(code: .recordNotWhitelisted).render()]
        }
        return lines
    }

    static func summary(_ report: Report) -> [String] {
        var lines = ["PHASE1_MEASURE_PLANNED=\(report.planned)"]
        for terminal in Terminal.allCases {
            let name = terminal.rawValue.uppercased().replacingOccurrences(of: "-", with: "_")
            let count = report.units.filter { $0.terminal == terminal }.count
            lines.append("PHASE1_TERMINAL_\(name)=\(count)")
        }
        lines.append("PHASE1_LEDGER_TERMINALS=\(report.units.count)")
        lines.append("PHASE1_LEDGER_DUPLICATES=\(report.duplicates)")
        lines.append("PHASE1_LEDGER=\(report.ledgerHolds ? "OK" : "BROKEN")")

        // A broken ledger forbids any quality conclusion at all (preregistration §7), so the metrics
        // are withheld rather than printed over partial accounting.
        guard report.ledgerHolds else {
            lines.append("PHASE1_MEASURE=BROKEN")
            return lines
        }

        guard !report.stopped else {
            lines.append("PHASE1_MEASURE=STOPPED")
            return lines
        }

        let metrics = self.metrics(report)
        lines.append(contentsOf: ratioLines("M1", metrics.m1))
        lines.append(contentsOf: ratioLines("M2", metrics.m2))
        lines.append(contentsOf: ratioLines("M3", metrics.m3))
        lines.append(contentsOf: ratioLines("M4", metrics.m4))
        lines.append(contentsOf: ratioLines("M5", metrics.m5))

        for row in metrics.m6 {
            var tokens = ["PHASE1_M6", "row=\(row.target)"]
            for (index, name) in confusionColumns.enumerated() {
                tokens.append("\(name)=\(row.counts[index])")
            }
            tokens.append("coverage=\(row.coverage)")
            lines.append(tokens.joined(separator: " "))
        }

        for cell in metrics.m7 {
            lines.append(
                "PHASE1_M7 stratum=\(cell.stratum) language=\(cell.language) count=\(cell.count)")
        }

        for row in metrics.m8 {
            lines.append(
                "PHASE1_M8 reason=\(row.reason) clear=\(row.clear) ambiguous=\(row.ambiguous) "
                    + "insufficient=\(row.insufficient)")
        }

        lines.append("PHASE1_M9_VALID=\(metrics.m9Valid)")
        lines.append("PHASE1_M9_MISSING=\(metrics.m9Missing)")
        lines.append("PHASE1_M9_MEDIAN_US=\(metrics.m9Median.map(String.init) ?? "N/A")")
        lines.append("PHASE1_M9_P95_US=\(metrics.m9P95.map(String.init) ?? "N/A")")
        lines.append("PHASE1_MEASURE=OK")
        return lines
    }

    static func ratioLines(_ name: String, _ ratio: Ratio) -> [String] {
        [
            "PHASE1_\(name)=\(ratio.text)",
            "PHASE1_\(name)_NUMERATOR=\(ratio.numerator)",
            "PHASE1_\(name)_DENOMINATOR=\(ratio.denominator)",
        ]
    }

    /// The summary whitelist. A summary line carries no unit value, so it only has to be a `PHASE1_`
    /// head followed by closed keys; a value can then only ever be a count or a closed code name.
    static func isAllowedSummaryLine(_ line: String) -> Bool {
        let allowedKeys: Set<String> = [
            "row", "stratum", "language", "count", "coverage", "reason",
            "neutral", "formal", "brief-reviewer-like", "mixed",
            "abstain", "failed", "cancelled", "redacted", "not-run", "missing",
            "clear", "ambiguous", "insufficient",
        ]
        let tokens = line.split(separator: " ").map(String.init)
        guard let head = tokens.first, head.hasPrefix("PHASE1_") else { return false }
        for token in tokens.dropFirst() {
            guard let separator = token.firstIndex(of: "=") else { return false }
            guard allowedKeys.contains(String(token[token.startIndex..<separator])) else {
                return false
            }
        }
        return true
    }
}
