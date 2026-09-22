import Foundation

/// High-level outcome of one interviewer turn against the active pack. A miss is a valid,
/// expected outcome: Phase 3 hands it to the VERIFIED Matrix / generated-reference fallback.
public enum InterviewPackDecision: String, Sendable, Equatable {
    case exact = "PACK_EXACT"
    case followUp = "PACK_FOLLOWUP"
    case miss = "PACK_MISS"
}

/// The one searchable section a new question is looked up in.
public enum InterviewPackSearchDomain: String, Sendable, Equatable {
    case questions
    case broadQuestions
}

public struct InterviewPackCandidate: Sendable, Equatable {
    public let kind: InterviewPackMatchKind
    /// `Q02`, `B01`, `Q02.F01`; for a contextual follow-up, the parent block ID.
    public let itemID: String
    /// Always the parent block.
    public let family: InterviewPackFamilyRef
    public let score: Double
}

public struct InterviewPackRetrievalDiagnostics: Sendable, Equatable {
    /// Which rule decided the outcome, in plain words.
    public let reason: String
    /// `exact`, `phrase`, `topic`, `weighted`, `continuity` or `none`.
    public let signal: String
    public let score: Double
    /// Top minus the next block (or sibling follow-up); `nil` when there was none.
    public let margin: Double?
    public let matchedTokens: [String]
    /// Section a new question was classified into; `nil` when no new-question search decided it.
    public let domain: InterviewPackSearchDomain?
    public let newTopic: Bool
}

public struct InterviewPackRetrievalResult: Sendable, Equatable {
    public let decision: InterviewPackDecision
    public let selected: InterviewPackCandidate?
    public let proposedState: InterviewPackRuntimeState
    public let diagnostics: InterviewPackRetrievalDiagnostics
}

/// Every threshold the retriever uses. Scores are in 0...1.
public enum InterviewPackRetrievalTuning {
    /// Normalised text identical to a canonical question / possible phrasing / follow-up.
    public static let exactScore = 1.0
    /// A prepared phrase (3+ words) contained in the turn, or the turn inside it.
    public static let phraseScore = 0.9
    /// A 1–2 word turn ("SAP?", "Freight?") fully covered by one text scores `topicBase` plus
    /// `topicSpan` × the share of that text's weight it covers, so shorter texts win.
    public static let topicBase = 0.7
    public static let topicSpan = 0.3
    /// A weighted (non-exact, non-phrase, non-topic) match needs this many shared content
    /// words, so one generic word can never produce a hit.
    public static let weightedMinimumTokens = 2
    /// Minimum score for a new-question hit.
    public static let exactMinimum = 0.55
    /// Minimum score for an explicit follow-up of the current parent.
    public static let followUpMinimum = 0.5
    /// A hit must beat the next block (or sibling follow-up) by this much.
    public static let minimumMargin = 0.08
    /// A new question must beat the best follow-up of the current parent by this much.
    public static let topicSwitchMargin = 0.1
    /// Share of a turn's weight the current parent's own text must cover to count as a
    /// detailed continuation rather than an unrelated new topic.
    public static let continuationMinimumCoverage = 0.3
    /// A turn is broad only if it has at most this many content words, all generic.
    public static let broadMaxContentTokens = 4
}

/// Deterministic, local retrieval over one compiled `InterviewPack`. No network, no
/// embeddings, no LLM, no Matrix, no STAR search. Inert until Phase 3 wires it in.
///
/// With a current parent block:
/// 1. a strong new full question (outside the parent) switches to it;
/// 2. otherwise the parent's own explicit follow-ups (never another parent's);
/// 3. a generic probe ("Why?") stays in the parent;
/// 4. a turn about the parent's own content stays in the parent;
/// 5. otherwise PACK_MISS, clearing the family.
///
/// For a new question: classify specific vs broad first (`domain(for:)`), then search only
/// `## Questions` or only `## Broad Questions` — canonical question and possible phrasings —
/// requiring an absolute score and a margin over the next block. No document-order winner.
public struct InterviewPackRetriever: Sendable {
    public let pack: InterviewPack

