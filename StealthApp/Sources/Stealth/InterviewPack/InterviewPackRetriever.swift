import Foundation

/// High-level outcome of one interviewer turn against the active pack.
public enum InterviewPackDecision: String, Sendable, Equatable {
    case exact = "PACK_EXACT"
    case followUp = "PACK_FOLLOWUP"
    case broad = "PACK_BROAD"
    case miss = "PACK_MISS"
}

public enum InterviewPackBroadIntent: String, Sendable, Equatable {
    /// "Tell me about a time…", "Give me an example…": one prepared past event.
    case pastExample
    /// "How do you…", "What is your approach…": method first, example optional.
    case approach
}

public struct InterviewPackCandidate: Sendable, Equatable {
    public let kind: InterviewPackMatchKind
    /// `Q02`, `Q02.F01`, `QA.erp-wms-sap`, `Reserve STAR`, `Reserve STAR.F01`; for a
    /// contextual follow-up, the family root (`Q06` / `STAR 5`).
    public let itemID: String
    /// `nil` only for Quick Answers.
    public let family: InterviewPackFamilyRef?
    public let score: Double
}

public struct InterviewPackRetrievalDiagnostics: Sendable, Equatable {
    /// Which rule decided the outcome, in plain words.
    public let reason: String
    /// `exact`, `phrase`, `topic`, `weighted`, `story`, `continuity`, `broad` or `none`.
    public let signal: String
    public let score: Double
    /// Top minus best competitor from a different family; `nil` when there was none.
    public let margin: Double?
    public let matchedTokens: [String]
    public let continuityBonus: Double
    public let newTopic: Bool
}

public struct InterviewPackRetrievalResult: Sendable, Equatable {
    public let decision: InterviewPackDecision
    public let selected: InterviewPackCandidate?
    /// Non-empty only for PACK_BROAD; at most `InterviewPackRetrievalTuning.maxBroadCandidates`.
    public let broadCandidates: [InterviewPackCandidate]
    public let broadIntent: InterviewPackBroadIntent?
    public let proposedState: InterviewPackRuntimeState
    public let diagnostics: InterviewPackRetrievalDiagnostics
}

/// Every threshold the retriever uses. Scores are in 0...1.
public enum InterviewPackRetrievalTuning {
    /// Normalised text identical to a title / variant / follow-up / heading.
    public static let exactScore = 1.0
    /// A prepared phrase (3+ words) contained in the turn, or the turn inside it.
    public static let phraseScore = 0.9
    /// A 1–2 token turn ("SAP?", "Inventory accuracy?") fully covered by one text scores
    /// `topicBase` plus `topicSpan` × the share of that text's weight it covers, so a short
    /// heading beats a long title that merely mentions the word.
    public static let topicBase = 0.7
    public static let topicSpan = 0.3
    /// Quick Answer headings are topic keys: a non-behavioural turn of at most
    /// `quickAnswerMaxTokens` content words that names one of a heading's rare words (in at
    /// most `rareTokenMaxEntries` pack items) scores like a topic hit, plus this bonus so the
    /// heading beats a Q variant that merely mentions the same word.
    public static let quickAnswerTopicBonus = 0.1
    public static let quickAnswerMaxTokens = 4
    public static let rareTokenMaxEntries = 3
    /// A weighted (non-exact, non-phrase, non-topic) match needs this many shared content
    /// words, so one generic word can never produce high confidence.
    public static let weightedMinimumTokens = 2
    /// Minimum score for PACK_EXACT / global explicit follow-up and for a topic switch.
    public static let exactMinimum = 0.55
    /// Lower bar for explicit follow-ups inside the current family.
    public static let inFamilyFollowUpMinimum = 0.5
    /// Top must beat the best candidate of any other family by this much.
    public static let minimumMargin = 0.08
    /// Added to current-family candidates when the turn has its own topic words.
    public static let continuityBonus = 0.1
    /// A topic switch must beat the best current-family candidate by this much.
    public static let topicSwitchMargin = 0.1
    /// Share of a turn's weight a current-family text must cover to count as a detailed continuation.
    public static let continuationMinimumCoverage = 0.3
    /// Direct STAR: weighted coverage, distinct matched tokens, and margin over the next STAR.
    public static let storyMinimum = 0.4
    public static let storyMinimumTokens = 2
    public static let storyMargin = 0.15
    /// Evidence-only and follow-up-only token matches count for less than title/capabilities.
    public static let storyEvidenceFactor = 0.6
    public static let storyFollowUpFactor = 0.4
    /// PACK_BROAD candidate formation and deterministic resolution.
    public static let maxBroadCandidates = 3
    /// A broad candidate must explain at least a third of the turn's token weight.
    public static let broadCandidateMinimum = 0.34
    public static let broadSelectMinimum = 0.6
    public static let broadSelectMargin = 0.25
}

