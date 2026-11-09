import Foundation

/// In-memory checks for the read-only fixture run mode.
///
/// Every input below is a JSON string held in memory: no fixture file, no fixture directory, no run
/// data and no report, so this check writes nothing to disk and creates nothing. The strings are
/// parser and validator inputs, not evaluation cases: like the 28 self-check windows they are
/// excluded from the evaluation set and must not be reused, reordered or parameterised into it.
enum StyleFixtureRunSelfCheck {
    /// The declared number of checks. `Phase1ShadowMain` reconciles it with the number that ran, so a
    /// check cannot be dropped silently.
    static let checkCount = 34

    /// Ordered checks over the reader, the validator, the runner and the record whitelist.
    static func all() -> [(name: String, pass: Bool)] {
        let results: [(name: String, pass: Bool)] = [
            ("decode-valid-minimal", decodeValidMinimal()),
            ("decode-valid-three-strata", decodeValidThreeStrata()),
            ("record-one-per-unit", recordOnePerUnit()),
            ("record-uses-tail-limit", recordUsesTailLimit()),
            ("record-carries-no-fixture-text", recordCarriesNoFixtureText()),
            ("ledger-holds", ledgerHolds()),
            ("stop-not-json", stopNotJSON()),
            ("stop-root-not-object", stopRootNotObject()),
            ("stop-unknown-root-field", stopUnknownRootField()),
            ("stop-unknown-unit-field", stopUnknownUnitField()),
            ("stop-unknown-line-field", stopUnknownLineField()),
            ("stop-missing-field", stopMissingField()),
            ("stop-type-mismatch-on-phone", stopTypeMismatchOnPhone()),
            ("stop-version-unsupported", stopVersionUnsupported()),
            ("stop-units-empty", stopUnitsEmpty()),
            ("stop-unit-count-mismatch", stopUnitCountMismatch()),
            ("stop-non-opaque-case-id", stopNonOpaqueCaseID()),
            ("stop-unknown-stratum", stopUnknownStratum()),
            ("stop-unknown-language", stopUnknownLanguage()),
            ("stop-phone-not-authorized", stopPhoneNotAuthorized()),
            ("stop-duplicate-case-attempt", stopDuplicateCaseAttempt()),
            ("stop-duplicate-line-id", stopDuplicateLineID()),
            ("stop-blank-text", stopBlankText()),
            ("stop-trigger-not-in-window", stopTriggerNotInWindow()),
            ("stop-window-rejected-keeps-earlier-records", stopWindowRejectedKeepsEarlierRecords()),
            ("whitelist-rejects-extra-field", whitelistRejectsExtraField()),
            ("whitelist-rejects-leaked-text", whitelistRejectsLeakedText()),
            ("whitelist-rejects-foreign-cue-id", whitelistRejectsForeignCueID()),
            ("whitelist-accepts-estimator-record", whitelistAcceptsEstimatorRecord()),
            ("stop-unsafe-root-field-not-echoed", stopUnsafeRootFieldNotEchoed()),
            ("stop-unsafe-unit-field-not-echoed", stopUnsafeUnitFieldNotEchoed()),
            ("cli-accepts-options-once", cliAcceptsOptionsOnce()),
            ("cli-rejects-duplicate-expect-units", cliRejectsDuplicateExpectUnits()),
            ("cli-rejects-duplicate-run-fixture", cliRejectsDuplicateRunFixture()),
        ]
        return results
    }

    // MARK: - Helpers

    static func decode(_ json: String) -> Phase1FixtureRun.ShadowFixture? {
        try? Phase1FixtureRun.decode(Data(json.utf8))
    }

    /// The stop a fixture produces, or `nil` when it is accepted. The thrown stop is reported as it
    /// is, so a check names the real code rather than a generic one.
    static func stop(_ json: String, expectUnits: Int? = nil) -> Phase1FixtureRun.Stop? {
        do {
            let fixture = try Phase1FixtureRun.decode(Data(json.utf8))
            try Phase1FixtureRun.validate(fixture, expectUnits: expectUnits)
            return nil
        } catch let error as Phase1FixtureRun.Stop {
            return error
        } catch {
            return Phase1FixtureRun.Stop(code: .fixtureTypeMismatch)
        }
    }

    static func matches(_ json: String, _ code: Phase1FixtureRun.StopCode) -> Bool {
        stop(json)?.code == code
    }

