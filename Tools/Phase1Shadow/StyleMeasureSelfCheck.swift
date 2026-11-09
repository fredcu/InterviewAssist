import Foundation

/// In-memory checks for the offline measurement entry.
///
/// Every input below is a JSON string held in memory, built from the same parser inputs the
/// fixture-runner checks use: no fixture file, no label file, no run directory, so this check writes
/// nothing and creates nothing. These strings are parser and validator inputs, not evaluation cases:
/// like the 28 self-check windows they are excluded from the evaluation set and must not be reused,
/// reordered or parameterised into it.
enum StyleMeasureSelfCheck {
    /// The declared number of checks. `Phase1ShadowMain` reconciles it with the number that ran, so a
    /// check cannot be dropped silently.
    static let checkCount = 44

    /// Ordered checks over the label manifest, the ledger, the metric arithmetic and the clock.
    static func all() -> [(name: String, pass: Bool)] {
        [
            ("labels-accepted", labelsAccepted()),
            ("labels-accept-not-estimable", labelsAcceptNotEstimable()),
            ("labels-reject-unresolved", labelsRejectUnresolved()),
            ("labels-reject-unknown-status", labelsRejectUnknownStatus()),
            ("labels-reject-clear-with-not-estimable", labelsRejectClearWithNotEstimable()),
            ("labels-reject-nonclear-with-style", labelsRejectNonClearWithStyle()),
            ("labels-reject-unknown-target-style", labelsRejectUnknownTargetStyle()),
            ("labels-reject-unknown-sufficiency", labelsRejectUnknownSufficiency()),
            ("labels-reject-duplicate-entry", labelsRejectDuplicateEntry()),
            ("labels-reject-missing-entry", labelsRejectMissingEntry()),
            ("labels-reject-extra-entry", labelsRejectExtraEntry()),
            ("labels-reject-unknown-field", labelsRejectUnknownField()),
            ("labels-reject-missing-field", labelsRejectMissingField()),
            ("labels-reject-version", labelsRejectVersion()),
            ("labels-reject-nonopaque-id", labelsRejectNonOpaqueID()),
            ("labels-reject-empty", labelsRejectEmpty()),
            ("labels-do-not-mix-into-fixture", labelsDoNotMixIntoFixture()),
            ("labels-reject-revision-mismatch", labelsRejectRevisionMismatch()),
            ("labels-reject-duplicate-field", labelsRejectDuplicateField()),
            ("fixture-rejects-duplicate-field", fixtureRejectsDuplicateField()),
            ("duplicate-field-at-line-level", duplicateFieldAtLineLevel()),
            ("duplicate-field-stop-omits-values", duplicateFieldStopOmitsValues()),
            ("measure-one-line-per-unit", measureOneLinePerUnit()),
            ("measure-books-estimate-terminal", measureBooksEstimateTerminal()),
            ("measure-books-abstain-terminal", measureBooksAbstainTerminal()),
            ("measure-books-failed-and-not-run", measureBooksFailedAndNotRun()),
            ("m1-counts-satisfied-actions", m1CountsSatisfiedActions()),
            ("m2-m3-clear-subset", m2M3ClearSubset()),
            ("m2-excludes-wrong-label-estimate", m2ExcludesWrongLabelEstimate()),
            ("m4-m5-nonclear-and-over-abstention", m4M5NonClearAndOverAbstention()),
            ("ratio-is-na-when-denominator-zero", ratioIsNAWhenDenominatorZero()),
            ("m6-confusion-columns-cover-terminals", m6ConfusionColumnsCoverTerminals()),
            ("m7-stratum-language-cells", m7StratumLanguageCells()),
            ("m8-reason-by-sufficiency", m8ReasonBySufficiency()),
            ("m9-median-odd-and-even", m9MedianOddAndEven()),
            ("m9-p95-nearest-rank", m9P95NearestRank()),
            ("m9-clock-regression-books-missing", m9ClockRegressionBooksMissing()),
            ("ledger-sums-to-planned", ledgerSumsToPlanned()),
            ("ledger-broken-on-duplicate-unit", ledgerBrokenOnDuplicateUnit()),
            ("measure-line-carries-no-fixture-text", measureLineCarriesNoFixtureText()),
            ("measure-line-whitelist-rejects-extra-key", measureLineWhitelistRejectsExtraKey()),
            ("summary-lines-pass-whitelist", summaryLinesPassWhitelist()),
            ("cli-measure-requires-labels", cliMeasureRequiresLabels()),
            ("cli-measure-rejects-duplicate-labels", cliMeasureRejectsDuplicateLabels()),
        ]
    }
}