/// Deterministic, local retrieval over one compiled `InterviewPack`. No network, no
/// embeddings, no LLM, no Matrix access. Inert until Phase 3 wires it in.
///
/// Priority for one turn:
/// 1. explicit follow-up of the current family
/// 2. strong new-topic switch (turn has topic words and another family clearly wins)
/// 3. generic continuation ("Why?", "What was the result?") stays in the current family
/// 4–6. best of global explicit follow-ups, primary Q title/variants, Quick Answer headings
///      (a hit on the current family's own Q is treated as a continuation)
/// – a non-behavioural turn overlapping the current family's text stays a continuation
/// 7. direct STAR for past-example turns, with score, token and margin gates
/// 8. PACK_BROAD: up to 3 bounded Q/STAR candidates; resolved only when one clearly wins
/// 9. PACK_MISS, clearing the family
public struct InterviewPackRetriever: Sendable {
    public let pack: InterviewPack

    private let entries: [Entry]
    private let idf: [String: Double]
    private let documentFrequency: [String: Int]
    private let unseenIDF: Double

    public init(pack: InterviewPack) {
        self.pack = pack
        var entries: [Entry] = []
        func add(_ kind: InterviewPackMatchKind, _ id: String, _ family: InterviewPackFamilyRef?, texts: [String],
                 identity: [String] = [], evidence: [String] = [], followUps: [String] = [], linkedStory: String? = nil) {
            entries.append(Entry(
                kind: kind, itemID: id, family: family, order: entries.count,
                texts: texts.map { (norm: TextNormalizer.normalize($0), stems: Set(Self.stems($0))) },
                identity: Set(identity.flatMap(Self.stems)),
                evidence: Set(evidence.flatMap(Self.stems)),
                followUpText: Set(followUps.flatMap(Self.stems)),
                linkedStory: linkedStory
            ))
        }
        for q in pack.primaryQuestions {
            let family = InterviewPackFamilyRef.question(q.id)
            add(.primaryQuestion, q.id, family, texts: [q.title] + q.likelyVariants,
                identity: [q.title] + q.likelyVariants, followUps: q.followUps.map(\.question),
                linkedStory: q.primaryEvidence.flatMap(Self.storyID(in:)))
            for f in q.followUps { add(.questionFollowUp, f.id, family, texts: [f.question]) }
        }
        for a in pack.quickAnswers { add(.quickAnswer, a.id, nil, texts: [a.title], identity: [a.title]) }
        for s in pack.starStories {
            let family = InterviewPackFamilyRef.story(s.id)
            add(.story, s.id, family, texts: [], identity: [s.title] + s.capabilities,
                evidence: [s.evidenceText], followUps: s.followUps.map(\.question))
            for f in s.followUps { add(.storyFollowUp, f.id, family, texts: [f.question]) }
        }
        self.entries = entries

        var df: [String: Int] = [:]
        for entry in entries { for token in entry.allStems { df[token, default: 0] += 1 } }
        let n = Double(max(entries.count, 1))
        self.idf = df.mapValues { log(1 + n / Double($0)) }
        self.documentFrequency = df
        self.unseenIDF = log(1 + n)
    }

