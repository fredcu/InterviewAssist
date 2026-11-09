import Foundation

/// In-memory self-check for the Phase 1 Shadow prototype.
///
/// Everything below is a hand-written synthetic window held in memory: there is no fixture file, no
/// run directory, no report and no persisted sample, and the check writes nothing to disk. Each
/// sample names the exact rendering it must produce, so a rule change that alters behaviour shows up
/// as a failing check rather than as narrative.
enum StyleShadowSelfCheck {
    struct Alternate {
        let window: [ShadowLine]
        let conditions: ShadowConditions
    }

    /// A frozen sample: name, window, condition tags, the exact expected rendering, and any extra
    /// spellings that must render the same way.
    struct Sample {
        let name: String
        let window: [ShadowLine]
        let conditions: ShadowConditions
        let expected: String
        var alternates: [Alternate] = []
    }

    /// The 28 frozen samples: 26 in-memory windows plus the 2 window-construction cases.
    static var allSamples: [Sample] { samples + abstainAndRejectSamples }

    /// The two window-construction cases are not estimator inputs, so they are counted separately
    /// and added to the window samples for the declared total.
    static let windowCaseCount = 2
    static var sampleTotalCount: Int { allSamples.count + windowCaseCount }

    static let sampleCount = 28
    static let checkCount = 34

    /// Ordered results: 26 sample checks, 2 window-construction checks, 6 invariant checks.
    static func all() -> [(name: String, pass: Bool)] {
        var results: [(name: String, pass: Bool)] = []
        for sample in allSamples {
            results.append(("sample-\(sample.name)", matches(sample)))
        }
        results.append(("window-tail-limit", windowTailLimit()))
        results.append(("window-tail-shorter", windowTailShorter()))
        results.append(("invariant-outcome-not-collapsed-into-neutral", outcomeNotCollapsed()))
        results.append(("invariant-estimate-implies-clear", estimateImpliesClear()))
        results.append(("invariant-cue-vocabulary-closed", cueVocabularyClosed()))
        results.append(("invariant-cue-ids-within-window", cueIDsWithinWindow()))
        results.append(("invariant-phone-tag-insensitive", phoneTagInsensitive()))
        results.append(("determinism-repeat-100", determinismRepeat()))
        return results
    }

    /// Every sample rendered, for the reviewer's evidence. A rendering carries cue codes, reason
    /// codes and fixture-local line ids only, so no input text can appear here.
    static func renders() -> [(name: String, render: String)] {
        allSamples.map { sample in
            (sample.name, estimate(sample.window, sample.conditions).render())
        }
    }

    static func estimate(_ window: [ShadowLine], _ conditions: ShadowConditions) -> ShadowStyleOutcome {
        StyleEstimator.estimate(window: window, conditions: conditions)
    }

    static func matches(_ sample: Sample) -> Bool {
        guard estimate(sample.window, sample.conditions).render() == sample.expected else { return false }
        return sample.alternates.allSatisfy {
            estimate($0.window, $0.conditions).render() == sample.expected
        }
    }

    // MARK: - Window construction

    static func windowTailLimit() -> Bool {
        var lines: [ShadowLine] = []
        for index in 1...6 {
            lines.append(you("Y\(index)", "answer \(index)"))
            lines.append(them("T\(index)", "question \(index)?"))
        }
        let tail = ShadowWindow.tail(lines)
        let rendered = tail.map { "\($0.lineID):\($0.speaker.rawValue)" }
        let expected = ["Y3:You", "T3:Them", "Y4:You", "T4:Them", "Y5:You", "T5:Them", "Y6:You", "T6:Them"]
        return lines.count == 12 && tail == Array(lines.suffix(8)) && rendered == expected
    }

    static func windowTailShorter() -> Bool {
        let lines = [you("Y1", "one"), them("T1", "two?"), you("Y2", "three")]
        return ShadowWindow.tail(lines) == lines
    }

    // MARK: - Synthetic line builders