// MARK: - Builders

extension StyleMeasureSelfCheck {
    /// One manifest entry. `extraFields` lets a check add an unexpected key; it is never used to build a
    /// case that is meant to be accepted.
    static func entry(
        caseID: String = "caseA1",
        attempt: String = "a1",
        status: String = "adjudicated",
        sufficiency: String = "clear",
        target: String = "formal",
        extraFields: String = ""
    ) -> String {
        """
        {"case_id": "\(caseID)", "attempt_id": "\(attempt)", \
        "label_status": "\(status)", "sufficiency": "\(sufficiency)", \
        "target_style": "\(target)"\(extraFields)}
        """
    }

    static func labels(
        _ entries: [String],
        revision: String = "r1",
        version: String = "phase1-shadow-labels-v1"
    ) -> String {
        """
        {"manifest_version": "\(version)", "revision": "\(revision)", \
        "labels": [\(entries.joined(separator: ", "))]}
        """
    }

    /// A single brief question: the frozen rules abstain on it with `single-brief-utterance`.
    static var briefWindow: [String] {
        [StyleFixtureRunSelfCheck.line("T1", "Them", "Why?")]
    }

    static func oneUnitFixture() -> String {
        StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                window: StyleFixtureRunSelfCheck.formalWindow()),
        ])
    }

    /// One clear case the rules estimate, one clear case they abstain on, and one `not-estimable`
    /// case they abstain on. It is the shared fixture for the M1–M8 checks.
    static func threeCaseFixture() -> String {
        StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                window: StyleFixtureRunSelfCheck.formalWindow()),
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseB2", attempt: "b1", stratum: "S2", window: briefWindow),
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseC3", attempt: "c1", stratum: "S5", window: briefWindow),
        ])
    }

    /// The estimator's own outcome per unit, computed from the decoded fixture so a check never
    /// hard-codes what the frozen rules decide.
    static func outcomes(_ fixtureJSON: String) -> [ShadowStyleOutcome]? {
        guard let fixture = try? Phase1FixtureRun.decode(Data(fixtureJSON.utf8)) else { return nil }
        return fixture.units.map { unit in
            let window = ShadowWindow.tail(
                unit.window.map {
                    ShadowLine(lineID: $0.lineID, speaker: $0.speaker, text: $0.text)
                })
            return StyleEstimator.estimate(
                window: window,
                conditions: ShadowConditions(language: unit.language, phone: unit.phone))
        }
    }
}

// MARK: - Running the entry in memory

extension StyleMeasureSelfCheck {
    /// The stop produced by decoding, validating and reconciling the two inputs, or `nil` when both
    /// reconcile and the batch would start.
    static func preparationStop(
        _ fixtureJSON: String, _ labelsJSON: String
    ) -> Phase1FixtureRun.Stop? {
        do {
            let fixture = try Phase1FixtureRun.decode(Data(fixtureJSON.utf8))
            try Phase1FixtureRun.validate(fixture, expectUnits: nil)
            let manifest = try Phase1LabelManifest.decode(Data(labelsJSON.utf8))
            _ = try Phase1LabelManifest.reconcile(manifest, with: fixture)
            return nil
        } catch let stop as Phase1FixtureRun.Stop {
            return stop
        } catch {
            return Phase1FixtureRun.Stop(code: .labelTypeMismatch)
        }
    }

