import Foundation

/// The independent label manifest of the Phase 1 offline measurement entry.
///
/// **This file is an implementation interface proposal, not an approved data format.** The
/// preregistration leaves the concrete fixture and label fields to the owner, so the shape below is
/// what the code accepts today; using it for real evaluation material still needs the owner's separate
/// written approval (`docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`, “剩余待决与下一门”).
///
/// The manifest is deliberately a second file. The fixture schema is unchanged, so no label field can
/// be smuggled into the input the estimator reads, and no fixture field can be read as a label: the
/// two vocabularies share only the `(case_id, attempt_id)` key that pairs them.
enum Phase1LabelManifest {
    /// The only `manifest_version` this reader accepts. Bumping it is a contract change.
    static let manifestVersion = "phase1-shadow-labels-v1"

    /// The frozen target of an adjudicated `ambiguous`/`insufficient` case. It is a state, not a
    /// fifth style: the four styles describe wording register, this says "no style may be claimed".
    static let notEstimable = "not-estimable"

    static let rootKeys: Set<String> = ["manifest_version", "revision", "labels"]
    static let entryKeys: Set<String> = [
        "case_id", "attempt_id", "label_status", "sufficiency", "target_style",
    ]

    static let adjudicatedStatus = "adjudicated"
    static let unresolvedStatus = "unresolved"

    // MARK: - Model

    /// The human target: one of the four frozen styles, or `not-estimable`.
    enum TargetStyle: Equatable {
        case style(StyleLabel)
        case notEstimable

        var rawValue: String {
            switch self {
            case let .style(label): return label.rawValue
            case .notEstimable: return Phase1LabelManifest.notEstimable
            }
        }

        init?(rawValue: String) {
            if rawValue == Phase1LabelManifest.notEstimable {
                self = .notEstimable
                return
            }
            guard let label = StyleLabel(rawValue: rawValue) else { return nil }
            self = .style(label)
        }
    }

    /// The action the frozen label forces. `clear` requires the named label; `ambiguous` and
    /// `insufficient` require an abstention. M1 compares this against what the runner actually did.
    enum ExpectedAction: Equatable {
        case estimate(StyleLabel)
        case abstain

        var rawValue: String {
            switch self {
            case let .estimate(label): return "estimate:\(label.rawValue)"
            case .abstain: return "abstain"
            }
        }
    }

    /// One adjudicated case. `expected` is derived at decode time, so an inconsistent entry cannot
    /// exist: `clear` with `not-estimable` is refused rather than coerced into an expectation.
    struct Entry: Equatable {
        let caseID: String
        let attemptID: String
        let sufficiency: ShadowSufficiency
        let target: TargetStyle
        let expected: ExpectedAction
    }

    struct Manifest: Equatable {
        let version: String
        let revision: String
        let entries: [Entry]
    }

    // MARK: - Read-only load

