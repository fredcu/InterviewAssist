import Foundation

/// Deterministic selector deciding whether one verified item is sufficiently
/// event-specific to be exposed as the single PRIMARY VERIFIED EXAMPLE for a
/// behavioural answer.
///
/// Distinct from `KnowledgeRetriever.isPreciseMatch`, which stays broad on purpose
/// (general retrieval confidence). This selector answers "is this THE specific past
/// event the question asked about?" and abstains (`itemID == nil`) whenever the
/// evidence can't clearly separate the candidates — a wrong story is worse than none.
public enum BehaviouralPrimarySelector {
    public struct Query {
        public let norm: String
        public let tokens: Set<String>

        public init(norm: String, tokens: Set<String>) {
            self.norm = norm
            self.tokens = tokens
        }
    }

    public enum Confidence: String {
        case high
        case ambiguous
        case none
    }

    public struct Signals: Equatable {
        public let itemID: String
        public let discriminativeOverlap: Int
        public let totalOverlap: Int
        public let strongPhrases: Int
        public let titleOverlap: Int
        public let eligible: Bool
    }

    /// `itemID` is non-nil only when `confidence == .high`. `top`/`runner` are
    /// diagnostic: for `.ambiguous`, `runner` is the first competitor (in ranking order)
    /// that blocked acceptance; for `.high`, the second-ranked eligible candidate.
    public struct Outcome {
        public let itemID: String?
        public let confidence: Confidence
        public let top: Signals?
        public let runner: Signals?
        /// Every input candidate's signals, in input order (diagnostics only).
        public let candidates: [Signals]

        public static let none = Outcome(itemID: nil, confidence: .none, top: nil, runner: nil, candidates: [])
    }

    /// Interview framing words that carry no event identity ("Tell me about a time…").
    /// Selector-local on purpose: `TextNormalizer.stopWords` also drives retrieval.
    static let scaffoldingTokens: Set<String> = [
        "tell", "about", "time", "example", "examples", "give", "describe", "situation",
        "occasion", "instance", "share", "walk", "through", "deal", "dealt", "handle", "handled"
    ]

    private struct Candidate {
        let item: KnowledgeItem
        let position: Int
        let signals: Signals
    }

    private static func tokens(_ text: String) -> [String] {
        TextNormalizer.tokenize(text)
    }

    private static func eventTokens(for item: KnowledgeItem) -> Set<String> {
        var result = identityTokens(for: item)
        for ev in item.evidence { result.formUnion(tokens(ev)) }
        for out in item.outcomes { result.formUnion(tokens(out)) }
        return result
    }

    private static func identityTokens(for item: KnowledgeItem) -> Set<String> {
        var result = Set(tokens(item.title))
        for phrase in item.topics + item.aliases { result.formUnion(tokens(phrase)) }
        return result
    }

