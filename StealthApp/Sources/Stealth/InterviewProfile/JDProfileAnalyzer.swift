import Foundation

/// Result of local, deterministic JD analysis.
public struct JDAnalysisResult: Equatable, Sendable {
    public struct ScoredItem: Equatable, Sendable {
        public let itemID: String
        public let score: Int

        public init(itemID: String, score: Int) {
            self.itemID = itemID
            self.score = score
        }
    }

    public let focusSuggestions: [ScoredItem]
    public let supportingSuggestions: [ScoredItem]
    public let roleContextLines: [String]

    public init(focusSuggestions: [ScoredItem], supportingSuggestions: [ScoredItem], roleContextLines: [String]) {
        self.focusSuggestions = focusSuggestions
        self.supportingSuggestions = supportingSuggestions
        self.roleContextLines = roleContextLines
    }

    public static let empty = JDAnalysisResult(focusSuggestions: [], supportingSuggestions: [], roleContextLines: [])
}

/// Deterministic, local, fully-offline analysis of a job description against existing
/// verified Matrix item *metadata* (title/category/topics/aliases). Deliberately never
/// looks at evidence/outcomes/boundaries/bridges — those are Fred's personal history, not
/// JD role requirements, and mixing them would let a JD keyword masquerade as something
/// Fred has verified evidence for. No LLM call, no embeddings, no network.
public enum JDProfileAnalyzer {
    public static let maxFocusSuggestions = 4
    public static let maxSupportingSuggestions = 4
    public static let maxRoleContextLines = 6
    public static let minItemScore = 4
    private static let longSegmentSentenceSplitThreshold = 200

    public static func analyze(
        fullJobDescription: String,
        roleTitle: String,
        items: [KnowledgeItem]
    ) -> JDAnalysisResult {
        let jdNorm = TextNormalizer.normalize(fullJobDescription)
        guard !jdNorm.isEmpty else { return .empty }

        let jdTokens = Set(TextNormalizer.tokenize(fullJobDescription))
        let roleTitleTokens = Set(TextNormalizer.tokenize(roleTitle))

        // profile.core and boundary items are never JD-role suggestions: profile.core is
        // the personal-background anchor (not a role requirement), and boundaries are
        // governed by explicit triggers/Matrix truth, never by role emphasis.
        let eligibleItems = items.filter { $0.id != "profile.core" && !$0.isBoundary }

        var scored: [(item: KnowledgeItem, score: Int)] = []
        for item in eligibleItems {
            var score = 0

            for topic in item.topics where TextNormalizer.phraseMatches(phrase: topic, in: jdNorm) {
                score += 12
            }
            for alias in item.aliases where TextNormalizer.phraseMatches(phrase: alias, in: jdNorm) {
                score += 10
            }

            let titleTokens = Set(TextNormalizer.tokenize(item.title))
            let titleOverlap = titleTokens.intersection(jdTokens).count
            score += min(titleOverlap * 4, 12)

            let catNorm = TextNormalizer.normalize(item.category)
            if !catNorm.isEmpty, TextNormalizer.phraseMatches(phrase: catNorm, in: jdNorm) || jdTokens.contains(catNorm) {
                score += 4
            }

            if !roleTitleTokens.isEmpty {
                let roleOverlap = titleTokens.intersection(roleTitleTokens).count
                score += min(roleOverlap * 2, 6)
            }

            if score >= minItemScore {
                scored.append((item, score))
            }
        }

        // Deterministic order: score desc, then item ID asc.
        let ranked = scored.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            return a.item.id < b.item.id
        }

        let focus = Array(ranked.prefix(maxFocusSuggestions))
        let support = Array(ranked.dropFirst(focus.count).prefix(maxSupportingSuggestions))

        let roleContext = extractRoleContext(from: fullJobDescription, targetItems: focus.map(\.item) + support.map(\.item))

        return JDAnalysisResult(
            focusSuggestions: focus.map { JDAnalysisResult.ScoredItem(itemID: $0.item.id, score: $0.score) },
            supportingSuggestions: support.map { JDAnalysisResult.ScoredItem(itemID: $0.item.id, score: $0.score) },
            roleContextLines: roleContext
        )
    }

    /// Extractive only: every produced line is exact JD wording, restored to source order.
    /// Never fabricates a summary — a JD with no scoring items produces no context lines.
    private static func extractRoleContext(from jobDescription: String, targetItems: [KnowledgeItem]) -> [String] {
        guard !targetItems.isEmpty else { return [] }

        var targetTokens = Set<String>()
        for item in targetItems {
            targetTokens.formUnion(TextNormalizer.tokenize(item.title))
            targetTokens.formUnion(TextNormalizer.tokenize(item.category))
            for topic in item.topics { targetTokens.formUnion(TextNormalizer.tokenize(topic)) }
            for alias in item.aliases { targetTokens.formUnion(TextNormalizer.tokenize(alias)) }
        }
        guard !targetTokens.isEmpty else { return [] }

        let segments = segmentJobDescription(jobDescription)
        guard !segments.isEmpty else { return [] }

        var scoredSegments: [(index: Int, text: String, score: Int)] = []
        for (index, segment) in segments.enumerated() {
            let segmentTokens = Set(TextNormalizer.tokenize(segment))
            let overlap = segmentTokens.intersection(targetTokens).count
            if overlap > 0 {
                scoredSegments.append((index, segment, overlap))
            }
        }

        let topSegments = scoredSegments
            .sorted { a, b in
                if a.score != b.score { return a.score > b.score }
                return a.index < b.index
            }
            .prefix(maxRoleContextLines)

        return topSegments
            .sorted { $0.index < $1.index }
            .map { String($0.text.prefix(InterviewProfile.maxRoleContextLineLength)) }
    }

    /// Splits into nonempty lines/bullets (bullet markers stripped), then splits any very
    /// long line into sentences so a single dense paragraph doesn't dominate the context.
    private static func segmentJobDescription(_ text: String) -> [String] {
        let rawLines = text.components(separatedBy: .newlines)
        var segments: [String] = []
        for rawLine in rawLines {
            let cleaned = stripBulletMarker(rawLine).trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty else { continue }
            if cleaned.count > longSegmentSentenceSplitThreshold {
                segments.append(contentsOf: splitIntoSentences(cleaned))
            } else {
                segments.append(cleaned)
            }
        }
        return segments
    }

    private static func stripBulletMarker(_ line: String) -> String {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        let bulletPrefixes = ["- ", "* ", "\u{2022} ", "\u{00B7} "]
        for prefix in bulletPrefixes where trimmed.hasPrefix(prefix) {
            trimmed.removeFirst(prefix.count)
            break
        }
        return trimmed
    }

    private static func splitIntoSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for char in text {
            current.append(char)
            if char == "." || char == "!" || char == "?" {
                let trimmed = current.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty { sentences.append(trimmed) }
                current = ""
            }
        }
        let remainder = current.trimmingCharacters(in: .whitespaces)
        if !remainder.isEmpty { sentences.append(remainder) }
        return sentences
    }
}