    /// Records emitted up to the point a run stops, plus that stop.
    static func partialRun(_ json: String) -> (records: [String], stop: Phase1FixtureRun.Stop?) {
        let fixture: Phase1FixtureRun.ShadowFixture
        do {
            fixture = try Phase1FixtureRun.decode(Data(json.utf8))
        } catch let error as Phase1FixtureRun.Stop {
            return ([], error)
        } catch {
            return ([], Phase1FixtureRun.Stop(code: .fixtureTypeMismatch))
        }
        var records: [String] = []
        do {
            _ = try Phase1FixtureRun.run(fixture) { records.append($0) }
            return (records, nil)
        } catch let error as Phase1FixtureRun.Stop {
            return (records, error)
        } catch {
            return (records, Phase1FixtureRun.Stop(code: .fixtureTypeMismatch))
        }
    }

    // MARK: - JSON builders

    static func line(_ id: String, _ speaker: String, _ text: String) -> String {
        "{\"line_id\": \"\(id)\", \"speaker\": \"\(speaker)\", \"text\": \"\(text)\"}"
    }

    static func unit(
        caseID: String = "caseA1",
        attempt: String = "a1",
        stratum: String = "S1",
        language: String = "english",
        phone: String = "false",
        trigger: String = "T1",
        extraFields: String = "",
        window: [String]
    ) -> String {
        """
        {"case_id": "\(caseID)", "attempt_id": "\(attempt)", "stratum": "\(stratum)", \
        "language": "\(language)", "phone": \(phone), "trigger_line_id": "\(trigger)"\(extraFields), \
        "window": [\(window.joined(separator: ", "))]}
        """
    }

    static func fixture(
        _ units: [String],
        revision: String = "r1",
        version: String = "phase1-shadow-fixture-v1"
    ) -> String {
        """
        {"fixture_version": "\(version)", "revision": "\(revision)", \
        "units": [\(units.joined(separator: ", "))]}
        """
    }

    // MARK: - Accepted fixtures

    /// Three new synthetic units, one per register. These are reader inputs, not evaluation cases.
    static func threeUnitFixture() -> String {
        let brief = [
            line("Y1", "You", "I ran the vendor review."),
            line("T1", "Them", "Why?"),
            line("T2", "Them", "How so?"),
        ]
        let chinese = [
            line("Y1", "You", "我们当时重新排了优先级。"),
            line("T1", "Them", "为什么？"),
            line("T2", "Them", "然后呢？"),
        ]
        return fixture([
            unit(window: formalWindow()),
            unit(caseID: "caseB2", stratum: "S2", window: brief),
            unit(caseID: "caseC3", stratum: "S3", language: "chinese", window: chinese),
        ])
    }

    static func formalWindow() -> [String] {
        [
            line("Y1", "You", "I led the regional rollout last quarter."),
            line("T1", "Them", "Would you walk me through that rollout sequence please?"),
            line("T2", "Them", "Could you describe the trade-offs you accepted?"),
        ]
    }

    // MARK: - Accepted fixtures and emitted records

    static func decodeValidMinimal() -> Bool {
        stop(fixture([unit(window: formalWindow())])) == nil
    }

    static func decodeValidThreeStrata() -> Bool {
        stop(threeUnitFixture()) == nil
    }

    static func recordOnePerUnit() -> Bool {
        let (records, failure) = partialRun(threeUnitFixture())
        return failure == nil && records.count == 3
            && records.allSatisfy { $0.hasPrefix("PHASE1_UNIT ") }
    }

    /// A ten-line window is trimmed by the frozen rule instead of being trusted as given.
    static func recordUsesTailLimit() -> Bool {
        var window: [String] = []
        for index in 1...5 {
            window.append(line("Z\(index)", "You", "answer number \(index)"))
            window.append(line("Q\(index)", "Them", "question number \(index) please?"))
        }
        let json = fixture([
            unit(caseID: "caseTail", trigger: "Q5", window: window),
        ])
        let (records, failure) = partialRun(json)
        guard failure == nil, records.count == 1 else { return false }
        // Z1 and Q1 fall outside the last eight lines, so nothing may name them.
        return records[0].contains("window=\(StyleRules.windowLimit)")
            && records[0].contains("trigger=Q5")
            && !records[0].contains("Z1")
            && !records[0].contains("[Q1")
    }

    static func recordCarriesNoFixtureText() -> Bool {
        let texts = [
            "I led the regional rollout last quarter.",
            "Would you walk me through that rollout sequence please?",
            "Could you describe the trade-offs you accepted?",
            "I ran the vendor review.",
            "Why?",
            "How so?",
        ]
        let (records, failure) = partialRun(threeUnitFixture())
        guard failure == nil else { return false }
        return records.allSatisfy { record in
            !texts.contains { record.contains($0) }
        }
    }

