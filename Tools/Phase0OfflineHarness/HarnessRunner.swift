import Foundation

/// Identity of the run: what it ran against. Every field is evidence a reviewer can re-check
/// (commit, sources, fixture hashes, environment).
struct RunIdentity {
    let runId: String
    let gitHead: String
    let gitBranch: String
    let swiftVersion: String
    let macOSVersion: String
    let hostName: String
    let repoRoot: String
}

@MainActor
final class HarnessRunner {
    private let identity: RunIdentity
    private let store: SecureStore
    private let fixturesDir: URL
    private let startedAt = Date()
    private let clock = VirtualClock()

    private var fixtures: [Fixture] = []
    private var results: [CaseResult] = []
    private var fixtureRecords: [[String: Any]] = []

    /// Production files compiled into this harness (the reused, side-effect-free logic) and files
    /// only read as the reference for the mirrored orchestration.
    nonisolated static let compiledSources = [
        "StealthApp/Sources/Stealth/Support/Config.swift",
        "StealthApp/Sources/Stealth/Translation/ReplySuggester.swift",
        "StealthApp/Sources/Stealth/Stores/TranscriptStore.swift",
        "StealthApp/Sources/Stealth/Stores/ReplyStore.swift",
    ]
    nonisolated static let referencedSources = [
        "StealthApp/Sources/Stealth/Stores/AppCoordinator.swift",
        "StealthApp/Sources/Stealth/Support/OpenAIChat.swift",
        "StealthApp/Sources/Stealth/Support/DebugLog.swift",
        "StealthApp/Sources/Stealth/Support/KeychainStore.swift",
        "StealthApp/Sources/Stealth/Stores/HistoryLog.swift",
        "StealthApp/Sources/Stealth/Stores/ProfileStore.swift",
    ]

    init(identity: RunIdentity, store: SecureStore, fixturesDir: URL) {
        self.identity = identity
        self.store = store
        self.fixturesDir = fixturesDir
    }

    // MARK: - Execute

    func execute() throws -> RunOutcome {
        try loadFixtures()
        try preWritePrivacyCheck()
        try writeFixtureCopies()

        for fixture in fixtures {
            let result = try CaseRun(fixture: fixture, store: store, clock: clock).run()
            results.append(result)
            try writeRating(result)
        }

        let metrics = buildMetrics()
        let pinned = pinnedConstantChecks()
        let selfChecks = privacySelfChecks()
        let manifest = ManifestBuilder(
            identity: identity, store: store, startedAt: startedAt, finishedAt: Date(),
            fixtures: fixtures, fixtureRecords: fixtureRecords, results: results,
            metrics: metrics, pinnedChecks: pinned, selfChecks: selfChecks,
            virtualEndMs: clock.absoluteMs)
        try store.write("manifest.json", json: manifest.dictionary())
        let report = ReportBuilder(
            identity: identity, store: store, startedAt: startedAt, finishedAt: Date(),
            results: results, metrics: metrics, pinnedChecks: pinned, selfChecks: selfChecks)
        try store.write("report.md", text: report.markdown())

        return RunOutcome(runDir: store.runDir, metrics: metrics, results: results, identity: identity)
    }

    private func buildMetrics() -> Metrics {
        let counts = stateCounts()
        let quality = results.filter(\.isQuality)
        let lifecycle = results.filter { !$0.isQuality }
        let expected = quality.filter { $0.fixture.expectsAnswerOrClarify }
        let failures = failedChecks()
        return Metrics(
            n: quality.count,
            stateCounts: counts,
            stateSum: counts.values.reduce(0, +),
            r: quality.filter(\.inR).count,
            expectedAnswerUnits: expected,
            shortLineDenominator: expected.filter(\.belowThreshold),
            shortLineMisses: expected.filter { $0.belowThreshold && $0.terminal == .filtered },
            shortLineMissing: expected.filter {
                $0.belowThreshold && ($0.terminal == .missing || $0.terminal == .notRun)
            },
            wrongSkips: expected.filter { $0.terminal == .skip },
            modelSkips: quality.filter { $0.terminal == .skip },
            actionSatisfied: quality.filter(\.actionSatisfied).count,
            lengthSamples: quality.filter { $0.inR && $0.replyLength != nil }.count,
            lifecycleAssertionsPassed: lifecycle.flatMap(\.assertions).filter(\.passed).count,
            lifecycleAssertionsTotal: lifecycle.flatMap(\.assertions).count,
            allChecksPass: failures.isEmpty,
            failedChecks: failures)
    }

    // MARK: - Fixtures

