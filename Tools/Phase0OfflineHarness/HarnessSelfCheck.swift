import Foundation

/// In-memory self-checks for the two fail-closed gates the review found wanting.
///
/// These run from `--self-check`, create **no** run directory, write no file and produce no case,
/// unit or attempt: every string and fixture below lives only in memory.
enum HarnessSelfCheck {
    static func all() -> [String: Bool] {
        var results: [String: Bool] = [:]
        for (name, value) in pathSafety() { results[name] = value }
        for (name, value) in privacyScanner() { results[name] = value }
        for (name, value) in privacyMaterialCoverage() { results[name] = value }
        for (name, value) in responseGate() { results[name] = value }
        for (name, value) in actionVerdicts() { results[name] = value }
        return results
    }

    /// Review finding 1: `../` must not reach the allow-list, the run directory or a run id.
    static func pathSafety() -> [String: Bool] {
        let base = URL(fileURLWithPath: "/base/phase0/Phase0-TEST", isDirectory: true)

        /// Mirrors `SecureStore.write`: validates the relative path and then the resolved location.
        func wouldWrite(_ relative: String) -> Bool {
            guard PathSafety.isValidRelativePath(relative) else { return false }
            return PathSafety.isInside(base: base, candidate: base.appendingPathComponent(relative))
        }

        return [
            "accepts_real_paths": wouldWrite("manifest.json")
                && wouldWrite("report.md")
                && wouldWrite("fixtures/Q1-factual-supported.json")
                && wouldWrite("requests/Q1-factual-supported-a1-RQ1.json"),
            "rejects_parent_traversal": !wouldWrite("../escape.json"),
            "rejects_nested_traversal": !wouldWrite("fixtures/../../escape.json"),
            "rejects_traversal_in_second_component": !wouldWrite("fixtures/../escape.json"),
            "rejects_absolute_path": !wouldWrite("/etc/passwd"),
            "rejects_top_level_outside_allow_list": !wouldWrite("secrets/x.json"),
            "rejects_empty_component": !wouldWrite("fixtures//x.json"),
            "rejects_infinite_depth": !wouldWrite("fixtures/a/b/c/d.json"),
            "rejects_run_id_traversal": !PathSafety.isValidRunId("..")
                && !PathSafety.isValidRunId("../evil")
                && !PathSafety.isValidRunId("a/b")
                && !PathSafety.isValidRunId(".hidden")
                && PathSafety.isValidRunId("Phase0-20261108-231622"),
            "rejects_unsafe_case_id": !PathSafety.isValidComponent("../x")
                && !PathSafety.isValidComponent("a/b")
                && PathSafety.isValidComponent("Q1-factual-supported"),
        ]
    }

    /// The gate is only meaningful if it actually matches; a scanner that never fires would "pass".
    static func privacyScanner() -> [String: Bool] {
        let terms = ["Prysmian"]
        return [
            "detects_api_key_like": PrivacyScanner.scan("sk-abcdefghijklmnop1234", forbiddenTerms: terms)
                .contains("openai_api_key_like"),
            "detects_email_address": PrivacyScanner.scan("contact sam@example.com", forbiddenTerms: terms)
                .contains("email_address"),
            "detects_au_mobile_like": PrivacyScanner.scan("call +61 412 345 678", forbiddenTerms: terms)
                .contains("au_mobile_like"),
            "detects_home_path": PrivacyScanner.scan("/Users/someone/Library/x", forbiddenTerms: terms)
                .contains("home_directory_path"),
            "detects_forbidden_term": PrivacyScanner.scan("at Prysmian we did", forbiddenTerms: terms)
                .contains("forbidden_term"),
            "clean_synthetic_text_has_no_findings":
                PrivacyScanner.scan("The weekly stock report was built in Power BI.", forbiddenTerms: terms).isEmpty,
        ]
    }
}

extension HarnessSelfCheck {
    /// Review finding 2: the material text must cover the fields the old hand-written list missed
    /// (`source`, most labels, `script[].body_json`). The canary is planted once in each of them, so
    /// the occurrence count proves all three are included.
    static func privacyMaterialCoverage() -> [String: Bool] {
        let canary = "CANARY-PRIVACY-MARKER-7Q2"
        guard let data = try? JSONEncoder().encode(canaryFixture(canary)),
              let material = Freeze.materialText(fixtureJSON: data)
        else {
            return ["material_text_encodes": false]
        }
        let occurrences = material.components(separatedBy: canary).count - 1
        let findings = PrivacyScanner.scan(material, forbiddenTerms: [canary])
        return [
            "material_text_encodes": true,
            "material_covers_source_labels_and_script_body": occurrences == 3,
            "material_scan_flags_canary": findings.contains("forbidden_term"),
            "unparseable_fixture_is_rejected": Freeze.materialText(fixtureJSON: Data("not-json".utf8)) == nil,
        ]
    }