    static func ledgerHolds() -> Bool {
        guard let fixture = decode(threeUnitFixture()) else { return false }
        guard let summary = try? Phase1FixtureRun.run(fixture, emit: { _ in }) else { return false }
        return summary.declared == 3 && summary.emitted == 3 && summary.ledgerHolds
            && summary.estimates + summary.abstains == summary.emitted
            && summary.render().contains("PHASE1_RUN_LEDGER=OK")
    }


    // MARK: - Stops on the file itself

    static func stopNotJSON() -> Bool {
        matches("phase1-shadow-fixture-v1", .fixtureNotJSON)
    }

    static func stopRootNotObject() -> Bool {
        matches("[]", .fixtureRootNotObject)
    }

    static func stopUnknownRootField() -> Bool {
        let json = """
            {"fixture_version": "phase1-shadow-fixture-v1", "revision": "r1", "units": [], \
            "notes": "x"}
            """
        return matches(json, .fixtureUnknownField) && stop(json)?.field == "notes"
    }

    static func stopUnknownUnitField() -> Bool {
        let json = """
            {"fixture_version": "phase1-shadow-fixture-v1", "revision": "r1", "units": [\
            {"case_id": "caseA1", "attempt_id": "a1", "stratum": "S1", "language": "english", \
            "phone": false, "trigger_line_id": "T1", "label": "formal", \
            "window": [{"line_id": "T1", "speaker": "Them", "text": "Why?"}]}]}
            """
        return matches(json, .fixtureUnknownField) && stop(json)?.field == "units[0].label"
    }

    static func stopUnknownLineField() -> Bool {
        let json = """
            {"fixture_version": "phase1-shadow-fixture-v1", "revision": "r1", "units": [\
            {"case_id": "caseA1", "attempt_id": "a1", "stratum": "S1", "language": "english", \
            "phone": false, "trigger_line_id": "T1", \
            "window": [{"line_id": "T1", "speaker": "Them", "text": "Why?", "at_ms": 3}]}]}
            """
        return matches(json, .fixtureUnknownField)
            && stop(json)?.field == "units[0].window[0].at_ms"
    }

    static func stopMissingField() -> Bool {
        let json = """
            {"fixture_version": "phase1-shadow-fixture-v1", \
            "units": [{"case_id": "caseA1", "attempt_id": "a1", "stratum": "S1", \
            "language": "english", "phone": false, "trigger_line_id": "T1", \
            "window": [{"line_id": "T1", "speaker": "Them", "text": "Why?"}]}]}
            """
        return matches(json, .fixtureMissingField) && stop(json)?.field == "revision"
    }

    /// A quoted boolean is a schema fault, not something to coerce: `phone` must be JSON `false`.
    static func stopTypeMismatchOnPhone() -> Bool {
        let json = fixture([unit(phone: "\"false\"", window: formalWindow())])
        return matches(json, .fixtureTypeMismatch) && stop(json)?.field == "units[0].phone"
    }

    static func stopVersionUnsupported() -> Bool {
        matches(
            fixture([unit(window: formalWindow())], version: "phase1-shadow-fixture-v2"),
            .fixtureVersionUnsupported)
    }

    static func stopUnitsEmpty() -> Bool {
        matches(fixture([]), .fixtureUnitsEmpty)
    }

    static func stopUnitCountMismatch() -> Bool {
        stop(fixture([unit(window: formalWindow())]), expectUnits: 32)?.code
            == .fixtureUnitCountMismatch
    }

    // MARK: - Stops on a unit

    static func stopNonOpaqueCaseID() -> Bool {
        let json = fixture([unit(caseID: "case/1", window: formalWindow())])
        return matches(json, .unitNonOpaqueID) && stop(json)?.field == "units[0].case_id"
    }

    static func stopUnknownStratum() -> Bool {
        matches(fixture([unit(stratum: "S9", window: formalWindow())]), .unitUnknownStratum)
    }

    static func stopUnknownLanguage() -> Bool {
        matches(fixture([unit(language: "french", window: formalWindow())]), .unitUnknownLanguage)
    }

    /// `phone = true` is an unapproved condition, so the fixture stops rather than being coerced.
    static func stopPhoneNotAuthorized() -> Bool {
        matches(fixture([unit(phone: "true", window: formalWindow())]), .unitPhoneNotAuthorized)
    }