    /// A full in-memory batch: the unit lines as they would be printed and the summary beside them.
    static func measure(
        _ fixtureJSON: String,
        _ labelsJSON: String,
        clock: Phase1Measure.Clock = .monotonic
    ) -> (lines: [String], summary: [String], report: Phase1Measure.Report?, stop: Phase1FixtureRun.Stop?) {
        do {
            let fixture = try Phase1FixtureRun.decode(Data(fixtureJSON.utf8))
            try Phase1FixtureRun.validate(fixture, expectUnits: nil)
            let manifest = try Phase1LabelManifest.decode(Data(labelsJSON.utf8))
            let entries = try Phase1LabelManifest.reconcile(manifest, with: fixture)
            var lines: [String] = []
            let report = Phase1Measure.run(fixture: fixture, entries: entries, clock: clock) {
                lines.append($0)
            }
            return (lines, Phase1Measure.render(report), report, report.stop)
        } catch let stop as Phase1FixtureRun.Stop {
            return ([], [], nil, stop)
        } catch {
            return ([], [], nil, Phase1FixtureRun.Stop(code: .labelTypeMismatch))
        }
    }

    /// The value of a `PHASE1_<key>=<value>` summary line.
    static func metric(_ summary: [String], _ key: String) -> String? {
        let head = "PHASE1_\(key)="
        for line in summary where line.hasPrefix(head) {
            return String(line.dropFirst(head.count))
        }
        return nil
    }

    /// The `key=value` pairs of one M6 row, or `nil` when the row is absent.
    static func m6Row(_ summary: [String], row: String) -> [String: Int]? {
        let head = "PHASE1_M6 row=\(row) "
        for line in summary where line.hasPrefix(head) {
            var values: [String: Int] = [:]
            for token in line.split(separator: " ").dropFirst(2) {
                let parts = token.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2, let number = Int(parts[1]) else { continue }
                values[parts[0]] = number
            }
            return values
        }
        return nil
    }

    /// Whether a summary line names the given cell and count.
    static func hasCell(
        _ summary: [String], stratum: String, language: String, count: Int
    ) -> Bool {
        summary.contains {
            $0 == "PHASE1_M7 stratum=\(stratum) language=\(language) count=\(count)"
        }
    }
}

// MARK: - Label manifest

extension StyleMeasureSelfCheck {
    static func labelStop(
        _ entries: [String], fixture: String? = nil, version: String = "phase1-shadow-labels-v1"
    ) -> Phase1FixtureRun.Stop? {
        preparationStop(
            fixture ?? oneUnitFixture(), labels(entries, version: version))
    }

    static func labelsAccepted() -> Bool {
        labelStop([entry()]) == nil
    }

    /// `ambiguous` with `not-estimable` is a valid adjudication: it requires an abstention, not a style.
    static func labelsAcceptNotEstimable() -> Bool {
        labelStop([entry(sufficiency: "ambiguous", target: "not-estimable")]) == nil
    }

    /// The frozen plan forbids starting a run while an adjudication is open.
    static func labelsRejectUnresolved() -> Bool {
        labelStop([entry(status: "unresolved")])?.code == .labelUnresolved
    }

    static func labelsRejectUnknownStatus() -> Bool {
        labelStop([entry(status: "draft")])?.code == .labelUnknownStatus
    }

    static func labelsRejectClearWithNotEstimable() -> Bool {
        labelStop([entry(sufficiency: "clear", target: "not-estimable")])?.code
            == .labelTargetInconsistent
    }

    static func labelsRejectNonClearWithStyle() -> Bool {
        labelStop([entry(sufficiency: "insufficient", target: "formal")])?.code
            == .labelTargetInconsistent
    }

    static func labelsRejectUnknownTargetStyle() -> Bool {
        labelStop([entry(target: "sarcastic")])?.code == .labelUnknownTargetStyle
    }

    static func labelsRejectUnknownSufficiency() -> Bool {
        labelStop([entry(sufficiency: "partial", target: "not-estimable")])?.code
            == .labelUnknownSufficiency
    }

