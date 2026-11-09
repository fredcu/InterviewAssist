import Foundation

/// Read-only fixture run mode for the Phase 1 Shadow prototype.
///
/// This file adds a *runner*, not a rule: `StyleRules`, `StyleEstimator`, `StyleEstimate` and
/// `StyleShadowSelfCheck` are untouched, so the frozen candidate behaviour is unchanged. The runner
/// does exactly three things:
///
/// 1. reads one fixture file, and only that one path, read-only;
/// 2. hands each unit's window to the unchanged estimator under the conditions the fixture declares;
/// 3. prints one machine-comparable record per unit on stdout.
///
/// It writes no file, creates no directory, opens no socket, calls no model, reads no profile, no
/// history, no reply card, no credential and no config, and it never echoes fixture text: a record
/// carries opaque ids, enum names, counts and cue codes only. A stop names a code, a unit index and a
/// schema key path for the same reason.
///
/// The fixture schema is provisional. It is stated here so the code and the plan can be compared, but
/// no fixture may be created for the evaluation until the owner approves the field set, the content
/// and the run controls (preregistration, “剩余待决与下一门”).
enum Phase1FixtureRun {
    /// The only `fixture_version` this runner accepts. Bumping it is a contract change, not a tweak.
    static let fixtureVersion = "phase1-shadow-fixture-v1"

    /// The eight mutually exclusive primary strata of the frozen plan.
    static let approvedStrata = ["S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8"]

    // MARK: - Model

    /// One frozen synthetic unit: identity, its single primary stratum, the condition tags and the
    /// window as committed. `window` may be longer than the frozen window limit; the runner applies
    /// the same `ShadowWindow.tail` rule the prototype uses instead of trusting the fixture.
    struct ShadowFixture {
        struct Line: Equatable {
            let lineID: String
            let speaker: ShadowSpeaker
            let text: String
        }

        struct Unit: Equatable {
            let caseID: String
            let attemptID: String
            let stratum: String
            let language: ShadowLanguage
            let phone: Bool
            let triggerLineID: String
            let window: [Line]
        }

        let version: String
        let revision: String
        let units: [Unit]
    }

    /// What a run produced. `declared` is the fixture's unit count, `emitted` the number of records
    /// that reached stdout; they must agree or the ledger is broken.
    struct RunSummary {
        let declared: Int
        let emitted: Int
        let estimates: Int
        let abstains: Int

        var ledgerHolds: Bool { declared == emitted }

        /// The closing lines. They restate counts only, so a stopped or a complete run stays
        /// comparable field by field.
        func render() -> [String] {
            [
                "PHASE1_RUN_DECLARED=\(declared)",
                "PHASE1_RUN_UNITS=\(emitted)",
                "PHASE1_RUN_ESTIMATE=\(estimates)",
                "PHASE1_RUN_ABSTAIN=\(abstains)",
                "PHASE1_RUN_LEDGER=\(ledgerHolds ? "OK" : "BROKEN")",
                "PHASE1_RUN=\(ledgerHolds ? "OK" : "STOPPED")",
            ]
        }
    }


    // MARK: - Stop codes

