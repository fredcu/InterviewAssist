import Foundation

/// Aggregated numbers the report and the manifest both need. Every value is a descriptive count or
/// ratio for the frozen offline set — never a pass threshold.
struct Metrics {
    let n: Int
    let stateCounts: [String: Int]
    let stateSum: Int
    let r: Int
    let expectedAnswerUnits: [CaseResult]
    let shortLineDenominator: [CaseResult]
    let shortLineMisses: [CaseResult]
    let shortLineMissing: [CaseResult]
    let wrongSkips: [CaseResult]
    let modelSkips: [CaseResult]
    let actionVerifiedSatisfied: Int
    let actionVerifiedMissed: Int
    let actionUnassessableNeedsAdjudication: Int
    let actionUnassessableRedacted: Int
    let actionUnknownExpectation: Int
    let actionNotSatisfied: Int
    let replyTextCount: Int
    let lengthSamples: Int
    let lifecycleAssertionsPassed: Int
    let lifecycleAssertionsTotal: Int
    let allChecksPass: Bool
    let failedChecks: [String]

    var identityHolds: Bool { stateSum == n }

    /// No reviewer round ran, so every reply has unadjudicated personal claims and style level.
    var factUnjudgeable: Int { r }
    var styleUnjudgeable: Int { r }

    func dictionary() -> [String: Any] {
        [
            "N": n,
            "terminal_state_counts": stateCounts,
            "identity": [
                "filtered": stateCounts["filtered"] ?? 0,
                "not_run": stateCounts["not-run"] ?? 0,
                "missing": stateCounts["missing"] ?? 0,
                "cancelled": stateCounts["cancelled"] ?? 0,
                "failed": stateCounts["failed"] ?? 0,
                "redacted": stateCounts["redacted"] ?? 0,
                "skip": stateCounts["skip"] ?? 0,
                "reply": stateCounts["reply"] ?? 0,
                "sum": stateSum,
                "matches_N": identityHolds,
            ],
            "R": r,
            "F": 0,
            "C": 0,
            "S": 0,
            "fact_unjudgeable": factUnjudgeable,
            "style_unjudgeable": styleUnjudgeable,
            // Review finding 3: no simulated reply may be counted as action completion. Only
            // mechanically decidable units reach a verified verdict; the rest stay unassessable.
            "action_verification": [
                "verified_satisfied": actionVerifiedSatisfied,
                "verified_missed": actionVerifiedMissed,
                "unassessable_without_adjudication": actionUnassessableNeedsAdjudication,
                "unassessable_redacted": actionUnassessableRedacted,
                "unknown_expected_action": actionUnknownExpectation,
                "not_satisfied_no_usable_output": actionNotSatisfied,
                "denominator": n,
                "note": "分母始终为 N；只有可机械核验的单位进入 verified_*。预期 answer／clarify 且产生了 reply 文本的单位需内容裁定（unassessable_without_adjudication）；需脱敏的输出动作未知（unassessable_redacted）；冻结标签不在 answer／clarify／skip 内的单列为 unknown_expected_action。三类都不计成功，也不并入已观察失败。",
            ],
            "reply_presence": [
                "numerator": replyTextCount,
                "denominator": n,
                "note": "仅描述存在 reply 文本，不是动作完成、也不代表回答正确。",
            ],
            "short_line_filter_miss": [
                "numerator": shortLineMisses.count,
                "denominator": shortLineDenominator.count,
                "frozen_denominator_case_ids": shortLineDenominator.map { $0.fixture.caseId },
                "missing_in_denominator": shortLineMissing.filter { $0.terminal == .missing }.count,
                "not_run_in_denominator": shortLineMissing.filter { $0.terminal == .notRun }.count,
                "misses_over_N": "\(shortLineMisses.count)/\(n)",
                "lower_bound": !shortLineMissing.isEmpty,
            ],
            "wrong_skip": [
                "numerator": wrongSkips.count,
                "denominator_expected_answer_or_clarify": expectedAnswerUnits.count,
            ],
            "model_skip_total": modelSkips.count,
            "length_sample_count": lengthSamples,
            "lifecycle": [
                "cases": 2,
                "assertions_passed": lifecycleAssertionsPassed,
                "assertions_total": lifecycleAssertionsTotal,
            ],
            "checks_all_passed": allChecksPass,
            "failed_checks": failedChecks,
        ]
    }
}