    public func retrieve(_ text: String, state incoming: InterviewPackRuntimeState) -> InterviewPackRetrievalResult {
        let state = incoming.forPack(pack.id)
        let query = makeQuery(text)
        let family = state.currentFamily

        guard !query.norm.isEmpty else {
            return miss(state, "empty turn")
        }

        let scored = entries.filter { $0.kind != .story }.map { score(query, $0) }

        // 1. Explicit follow-up of the current family.
        if let family {
            let own = scored.filter { $0.entry.family == family && $0.entry.isFollowUp }
            if let top = ranked(own).first, top.score >= InterviewPackRetrievalTuning.inFamilyFollowUpMinimum {
                let margin = own.filter { $0.entry.itemID != top.entry.itemID }.map(\.score).max().map { top.score - $0 }
                if margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true {
                    return resolve(top, .followUp, state, margin: margin, reason: "explicit follow-up of current family")
                }
            }
        }

        // 2. Strong new-topic switch.
        if let family, !query.isGeneric {
            let outside = scored.filter { $0.entry.family != family }
            let insideBest = scored.filter { $0.entry.family == family }.map(\.score).max() ?? 0
            if let top = ranked(outside).first, top.score >= InterviewPackRetrievalTuning.exactMinimum,
               top.score >= insideBest + InterviewPackRetrievalTuning.topicSwitchMargin {
                let margin = competitorMargin(top, in: outside)
                if margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true {
                    return resolve(top, top.entry.isFollowUp ? .followUp : .exact, state, margin: margin,
                                   reason: "strong new topic outside current family", newTopic: true)
                }
            }
        }

        // 3. Generic continuation.
        if let family, query.isGeneric {
            return contextual(family, state, reason: "generic follow-up stays in current family", signal: "continuity")
        }
        if query.isGeneric {
            return miss(state, "generic follow-up with no current family")
        }

        // 4–6. Global explicit follow-ups, primary Qs, Quick Answers.
        let bonus = InterviewPackRetrievalTuning.continuityBonus
        let pool = scored.map { family != nil && $0.entry.family == family ? $0.boosted(by: bonus) : $0 }
        if let top = ranked(pool).first, top.score >= InterviewPackRetrievalTuning.exactMinimum {
            let margin = competitorMargin(top, in: pool)
            if margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true {
                if let family, top.entry.family == family, top.entry.kind == .primaryQuestion, top.signal != "exact" {
                    return contextual(family, state, reason: "turn re-addresses the current family's own question", signal: top.signal, score: top.score)
                }
                return resolve(top, top.entry.isFollowUp ? .followUp : .exact, state, margin: margin,
                               reason: "strongest prepared \(top.entry.kind.rawValue) match", bonus: top.bonus)
            }
        }

        // Detailed continuation: a non-behavioural turn about the current family's own content.
        if let family, query.broadIntent == nil, familyCoverage(query, family) >= InterviewPackRetrievalTuning.continuationMinimumCoverage {
            return contextual(family, state, reason: "turn overlaps current family content", signal: "continuity")
        }

        // 7. Direct STAR for past-example turns.
        let stories = entries.filter { $0.kind == .story }.map { storyScore(query, $0) }
        if query.broadIntent == .pastExample, let top = ranked(stories).first,
           top.score >= InterviewPackRetrievalTuning.storyMinimum,
           top.matched.count >= InterviewPackRetrievalTuning.storyMinimumTokens {
            let margin = competitorMargin(top, in: stories)
            if margin.map({ $0 >= InterviewPackRetrievalTuning.storyMargin }) ?? true {
                return resolve(top, .exact, state, margin: margin, reason: "direct STAR is the one clearly relevant prepared event")
            }
        }

        // 8. PACK_BROAD.
        if let intent = query.broadIntent {
            return broad(query, intent: intent, stories: stories, state)
        }

        return miss(state, "no prepared item meaningfully fits")
    }

    // MARK: - Outcomes

    private func resolve(_ top: Scored, _ decision: InterviewPackDecision, _ state: InterviewPackRuntimeState,
                         margin: Double?, reason: String, newTopic: Bool = false, bonus: Double = 0) -> InterviewPackRetrievalResult {
        let candidate = top.candidate
        return InterviewPackRetrievalResult(
            decision: decision, selected: candidate, broadCandidates: [], broadIntent: nil,
            proposedState: state.applying(candidate),
            diagnostics: .init(reason: reason, signal: top.signal, score: top.score, margin: margin,
                               matchedTokens: top.matched.sorted(), continuityBonus: bonus, newTopic: newTopic)
        )
    }

    private func contextual(_ family: InterviewPackFamilyRef, _ state: InterviewPackRuntimeState, reason: String,
                            signal: String, score: Double = 0) -> InterviewPackRetrievalResult {
        let root: String
        switch family { case .question(let id), .story(let id): root = id }
        let candidate = InterviewPackCandidate(kind: .contextualFollowUp, itemID: root, family: family, score: score)
        return InterviewPackRetrievalResult(
            decision: .followUp, selected: candidate, broadCandidates: [], broadIntent: nil,
            proposedState: state.applying(candidate),
            diagnostics: .init(reason: reason, signal: signal, score: score, margin: nil, matchedTokens: [], continuityBonus: 0, newTopic: false)
        )
    }