    /// Every stop the runner can report. The vocabulary is closed and carries no message field, so a
    /// stopped run cannot smuggle a fixture value or a quotation into its own evidence.
    enum StopCode: String {
        // The file itself cannot be used. Nothing was estimated and nothing was emitted.
        case fixtureUnreadable = "fixture-unreadable"
        case fixtureNotJSON = "fixture-not-json"
        case fixtureRootNotObject = "fixture-root-not-object"
        case fixtureUnknownField = "fixture-unknown-field"
        case fixtureMissingField = "fixture-missing-field"
        case fixtureTypeMismatch = "fixture-type-mismatch"
        case fixtureVersionUnsupported = "fixture-version-unsupported"
        case fixtureUnitsEmpty = "fixture-units-empty"
        case fixtureUnitCountMismatch = "fixture-unit-count-mismatch"
        /// A JSON object repeats a member name. `JSONSerialization` keeps only the last one, so the raw
        /// text is refused instead of resolving which of the two the author meant.
        case fixtureDuplicateField = "fixture-duplicate-field"
        // The fixture is well-formed but a unit breaks a frozen rule.
        case unitNonOpaqueID = "unit-non-opaque-id"
        case unitUnknownStratum = "unit-unknown-stratum"
        case unitUnknownLanguage = "unit-unknown-language"
        case unitPhoneNotAuthorized = "unit-phone-not-authorized"
        case unitDuplicateCaseAttempt = "unit-duplicate-case-attempt"
        case unitDuplicateLineID = "unit-duplicate-line-id"
        case unitBlankText = "unit-blank-text"
        case unitTriggerNotInWindow = "unit-trigger-not-in-window"
        /// The estimator rejected a structurally valid unit. On synthetic input that is a fixture or
        /// window-construction defect, not a candidate failure (preregistration, “停止条件”).
        case unitWindowRejected = "unit-window-rejected"
        /// A record would have carried something outside the whitelist. The batch stops and the
        /// offending unit is not printed.
        case recordNotWhitelisted = "record-not-whitelisted"

        // The label manifest cannot be used, or it does not reconcile with the fixture. Only the
        // offline measurement entry reads labels, so the single-fixture runner can never report these.
        case labelUnreadable = "label-unreadable"
        case labelNotJSON = "label-not-json"
        case labelRootNotObject = "label-root-not-object"
        case labelUnknownField = "label-unknown-field"
        case labelMissingField = "label-missing-field"
        case labelTypeMismatch = "label-type-mismatch"
        case labelVersionUnsupported = "label-version-unsupported"
        case labelEntriesEmpty = "label-entries-empty"
        case labelNonOpaqueID = "label-non-opaque-id"
        case labelUnknownStatus = "label-unknown-status"
        /// An adjudication is still open. The frozen plan forbids starting a run with `unresolved`
        /// cases, so this stops before any unit is estimated.
        case labelUnresolved = "label-unresolved"
        case labelUnknownSufficiency = "label-unknown-sufficiency"
        case labelUnknownTargetStyle = "label-unknown-target-style"
        /// `clear` without one of the four styles, or `ambiguous`/`insufficient` with one.
        case labelTargetInconsistent = "label-target-inconsistent"
        case labelDuplicateEntry = "label-duplicate-entry"
        /// A fixture unit has no label. The frozen plan requires a one-to-one frozen label file.
        case labelMissingEntry = "label-missing-entry"
        /// A label names a `(case_id, attempt_id)` the fixture does not plan.
        case labelExtraEntry = "label-extra-entry"
        /// A JSON object in the manifest repeats a member name; the fixture's twin is
        /// `fixture-duplicate-field`.
        case labelDuplicateField = "label-duplicate-field"
        /// The manifest was frozen against a different fixture revision than the one being measured.
        /// Reusing the same ids for new material would silently pair old labels with new fixtures.
        case labelRevisionMismatch = "label-revision-mismatch"
        /// The monotonic clock went backwards, so dispatch and verification cannot be paired.
        case clockNonMonotonic = "clock-non-monotonic"

        /// Fixture defects exit `3` because no evidence was produced; a whitelist violation exits `1`
        /// because the batch had already started emitting.
        var exitCode: Int32 {
            self == .recordNotWhitelisted ? 1 : 3
        }
    }

    /// A stop: code, optional unit index and schema key path. Never a fixture value.
    struct Stop: Error, Equatable {
        /// The marker printed in place of a key path that cannot be rendered safely.
        static let unrecognizedField = "unrecognized"

        /// The longest key path rendered verbatim. The schema's own paths are far shorter; the bound
        /// exists so a fixture cannot pad a stop line with a long key.
        static let maximalFieldLength = 64