    static func stopDuplicateCaseAttempt() -> Bool {
        let json = fixture([unit(window: formalWindow()), unit(window: formalWindow())])
        return matches(json, .unitDuplicateCaseAttempt) && stop(json)?.unitIndex == 2
    }

    static func stopDuplicateLineID() -> Bool {
        let window = [
            line("T1", "Them", "Why?"),
            line("T1", "Them", "How so?"),
        ]
        return matches(fixture([unit(window: window)]), .unitDuplicateLineID)
    }

    static func stopBlankText() -> Bool {
        let window = [line("T1", "Them", "   ")]
        return matches(fixture([unit(window: window)]), .unitBlankText)
    }

    /// The trigger line must survive the frozen tail trim, or the unit names a line the rules never
    /// see.
    static func stopTriggerNotInWindow() -> Bool {
        let (records, failure) = partialRun(fixture([unit(trigger: "T9", window: formalWindow())]))
        return records.isEmpty && failure?.code == .unitTriggerNotInWindow
    }


    /// A structurally valid unit the estimator rejects is reported as a fixture/window defect at the
    /// unit that caused it, and the records already emitted stay visible.
    static func stopWindowRejectedKeepsEarlierRecords() -> Bool {
        let mismatched = [
            line("Y1", "You", "我们当时重新排了优先级。"),
            line("T1", "Them", "为什么？"),
        ]
        let json = fixture([
            unit(window: formalWindow()),
            unit(caseID: "caseB2", stratum: "S2", window: mismatched),
        ])
        let (records, failure) = partialRun(json)
        return records.count == 1
            && failure?.code == .unitWindowRejected
            && failure?.unitIndex == 2
            && failure?.estimatorReason == .conditionMismatch
    }

    // MARK: - Record whitelist

    static func windowAndOutcome(_ unit: Phase1FixtureRun.ShadowFixture.Unit)
        -> (window: [ShadowLine], outcome: ShadowStyleOutcome)
    {
        let window = ShadowWindow.tail(
            unit.window.map { ShadowLine(lineID: $0.lineID, speaker: $0.speaker, text: $0.text) })
        let outcome = StyleEstimator.estimate(
            window: window, conditions: ShadowConditions(language: unit.language, phone: unit.phone))
        return (window, outcome)
    }

    static func firstUnit(_ json: String)
        -> (unit: Phase1FixtureRun.ShadowFixture.Unit, revision: String)?
    {
        guard let fixture = decode(json), let unit = fixture.units.first else { return nil }
        return (unit, fixture.revision)
    }

    static func whitelistAcceptsEstimatorRecord() -> Bool {
        guard let (unit, revision) = firstUnit(fixture([unit(window: formalWindow())])) else {
            return false
        }
        let (window, outcome) = windowAndOutcome(unit)
        let record = Phase1FixtureRun.render(
            index: 1, revision: revision, unit: unit, windowCount: window.count, outcome: outcome)
        return Phase1FixtureRun.isWhitelisted(record, unit: unit, window: window, outcome: outcome)
    }

    /// An extra key is refused even when every other token is on the whitelist.
    static func whitelistRejectsExtraField() -> Bool {
        guard let (unit, revision) = firstUnit(fixture([unit(window: formalWindow())])) else {
            return false
        }
        let (window, outcome) = windowAndOutcome(unit)
        let record = Phase1FixtureRun.render(
            index: 1, revision: revision, unit: unit, windowCount: window.count, outcome: outcome)
        let tampered = record + " quote=abc"
        return Phase1FixtureRun.isWhitelisted(record, unit: unit, window: window, outcome: outcome)
            && !Phase1FixtureRun.isWhitelisted(
                tampered, unit: unit, window: window, outcome: outcome)
    }

    /// Fixture text smuggled into a whitelisted key is still refused: the text guard runs on top of
    /// the key vocabulary, so a value cannot become a copy of the input.
    static func whitelistRejectsLeakedText() -> Bool {
        let json = fixture([
            unit(trigger: "T1", window: [line("T1", "Them", "RolloutSequence")]),
        ])
        guard let (unit, revision) = firstUnit(json) else { return false }
        let (window, outcome) = windowAndOutcome(unit)
        let record = Phase1FixtureRun.render(
            index: 1, revision: revision, unit: unit, windowCount: window.count, outcome: outcome)
        let leaked = record.replacingOccurrences(
            of: "trigger=T1", with: "trigger=RolloutSequence")
        return leaked != record
            && Phase1FixtureRun.isWhitelisted(record, unit: unit, window: window, outcome: outcome)
            && !Phase1FixtureRun.isWhitelisted(
                leaked, unit: unit, window: window, outcome: outcome)
    }