    private func broad(_ query: Query, intent: InterviewPackBroadIntent, stories: [Scored], _ state: InterviewPackRuntimeState) -> InterviewPackRetrievalResult {
        let questions = entries.filter { $0.kind == .primaryQuestion }.map { coverageScore(query, $0, tokens: $0.identity, signal: "broad") }
        let fitting = (questions + stories).filter { $0.score >= InterviewPackRetrievalTuning.broadCandidateMinimum && !$0.matched.isEmpty }
        // A STAR already carried as a fitting Q's primary evidence is the same event.
        let linked = Set(fitting.compactMap(\.entry.linkedStory))
        let bounded = Array(ranked(fitting.filter { $0.entry.kind != .story || !linked.contains($0.entry.itemID) })
            .prefix(InterviewPackRetrievalTuning.maxBroadCandidates))

        guard let top = bounded.first else {
            return miss(state, "broad \(intent.rawValue) turn but no prepared item fits")
        }
        let candidates = bounded.map { Scored(entry: $0.entry, score: $0.score, signal: "broad", matched: $0.matched).candidate(kind: .broad) }
        let margin = bounded.count > 1 ? top.score - bounded[1].score : nil
        let clearWinner = top.score >= InterviewPackRetrievalTuning.broadSelectMinimum
            && (margin ?? 1) >= InterviewPackRetrievalTuning.broadSelectMargin
        let selected = clearWinner ? candidates[0] : nil
        return InterviewPackRetrievalResult(
            decision: .broad, selected: selected, broadCandidates: candidates, broadIntent: intent,
            proposedState: selected.map { state.applying($0) } ?? state.cleared(kind: .broad),
            diagnostics: .init(
                reason: clearWinner ? "broad turn with one clear candidate" : "broad turn, candidates left for Phase 3 to choose",
                signal: "broad", score: top.score, margin: margin, matchedTokens: top.matched.sorted(), continuityBonus: 0, newTopic: false
            )
        )
    }

    private func miss(_ state: InterviewPackRuntimeState, _ reason: String) -> InterviewPackRetrievalResult {
        InterviewPackRetrievalResult(
            decision: .miss, selected: nil, broadCandidates: [], broadIntent: nil,
            proposedState: state.cleared(kind: nil),
            diagnostics: .init(reason: reason, signal: "none", score: 0, margin: nil, matchedTokens: [], continuityBonus: 0, newTopic: false)
        )
    }

    // MARK: - Scoring

    private struct Entry: Sendable {
        let kind: InterviewPackMatchKind
        let itemID: String
        let family: InterviewPackFamilyRef?
        let order: Int
        /// (normalised text, content stems) per matchable text.
        let texts: [(norm: String, stems: Set<String>)]
        let identity: Set<String>
        let evidence: Set<String>
        let followUpText: Set<String>
        /// For a Q: the STAR named by its Primary evidence.
        let linkedStory: String?

        var isFollowUp: Bool { kind == .questionFollowUp || kind == .storyFollowUp }
        /// Candidates of the same family (or the same Quick Answer) never compete for margin.
        var group: String {
            switch family {
            case .question(let id)?: return "Q:" + id
            case .story(let id)?: return "S:" + id
            case nil: return "A:" + itemID
            }
        }
        var allStems: Set<String> {
            texts.reduce(identity.union(evidence).union(followUpText)) { $0.union($1.stems) }
        }
    }

    private struct Scored: Sendable {
        let entry: Entry
        let score: Double
        let signal: String
        let matched: Set<String>
        var bonus: Double = 0

        func boosted(by amount: Double) -> Scored {
            Scored(entry: entry, score: score + amount, signal: signal, matched: matched, bonus: amount)
        }

        var candidate: InterviewPackCandidate { candidate(kind: entry.kind) }

        func candidate(kind: InterviewPackMatchKind) -> InterviewPackCandidate {
            InterviewPackCandidate(kind: kind, itemID: entry.itemID, family: entry.family, score: score)
        }
    }

    private struct Query {
        let norm: String
        let content: Set<String>
        let isGeneric: Bool
        let broadIntent: InterviewPackBroadIntent?
    }