        /// The only characters a rendered key path may contain: ASCII letters, digits, `_`, `.`, `[`,
        /// `]` and `-`. Every schema path the runner builds is inside this set.
        private static let renderableFieldCharacters: Set<Character> = Set(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.[]-")

        /// A JSON key comes from the fixture, so it is only echoed when it is a bounded ASCII token.
        /// Anything else — a space, a newline, a quote, a non-ASCII character — would let an unknown
        /// key write itself into the stop line and forge a second line, so it is refused.
        static func isRenderableField(_ field: String) -> Bool {
            guard !field.isEmpty, field.count <= maximalFieldLength else { return false }
            return field.allSatisfy { $0.isASCII && renderableFieldCharacters.contains($0) }
        }

        /// The field as it may be printed: itself when it is renderable, the fixed marker otherwise.
        static func safeField(_ field: String) -> String {
            isRenderableField(field) ? field : unrecognizedField
        }

        let code: StopCode
        var unitIndex: Int? = nil
        var field: String? = nil
        var estimatorReason: ShadowReason? = nil

        /// Normalises the key path at the single point every stop is built, so neither the in-memory
        /// stop nor the rendered line can carry a fixture key the schema rules do not allow.
        init(
            code: StopCode,
            unitIndex: Int? = nil,
            field: String? = nil,
            estimatorReason: ShadowReason? = nil
        ) {
            self.code = code
            self.unitIndex = unitIndex
            self.field = field.map(Stop.safeField)
            self.estimatorReason = estimatorReason
        }

        func render() -> String {
            var tokens = ["PHASE1_RUN=STOPPED", "reason=\(code.rawValue)"]
            if let unitIndex { tokens.append("unit=\(unitIndex)") }
            if let field { tokens.append("field=\(field)") }
            if let estimatorReason { tokens.append("estimator=\(estimatorReason.rawValue)") }
            return tokens.joined(separator: " ")
        }
    }

    // MARK: - Schema

    /// The exact key set at each level. A key that is not listed here is a schema violation rather
    /// than something to ignore, so a fixture cannot carry a field that no rule accounts for.
    static let rootKeys: Set<String> = ["fixture_version", "revision", "units"]
    static let unitKeys: Set<String> = [
        "case_id", "attempt_id", "stratum", "language", "phone", "trigger_line_id", "window",
    ]
    static let lineKeys: Set<String> = ["line_id", "speaker", "text"]

    /// Coding shapes for the typed pass. `stratum`, `language` and `speaker` stay `String` here so an
    /// unknown tag is reported as a named schema fault instead of an opaque decode error.
    private struct FixtureDTO: Decodable {
        struct Line: Decodable {
            let lineID: String
            let speaker: String
            let text: String

            enum CodingKeys: String, CodingKey {
                case lineID = "line_id"
                case speaker
                case text
            }
        }

        struct Unit: Decodable {
            let caseID: String
            let attemptID: String
            let stratum: String
            let language: String
            let phone: Bool
            let triggerLineID: String
            let window: [Line]

            enum CodingKeys: String, CodingKey {
                case caseID = "case_id"
                case attemptID = "attempt_id"
                case stratum
                case language
                case phone
                case triggerLineID = "trigger_line_id"
                case window
            }
        }

        let fixtureVersion: String
        let revision: String
        let units: [Unit]

        enum CodingKeys: String, CodingKey {
            case fixtureVersion = "fixture_version"
            case revision
            case units
        }
    }


    // MARK: - Read-only load

    /// Reads exactly one path, read-only, and never recurses into a directory. The path is the
    /// caller's approved local path; the runner does not choose it and does not create anything.
    static func load(fromFileAt path: String) throws -> ShadowFixture {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: []) else {
            throw Stop(code: .fixtureUnreadable)
        }
        return try decode(data)
    }

    /// Pure decode: schema keys, then types, then the semantic rules the frozen plan states.
    static func decode(_ data: Data) throws -> ShadowFixture {
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw Stop(code: .fixtureNotJSON)
        }
        guard let root = object as? [String: Any] else {
            throw Stop(code: .fixtureRootNotObject)
        }

        // `JSONSerialization` collapses a repeated member — the last one wins — so `{"phone": false,
        // "phone": true}` would be validated as a single value and the other would vanish. The raw text
        // is scanned before any value is used: a repeat is a schema fault, not a preference to resolve.
        if let repeated = Phase1JSONScan.repeatedMemberPath(data) {
            throw Stop(
                code: .fixtureDuplicateField, field: repeated.isEmpty ? nil : repeated)
        }

