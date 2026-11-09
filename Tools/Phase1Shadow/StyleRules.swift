import Foundation

/// The frozen rule vocabulary of the Phase 1 Shadow prototype.
///
/// Every constant here is part of the prototype's definition, not a tunable: changing a threshold
/// changes what the estimate means. `README.md` reports the same numbers, and the self-check asserts
/// the behaviour they produce, so a rule cannot drift silently. The estimator has no other source of
/// policy: it reads no config, no profile and no history.
enum StyleRules {
    /// The window is the last 8 committed lines, per the design's frozen input window.
    static let windowLimit = 8

    /// Units are counted as "CJK characters + Latin word tokens" so one rule set covers English,
    /// Chinese and mixed-script lines. A CJK line uses the CJK thresholds, a Latin line the word
    /// thresholds; 7–9 CJK units is deliberately a dead zone that produces no evidence at all.
    static let briefWordLimit = 4
    static let plainWordFloor = 5
    static let briefCJKLimit = 6
    static let plainCJKFloor = 10

    /// A formal estimate needs at least this many markers across the window, and no single line may
    /// contribute more than `maximumMarkersPerLine` of them.
    static let formalMarkersForEstimate = 2
    static let maximumMarkersPerLine = 3

    /// A brief-reviewer-like estimate needs this many terse question lines.
    static let briefLinesForEstimate = 2

    /// A neutral estimate needs this many ordinary question lines and zero formal markers.
    static let plainLinesForNeutral = 3

    /// Politeness and corporate-register markers. Matched case-insensitively as substrings, and only
    /// on question-form `Them` lines: the estimator discards a non-question line's markers entirely,
    /// so "Thank you." is never formal evidence. The matched phrase never leaves the estimator — the
    /// output carries the `formal-marker` cue code and line ids only.
    static let formalMarkersEnglish = [
        "would you", "could you", "might you", "may i ask", "i would like", "i'd like to",
        "please", "thank you", "kindly", "if you don't mind", "at your earliest",
        "regarding", "with respect to", "in terms of", "furthermore", "additionally",
        "to clarify", "would you be so kind",
    ]

    static let formalMarkersChinese = [
        "请问", "请您", "烦请", "能否", "可否", "您", "谢谢", "关于", "进一步", "详细说明", "此外",
    ]

    /// Question detection: a question mark anywhere, or an interrogative/imperative opening. Only
    /// question-form interviewer lines carry style evidence, so a terse acknowledgement ("Got it")
    /// is ignored rather than read as brevity.
    static let questionStartsEnglish = [
        "what", "why", "how", "when", "where", "which", "who", "whom", "what's",
        "tell", "describe", "explain", "walk", "give", "can you", "do you", "did you",
        "are you", "have you", "is there", "was there",
    ]

    static let questionStartsChinese = [
        "什么", "为什么", "怎么", "如何", "哪", "谁", "是否", "介绍", "说", "讲", "谈", "能", "可以",
    ]
}

/// Text scanning used by the rules. Pure string work: no locale, no tokeniser, no network.
enum ShadowTextScan {
    /// CJK ideographs only. Ranges are the BMP ideograph blocks, so no language detection is implied.
    static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF:
            return true
        default:
            return false
        }
    }

    static func cjkCount(_ text: String) -> Int {
        text.unicodeScalars.reduce(0) { $0 + (isCJK($1) ? 1 : 0) }
    }

    static func containsCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains(where: isCJK)
    }

    static func containsLatinLetter(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
    }

    /// Latin word tokens, counted after CJK scalars are treated as separators so a mixed-script line
    /// does not hide its words inside one whitespace run.
    static func latinWordCount(_ text: String) -> Int {
        var buffer = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            buffer.append(isCJK(scalar) ? Unicode.Scalar(0x20)! : scalar)
        }
        return String(buffer)
            .split(whereSeparator: { $0.isWhitespace })
            .filter { token in
                token.unicodeScalars.contains { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
            }
            .count
    }

    /// Length in the units `StyleRules` thresholds are expressed in.
    static func lengthUnits(_ text: String) -> (cjk: Int, latinWords: Int) {
        (cjkCount(text), latinWordCount(text))
    }

    static func isBrief(_ text: String) -> Bool {
        let units = lengthUnits(text)
        if units.cjk == 0 { return units.latinWords <= StyleRules.briefWordLimit }
        return units.cjk + units.latinWords <= StyleRules.briefCJKLimit
    }

    static func isLongEnoughForPlain(_ text: String) -> Bool {
        let units = lengthUnits(text)
        if units.cjk == 0 { return units.latinWords >= StyleRules.plainWordFloor }
        return units.cjk + units.latinWords >= StyleRules.plainCJKFloor
    }

    static func isQuestion(_ text: String) -> Bool {
        if text.contains("?") || text.contains("？") { return true }
        let lowered = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if StyleRules.questionStartsEnglish.contains(where: { lowered.hasPrefix($0) }) { return true }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return StyleRules.questionStartsChinese.contains(where: { trimmed.hasPrefix($0) })
    }

    static func formalMarkerCount(_ text: String) -> Int {
        let lowered = text.lowercased()
        let english = StyleRules.formalMarkersEnglish.filter { lowered.contains($0) }.count
        let chinese = StyleRules.formalMarkersChinese.filter { text.contains($0) }.count
        return min(english + chinese, StyleRules.maximumMarkersPerLine)
    }
}