    static func you(_ id: String, _ text: String) -> ShadowLine {
        ShadowLine(lineID: id, speaker: .you, text: text)
    }

    static func them(_ id: String, _ text: String) -> ShadowLine {
        ShadowLine(lineID: id, speaker: .them, text: text)
    }

    static func conditions(_ language: ShadowLanguage, phone: Bool = false) -> ShadowConditions {
        ShadowConditions(language: language, phone: phone)
    }

    /// The 26 synthetic windows: 10 estimates, 7 abstentions and 9 invalid inputs.
    static var samples: [Sample] {
        [
            Sample(
                name: "label-formal-english",
                window: [
                    you("Y1", "I led the migration across two regions."),
                    you("Y2", "It took about three months."),
                    them("T1", "Would you walk me through how you sequenced the rollout?"),
                    them("T2", "Could you describe the trade-offs you accepted?"),
                    you("Y3", "We staged it region by region."),
                ],
                conditions: conditions(.english),
                expected: "estimate label=formal sufficiency=clear cues=formal-marker[T1|T2]"),
            Sample(
                name: "label-formal-chinese",
                window: [
                    you("Y1", "我负责那个项目的交付排期。"),
                    them("T1", "请问您能详细说明一下这个项目的排期安排吗？"),
                    them("T2", "能否介绍一下您处理异常情况的做法？"),
                ],
                conditions: conditions(.chinese),
                expected: "estimate label=formal sufficiency=clear cues=formal-marker[T1|T2]"),
            Sample(
                name: "label-brief-english",
                window: [
                    you("Y1", "I ran the vendor review last quarter."),
                    them("T1", "Why?"),
                    you("Y2", "Because two suppliers missed their dates."),
                    them("T2", "How so?"),
                ],
                conditions: conditions(.english),
                expected: "estimate label=brief-reviewer-like sufficiency=clear cues=brief-utterance[T1|T2]"),
            Sample(
                name: "label-brief-chinese",
                window: [
                    you("Y1", "我们当时重新排了优先级。"),
                    them("T1", "为什么？"),
                    them("T2", "然后呢？"),
                ],
                conditions: conditions(.chinese),
                expected: "estimate label=brief-reviewer-like sufficiency=clear cues=brief-utterance[T1|T2]"),
            Sample(
                name: "label-neutral-english",
                window: [
                    them("T1", "What did you change in the pipeline last quarter?"),
                    them("T2", "How many people were on the team?"),
                    them("T3", "Which trade-offs did you accept there?"),
                    you("Y1", "We cut the manual handover."),
                ],
                conditions: conditions(.english),
                expected: "estimate label=neutral sufficiency=clear cues=plain-register[T1|T2|T3]"),
            Sample(
                name: "label-neutral-chinese",
                window: [
                    them("T1", "这个项目你主要负责哪一部分工作？"),
                    them("T2", "当时团队里一共有多少人一起做？"),
                    them("T3", "上线之后你观察到了什么变化？"),
                ],
                conditions: conditions(.chinese),
                expected: "estimate label=neutral sufficiency=clear cues=plain-register[T1|T2|T3]"),
            Sample(
                name: "label-mixed-english",
                window: [
                    them("T1", "Would you describe how you ran the review?"),
                    you("Y1", "I owned the agenda and the follow-ups."),
                    them("T2", "Why?"),
                ],
                conditions: conditions(.english),
                expected: "estimate label=mixed sufficiency=clear cues=formal-marker[T1],brief-utterance[T2],style-varies-across-turns[T1|T2]"),
            Sample(
                name: "label-mixed-chinese",
                window: [
                    them("T1", "能否说一下您当时的汇报对象？"),
                    them("T2", "然后呢？"),
                ],
                conditions: conditions(.chinese),
                expected: "estimate label=mixed sufficiency=clear cues=formal-marker[T1],brief-utterance[T2],style-varies-across-turns[T1|T2]"),
            // Review finding F1 regression: a polite non-question ("Thank you, that helps.") is not a
            // style cue, so it must neither reach the formal threshold nor block `neutral`.
            Sample(
                name: "label-neutral-amid-polite-acknowledgements",
                window: [
                    them("T1", "Thank you, that helps."),
                    them("T2", "What did you change in the pipeline last quarter?"),
                    them("T3", "How many people were on the team?"),
                    them("T4", "Which trade-offs did you accept there?"),
                ],
                conditions: conditions(.english),
                expected: "estimate label=neutral sufficiency=clear cues=plain-register[T2|T3|T4]"),
            // Follow-up review regression: a terse-and-formal line beside a standalone formal line and a
            // standalone terse line must stay out of `style-varies-across-turns` — it supports both
            // labels at once, so it is not evidence that the register changes between turns.
            Sample(
                name: "label-mixed-dual-line-not-variation",
                window: [
                    them("T1", "Would you describe the rollout in more detail?"),
                    them("T2", "Why?"),
                    them("T3", "Could you elaborate?"),
                ],
                conditions: conditions(.english),
                expected: "estimate label=mixed sufficiency=clear cues=formal-marker[T1|T3],brief-utterance[T2|T3],style-varies-across-turns[T1|T2]"),
        ]
    }