    /// A cue may only name interviewer lines of its own window, so a cue pointing at a `You` line is
    /// refused.
    static func whitelistRejectsForeignCueID() -> Bool {
        guard let (unit, revision) = firstUnit(fixture([unit(window: formalWindow())])) else {
            return false
        }
        let (window, _) = windowAndOutcome(unit)
        let foreign = ShadowStyleOutcome.estimate(
            label: .formal, cues: [ShadowCue(code: .formalMarker, lineIDs: ["Y1"])])
        let record = Phase1FixtureRun.render(
            index: 1, revision: revision, unit: unit, windowCount: window.count, outcome: foreign)
        return !Phase1FixtureRun.isWhitelisted(
            record, unit: unit, window: window, outcome: foreign)
    }

    // MARK: - Stop-line safety

    /// An unknown key is fixture input, so it may only be echoed when it is a bounded ASCII token. A
    /// key carrying a space, a newline and non-ASCII text is replaced by the fixed marker: the original
    /// key never appears, and the newline cannot forge a second evidence line.
    static func stopUnsafeRootFieldNotEchoed() -> Bool {
        let json = """
            {"fixture_version": "phase1-shadow-fixture-v1", "revision": "r1", "units": [], \
            "bad key\\nPHASE1_RUN=OK": "x", "笔记": "y"}
            """
        guard let failure = stop(json), failure.code == .fixtureUnknownField else { return false }
        let rendered = failure.render()
        return failure.field == Phase1FixtureRun.Stop.unrecognizedField
            && rendered.hasPrefix("PHASE1_RUN=STOPPED reason=fixture-unknown-field")
            && rendered.contains("field=\(Phase1FixtureRun.Stop.unrecognizedField)")
            && !rendered.contains("bad")
            && !rendered.contains("key")
            && !rendered.contains("笔记")
            && !rendered.contains("PHASE1_RUN=OK")
            && !rendered.contains("\n")
    }

    /// The same rule one level down: a unit's fixed path is kept and only the unsafe key is replaced,
    /// so the location stays reportable without the key reaching the line.
    static func stopUnsafeUnitFieldNotEchoed() -> Bool {
        let json = fixture([
            unit(
                extraFields: ", \"leak key\\nfield=forged\" : 1",
                window: formalWindow()),
        ])
        guard let failure = stop(json), failure.code == .fixtureUnknownField else { return false }
        let rendered = failure.render()
        return failure.field == "units[0].\(Phase1FixtureRun.Stop.unrecognizedField)"
            && rendered.contains("field=units[0].\(Phase1FixtureRun.Stop.unrecognizedField)")
            && !rendered.contains("leak")
            && !rendered.contains("forged")
            && !rendered.contains("\n")
    }

    // MARK: - Command line

    /// The single-occurrence form still parses, so a rejection below is about repetition only.
    static func cliAcceptsOptionsOnce() -> Bool {
        let parsed = Phase1ShadowMain.RunFixtureArguments(arguments: [
            "--run-fixture", "unit.json", "--expect-units", "32",
        ])
        guard let parsed else { return false }
        return !parsed.malformed && parsed.path == "unit.json" && parsed.expectUnits == 32
    }

    /// Two count gates must not resolve to the last value: a one-unit fixture with
    /// `--expect-units 32 --expect-units 1` would otherwise pass a gate it does not meet. The
    /// repetition is malformed and the first value is the one kept.
    static func cliRejectsDuplicateExpectUnits() -> Bool {
        let parsed = Phase1ShadowMain.RunFixtureArguments(arguments: [
            "--run-fixture", "unit.json", "--expect-units", "32", "--expect-units", "1",
        ])
        guard let parsed else { return false }
        return parsed.malformed && parsed.expectUnits == 32 && parsed.path == "unit.json"
    }

    /// Two paths must not silently swap the approved file: the repetition is malformed and the first
    /// path is the one kept.
    static func cliRejectsDuplicateRunFixture() -> Bool {
        let parsed = Phase1ShadowMain.RunFixtureArguments(arguments: [
            "--run-fixture", "first.json", "--run-fixture", "second.json",
        ])
        guard let parsed else { return false }
        return parsed.malformed && parsed.path == "first.json" && parsed.expectUnits == nil
    }
}