        // Unknown keys are reported before types, so a typo shows up as a named field instead of as
        // a silent default. The walk only descends where the JSON shape allows it: anything else is
        // left to the typed pass, which names the same path.
        try checkKeys(root, allowed: rootKeys, path: nil)
        if let rawUnits = root["units"] as? [Any] {
            for (offset, element) in rawUnits.enumerated() {
                guard let unit = element as? [String: Any] else { continue }
                try checkKeys(unit, allowed: unitKeys, path: "units[\(offset)]")
                guard let rawWindow = unit["window"] as? [Any] else { continue }
                for (lineOffset, lineElement) in rawWindow.enumerated() {
                    guard let line = lineElement as? [String: Any] else { continue }
                    try checkKeys(
                        line, allowed: lineKeys, path: "units[\(offset)].window[\(lineOffset)]")
                }
            }
        }

        let dto = try typed(root: root)

        var units: [ShadowFixture.Unit] = []
        for (offset, unit) in dto.units.enumerated() {
            let index = offset + 1
            let base = "units[\(offset)]"

            guard isOpaque(unit.caseID) else {
                throw Stop(code: .unitNonOpaqueID, unitIndex: index, field: "\(base).case_id")
            }
            guard isOpaque(unit.attemptID) else {
                throw Stop(code: .unitNonOpaqueID, unitIndex: index, field: "\(base).attempt_id")
            }
            guard approvedStrata.contains(unit.stratum) else {
                throw Stop(code: .unitUnknownStratum, unitIndex: index, field: "\(base).stratum")
            }
            guard let language = ShadowLanguage(rawValue: unit.language) else {
                throw Stop(code: .unitUnknownLanguage, unitIndex: index, field: "\(base).language")
            }
            // The plan fixes `phone = false` for this evaluation. Any other value is an unapproved
            // condition, so it stops the fixture instead of being coerced.
            guard unit.phone == false else {
                throw Stop(code: .unitPhoneNotAuthorized, unitIndex: index, field: "\(base).phone")
            }
            guard isOpaque(unit.triggerLineID) else {
                throw Stop(
                    code: .unitNonOpaqueID, unitIndex: index, field: "\(base).trigger_line_id")
            }

            var seenLineIDs = Set<String>()
            var lines: [ShadowFixture.Line] = []
            for (lineOffset, line) in unit.window.enumerated() {
                let linePath = "\(base).window[\(lineOffset)]"
                guard isOpaque(line.lineID) else {
                    throw Stop(
                        code: .unitNonOpaqueID, unitIndex: index, field: "\(linePath).line_id")
                }
                guard seenLineIDs.insert(line.lineID).inserted else {
                    throw Stop(
                        code: .unitDuplicateLineID, unitIndex: index, field: "\(linePath).line_id")
                }
                guard let speaker = ShadowSpeaker(rawValue: line.speaker) else {
                    throw Stop(
                        code: .fixtureTypeMismatch, unitIndex: index, field: "\(linePath).speaker")
                }
                guard !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw Stop(code: .unitBlankText, unitIndex: index, field: "\(linePath).text")
                }
                lines.append(.init(lineID: line.lineID, speaker: speaker, text: line.text))
            }