    /// Review finding 2: a response body — including the body behind a SKIP — is gated before write.
    static func responseGate() -> [String: Bool] {
        let terms = ["CANARY-PRIVACY-MARKER-7Q2"]
        let dirty = #"{"choices":[{"message":{"content":"at CANARY-PRIVACY-MARKER-7Q2 site"}}]}"#
        let clean = #"{"choices":[{"message":{"content":"I used Power BI for the weekly stock reports."}}]}"#
        let gate = PersistGate.check([dirty], forbiddenTerms: terms)
        return [
            "blocks_body_with_term": !gate.allowedToPersist,
            "blocks_body_with_api_key": !PersistGate.check(
                [#"{"content":"sk-abcdefghijklmnop1234"}"#], forbiddenTerms: []).allowedToPersist,
            "allows_clean_body": PersistGate.check([clean], forbiddenTerms: terms).allowedToPersist,
            "reports_category_not_excerpt": gate.findings == ["forbidden_term"],
        ]
    }

    /// Review finding 3: a simulated reply must never be reported as action completion, and the
    /// mechanically decidable cases must reach the verdict the plan assigns them.
    static func actionVerdicts() -> [String: Bool] {
        func verdict(_ expected: String, _ terminal: TerminalState, cardsPreserved: Bool = true) -> String {
            CaseResult.verdict(expected: expected, terminal: terminal, cardsPreserved: cardsPreserved)
        }
        return [
            "answer_with_reply_is_unassessable_not_completed":
                verdict("answer", .reply).hasPrefix("unassessable"),
            "clarify_with_reply_is_unassessable_not_completed":
                verdict("clarify", .reply).hasPrefix("unassessable"),
            "answer_with_short_line_filter_is_verified_miss":
                verdict("answer", .filtered).hasPrefix("verified-missed"),
            "answer_with_wrong_skip_is_verified_miss":
                verdict("answer", .skip).hasPrefix("verified-missed"),
            "answer_with_failure_is_not_satisfied":
                verdict("answer", .failed).hasPrefix("not-satisfied"),
            "skip_with_filtered_and_card_kept_is_verified_satisfied":
                verdict("skip", .filtered, cardsPreserved: true).hasPrefix("verified-satisfied"),
            "skip_with_filtered_and_card_lost_is_verified_miss":
                verdict("skip", .filtered, cardsPreserved: false).hasPrefix("verified-missed"),
            "skip_expectation_answered_is_verified_miss":
                verdict("skip", .reply).hasPrefix("verified-missed"),
            "no_verdict_starts_with_satisfied_without_verified_prefix":
                !verdict("answer", .reply).hasPrefix("satisfied"),
        ]
    }

    /// A minimal fixture whose canary sits only in the three fields the old check missed.
    static func canaryFixture(_ canary: String) -> Fixture {
        Fixture(
            caseId: "SELF-CHECK",
            revision: 1,
            caseSet: "quality",
            approvalRef: "self-check",
            source: "self-check \(canary)",
            phone: false,
            profile: Fixture.Profile(text: "synthetic profile"),
            lines: [Fixture.Line(ref: "L1", speaker: "Them", atMs: 0, text: "synthetic question")],
            priorCards: [],
            labels: Fixture.Labels(
                frozenAt: "self-check",
                currentQuestionRef: "L1",
                currentQuestion: "synthetic question",
                questionType: "factual",
                styleCues: [],
                styleLabel: "neutral",
                confidence: "clear",
                allowedFactIds: [],
                allowedStoryIds: [],
                explicitNotDone: [],
                unrecordedFields: ["self-check \(canary)"],
                forbiddenInference: [],
                expectedAction: "answer",
                requiredPoints: [],
                styleRequirements: []),
            script: [Fixture.Step(
                atMs: 0, kind: "deliver_response", lineRef: nil, requestId: "RQ1",
                status: 200, bodyJson: "body \(canary)", note: nil)],
            expect: Fixture.Expect(requests: 0, responsesDelivered: 0, filtered: false),
            assertions: [],
            privacy: Fixture.Privacy(forbiddenTerms: []))
    }
}