    private let blocks: [Entry]
    private let followUps: [Entry]
    /// Per parent: every stem of its title, phrasings, answer and follow-ups.
    private let parentText: [InterviewPackFamilyRef: Set<String>]
    /// Normalised canonical questions / phrasings per section, for the authored-domain rule.
    private let authoredText: [InterviewPackSearchDomain: Set<String>]
    private let idf: [String: Double]
    private let unseenIDF: Double

    public init(pack: InterviewPack) {
        self.pack = pack
        var blocks: [Entry] = []
        var followUps: [Entry] = []
        var parentText: [InterviewPackFamilyRef: Set<String>] = [:]
        var authoredText: [InterviewPackSearchDomain: Set<String>] = [:]

        for (domain, section) in [(InterviewPackSearchDomain.questions, pack.questions), (.broadQuestions, pack.broadQuestions)] {
            for block in section {
                let family: InterviewPackFamilyRef = domain == .questions ? .question(block.id) : .broad(block.id)
                let texts = [block.title] + block.possiblePhrasings
                blocks.append(Entry(itemID: block.id, family: family, domain: domain, order: blocks.count, texts: texts))
                authoredText[domain, default: []].formUnion(texts.map(TextNormalizer.normalize))
                var own = Set((texts + [block.answer]).flatMap(Self.stems))
                for f in block.followUps {
                    followUps.append(Entry(itemID: f.id, family: family, domain: domain, order: followUps.count, texts: [f.question]))
                    own.formUnion(Self.stems(f.question + " " + f.answer))
                }
                parentText[family] = own
            }
        }
        self.blocks = blocks
        self.followUps = followUps
        self.parentText = parentText
        self.authoredText = authoredText

        var df: [String: Int] = [:]
        for entry in blocks + followUps {
            for token in entry.texts.reduce(Set<String>(), { $0.union($1.stems) }) { df[token, default: 0] += 1 }
        }
        let n = Double(max(blocks.count + followUps.count, 1))
        self.idf = df.mapValues { log(1 + n / Double($0)) }
        self.unseenIDF = log(1 + n)
    }

    public func retrieve(_ text: String, state incoming: InterviewPackRuntimeState) -> InterviewPackRetrievalResult {
        let state = incoming.forPack(pack.id)
        let query = makeQuery(text)
        guard !query.norm.isEmpty else { return miss(state, "empty turn", domain: nil) }

        let domain = domain(for: query)
        let newQuestion = query.isGeneric ? nil : bestBlock(query, in: domain)

        guard let parent = state.currentFamily else {
            if query.isGeneric { return miss(state, "generic follow-up with no current parent", domain: nil) }
            guard let hit = newQuestion else { return miss(state, "no \(domain.rawValue) block matches strongly enough", domain: domain) }
            return resolve(hit.top, .exact, state, margin: hit.margin, domain: domain, reason: "best \(domain.rawValue) match")
        }

        let own = followUps.filter { $0.family == parent }.map { score(query, $0) }
        let bestOwn = ranked(own).first

        // 1. A strong new full question outside the current parent.
        if let hit = newQuestion, hit.top.entry.family != parent,
           hit.top.score >= (bestOwn?.score ?? 0) + InterviewPackRetrievalTuning.topicSwitchMargin {
            return resolve(hit.top, .exact, state, margin: hit.margin, domain: domain,
                           reason: "new \(domain.rawValue) question outside current parent", newTopic: true)
        }

        // 2. Explicit follow-up of the current parent only.
        if let top = bestOwn, top.score >= InterviewPackRetrievalTuning.followUpMinimum {
            let margin = own.filter { $0.entry.itemID != top.entry.itemID }.map(\.score).max().map { top.score - $0 }
            if margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true {
                return resolve(top, .followUp, state, margin: margin, domain: nil, reason: "explicit follow-up of current parent")
            }
        }

        // The current parent's own question asked again.
        if let hit = newQuestion, hit.top.entry.family == parent {
            return resolve(hit.top, .exact, state, margin: hit.margin, domain: domain, reason: "current parent's question asked again")
        }

        // 3–4. Generic probe, or a turn about the parent's own content.
        if query.isGeneric {
            return contextual(parent, state, reason: "generic follow-up stays in current parent")
        }
        if coverage(query, parentText[parent] ?? []) >= InterviewPackRetrievalTuning.continuationMinimumCoverage {
            return contextual(parent, state, reason: "turn overlaps current parent's content")
        }
        return miss(state, "new topic with no \(domain.rawValue) match", domain: domain)
    }