    static func labelsRejectDuplicateEntry() -> Bool {
        labelStop([entry(), entry()])?.code == .labelDuplicateEntry
    }

    /// A fixture unit with no label is a missing entry, not an abstention.
    static func labelsRejectMissingEntry() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                window: StyleFixtureRunSelfCheck.formalWindow()),
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseB2", attempt: "b1", stratum: "S2", window: briefWindow),
        ])
        return labelStop([entry()], fixture: fixture)?.code == .labelMissingEntry
    }

    /// A label for a unit the fixture does not plan is an extra entry.
    static func labelsRejectExtraEntry() -> Bool {
        labelStop([entry(), entry(caseID: "caseZ9", attempt: "z1")])?.code == .labelExtraEntry
    }

    static func labelsRejectUnknownField() -> Bool {
        labelStop([entry(extraFields: ", \"annotator\": \"a\"")])?.code == .labelUnknownField
    }

    /// A label entry without `target_style` is a missing field, not an implicit abstention.
    static func labelsRejectMissingField() -> Bool {
        let raw = """
            {"case_id": "caseA1", "attempt_id": "a1", \
            "label_status": "adjudicated", "sufficiency": "clear"}
            """
        return labelStop([raw]).map {
            $0.code == .labelMissingField && $0.field == "labels[0].target_style"
        } ?? false
    }

    static func labelsRejectVersion() -> Bool {
        labelStop([entry()], version: "phase1-shadow-labels-v2")?.code
            == .labelVersionUnsupported
    }

    static func labelsRejectNonOpaqueID() -> Bool {
        labelStop([entry(caseID: "case/1")])?.code == .labelNonOpaqueID
    }

    static func labelsRejectEmpty() -> Bool {
        labelStop([])?.code == .labelEntriesEmpty
    }

    /// The label fields live in the manifest only. A fixture unit that carries `label_status` is an
    /// unknown field, so a label can never ride along inside the input the estimator reads.
    static func labelsDoNotMixIntoFixture() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                extraFields: ", \"label_status\": \"adjudicated\"",
                window: StyleFixtureRunSelfCheck.formalWindow()),
        ])
        return preparationStop(fixture, labels([entry()]))?.code == .fixtureUnknownField
    }

    /// A manifest records the revision it was frozen against. Reusing an id in a later revision must not
    /// let an old label attach to new material, so the mismatch stops before anything is estimated.
    static func labelsRejectRevisionMismatch() -> Bool {
        preparationStop(oneUnitFixture(), labels([entry()], revision: "r2"))?.code
            == .labelRevisionMismatch
    }

    /// `JSONSerialization` keeps only the last of two same-named members, so the manifest is refused
    /// rather than one of the two targets being chosen silently.
    static func labelsRejectDuplicateField() -> Bool {
        let raw = """
            {"case_id": "caseA1", "attempt_id": "a1", "label_status": "adjudicated", \
            "sufficiency": "clear", "target_style": "neutral", "target_style": "formal"}
            """
        return labelStop([raw])?.code == .labelDuplicateField
    }

    /// The same rule inside a fixture: a second `phone` member must not be resolved to the last value.
    static func fixtureRejectsDuplicateField() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                extraFields: ", \"phone\": true",
                window: StyleFixtureRunSelfCheck.formalWindow()),
        ])
        return preparationStop(fixture, labels([entry()]))?.code == .fixtureDuplicateField
    }

    /// The rule holds at every object level, and the stop names the object rather than the member.
    static func duplicateFieldAtLineLevel() -> Bool {
        let duplicated = """
            {"line_id": "T1", "speaker": "Them", "text": "Why?", "text": "How so?"}
            """
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1", window: [duplicated]),
        ])
        guard let failure = preparationStop(fixture, labels([entry()])) else { return false }
        return failure.code == .fixtureDuplicateField && failure.field == "units[0].window[0]"
    }

    /// The stop reports a structural path only: never the repeated member name, never either value, and
    /// never a newline that could forge a second line.
    static func duplicateFieldStopOmitsValues() -> Bool {
        let raw = """
            {"case_id": "caseA1", "attempt_id": "a1", "label_status": "adjudicated", \
            "sufficiency": "clear", "target_style": "sarcastic", "target_style": "formal"}
            """
        guard let failure = labelStop([raw]) else { return false }
        let rendered = failure.render()
        return failure.code == .labelDuplicateField
            && failure.field == "labels[0]"
            && !rendered.contains("target_style")
            && !rendered.contains("sarcastic")
            && !rendered.contains("formal")
            && !rendered.contains("\n")
    }
}