    /// Reads exactly one path, read-only. The path is the caller's approved local path; this reader
    /// chooses nothing, creates nothing and looks at no second file.
    static func load(fromFileAt path: String) throws -> Manifest {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: []) else {
            throw Phase1FixtureRun.Stop(code: .labelUnreadable)
        }
        return try decode(data)
    }

    /// Pure decode: schema keys, then types, then the frozen label rules.
    static func decode(_ data: Data) throws -> Manifest {
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw Phase1FixtureRun.Stop(code: .labelNotJSON)
        }
        guard let root = object as? [String: Any] else {
            throw Phase1FixtureRun.Stop(code: .labelRootNotObject)
        }

        // Same rule as the fixture: a repeated member name is refused before any value is read, so the
        // manifest cannot offer two targets and let the last one win.
        if let repeated = Phase1JSONScan.repeatedMemberPath(data) {
            throw Phase1FixtureRun.Stop(
                code: .labelDuplicateField, field: repeated.isEmpty ? nil : repeated)
        }

        try Phase1FixtureRun.checkKeys(
            root, allowed: rootKeys, path: nil, unknownCode: .labelUnknownField)

        let version = try string(root, "manifest_version", path: "")
        let revision = try string(root, "revision", path: "")
        guard let rawEntries = root["labels"] else {
            throw Phase1FixtureRun.Stop(code: .labelMissingField, field: "labels")
        }
        guard let rawList = rawEntries as? [Any] else {
            throw Phase1FixtureRun.Stop(code: .labelTypeMismatch, field: "labels")
        }

        var entries: [Entry] = []
        for (offset, element) in rawList.enumerated() {
            let path = "labels[\(offset)]"
            guard let object = element as? [String: Any] else {
                throw Phase1FixtureRun.Stop(code: .labelTypeMismatch, field: path)
            }
            try Phase1FixtureRun.checkKeys(
                object, allowed: entryKeys, path: path, unknownCode: .labelUnknownField)
            entries.append(try entry(object, path: path))
        }

        // Whole-file rules come after the per-entry ones, so a single malformed entry is reported
        // before a count or pairing problem it would also cause.
        guard version == manifestVersion else {
            throw Phase1FixtureRun.Stop(
                code: .labelVersionUnsupported, field: "manifest_version")
        }
        guard !entries.isEmpty else {
            throw Phase1FixtureRun.Stop(code: .labelEntriesEmpty, field: "labels")
        }
        guard Phase1FixtureRun.isOpaque(revision) else {
            throw Phase1FixtureRun.Stop(code: .labelNonOpaqueID, field: "revision")
        }

        var seen = Set<String>()
        for (offset, entry) in entries.enumerated() {
            guard seen.insert("\(entry.caseID)/\(entry.attemptID)").inserted else {
                throw Phase1FixtureRun.Stop(
                    code: .labelDuplicateEntry, field: "labels[\(offset)].attempt_id")
            }
        }

        return Manifest(version: version, revision: revision, entries: entries)
    }

    /// One entry, with the frozen consistency rule applied. A `clear` target must name one of the four
    /// styles; `ambiguous`/`insufficient` must be `not-estimable`. `unresolved` is refused outright:
    /// the frozen plan forbids a run while any adjudication is open.
    private static func entry(_ object: [String: Any], path: String) throws -> Entry {
        let caseID = try string(object, "case_id", path: path)
        let attemptID = try string(object, "attempt_id", path: path)
        let status = try string(object, "label_status", path: path)
        let sufficiencyText = try string(object, "sufficiency", path: path)
        let targetText = try string(object, "target_style", path: path)

        if status == unresolvedStatus {
            throw Phase1FixtureRun.Stop(code: .labelUnresolved, field: "\(path).label_status")
        }
        guard status == adjudicatedStatus else {
            throw Phase1FixtureRun.Stop(
                code: .labelUnknownStatus, field: "\(path).label_status")
        }
        guard Phase1FixtureRun.isOpaque(caseID) else {
            throw Phase1FixtureRun.Stop(code: .labelNonOpaqueID, field: "\(path).case_id")
        }
        guard Phase1FixtureRun.isOpaque(attemptID) else {
            throw Phase1FixtureRun.Stop(code: .labelNonOpaqueID, field: "\(path).attempt_id")
        }
        guard let sufficiency = ShadowSufficiency(rawValue: sufficiencyText) else {
            throw Phase1FixtureRun.Stop(
                code: .labelUnknownSufficiency, field: "\(path).sufficiency")
        }
        guard let target = TargetStyle(rawValue: targetText) else {
            throw Phase1FixtureRun.Stop(
                code: .labelUnknownTargetStyle, field: "\(path).target_style")
        }

        let expected: ExpectedAction
        switch (sufficiency, target) {
        case let (.clear, .style(label)):
            expected = .estimate(label)
        case (.ambiguous, .notEstimable), (.insufficient, .notEstimable):
            expected = .abstain
        default:
            throw Phase1FixtureRun.Stop(
                code: .labelTargetInconsistent, field: "\(path).target_style")
        }

        return Entry(
            caseID: caseID, attemptID: attemptID, sufficiency: sufficiency, target: target,
            expected: expected)
    }

    /// A required string, reported as a missing field rather than a null one.
    private static func string(_ object: [String: Any], _ key: String, path: String) throws
        -> String
    {
        let full = path.isEmpty ? key : "\(path).\(key)"
        guard let value = object[key] else {
            throw Phase1FixtureRun.Stop(code: .labelMissingField, field: full)
        }
        guard let text = value as? String else {
            throw Phase1FixtureRun.Stop(code: .labelTypeMismatch, field: full)
        }
        return text
    }

    // MARK: - Reconciliation

    /// Pairs the manifest with the fixture one-to-one and returns the entries in fixture order.
    ///
    /// Rejected: a duplicate key, a fixture unit without a label, and a label without a unit. The
    /// pairing is by set, so a manifest that is short by one case and long by another is a mismatch
    /// rather than a silent reinterpretation of which label belongs to which unit.
    static func reconcile(
        _ manifest: Manifest, with fixture: Phase1FixtureRun.ShadowFixture
    ) throws -> [Entry] {
        // A label file is frozen against one fixture revision. If the ids are reused for new material,
        // pairing by `(case_id, attempt_id)` alone would attach old labels to a different fixture and
        // the report would only ever name the fixture's revision, so the mismatch stops here — before
        // any unit is estimated and before any record is printed.
        guard manifest.revision == fixture.revision else {
            throw Phase1FixtureRun.Stop(code: .labelRevisionMismatch, field: "revision")
        }

        var byKey: [String: Entry] = [:]
        for entry in manifest.entries {
            byKey["\(entry.caseID)/\(entry.attemptID)"] = entry
        }

        var ordered: [Entry] = []
        var matched = Set<String>()
        for (offset, unit) in fixture.units.enumerated() {
            let key = "\(unit.caseID)/\(unit.attemptID)"
            guard let entry = byKey[key], !matched.contains(key) else {
                throw Phase1FixtureRun.Stop(code: .labelMissingEntry, field: "units[\(offset)]")
            }
            matched.insert(key)
            ordered.append(entry)
        }

        for (offset, entry) in manifest.entries.enumerated()
        where !matched.contains("\(entry.caseID)/\(entry.attemptID)") {
            throw Phase1FixtureRun.Stop(code: .labelExtraEntry, field: "labels[\(offset)]")
        }

        return ordered
    }
}