    /// Specific vs broad, decided before any scoring. A turn written exactly as an authored
    /// canonical question / phrasing belongs to that section. Otherwise it is broad when it
    /// has 1...`broadMaxContentTokens` content words and every one is generic ("challenge",
    /// "priorities", "stakeholders", "pressure"...); anything naming a system, process,
    /// metric or other concrete topic is specific.
    public func domain(for text: String) -> InterviewPackSearchDomain {
        domain(for: makeQuery(text))
    }

    private func domain(for query: Query) -> InterviewPackSearchDomain {
        if authoredText[.broadQuestions]?.contains(query.norm) == true { return .broadQuestions }
        if authoredText[.questions]?.contains(query.norm) == true { return .questions }
        let broad = !query.content.isEmpty
            && query.content.count <= InterviewPackRetrievalTuning.broadMaxContentTokens
            && query.content.isSubset(of: Self.broadStems)
        return broad ? .broadQuestions : .questions
    }

    // MARK: - Outcomes

    private func resolve(_ top: Scored, _ decision: InterviewPackDecision, _ state: InterviewPackRuntimeState,
                         margin: Double?, domain: InterviewPackSearchDomain?, reason: String, newTopic: Bool = false) -> InterviewPackRetrievalResult {
        let kind: InterviewPackMatchKind
        switch (decision, top.entry.domain) {
        case (.followUp, _): kind = .followUp
        case (_, .questions): kind = .question
        case (_, .broadQuestions): kind = .broadQuestion
        }
        let candidate = InterviewPackCandidate(kind: kind, itemID: top.entry.itemID, family: top.entry.family, score: top.score)
        return InterviewPackRetrievalResult(
            decision: decision, selected: candidate, proposedState: state.applying(candidate),
            diagnostics: .init(reason: reason, signal: top.signal, score: top.score, margin: margin,
                               matchedTokens: top.matched.sorted(), domain: domain, newTopic: newTopic)
        )
    }

    private func contextual(_ parent: InterviewPackFamilyRef, _ state: InterviewPackRuntimeState, reason: String) -> InterviewPackRetrievalResult {
        let id: String
        switch parent { case .question(let value), .broad(let value): id = value }
        let candidate = InterviewPackCandidate(kind: .contextualFollowUp, itemID: id, family: parent, score: 0)
        return InterviewPackRetrievalResult(
            decision: .followUp, selected: candidate, proposedState: state.applying(candidate),
            diagnostics: .init(reason: reason, signal: "continuity", score: 0, margin: nil, matchedTokens: [], domain: nil, newTopic: false)
        )
    }

    private func miss(_ state: InterviewPackRuntimeState, _ reason: String, domain: InterviewPackSearchDomain?) -> InterviewPackRetrievalResult {
        InterviewPackRetrievalResult(
            decision: .miss, selected: nil, proposedState: state.cleared(),
            diagnostics: .init(reason: reason, signal: "none", score: 0, margin: nil, matchedTokens: [], domain: domain, newTopic: false)
        )
    }

    // MARK: - Scoring

    private struct Entry: Sendable {
        let itemID: String
        let family: InterviewPackFamilyRef
        let domain: InterviewPackSearchDomain
        let order: Int
        /// (normalised text, content stems) per matchable text.
        let texts: [(norm: String, stems: Set<String>)]