// MARK: - Terminals and the ledger

extension StyleMeasureSelfCheck {
    /// A window the frozen rules reject as an input defect: Chinese interviewer line under the
    /// `english` condition tag.
    static var rejectedWindow: [String] {
        [
            StyleFixtureRunSelfCheck.line("Y1", "You", "我们当时重新排了优先级。"),
            StyleFixtureRunSelfCheck.line("T1", "Them", "为什么？"),
        ]
    }

    static func duration(_ line: String) -> UInt64? {
        guard let token = line.split(separator: " ").last, token.hasPrefix("us=") else {
            return nil
        }
        return UInt64(token.dropFirst("us=".count))
    }

    static func measureOneLinePerUnit() -> Bool {
        let result = measure(oneUnitFixture(), labels([entry()]))
        return result.stop == nil && result.lines.count == 1
            && result.lines[0].hasPrefix("PHASE1_MEASURE_UNIT ")
    }

    /// A window the rules estimate is booked `estimate`, carries the label and a real duration.
    static func measureBooksEstimateTerminal() -> Bool {
        let fixture = oneUnitFixture()
        guard let outcome = outcomes(fixture)?.first, case let .estimate(label, _) = outcome else {
            return false
        }
        let result = measure(fixture, labels([entry(target: label.rawValue)]))
        guard result.stop == nil, result.lines.count == 1 else { return false }
        let line = result.lines[0]
        return line.contains(" terminal=estimate ")
            && line.contains(" label=\(label.rawValue) ")
            && line.contains(" matched=yes ")
            && duration(line) != nil
    }

    /// A window the rules abstain on is booked `abstain` with no label and no invented style.
    static func measureBooksAbstainTerminal() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseB2", attempt: "b1", stratum: "S2", window: briefWindow),
        ])
        guard let outcome = outcomes(fixture)?.first, case .abstain = outcome else { return false }
        let result = measure(
            fixture,
            labels([
                entry(
                    caseID: "caseB2", attempt: "b1", sufficiency: "ambiguous",
                    target: "not-estimable")
            ]))
        guard result.stop == nil, result.lines.count == 1 else { return false }
        let line = result.lines[0]
        return line.contains(" terminal=abstain ")
            && line.contains(" label=none ")
            && line.contains(" matched=yes ")
            && duration(line) != nil
    }

    /// A rejected window is booked `failed` and stops the batch; every later planned unit is `not-run`
    /// rather than being dropped from the ledger.
    static func measureBooksFailedAndNotRun() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(caseID: "caseA1", attempt: "a1", window: rejectedWindow),
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseB2", attempt: "b1", stratum: "S2",
                window: StyleFixtureRunSelfCheck.formalWindow()),
        ])
        let result = measure(fixture, labels([entry(), entry(caseID: "caseB2", attempt: "b1")]))
        guard let report = result.report, result.lines.count == 2 else { return false }
        return result.stop?.code == .unitWindowRejected
            && result.lines[0].contains(" terminal=failed ")
            && result.lines[1].contains(" terminal=not-run ")
            && report.planned == 2
            && report.units.count == 2
            && report.ledgerHolds
    }
}

// MARK: - Metrics

