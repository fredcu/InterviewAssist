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
    let actionSatisfied: Int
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
            "action_completion": [
                "numerator": actionSatisfied,
                "denominator": n,
                "note": "Simulated stand-in only: the numerator counts that a reply text exists, not that it answers correctly.",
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