    /// Selects the single behavioural-primary item. `candidates` is the complete eligible
    /// pool from the retriever (selected items, retrieval order, behavioural-capable,
    /// non-boundary, not the profile fallback, with evidence or outcomes).
    public static func select(candidates: [KnowledgeItem], query: Query, subqueries: [Query]) -> Outcome {
        guard !candidates.isEmpty else { return .none }

        var queryTokens = query.tokens
        for sub in subqueries { queryTokens.formUnion(sub.tokens) }
        queryTokens.subtract(scaffoldingTokens)
        let queryNorms = [query.norm] + subqueries.map(\.norm)

        // Document frequency over the full input pool, computed once before eligibility.
        let eventSets = candidates.map(eventTokens(for:))
        var documentFrequency = [String: Int]()
        for set in eventSets {
            for token in set { documentFrequency[token, default: 0] += 1 }
        }
        func isDiscriminative(_ token: String) -> Bool { documentFrequency[token] == 1 }

        let scored: [Candidate] = candidates.enumerated().map { index, item in
            let overlap = eventSets[index].intersection(queryTokens)
            let discriminative = overlap.filter(isDiscriminative)

            var strongPhrases = 0
            for phrase in item.topics + item.aliases {
                let phraseTokens = tokens(phrase).filter { !scaffoldingTokens.contains($0) }
                guard phraseTokens.count >= 2,
                      queryNorms.contains(where: { TextNormalizer.phraseMatches(phrase: phrase, in: $0) })
                else { continue }
                if phraseTokens.count >= 3 || phraseTokens.contains(where: isDiscriminative) {
                    strongPhrases += 1
                }
            }

            let identityOverlap = !identityTokens(for: item).isDisjoint(with: overlap)

            // With a single candidate every overlapping token is trivially "discriminative",
            // so the frequency-based gates additionally need the question to name the story's
            // own title — incidental evidence-prose words alone must not crown it.
            let titleOverlap = Set(tokens(item.title)).intersection(queryTokens).count
            let frequencyGatesApply = candidates.count > 1 || titleOverlap > 0
            let gateA = strongPhrases > 0
            let gateB = frequencyGatesApply && overlap.count >= 3 && discriminative.count >= 1
            let gateC = frequencyGatesApply && overlap.count >= 2 && discriminative.count >= 2 && identityOverlap

            return Candidate(
                item: item,
                position: index,
                signals: Signals(
                    itemID: item.id,
                    discriminativeOverlap: discriminative.count,
                    totalOverlap: overlap.count,
                    strongPhrases: strongPhrases,
                    titleOverlap: titleOverlap,
                    eligible: gateA || gateB || gateC
                )
            )
        }

        let ranked = scored.filter(\.signals.eligible).sorted { a, b in
            let x = a.signals, y = b.signals
            if x.discriminativeOverlap != y.discriminativeOverlap { return x.discriminativeOverlap > y.discriminativeOverlap }
            if x.totalOverlap != y.totalOverlap { return x.totalOverlap > y.totalOverlap }
            if x.strongPhrases != y.strongPhrases { return x.strongPhrases > y.strongPhrases }
            if x.titleOverlap != y.titleOverlap { return x.titleOverlap > y.titleOverlap }
            return a.position < b.position
        }

        let all = scored.map(\.signals)
        guard let top = ranked.first else {
            return Outcome(itemID: nil, confidence: .none, top: nil, runner: nil, candidates: all)
        }

        // The top candidate must clearly beat EVERY other eligible candidate; beating
        // only the second-ranked one is not enough. No fallback to a lower-ranked item.
        for competitor in ranked.dropFirst() where !clearlyBeats(top.signals, competitor.signals) {
            return Outcome(itemID: nil, confidence: .ambiguous, top: top.signals, runner: competitor.signals, candidates: all)
        }

        // A top with no strong phrase wins only on shared-token rarity. An ineligible
        // candidate matching at least as many question tokens is then an equally plausible
        // story whose tokens merely happened to be shared, so abstain rather than guess.
        if top.signals.strongPhrases == 0,
           let competitor = scored.first(where: { !$0.signals.eligible && $0.signals.totalOverlap >= top.signals.totalOverlap }) {
            return Outcome(itemID: nil, confidence: .ambiguous, top: top.signals, runner: competitor.signals, candidates: all)
        }

        return Outcome(itemID: top.item.id, confidence: .high, top: top.signals, runner: ranked.dropFirst().first?.signals, candidates: all)
    }

    static func clearlyBeats(_ top: Signals, _ runner: Signals) -> Bool {
        if top.discriminativeOverlap >= runner.discriminativeOverlap + 1 && top.totalOverlap >= runner.totalOverlap { return true }
        if top.totalOverlap >= runner.totalOverlap + 2 && top.discriminativeOverlap >= 1 { return true }
        if top.strongPhrases >= 1 && runner.strongPhrases == 0 && top.totalOverlap >= runner.totalOverlap { return true }
        return false
    }
}