extension StyleMeasureSelfCheck {
    /// The shared M1–M5 fixture: a clear case the rules estimate, a clear case they abstain on, and a
    /// `not-estimable` case they abstain on. `nil` when the frozen rules no longer produce that shape,
    /// so a rule drift fails the checks instead of quietly changing their expectation.
    static func scoredFixture() -> (fixture: String, labels: String)? {
        let fixture = threeCaseFixture()
        guard let outcomes = outcomes(fixture), outcomes.count == 3,
            case let .estimate(label, _) = outcomes[0],
            case .abstain = outcomes[1],
            case .abstain = outcomes[2]
        else { return nil }
        let other = StyleLabel.allCases.first { $0 != label } ?? .neutral
        return (
            fixture,
            labels([
                entry(sufficiency: "clear", target: label.rawValue),
                entry(
                    caseID: "caseB2", attempt: "b1", sufficiency: "clear", target: other.rawValue),
                entry(
                    caseID: "caseC3", attempt: "c1", sufficiency: "ambiguous",
                    target: "not-estimable"),
            ])
        )
    }

    /// M1 counts every unit whose output satisfied the frozen expectation, so a correct abstention
    /// counts just as a correct estimate does: the estimate and the `not-estimable` abstention satisfy,
    /// the over-abstention on a `clear` case does not.
    static func m1CountsSatisfiedActions() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil else { return false }
        return metric(result.summary, "M1") == "2/3"
            && metric(result.summary, "M1_NUMERATOR") == "2"
            && metric(result.summary, "M1_DENOMINATOR") == "3"
    }

    /// M2 (correct clear-subset style) and M3 (clear-subset coverage) differ here on purpose: one clear
    /// case is estimated correctly, the other abstains, so both are 1/2 over the same denominator.
    static func m2M3ClearSubset() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil else { return false }
        return metric(result.summary, "M2") == "1/2"
            && metric(result.summary, "M3") == "1/2"
            && metric(result.summary, "M2_DENOMINATOR") == "2"
    }

    /// A clear case that is estimated with the *wrong* label must never count as correct: M3 (coverage)
    /// sees both estimates while M2 (correct style) sees only the matching one. Without this, a predicate
    /// that accepts any estimate would still pass every other metric check.
    static func m2ExcludesWrongLabelEstimate() -> Bool {
        let fixture = StyleFixtureRunSelfCheck.fixture([
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseA1", attempt: "a1",
                window: StyleFixtureRunSelfCheck.formalWindow()),
            StyleFixtureRunSelfCheck.unit(
                caseID: "caseB2", attempt: "b1", stratum: "S2",
                window: StyleFixtureRunSelfCheck.formalWindow()),
        ])
        guard let outcomes = outcomes(fixture), outcomes.count == 2,
            case let .estimate(label, _) = outcomes[0],
            case let .estimate(second, _) = outcomes[1],
            second == label
        else { return false }
        let wrong = StyleLabel.allCases.first { $0 != label } ?? .neutral
        let result = measure(
            fixture,
            labels([
                entry(sufficiency: "clear", target: label.rawValue),
                entry(
                    caseID: "caseB2", attempt: "b1", sufficiency: "clear", target: wrong.rawValue),
            ]))
        guard result.stop == nil else { return false }
        return metric(result.summary, "M1") == "1/2"
            && metric(result.summary, "M2") == "1/2"
            && metric(result.summary, "M3") == "2/2"
            && metric(result.summary, "M5") == "0/2"
    }

    /// M4 over the `not-estimable` subset, M5 as over-abstention inside the clear subset.
    static func m4M5NonClearAndOverAbstention() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil else { return false }
        return metric(result.summary, "M4") == "1/1"
            && metric(result.summary, "M5") == "1/2"
    }

    /// With no `clear` case the clear-subset metrics must read `N/A`, never `0%` or `100%`.
    static func ratioIsNAWhenDenominatorZero() -> Bool {
        let result = measure(
            threeCaseFixture(),
            labels([
                entry(sufficiency: "ambiguous", target: "not-estimable"),
                entry(
                    caseID: "caseB2", attempt: "b1", sufficiency: "ambiguous",
                    target: "not-estimable"),
                entry(
                    caseID: "caseC3", attempt: "c1", sufficiency: "insufficient",
                    target: "not-estimable"),
            ]))
        guard result.stop == nil else { return false }
        return metric(result.summary, "M2") == "N/A"
            && metric(result.summary, "M3") == "N/A"
            && metric(result.summary, "M5") == "N/A"
            && metric(result.summary, "M2_DENOMINATOR") == "0"
            && metric(result.summary, "M4") == "2/3"
    }

    /// Every M6 row has all ten output columns plus its coverage, and each case lands in the column of
    /// what the runner actually did: the estimated style, an `abstain`, or a terminal state.
    static func m6ConfusionColumnsCoverTerminals() -> Bool {
        guard let scored = scoredFixture(), let outcome = outcomes(scored.fixture)?.first,
            case let .estimate(label, _) = outcome,
            let other = StyleLabel.allCases.first(where: { $0 != label })
        else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil,
            let estimated = m6Row(result.summary, row: label.rawValue),
            let overAbstained = m6Row(result.summary, row: other.rawValue),
            let notEstimable = m6Row(result.summary, row: "not-estimable")
        else { return false }
        return estimated.count == Phase1Measure.confusionColumns.count + 1
            && estimated[label.rawValue] == 1
            && estimated["coverage"] == 1
            && overAbstained["abstain"] == 1
            && overAbstained["coverage"] == 1
            && notEstimable["abstain"] == 1
            && notEstimable["coverage"] == 1
            && Phase1Measure.confusionColumns.contains("not-run")
            && Phase1Measure.confusionColumns.contains("missing")
    }

    static func m7StratumLanguageCells() -> Bool {
        let result = measure(
            threeCaseFixture(),
            labels([
                entry(),
                entry(caseID: "caseB2", attempt: "b1"),
                entry(caseID: "caseC3", attempt: "c1"),
            ]))
        guard result.stop == nil else { return false }
        return hasCell(result.summary, stratum: "S1", language: "english", count: 1)
            && hasCell(result.summary, stratum: "S2", language: "english", count: 1)
            && hasCell(result.summary, stratum: "S5", language: "english", count: 1)
            && hasCell(result.summary, stratum: "S8", language: "chinese", count: 0)
    }

    /// M8 splits abstention reasons by the human sufficiency, so an over-abstention on a `clear` case is
    /// visible beside a correct abstention on an `ambiguous` one.
    static func m8ReasonBySufficiency() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil else { return false }
        return result.summary.contains {
            $0 == "PHASE1_M8 reason=single-brief-utterance clear=1 ambiguous=1 insufficient=0"
        }
    }
}