            units.append(
                .init(
                    caseID: unit.caseID,
                    attemptID: unit.attemptID,
                    stratum: unit.stratum,
                    language: language,
                    phone: unit.phone,
                    triggerLineID: unit.triggerLineID,
                    window: lines))
        }

        return ShadowFixture(version: dto.fixtureVersion, revision: dto.revision, units: units)
    }


    /// Typed pass over the same bytes. A JSON string where a boolean belongs fails here instead of
    /// being coerced, and every message the runner can produce is a schema key path, never a value.
    private static func typed(root: [String: Any]) throws -> FixtureDTO {
        let data: Data
        do {
            data = try JSONSerialization.data(withJSONObject: root, options: [])
        } catch {
            throw Stop(code: .fixtureTypeMismatch)
        }
        do {
            return try JSONDecoder().decode(FixtureDTO.self, from: data)
        } catch let error as DecodingError {
            switch error {
            case let .keyNotFound(key, context):
                throw Stop(code: .fixtureMissingField, field: renderPath(context.codingPath + [key]))
            case let .valueNotFound(_, context):
                throw Stop(code: .fixtureMissingField, field: renderPath(context.codingPath))
            case let .typeMismatch(_, context):
                throw Stop(code: .fixtureTypeMismatch, field: renderPath(context.codingPath))
            case let .dataCorrupted(context):
                throw Stop(code: .fixtureTypeMismatch, field: renderPath(context.codingPath))
            @unknown default:
                throw Stop(code: .fixtureTypeMismatch)
            }
        } catch {
            throw Stop(code: .fixtureTypeMismatch)
        }
    }

    /// Names the first offending key in a stable order. An unknown key is named only when the name is
    /// itself a safe token; its value is never named, and neither is any fixture text. A key that is
    /// not renderable keeps the container's fixed path and reports the generic marker instead, so a
    /// fixture cannot spell into the stop line. `unknownCode` lets the label manifest reuse the same
    /// walk while reporting its own file's reason code.
    static func checkKeys(
        _ object: [String: Any],
        allowed: Set<String>,
        path: String?,
        unknownCode: StopCode = .fixtureUnknownField
    ) throws {
        let unknown = Set(object.keys).subtracting(allowed).sorted()
        guard let first = unknown.first else { return }
        let token = Stop.isRenderableField(first) ? first : Stop.unrecognizedField
        throw Stop(code: unknownCode, field: path.map { "\($0).\(token)" } ?? token)
    }

    /// A coding path as `units[0].window[1].text`, so a reported field is stable and comparable.
    static func renderPath(_ path: [CodingKey]) -> String {
        var rendered = ""
        for key in path {
            if let index = key.intValue {
                rendered += "[\(index)]"
            } else if rendered.isEmpty {
                rendered = key.stringValue
            } else {
                rendered += ".\(key.stringValue)"
            }
        }
        return rendered
    }

    /// The same opaque-id rule the estimator applies to line ids: ASCII, letter first, at most 32
    /// characters, no separators, no spaces, no dots. Case, attempt and revision ids use it too, so no
    /// record can carry a source row id, a path or a free-form label.
    static func isOpaque(_ id: String) -> Bool {
        StyleEstimator.isOpaqueLineID(id)
    }


    // MARK: - Validation

    /// Whole-fixture rules that must hold before any unit is estimated. `expectUnits` is the
    /// owner-approved `N` for the run: a mismatch stops the batch before it starts, so an unapproved
    /// unit count cannot be reported as a complete run.
    static func validate(_ fixture: ShadowFixture, expectUnits: Int?) throws {
        guard fixture.version == fixtureVersion else {
            throw Stop(code: .fixtureVersionUnsupported, field: "fixture_version")
        }
        guard isOpaque(fixture.revision) else {
            throw Stop(code: .unitNonOpaqueID, field: "revision")
        }
        guard !fixture.units.isEmpty else {
            throw Stop(code: .fixtureUnitsEmpty, field: "units")
        }
        if let expectUnits, expectUnits != fixture.units.count {
            throw Stop(code: .fixtureUnitCountMismatch, field: "units")
        }

        var seen = Set<String>()
        for (offset, unit) in fixture.units.enumerated() {
            guard seen.insert("\(unit.caseID)/\(unit.attemptID)").inserted else {
                throw Stop(
                    code: .unitDuplicateCaseAttempt,
                    unitIndex: offset + 1,
                    field: "units[\(offset)].attempt_id")
            }
        }
    }

    // MARK: - Execution

    /// Estimates every unit in fixture order and emits one record per unit through `emit`.
    ///
    /// A unit the estimator rejects stops the batch: on synthetic material that is a fixture or
    /// window-construction defect, so it is reported as such and never scored as a candidate failure.
    static func run(_ fixture: ShadowFixture, emit: (String) -> Void) throws -> RunSummary {
        var estimates = 0
        var abstains = 0

        for (offset, unit) in fixture.units.enumerated() {
            let index = offset + 1
            let lines = unit.window.map {
                ShadowLine(lineID: $0.lineID, speaker: $0.speaker, text: $0.text)
            }
            // The frozen rule is the last 8 committed lines, so the runner applies it rather than
            // trusting the fixture to be pre-trimmed.
            let window = ShadowWindow.tail(lines)
            guard window.contains(where: { $0.lineID == unit.triggerLineID }) else {
                throw Stop(
                    code: .unitTriggerNotInWindow,
                    unitIndex: index,
                    field: "units[\(offset)].trigger_line_id")
            }

            let outcome = StyleEstimator.estimate(
                window: window,
                conditions: ShadowConditions(language: unit.language, phone: unit.phone))

            if case let .rejected(reason) = outcome {
                throw Stop(code: .unitWindowRejected, unitIndex: index, estimatorReason: reason)
            }

            let record = render(
                index: index, revision: fixture.revision, unit: unit, windowCount: window.count,
                outcome: outcome)
            guard isWhitelisted(record, unit: unit, window: window, outcome: outcome) else {
                throw Stop(code: .recordNotWhitelisted, unitIndex: index)
            }

            if case .estimate = outcome { estimates += 1 } else { abstains += 1 }
            emit(record)
        }

        return RunSummary(
            declared: fixture.units.count,
            emitted: estimates + abstains,
            estimates: estimates,
            abstains: abstains)
    }


    /// One record: `PHASE1_UNIT`, then identity and condition tokens, then the estimator's own
    /// rendering. Values are opaque ids, closed enum names, counts or cue codes only.
    static func render(
        index: Int,
        revision: String,
        unit: ShadowFixture.Unit,
        windowCount: Int,
        outcome: ShadowStyleOutcome
    ) -> String {
        [
            "PHASE1_UNIT",
            "index=\(index)",
            "case_id=\(unit.caseID)",
            "attempt_id=\(unit.attemptID)",
            "revision=\(revision)",
            "stratum=\(unit.stratum)",
            "language=\(unit.language.rawValue)",
            "phone=\(unit.phone)",
            "window=\(windowCount)",
            "trigger=\(unit.triggerLineID)",
            outcome.render(),
        ].joined(separator: " ")
    }

    /// The record whitelist, checked in memory before anything reaches stdout.
    ///
    /// Two independent guarantees: every `key=` token is on the whitelist, so a field cannot be added
    /// by accident, and the cue evidence names only interviewer lines of this window, sorted and
    /// unique. On top of that no fixture text of four characters or more may appear in the record,
    /// which is a belt-and-braces check on values that are already typed.
    static func isWhitelisted(
        _ record: String,
        unit: ShadowFixture.Unit,
        window: [ShadowLine],
        outcome: ShadowStyleOutcome
    ) -> Bool {
        let allowedKeys: Set<String> = [
            "index", "case_id", "attempt_id", "revision", "stratum", "language", "phone", "window",
            "trigger", "label", "sufficiency", "reason", "cues",
        ]
        let outcomeHeads: Set<String> = ["estimate", "abstain", "rejected"]

        let tokens = record.split(separator: " ").map(String.init)
        guard tokens.first == "PHASE1_UNIT" else { return false }
        for token in tokens.dropFirst() {
            if outcomeHeads.contains(token) { continue }
            guard let separator = token.firstIndex(of: "=") else { return false }
            guard allowedKeys.contains(String(token[token.startIndex..<separator])) else {
                return false
            }
        }

        let interviewerIDs = Set(window.filter { $0.speaker == .them }.map(\.lineID))
        let cuesAreSound = outcome.cues.allSatisfy { cue in
            !cue.lineIDs.isEmpty
                && cue.lineIDs == cue.lineIDs.sorted()
                && Set(cue.lineIDs).count == cue.lineIDs.count
                && cue.lineIDs.allSatisfy { interviewerIDs.contains($0) }
        }
        guard cuesAreSound else { return false }

        return !unit.window.map(\.text).contains { $0.count >= 4 && record.contains($0) }
    }
}