    /// Score desc, then follow-up before Q before Quick Answer before STAR, then document order.
    private func ranked(_ items: [Scored]) -> [Scored] {
        func priority(_ kind: InterviewPackMatchKind) -> Int {
            switch kind {
            case .questionFollowUp, .storyFollowUp: return 0
            case .primaryQuestion: return 1
            case .quickAnswer: return 2
            default: return 3
            }
        }
        return items.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if priority($0.entry.kind) != priority($1.entry.kind) { return priority($0.entry.kind) < priority($1.entry.kind) }
            return $0.entry.order < $1.entry.order
        }
    }

    private func competitorMargin(_ top: Scored, in items: [Scored]) -> Double? {
        items.filter { $0.entry.group != top.entry.group }.map(\.score).max().map { top.score - $0 }
    }

    private func weight(_ token: String) -> Double { idf[token] ?? unseenIDF }

    private func score(_ query: Query, _ entry: Entry) -> Scored {
        var best = Scored(entry: entry, score: 0, signal: "none", matched: [])
        let paddedQuery = " \(query.norm) "
        for text in entry.texts {
            let matched = query.content.intersection(text.stems)
            var score = 0.0
            var signal = "none"
            func consider(_ value: Double, _ name: String) { if value > score { score = value; signal = name } }

            if query.norm == text.norm { consider(InterviewPackRetrievalTuning.exactScore, "exact") }
            let textWords = text.norm.split(separator: " ").count
            if textWords >= 3, paddedQuery.contains(" \(text.norm) ") {
                consider(InterviewPackRetrievalTuning.phraseScore, "phrase")
            }
            if !query.content.isEmpty, query.content.isSubset(of: text.stems), query.norm.split(separator: " ").count >= 3,
               " \(text.norm) ".contains(paddedQuery) {
                consider(InterviewPackRetrievalTuning.phraseScore, "phrase")
            }
            let shared = matched.reduce(0) { $0 + weight($1) }
            let textWeight = text.stems.reduce(0) { $0 + weight($1) }
            if textWeight > 0, query.broadIntent != .pastExample {
                let topic = InterviewPackRetrievalTuning.topicBase + InterviewPackRetrievalTuning.topicSpan * shared / textWeight
                if entry.kind == .quickAnswer {
                    let namesRareWord = matched.contains { (documentFrequency[$0] ?? 0) <= InterviewPackRetrievalTuning.rareTokenMaxEntries }
                    if query.content.count <= InterviewPackRetrievalTuning.quickAnswerMaxTokens, namesRareWord || query.content.isSubset(of: text.stems) {
                        consider(topic + InterviewPackRetrievalTuning.quickAnswerTopicBonus, "topic")
                    }
                } else if (1...2).contains(query.content.count), query.content.isSubset(of: text.stems) {
                    consider(topic, "topic")
                }
            }
            let total = query.content.reduce(0) { $0 + weight($1) } + textWeight
            if total > 0, matched.count >= InterviewPackRetrievalTuning.weightedMinimumTokens {
                consider(2 * shared / total, "weighted")
            }

            if score > best.score { best = Scored(entry: entry, score: score, signal: signal, matched: matched) }
        }
        return best
    }

    /// Share of the turn's token weight found in `tokens`.
    private func coverageScore(_ query: Query, _ entry: Entry, tokens: Set<String>, signal: String) -> Scored {
        let total = query.content.reduce(0) { $0 + weight($1) }
        let matched = query.content.intersection(tokens)
        let score = total > 0 ? matched.reduce(0) { $0 + weight($1) } / total : 0
        return Scored(entry: entry, score: score, signal: signal, matched: matched)
    }

    /// Coverage where title/capabilities count fully and evidence / follow-up text count less.
    private func storyScore(_ query: Query, _ entry: Entry) -> Scored {
        let total = query.content.reduce(0) { $0 + weight($1) }
        var shared = 0.0
        var matched = Set<String>()
        for token in query.content {
            let factor = entry.identity.contains(token) ? 1
                : entry.evidence.contains(token) ? InterviewPackRetrievalTuning.storyEvidenceFactor
                : entry.followUpText.contains(token) ? InterviewPackRetrievalTuning.storyFollowUpFactor : 0
            if factor > 0 { shared += weight(token) * factor; matched.insert(token) }
        }
        return Scored(entry: entry, score: total > 0 ? shared / total : 0, signal: "story", matched: matched)
    }

    /// Coverage of the turn by everything in the current family, including its linked STAR.
    private func familyCoverage(_ query: Query, _ family: InterviewPackFamilyRef) -> Double {
        var tokens = Set<String>()
        var linked: String?
        for entry in entries where entry.family == family {
            tokens.formUnion(entry.allStems)
            linked = linked ?? entry.linkedStory
        }
        if let linked { for entry in entries where entry.family == .story(linked) { tokens.formUnion(entry.allStems) } }
        let total = query.content.reduce(0) { $0 + weight($1) }
        return total > 0 ? query.content.intersection(tokens).reduce(0) { $0 + weight($1) } / total : 0
    }

    // MARK: - Text

    private func makeQuery(_ text: String) -> Query {
        let norm = TextNormalizer.normalize(text)
        let content = Set(Self.stems(text))
        return Query(
            norm: norm,
            content: content,
            isGeneric: content.isSubset(of: Self.genericStems),
            broadIntent: Self.broadIntent(norm)
        )
    }

    private static func broadIntent(_ norm: String) -> InterviewPackBroadIntent? {
        let padded = " \(norm) "
        if approachCues.contains(where: { padded.contains(" \($0) ") }) { return .approach }
        if pastExampleCues.contains(where: { padded.contains(" \($0) ") }) { return .pastExample }
        return nil
    }

    private static let pastExampleCues = [
        "tell me about a", "tell us about a", "tell me about an", "tell us about an",
        "give me an example", "give us an example", "give an example",
        "describe a", "describe an", "when have you", "have you ever",
    ]
    private static let approachCues = [
        "how do you", "what is your approach", "what s your approach", "how would you normally", "what steps do you take",
    ]

    /// Interview framing words that name no topic.
    private static let frameStems = Set([
        "tell", "us", "about", "time", "times", "example", "examples", "give", "describe", "share", "walk",
        "through", "talk", "please", "like", "think", "something", "anything", "situation", "used", "use",
        "using", "ever", "occasion", "instance", "really", "just", "also", "one",
    ].map(stem))

    /// Words that carry no topic of their own in a follow-up turn ("What was the result?").
    private static let genericStems = Set([
        "happen", "happened", "next", "personally", "personal", "role", "result", "results", "outcome",
        "change", "changed", "learn", "learned", "learnt", "lesson", "lessons", "decide", "decided", "decision",
        "respond", "responded", "response", "react", "reacted", "differently", "explain", "detail", "details",
        "more", "elaborate", "mean", "else", "impact", "after", "afterwards", "exactly", "specifically",
        "real", "further", "go", "went", "actually", "part", "contribution", "own", "doing", "done", "then",
    ].map(stem))

    /// Content stems: normalised tokens without stop words or framing words.
    static func stems(_ text: String) -> [String] {
        TextNormalizer.tokenize(text).map(stem).filter { !frameStems.contains($0) }
    }

    /// Minimal deterministic stemmer so "saved"/"save", "prioritise"/"priorities" meet:
    /// strip up to two common suffixes, then keep the first six characters.
    /// ponytail: crude truncation stemmer; swap for a real stemmer if collisions show up in probes.
    static func stem(_ token: String) -> String {
        var word = token
        for _ in 0..<2 {
            if word.count > 4, word.hasSuffix("ies") {
                word = String(word.dropLast(3)) + "y"
                continue
            }
            guard let suffix = ["ing", "ed", "es", "s", "e"].first(where: {
                word.hasSuffix($0) && word.count - $0.count >= 3 && !($0 == "s" && word.hasSuffix("ss"))
            }) else { break }
            word = String(word.dropLast(suffix.count))
        }
        return String(word.prefix(6))
    }

    /// `STAR 1` / `Reserve STAR` at the start of a Primary evidence value.
    private static func storyID(in value: String) -> String? {
        let words = value.split(whereSeparator: \.isWhitespace).map { $0.trimmingCharacters(in: .punctuationCharacters) }
        if words.count >= 2, words[0] == "Reserve", words[1] == "STAR" { return "Reserve STAR" }
        if words.count >= 2, words[0] == "STAR", Int(words[1]) != nil { return "STAR \(words[1])" }
        return nil
    }
}