    private func loadFixtures() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: fixturesDir.path)
            .filter { $0.hasSuffix(".json") }
            .sorted()
        guard !names.isEmpty else { throw HarnessError.fatal("no fixtures found in \(fixturesDir.path)") }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        fixtures = try names.map { name in
            let url = fixturesDir.appendingPathComponent(name)
            let data = try Data(contentsOf: url)
            do {
                return try decoder.decode(Fixture.self, from: data)
            } catch {
                throw HarnessError.fatal("could not decode fixture \(name): \(error)")
            }
        }
        let quality = fixtures.filter(\.isQuality).count
        let lifecycle = fixtures.count - quality
        guard quality == 5, lifecycle == 2 else {
            throw HarnessError.fatal("approved scope is 5 quality + 2 lifecycle fixtures, found \(quality) + \(lifecycle)")
        }
    }

    /// Phase 0 plan: the manual/local sensitive-field check covers the profile, all context, the
    /// previously displayed suggestions, the labels and the notes *before* any write or call.
    private func preWritePrivacyCheck() throws {
        for fixture in fixtures {
            let findings = PrivacyScanner.scan(
                Freeze.materialText(fixture), forbiddenTerms: fixture.privacy.forbiddenTerms)
            guard findings.isEmpty else {
                throw HarnessError.fatal("fixture \(fixture.caseId) failed the pre-write privacy check: \(findings.joined(separator: ","))")
            }
        }
    }

    private func writeFixtureCopies() throws {
        for fixture in fixtures {
            let source = fixturesDir.appendingPathComponent("\(fixture.caseId).json")
            let data = try Data(contentsOf: source)
            try store.write("fixtures/\(fixture.caseId).json", data: data)
            fixtureRecords.append([
                "case_id": fixture.caseId,
                "set": fixture.caseSet,
                "revision": fixture.revision,
                "file": "fixtures/\(fixture.caseId).json",
                "sha256": Hash.sha256(data),
                "labels_sha256": Freeze.labelsDigest(fixture),
                "labels_frozen_at": fixture.labels.frozenAt,
                "approval_ref": fixture.approvalRef,
                "source": fixture.source,
                "phone": fixture.phone,
                "seeded_line_refs": Array(fixture.seededLineRefs).sorted(),
                "script_step_count": fixture.script.count,
            ])
        }
    }


    private func writeRating(_ result: CaseResult) throws {
        var verified = result.dictionary()
        verified.removeValue(forKey: "frozen_labels")
        let rating: [String: Any] = [
            "case_id": result.fixture.caseId,
            "attempt_id": 1,
            "set": result.fixture.caseSet,
            "unit_id": result.fixture.isQuality ? result.fixture.unitId : NSNull(),
            "artifact_origin": "simulated",
            "origin_note": "The reply text in this unit is a canned fixture response, not a model output. Content ratings stay pending and must not be read as model quality.",
            "frozen_labels": result.dictionary()["frozen_labels"] ?? [:],
            "harness_verified": verified,
            "reviewer_adjudication": [
                "status": "pending",
                "reason": "No independent reviewer round ran in this offline harness scope.",
                "reviewer_a": NSNull(),
                "reviewer_b": NSNull(),
                "third_adjudicator": NSNull(),
                "fact_claims": NSNull(),
                "style_level": NSNull(),
                "action_verdict": NSNull(),
            ],
        ]
        try store.write("ratings/\(result.unitId).json", json: rating)
    }

    // MARK: - Checks

    private func stateCounts() -> [String: Int] {
        var counts: [String: Int] = [:]
        for state in ["filtered", "not-run", "missing", "cancelled", "failed", "redacted", "skip", "reply"] {
            counts[state] = 0
        }
        for result in results where result.isQuality {
            counts[result.terminal.rawValue, default: 0] += 1
        }
        return counts
    }

    private func failedChecks() -> [String] {
        var failures: [String] = []
        for (name, value) in pinnedConstantChecks() where !value {
            failures.append("pinned_constant:\(name)")
        }
        for (name, value) in privacySelfChecks() where !value {
            failures.append("privacy_self_check:\(name)")
        }
        for result in results {
            for (name, value) in result.checks where !value {
                failures.append("\(result.fixture.caseId):\(name)")
            }
            for assertion in result.assertions where !assertion.passed {
                failures.append("\(result.fixture.caseId):\(assertion.id)")
            }
            if !result.privacyFindings.isEmpty {
                failures.append("\(result.fixture.caseId):privacy_\(result.privacyFindings.joined(separator: "_"))")
            }
        }
        if results.filter(\.isQuality).count != 5 { failures.append("quality_unit_count") }
        if results.filter({ !$0.isQuality }).count != 2 { failures.append("lifecycle_case_count") }
        return failures
    }

    /// Executed self-checks for the privacy gate: without them, "the privacy check passed" could
    /// just mean the scanner never matches anything. These strings are literals inside the harness,
    /// not fixtures — they create no case, unit, attempt or scoring sample.
    private func privacySelfChecks() -> [String: Bool] {
        let terms = ["Prysmian"]
        let apiKey = PrivacyScanner.scan("sk-abcdefghijklmnop1234", forbiddenTerms: terms)
        let email = PrivacyScanner.scan("contact sam@example.com today", forbiddenTerms: terms)
        let mobile = PrivacyScanner.scan("call +61 412 345 678 now", forbiddenTerms: terms)
        let banned = PrivacyScanner.scan("we rolled it out at Prysmian", forbiddenTerms: terms)
        let clean = PrivacyScanner.scan("The weekly stock report was built in Power BI.", forbiddenTerms: terms)
        return [
            "detects_api_key_like": apiKey.contains("openai_api_key_like"),
            "detects_email_address": email.contains("email_address"),
            "detects_au_mobile_like": mobile.contains("au_mobile_like"),
            "detects_forbidden_term": banned.contains("forbidden_term"),
            "clean_synthetic_text_has_no_findings": clean.isEmpty,
        ]
    }

    private func pinnedConstantChecks() -> [String: Bool] {
        [
            "reply_context_lines_8": Config.replyContextLines == 8,
            "reply_min_words_3": Config.replyMinWords == 3,
            "reply_min_chinese_chars_5": Config.replyMinChineseChars == 5,
            "reply_keep_count_5": Config.replyKeepCount == 5,
            "reply_model_gpt-4.1": Config.replyModel == "gpt-4.1",
            "reply_timeout_8s": Config.replyTimeout == 8,
            "temperature_0.5": RequestSnapshot.temperature == 0.5,
            "max_tokens_300": RequestSnapshot.maxTokens == 300,
            "endpoint_chat_completions": Config.chatURL.absoluteString == "https://api.openai.com/v1/chat/completions",
        ]
    }
}

struct RunOutcome {
    let runDir: URL
    let metrics: Metrics
    let results: [CaseResult]
    let identity: RunIdentity
}