        init(itemID: String, family: InterviewPackFamilyRef, domain: InterviewPackSearchDomain, order: Int, texts: [String]) {
            self.itemID = itemID
            self.family = family
            self.domain = domain
            self.order = order
            self.texts = texts.map { (norm: TextNormalizer.normalize($0), stems: Set(InterviewPackRetriever.stems($0))) }
        }
    }

    private struct Scored: Sendable {
        let entry: Entry
        let score: Double
        let signal: String
        let matched: Set<String>
    }

    private struct Query {
        let norm: String
        let content: Set<String>
        let isGeneric: Bool
    }

    /// Best block of one section, if it clears the absolute score and beats the next block by
    /// the margin. Ambiguity is a miss, never a document-order pick.
    private func bestBlock(_ query: Query, in domain: InterviewPackSearchDomain) -> (top: Scored, margin: Double?)? {
        let scored = blocks.filter { $0.domain == domain }.map { score(query, $0) }
        guard let top = ranked(scored).first, top.score >= InterviewPackRetrievalTuning.exactMinimum else { return nil }
        let margin = scored.filter { $0.entry.itemID != top.entry.itemID }.map(\.score).max().map { top.score - $0 }
        guard margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true else { return nil }
        return (top, margin)
    }

    private func ranked(_ items: [Scored]) -> [Scored] {
        items.sorted { $0.score != $1.score ? $0.score > $1.score : $0.entry.order < $1.entry.order }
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
            if text.norm.split(separator: " ").count >= 3, paddedQuery.contains(" \(text.norm) ") {
                consider(InterviewPackRetrievalTuning.phraseScore, "phrase")
            }
            if !query.content.isEmpty, query.content.isSubset(of: text.stems), query.norm.split(separator: " ").count >= 3,
               " \(text.norm) ".contains(paddedQuery) {
                consider(InterviewPackRetrievalTuning.phraseScore, "phrase")
            }
            let shared = matched.reduce(0) { $0 + weight($1) }
            let textWeight = text.stems.reduce(0) { $0 + weight($1) }
            if (1...2).contains(query.content.count), query.content.isSubset(of: text.stems), textWeight > 0 {
                consider(InterviewPackRetrievalTuning.topicBase + InterviewPackRetrievalTuning.topicSpan * shared / textWeight, "topic")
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
    private func coverage(_ query: Query, _ tokens: Set<String>) -> Double {
        let total = query.content.reduce(0) { $0 + weight($1) }
        return total > 0 ? query.content.intersection(tokens).reduce(0) { $0 + weight($1) } / total : 0
    }

    // MARK: - Text

    private func makeQuery(_ text: String) -> Query {
        let content = Set(Self.stems(text))
        return Query(norm: TextNormalizer.normalize(text), content: content, isGeneric: content.isSubset(of: Self.genericStems))
    }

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

    /// Generic, low-specificity words: a turn made only of these is a broad question.
    /// ponytail: fixed English word list; extend when real interview probes show misses.
    private static let broadStems = Set([
        "challenge", "challenging", "difficult", "difficulty", "problem", "problems", "issue", "issues",
        "priorities", "priority", "prioritise", "prioritize", "competing", "pressure", "stress", "stressful",
        "stakeholder", "stakeholders", "different", "expectations", "manage", "managing", "handle", "handling",
        "deal", "work", "working", "under", "solve", "solving", "face", "faced", "overcome", "mistake",
        "failure", "fail", "failed", "weakness", "weaknesses", "strength", "strengths", "team", "teamwork",
        "deadline", "deadlines", "conflict", "improve", "improved", "improvement", "success", "successful",
        "proud", "achievement", "lead", "leadership", "communicate", "communication", "decisions",
        "feedback", "approach", "style", "colleague", "colleagues", "people", "others", "busy", "several",
        "multiple", "urgent", "things", "tasks", "workload", "organise", "organize", "adapt", "normally",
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
}