// MARK: - M9, the ledger and the output whitelist

extension StyleMeasureSelfCheck {
    /// The median is the middle value, or the integer mean of the two middle values; an empty sample
    /// has none, so it renders `N/A` instead of zero.
    static func m9MedianOddAndEven() -> Bool {
        Phase1Measure.median([]) == nil
            && Phase1Measure.median([30, 10, 20]) == 20
            && Phase1Measure.median([10, 20, 30, 40]) == 25
    }

    /// Nearest rank with no interpolation, so every reported percentile is a duration that occurred.
    static func m9P95NearestRank() -> Bool {
        let twenty = (1...20).map(UInt64.init)
        return Phase1Measure.p95([7, 1, 3, 5, 2, 4, 6]) == 7
            && Phase1Measure.p95(twenty) == 19
            && Phase1Measure.p95([42]) == 42
            && Phase1Measure.p95([]) == nil
    }

    /// A clock that goes backwards cannot pair dispatch with verification: the unit holds no valid
    /// evidence, is booked `missing`, and the batch stops without reporting M9.
    static func m9ClockRegressionBooksMissing() -> Bool {
        var ticks: [UInt64] = [1_000, 900]
        let clock = Phase1Measure.Clock(now: { ticks.isEmpty ? 900 : ticks.removeFirst() })
        let result = measure(oneUnitFixture(), labels([entry()]), clock: clock)
        guard let report = result.report, let unit = report.units.first else { return false }
        return result.stop?.code == .clockNonMonotonic
            && unit.terminal == .missing
            && unit.microseconds == nil
            && metric(result.summary, "MEASURE") == "STOPPED"
            && metric(result.summary, "M9_VALID") == nil
    }

