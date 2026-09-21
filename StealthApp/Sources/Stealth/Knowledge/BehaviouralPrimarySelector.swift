import Foundation

/// Deterministic selector deciding whether one verified item is sufficiently
/// event-specific to be exposed as the single PRIMARY VERIFIED EXAMPLE for a
/// behavioural answer.
///
/// This is a distinct concept from `KnowledgeRetriever.isPreciseMatch`: that
/// predicate governs general retrieval confidence and stays broad by design
/// (a single generic topic token, e.g. "inventory", is enough to be a useful
/// retrieval candidate). This selector answers a narrower question — event
/// identity — and requires stronger, more specific evidence before letting
/// one item become "the" past-event story. A broad responsibility item must
/// never win this just because it shares one generic domain word with the
/// question.
public enum BehaviouralPrimarySelector {
    public struct Query {
        public let norm: String
        public let tokens: Set<String>

        public init(norm: String, tokens: Set<String>) {
            self.norm = norm
            self.tokens = tokens
        }
    }

    /// `itemID == nil` means no candidate cleared the event-specific gate —
    /// callers must never force a primary in that case. The metric fields
    /// describe the winning candidate (all zero when `itemID` is nil).
    public struct Outcome {
        public let itemID: String?
        public let phraseHits: Int
        public let discriminativeOverlap: Int
        public let totalOverlap: Int

        public static let none = Outcome(itemID: nil, phraseHits: 0, discriminativeOverlap: 0, totalOverlap: 0)
    }

    private struct CandidateSignals {
        let item: KnowledgeItem
        let position: Int
        let aliasPhraseHits: Int
        let topicPhraseHits: Int
        let overlap: Set<String>
        let discriminativeOverlapCount: Int
        let titleOverlapCount: Int
        let eligible: Bool
    }

    /// Event-text token set for one item: title + topics + aliases + evidence + outcomes.
    /// Deliberately excludes category, priority, boundary text, and bridges — none of
    /// those establish that an item describes one specific past event.
    private static func eventTokens(for item: KnowledgeItem) -> Set<String> {
        var tokens = Set<String>()
        tokens.formUnion(TextNormalizer.tokenize(item.title))
        for topic in item.topics { tokens.formUnion(TextNormalizer.tokenize(topic)) }
        for alias in item.aliases { tokens.formUnion(TextNormalizer.tokenize(alias)) }
        for ev in item.evidence { tokens.formUnion(TextNormalizer.tokenize(ev)) }
        for out in item.outcomes { tokens.formUnion(TextNormalizer.tokenize(out)) }
        return tokens
    }

    /// Counts exact phrase matches (question or any subquery) among `phrases` that
    /// themselves contain at least two meaningful tokens. A one-token phrase such as
    /// "inventory" or "system" can never contribute a strong phrase signal.
    private static func multiTokenPhraseHits(phrases: [String], query: Query, subqueries: [Query]) -> Int {
        var hits = 0
        for phrase in phrases {
            guard TextNormalizer.tokenize(phrase).count >= 2 else { continue }
            if TextNormalizer.phraseMatches(phrase: phrase, in: query.norm) {
                hits += 1
                continue
            }
            if subqueries.contains(where: { TextNormalizer.phraseMatches(phrase: phrase, in: $0.norm) }) {
                hits += 1
            }
        }
        return hits
    }

    /// Selects the single behavioural-primary item, or `.none` if no candidate clears
    /// the event-specific gate. `candidates` must already be restricted by the caller to
    /// the eligible pool (behavioural-capable, non-boundary, has evidence/outcomes, and
    /// part of this turn's normal retrieval selection), in that selection's own order —
    /// the final tie-break falls back to this order and never re-ranks it.
    public static func select(candidates: [KnowledgeItem], query: Query, subqueries: [Query]) -> Outcome {
        guard !candidates.isEmpty else { return .none }

        var allQueryTokens = query.tokens
        for sub in subqueries { allQueryTokens.formUnion(sub.tokens) }

        let eventTokenSets = candidates.map { eventTokens(for: $0) }

        // Document frequency across the eligible candidate pool only (not the whole
        // knowledge base) — a token discriminates candidates for THIS question, not
        // globally.
        var documentFrequency = [String: Int]()
        for tokens in eventTokenSets {
            for token in tokens {
                documentFrequency[token, default: 0] += 1
            }
        }
        let candidateCount = candidates.count
        let discriminativeThreshold = max(2, Int(ceil(Double(candidateCount) * 0.25)))
        func isDiscriminative(_ token: String) -> Bool {
            (documentFrequency[token] ?? 0) <= discriminativeThreshold
        }

        var signals = [CandidateSignals]()
        signals.reserveCapacity(candidates.count)
        for (index, item) in candidates.enumerated() {
            let overlap = eventTokenSets[index].intersection(allQueryTokens)
            let aliasHits = multiTokenPhraseHits(phrases: item.aliases, query: query, subqueries: subqueries)
            let topicHits = multiTokenPhraseHits(phrases: item.topics, query: query, subqueries: subqueries)
            let discriminativeOverlapCount = overlap.filter(isDiscriminative).count
            let gateA = overlap.count >= 3
            let gateB = overlap.count >= 2 && discriminativeOverlapCount >= 1
            let titleOverlapCount = Set(TextNormalizer.tokenize(item.title)).intersection(allQueryTokens).count

            signals.append(CandidateSignals(
                item: item,
                position: index,
                aliasPhraseHits: aliasHits,
                topicPhraseHits: topicHits,
                overlap: overlap,
                discriminativeOverlapCount: discriminativeOverlapCount,
                titleOverlapCount: titleOverlapCount,
                eligible: aliasHits > 0 || topicHits > 0 || gateA || gateB
            ))
        }

        // Tie-break order (most to least specific), position last:
        // 1. exact multi-token alias phrase hits
        // 2. exact multi-token topic phrase hits
        // 3. discriminative overlapping tokens
        // 4. total distinct meaningful overlapping tokens
        // 5. title-token overlap
        // 6. caller's existing order (already-selected retrieval order)
        guard let winner = signals.filter(\.eligible).min(by: { a, b in
            if a.aliasPhraseHits != b.aliasPhraseHits { return a.aliasPhraseHits > b.aliasPhraseHits }
            if a.topicPhraseHits != b.topicPhraseHits { return a.topicPhraseHits > b.topicPhraseHits }
            if a.discriminativeOverlapCount != b.discriminativeOverlapCount { return a.discriminativeOverlapCount > b.discriminativeOverlapCount }
            if a.overlap.count != b.overlap.count { return a.overlap.count > b.overlap.count }
            if a.titleOverlapCount != b.titleOverlapCount { return a.titleOverlapCount > b.titleOverlapCount }
            return a.position < b.position
        }) else {
            return .none
        }

        return Outcome(
            itemID: winner.item.id,
            phraseHits: winner.aliasPhraseHits + winner.topicPhraseHits,
            discriminativeOverlap: winner.discriminativeOverlapCount,
            totalOverlap: winner.overlap.count
        )
    }
}