    /// The 7 synthetic windows that must abstain, and the 9 that must be rejected as invalid input.
    static var abstainAndRejectSamples: [Sample] {
        [
            Sample(
                name: "abstain-conflicting-single-line",
                window: [
                    you("Y1", "I rebuilt the intake process."),
                    them("T1", "Could you elaborate?"),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=ambiguous reason=conflicting-cues cues=formal-marker[T1],brief-utterance[T1]"),
            Sample(
                name: "abstain-no-them-line",
                window: [
                    you("Y1", "I led the migration."),
                    you("Y2", "Two regions, about three months."),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=insufficient reason=no-interviewer-line cues=none"),
            Sample(
                name: "abstain-weak-formal",
                window: [
                    them("T1", "Regarding the handover, what changed?"),
                    you("Y1", "The owner changed."),
                    them("T2", "Got it."),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=insufficient reason=weak-formal-evidence cues=formal-marker[T1]",
                alternates: [
                    // Same weak formal evidence, but with three ordinary questions beside it: the
                    // `neutral` path must stay closed while any formal marker is present, otherwise
                    // this alternate would render `estimate label=neutral`.
                    Alternate(
                        window: [
                            them("T1", "Regarding the handover, what changed?"),
                            them("T2", "What did you change in the pipeline last quarter?"),
                            them("T3", "How many people were on the team?"),
                            them("T4", "Which trade-offs did you accept there?"),
                        ],
                        conditions: conditions(.english)),
                ]),
            Sample(
                name: "abstain-single-brief",
                window: [
                    them("T1", "Why?"),
                    you("Y1", "Because the dates slipped."),
                    them("T2", "Got it."),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=insufficient reason=single-brief-utterance cues=brief-utterance[T1]"),
            Sample(
                name: "abstain-few-plain",
                window: [
                    them("T1", "What did you change in the pipeline?"),
                    them("T2", "How many people were involved?"),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=insufficient reason=insufficient-plain-evidence cues=plain-register[T1|T2]"),
            // Review finding F1 regression: two polite non-questions carry no style evidence at all, so
            // a window made of them cannot reach the formal threshold. Before the fix this rendered
            // `estimate label=formal`.
            Sample(
                name: "abstain-non-question-markers-ignored",
                window: [
                    them("T1", "Thank you."),
                    them("T2", "Please, go on."),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=insufficient reason=insufficient-plain-evidence cues=none"),
            // Review finding F2 regression: one terse-and-formal line beside one ordinary question is not
            // cross-turn variation, so the window must abstain instead of rendering `mixed`.
            Sample(
                name: "abstain-dual-plus-plain",
                window: [
                    them("T1", "Could you elaborate?"),
                    them("T2", "What did you change in the pipeline last quarter?"),
                ],
                conditions: conditions(.english),
                expected: "abstain sufficiency=ambiguous reason=conflicting-cues cues=formal-marker[T1],brief-utterance[T1]"),
            Sample(
                name: "reject-empty-window",
                window: [],
                conditions: conditions(.english),
                expected: "rejected reason=empty-window"),
            Sample(
                name: "reject-window-exceeds-limit",
                window: (1...9).map { them("T\($0)", "Why?") },
                conditions: conditions(.english),
                expected: "rejected reason=window-exceeds-limit"),
            Sample(
                name: "reject-blank-line-id",
                window: [you("", "I led the migration.")],
                conditions: conditions(.english),
                expected: "rejected reason=blank-line-id"),
            Sample(
                name: "reject-duplicate-line-id",
                window: [them("T1", "Why?"), you("T1", "Because.")],
                conditions: conditions(.english),
                expected: "rejected reason=duplicate-line-id"),
            Sample(
                name: "reject-nonopaque-line-id",
                window: [them("source/app:12", "Why?")],
                conditions: conditions(.english),
                expected: "rejected reason=non-opaque-line-id",
                alternates: [
                    Alternate(window: [them("T 1", "Why?")], conditions: conditions(.english)),
                    Alternate(window: [them("1T", "Why?")], conditions: conditions(.english)),
                    Alternate(
                        window: [them("T1".padding(toLength: 33, withPad: "T", startingAt: 0), "Why?")],
                        conditions: conditions(.english)),
                ]),
            Sample(
                name: "reject-blank-line-text",
                window: [them("T1", "   ")],
                conditions: conditions(.english),
                expected: "rejected reason=blank-line-text"),
            Sample(
                name: "reject-english-condition-mismatch",
                window: [them("T1", "请问您能详细说明吗？")],
                conditions: conditions(.english),
                expected: "rejected reason=condition-mismatch"),
            Sample(
                name: "reject-chinese-condition-mismatch",
                window: [them("T1", "Why did the dates slip?")],
                conditions: conditions(.chinese),
                expected: "rejected reason=condition-mismatch"),
            Sample(
                name: "reject-mixed-condition-mismatch",
                window: [them("T1", "Why did the dates slip?")],
                conditions: conditions(.mixed),
                expected: "rejected reason=condition-mismatch"),
        ]
    }

    // MARK: - Invariants

    /// An abstention or a rejection must never be readable as a style estimate, and in particular
    /// must never surface `neutral`: that is the failure mode the design calls out by name.
    static func outcomeNotCollapsed() -> Bool {
        allSamples.allSatisfy { sample in
            let outcome = estimate(sample.window, sample.conditions)
            switch outcome {
            case .estimate:
                return true
            case .abstain, .rejected:
                return outcome.estimatedLabel == nil && !outcome.render().contains("label=")
            }
        }
    }

    /// Only a `clear` cue set may produce a definite style; an abstention is `ambiguous` or
    /// `insufficient`; a rejected input has no sufficiency at all. All three shapes must be exercised.
    static func estimateImpliesClear() -> Bool {
        var heads = Set<String>()
        let ok = allSamples.allSatisfy { sample in
            let outcome = estimate(sample.window, sample.conditions)
            heads.insert(outcome.render().split(separator: " ").first.map(String.init) ?? "")
            switch outcome {
            case .estimate:
                return outcome.sufficiency == .clear && outcome.estimatedLabel != nil
            case .abstain:
                return outcome.sufficiency == .ambiguous || outcome.sufficiency == .insufficient
            case .rejected:
                return outcome.sufficiency == nil
            }
        }
        return ok && heads == Set(["estimate", "abstain", "rejected"])
    }

    /// The rendering is a closed vocabulary: no input text, no identity claim, and only the four cue
    /// codes, the four labels, the three sufficiencies and the known reason codes.
    static func cueVocabularyClosed() -> Bool {
        let labels = Set(StyleLabel.allCases.map(\.rawValue))
        let sufficiencies = Set(ShadowSufficiency.allCases.map(\.rawValue))
        let reasons = Set(ShadowReason.allCases.map(\.rawValue))
        let cueCodes = Set(StyleCueCode.allCases.map(\.rawValue))
        let texts = allSamples.flatMap { $0.window.map(\.text) }
        let forbiddenIdentityTerms = ["human", "bot", "person", "identity", "real person"]

        return allSamples.allSatisfy { sample in
            let render = estimate(sample.window, sample.conditions).render()
            if texts.contains(where: { render.contains($0) }) { return false }
            if forbiddenIdentityTerms.contains(where: { render.contains($0) }) { return false }
            let tokens = render.split(separator: " ").map(String.init)
            guard let head = tokens.first, ["estimate", "abstain", "rejected"].contains(head) else {
                return false
            }
            for token in tokens.dropFirst() {
                if let value = keyed(token, "label") {
                    if !labels.contains(value) { return false }
                } else if let value = keyed(token, "sufficiency") {
                    if !sufficiencies.contains(value) { return false }
                } else if let value = keyed(token, "reason") {
                    if !reasons.contains(value) { return false }
                } else if let value = keyed(token, "cues") {
                    if !cuesAreClosed(value, codes: cueCodes) { return false }
                } else {
                    return false
                }
            }
            return true
        }
    }

    /// A cue may only name interviewer lines of its own window, sorted and unique: the estimator
    /// cannot invent an id or point at a `You` line.
    static func cueIDsWithinWindow() -> Bool {
        allSamples.allSatisfy { sample in
            let themIDs = Set(sample.window.filter { $0.speaker == .them }.map(\.lineID))
            return estimate(sample.window, sample.conditions).cues.allSatisfy { cue in
                guard !cue.lineIDs.isEmpty else { return false }
                guard cue.lineIDs == cue.lineIDs.sorted() else { return false }
                guard Set(cue.lineIDs).count == cue.lineIDs.count else { return false }
                return cue.lineIDs.allSatisfy { themIDs.contains($0) }
            }
        }
    }

    /// The Phone condition is carried and validated but no rule branches on it, so toggling it must
    /// not change a single outcome. If a future rule starts using it, this check fails first.
    static func phoneTagInsensitive() -> Bool {
        allSamples.allSatisfy { sample in
            let flipped = ShadowConditions(
                language: sample.conditions.language, phone: !sample.conditions.phone)
            return estimate(sample.window, sample.conditions).render()
                == estimate(sample.window, flipped).render()
        }
    }

    /// Repeated runs over the same window must be byte-identical: no clock, no set-order leak, no
    /// locale-dependent scanning.
    static func determinismRepeat() -> Bool {
        allSamples.allSatisfy { sample in
            let first = estimate(sample.window, sample.conditions).render()
            return (0..<100).allSatisfy { _ in
                estimate(sample.window, sample.conditions).render() == first
            }
        }
    }

    // MARK: - Rendering grammar

    static func keyed(_ token: String, _ key: String) -> String? {
        let prefix = key + "="
        guard token.hasPrefix(prefix) else { return nil }
        return String(token.dropFirst(prefix.count))
    }

    static func cuesAreClosed(_ value: String, codes: Set<String>) -> Bool {
        if value == "none" { return true }
        return value.split(separator: ",").allSatisfy { entry in
            guard let open = entry.firstIndex(of: "["), entry.hasSuffix("]") else { return false }
            guard codes.contains(String(entry[entry.startIndex..<open])) else { return false }
            let ids = entry[entry.index(after: open)..<entry.index(before: entry.endIndex)]
            guard !ids.isEmpty else { return false }
            return ids.split(separator: "|").allSatisfy { id in
                !id.isEmpty && id.allSatisfy {
                    $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
                }
            }
        }
    }
}