    /// T7: the terminal counts add up to the planned units, with none missing.
    static func ledgerSumsToPlanned() -> Bool {
        guard let scored = scoredFixture(),
            let report = measure(scored.fixture, scored.labels).report
        else { return false }
        let total = Phase1Measure.Terminal.allCases.reduce(0) { sum, terminal in
            sum + report.units.filter { $0.terminal == terminal }.count
        }
        return report.ledgerHolds && report.planned == 3 && total == report.planned
    }

    /// A repeated `(case_id, attempt_id)` breaks the ledger, and a broken ledger reports no metrics.
    static func ledgerBrokenOnDuplicateUnit() -> Bool {
        let report = Phase1Measure.Report(
            planned: 2,
            units: [dummyUnit(index: 1), dummyUnit(index: 2)],
            stop: nil)
        let summary = Phase1Measure.render(report)
        return report.duplicates == 1
            && !report.ledgerHolds
            && metric(summary, "LEDGER") == "BROKEN"
            && metric(summary, "LEDGER_DUPLICATES") == "1"
            && metric(summary, "MEASURE") == "BROKEN"
            && metric(summary, "M1") == nil
    }

    static func dummyUnit(
        index: Int, caseID: String = "caseA1", attempt: String = "a1"
    ) -> Phase1Measure.UnitMeasure {
        Phase1Measure.UnitMeasure(
            index: index, caseID: caseID, attemptID: attempt, revision: "r1", stratum: "S1",
            language: .english, terminal: .abstain, expected: .abstain, target: .notEstimable,
            humanSufficiency: .ambiguous, label: nil, sufficiency: nil, reason: nil, cues: [],
            microseconds: nil)
    }

    static func measureLineCarriesNoFixtureText() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let result = measure(scored.fixture, scored.labels)
        guard result.stop == nil, !result.lines.isEmpty else { return false }
        let texts = StyleFixtureRunSelfCheck.formalWindow() + briefWindow
        return result.lines.allSatisfy { line in !texts.contains { line.contains($0) } }
    }

    /// An extra key is refused even when every other token is on the whitelist.
    static func measureLineWhitelistRejectsExtraKey() -> Bool {
        guard let scored = scoredFixture(),
            let line = measure(scored.fixture, scored.labels).lines.first
        else { return false }
        let texts = StyleFixtureRunSelfCheck.formalWindow()
        let ids: Set<String> = ["T1", "T2"]
        return Phase1Measure.isWhitelisted(line, texts: texts, interviewerIDs: ids, cues: [])
            && !Phase1Measure.isWhitelisted(
                line + " annotator=a", texts: texts, interviewerIDs: ids, cues: [])
    }

    static func summaryLinesPassWhitelist() -> Bool {
        guard let scored = scoredFixture() else { return false }
        let summary = measure(scored.fixture, scored.labels).summary
        return !summary.isEmpty && summary.allSatisfy(Phase1Measure.isAllowedSummaryLine)
    }
}

// MARK: - Command line

extension StyleMeasureSelfCheck {
    /// Both paths are required: a fixture without a label file cannot be measured.
    static func cliMeasureRequiresLabels() -> Bool {
        Phase1ShadowMain.MeasureArguments(arguments: ["--measure-fixture", "f.json"])?.malformed
            == true
    }

    /// A repeated `--labels` must not silently swap the frozen label file; the first one is kept.
    static func cliMeasureRejectsDuplicateLabels() -> Bool {
        let parsed = Phase1ShadowMain.MeasureArguments(arguments: [
            "--measure-fixture", "f.json", "--labels", "a.json", "--labels", "b.json",
        ])
        guard let parsed else { return false }
        return parsed.malformed && parsed.fixturePath == "f.json" && parsed.labelPath == "a.json"
    }
}
