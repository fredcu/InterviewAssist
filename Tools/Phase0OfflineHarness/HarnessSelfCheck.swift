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
        for (name, value) in actionBuckets() { results[name] = value }
        for (name, value) in runContext() { results[name] = value }
        for (name, value) in frozenLabels() { results[name] = value }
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

    /// Review findings 2 and 3: a redacted output and an unknown frozen label must not be counted as
    /// observed "no usable output", and the buckets must stay disjoint.
    static func actionBuckets() -> [String: Bool] {
        let redactedAnswer = CaseResult.verdict(expected: "answer", terminal: .redacted, cardsPreserved: true)
        let redactedSkip = CaseResult.verdict(expected: "skip", terminal: .redacted, cardsPreserved: true)
        let unknown = CaseResult.verdict(expected: "maybe", terminal: .reply, cardsPreserved: true)
        let failed = CaseResult.verdict(expected: "answer", terminal: .failed, cardsPreserved: true)
        return [
            "redacted_answer_is_unassessable_redacted": redactedAnswer.hasPrefix("unassessable-redacted"),
            "redacted_skip_is_unassessable_redacted": redactedSkip.hasPrefix("unassessable-redacted"),
            "redacted_is_not_not_satisfied": !redactedAnswer.hasPrefix("not-satisfied"),
            "redacted_is_not_a_verified_success": !redactedAnswer.hasPrefix("verified-"),
            "unknown_expectation_is_its_own_bucket": unknown.hasPrefix("unknown-expectation"),
            "unknown_expectation_is_not_not_satisfied": !unknown.hasPrefix("not-satisfied"),
            "failure_stays_not_satisfied": failed.hasPrefix("not-satisfied"),
            "buckets_are_disjoint": !(redactedAnswer.hasPrefix("not-satisfied")
                || unknown.hasPrefix("not-satisfied")
                || failed.hasPrefix("verified-")),
        ]
    }

    /// Review finding 1: the declared run context must equal what the harness measured, so a
    /// fabricated 64-character hash or a faked worktree flag can never pass.
    ///
    /// Round-4 and round-5 findings are covered at the end of the table: the change-list parser must
    /// refuse a rename/copy in either status column, a truncated (non-NUL-terminated) listing and any
    /// path whose bytes are not valid UTF-8, and the two lists are compared byte for byte so
    /// canonically equivalent spellings of a path never match.
    static func runContext() -> [String: Bool] {
        let hash = String(repeating: "a", count: 64)
        let head = String(repeating: "b", count: 40)
        func matches(
            declaredWrapper: String, actualWrapper: String?,
            declaredHead: String = head, actualHead: String? = head,
            declaredClean: String = "no", actualClean: String? = "no",
            declaredChanges: [String] = ["a.swift"], actualChanges: [String] = ["a.swift"],
            probeError: String? = nil
        ) -> Bool {
            RunContextValidation.matches(
                declaredWrapperSha256: declaredWrapper,
                actualWrapperSha256: actualWrapper,
                declaredGitHead: declaredHead,
                actualGitHead: actualHead,
                declaredWorktreeClean: declaredClean,
                actualWorktreeClean: actualClean,
                declaredWorktreeChanges: declaredChanges,
                actualWorktreeChanges: actualChanges,
                gitProbeError: probeError)
        }
        return [
            "accepts_matching_context": matches(declaredWrapper: hash, actualWrapper: hash),
            "rejects_fabricated_wrapper_hash":
                !matches(declaredWrapper: hash, actualWrapper: String(repeating: "c", count: 64)),
            "rejects_wrapper_hash_when_file_missing":
                !matches(declaredWrapper: hash, actualWrapper: nil),
            "rejects_stale_git_head":
                !matches(declaredWrapper: hash, actualWrapper: hash,
                         actualHead: String(repeating: "d", count: 40)),
            "rejects_faked_worktree_flag":
                !matches(declaredWrapper: hash, actualWrapper: hash,
                         declaredClean: "yes", actualClean: "no"),
            "rejects_failed_git_probe":
                !matches(declaredWrapper: hash, actualWrapper: hash, probeError: "git missing"),
            "rejects_empty_declarations": !matches(declaredWrapper: "", actualWrapper: ""),
            // Round-3 finding: the change list is part of the comparison, not just the clean flag.
            "rejects_fabricated_change_list": !matches(
                declaredWrapper: hash, actualWrapper: hash,
                declaredChanges: ["only/claimed.swift"], actualChanges: ["really/changed.swift"]),
            "rejects_truncated_change_list": !matches(
                declaredWrapper: hash, actualWrapper: hash,
                declaredChanges: ["a.swift"], actualChanges: ["a.swift", "b.swift"]),
            "accepts_matching_change_list": matches(
                declaredWrapper: hash, actualWrapper: hash,
                declaredChanges: ["a.swift", "b.swift"], actualChanges: ["a.swift", "b.swift"]),
            "accepts_change_list_in_any_order": matches(
                declaredWrapper: hash, actualWrapper: hash,
                declaredChanges: ["b.swift", "a.swift"], actualChanges: ["a.swift", "b.swift"]),
            "paths_with_space_and_comma_round_trip":
                matches(declaredWrapper: hash, actualWrapper: hash,
                        declaredChanges: ["dir name with space/file, comma.swift"],
                        actualChanges: ["dir name with space/file, comma.swift"])
                && !matches(declaredWrapper: hash, actualWrapper: hash,
                            declaredChanges: ["dir"],
                            actualChanges: ["dir name with space/file, comma.swift"]),
            "change_list_transport_is_lossless": transportsLosslessly(
                ["dir name with space/file, comma.swift", "plain.swift"]),
            "git_status_z_parser_keeps_spaces_and_commas":
                RunContextProbe.parseStatusEntries(
                    " M dir name with space/file, comma.swift\0?? plain.swift\0")
                == ["dir name with space/file, comma.swift", "plain.swift"].sorted(),
            "git_status_z_parser_keeps_multibyte_paths":
                RunContextProbe.parseStatusEntries(" M 路径/文件.swift\0") == ["路径/文件.swift"],
            "git_status_z_parser_accepts_empty_listing":
                RunContextProbe.parseStatusEntries("")?.isEmpty == true,
            // Round-4 finding 2: either status column can hold R/C, and such a record carries a
            // second path in the same NUL block; all four spellings must stop the parse.
            "git_status_z_parser_refuses_rename_in_first_column":
                RunContextProbe.parseStatusEntries("R  new.swift\0old.swift\0") == nil,
            "git_status_z_parser_refuses_rename_in_second_column":
                RunContextProbe.parseStatusEntries(" R new.swift\0old.swift\0") == nil,
            "git_status_z_parser_refuses_copy_in_first_column":
                RunContextProbe.parseStatusEntries("C  new.swift\0old.swift\0") == nil,
            "git_status_z_parser_refuses_copy_in_second_column":
                RunContextProbe.parseStatusEntries(" C new.swift\0old.swift\0") == nil,
            "git_status_z_parser_refuses_truncated_entry":
                RunContextProbe.parseStatusEntries(" M\0") == nil
                && RunContextProbe.parseStatusEntries(" M\0 M a.swift\0") == nil,
            // A missing `XY<space>` separator, or a bare old-path field, would otherwise be read as
            // a status prefix and become a pseudo path.
            "git_status_z_parser_refuses_entry_without_separator":
                RunContextProbe.parseStatusEntries(" Mxpath.swift\0") == nil
                && RunContextProbe.parseStatusEntries(" M a.swift\0old.swift\0") == nil,
            "git_status_z_parser_refuses_unknown_status_byte":
                RunContextProbe.parseStatusEntries("ZZ path.swift\0") == nil
                && RunContextProbe.parseStatusEntries("m  path.swift\0") == nil,
            // Round-5 finding 2: `-z` terminates every entry with NUL, so a listing that does not end
            // with one may be truncated; it must not be read as a complete list.
            "git_status_z_parser_refuses_listing_without_trailing_nul":
                RunContextProbe.parseStatusEntries(" M file.swift") == nil
                && RunContextProbe.parseStatusEntries(" M a.swift\0 M b.swift") == nil,
            // Round-5 finding 1: `String ==` is Unicode canonical equivalence, so NFC "é" (C3 A9) and
            // NFD "e" + U+0301 (65 CC 81) are equal as strings although the path bytes differ.
            "same_paths_compares_utf8_bytes_not_unicode_equivalence":
                "\u{e9}" == "e\u{301}"
                && Array("\u{e9}".utf8) != Array("e\u{301}".utf8)
                && !RunContextValidation.samePaths(["\u{e9}"], ["e\u{301}"])
                && RunContextValidation.samePaths(["\u{e9}"], ["\u{e9}"]),
            "rejects_canonically_equivalent_path_list":
                !matches(declaredWrapper: hash, actualWrapper: hash,
                         declaredChanges: ["caf\u{e9}.swift"],
                         actualChanges: ["cafe\u{301}.swift"]),
            // Round-4 finding 1: 0xff and 0xfe both decode to U+FFFD under `replace`, so distinct
            // path bytes could compare equal; both must be refused instead. Every listing below is
            // NUL-terminated and otherwise well formed (`XY<space>PATH` with in-set status bytes), and
            // `parseStatusEntries` checks the trailing NUL first — so the refusal proves the strict
            // UTF-8 decode at `RunContextProbe.swift:204` fired, not an earlier gate. Drop the NUL and
            // these inputs would still be refused, but by the truncation gate, and a replacing decode
            // would then slip through unnoticed.
            "git_status_z_parser_refuses_non_utf8_path":
                RunContextProbe.parseStatusEntries(
                    Data([0x20, 0x4D, 0x20, 0xFF, 0x2E, 0x73, 0x77, 0x00])) == nil
                && RunContextProbe.parseStatusEntries(
                    Data([0x20, 0x4D, 0x20, 0xFE, 0x2E, 0x73, 0x77, 0x00])) == nil
                && RunContextProbe.parseStatusEntries(
                    Data([0x20, 0x4D, 0x20, 0x61, 0xFF, 0x2E, 0x73, 0x77, 0x00])) == nil,
        ]
    }

    /// Round-trip check for the change-list transport: JSON array in, identical array out.
    static func transportsLosslessly(_ paths: [String]) -> Bool {
        guard let data = try? JSONSerialization.data(withJSONObject: paths),
              let text = String(data: data, encoding: .utf8),
              let roundTripped = Options.parseChangeListForSelfCheck(text)
        else { return false }
        return roundTripped == paths
    }

    /// Review finding 3: only answer/clarify/skip are valid frozen labels.
    static func frozenLabels() -> [String: Bool] {
        [
            "accepts_plan_labels": FrozenLabels.isKnownExpectedAction("answer")
                && FrozenLabels.isKnownExpectedAction("clarify")
                && FrozenLabels.isKnownExpectedAction("skip"),
            "rejects_other_labels": !FrozenLabels.isKnownExpectedAction("maybe")
                && !FrozenLabels.isKnownExpectedAction("")
                && !FrozenLabels.isKnownExpectedAction("Answer"),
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

