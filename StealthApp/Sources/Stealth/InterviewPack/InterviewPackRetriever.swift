import Foundation

/// High-level outcome of one interviewer turn against the active pack. A miss is a valid,
/// expected outcome: Phase 3 hands it to the VERIFIED Matrix / generated-reference fallback.
public enum InterviewPackDecision: String, Sendable, Equatable {
    case exact = "PACK_EXACT"
    case followUp = "PACK_FOLLOWUP"
    case miss = "PACK_MISS"
}

/// A searchable section: `Questions` is searched first, `Broad Questions` only after it misses.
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
    /// Last section the new-question cascade searched; `nil` when a parent follow-up decided it.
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
    /// A 1–2 word turn ("SAP?", "Freight?") fully covered by a short text (at most
    /// `topicMaxTextTokens` content words) scores `topicBase` plus `topicSpan` × the share of
    /// that text's weight it covers. Long titles never get a topic hit: two generic words
    /// inside a seven-word question are not a strong match.
    public static let topicBase = 0.7
    public static let topicSpan = 0.3
    public static let topicMaxTextTokens = 3
    /// A weighted (non-exact, non-phrase, non-topic) match needs this many shared content
    /// words, so one generic word can never produce a hit.
    public static let weightedMinimumTokens = 2
    /// Minimum score for a new-question hit in either layer. High enough that a partial
    /// overlap with a long specific question does not shadow a Broad Questions wording.
    public static let exactMinimum = 0.7
    /// Minimum score for an explicit follow-up of the current parent.
    public static let followUpMinimum = 0.5
    /// A hit must beat the next block (or sibling follow-up) by this much.
    public static let minimumMargin = 0.08
    /// A cued contextual probe ("What did you personally do about the negative stock?") stays
    /// in the current parent only if the parent's own text covers this share of its topic words.
    public static let probeParentCoverage = 0.5
}

/// Deterministic, local retrieval over one compiled `InterviewPack`. No network, no
/// embeddings, no LLM, no Matrix, no STAR search. Inert until Phase 3 wires it in.
///
/// A. With a current parent, first resolve a genuine parent-scoped turn: an explicit follow-up
///    of that parent (never another parent's), a generic probe ("Why?"), a low-information
///    deictic probe ("How would you learn that quickly?") once the normal new-question search
///    has confirmed it finds no strong hit of its own, or a cued probe ("What did you
///    personally do about…", "Tell me more about…") about the parent's own topic. Word overlap
///    with the parent alone never keeps a new question in it, and neither does a bare
///    "that"/"it"/"this" when a strong prepared topic switch is right there ("What about that
///    SAP?" still switches).
/// B–D. Otherwise it is a new question: `Questions`, then `Broad Questions`, then PACK_MISS
///    (clearing the family). Each layer needs its own absolute score and margin; Q and B are
///    never ranked together, and a weak Q never blocks a strong B. No document-order winner.
public struct InterviewPackRetriever: Sendable {
    public let pack: InterviewPack

    private let blocks: [Entry]
    private let followUps: [Entry]
    /// Per parent: every stem of its title, phrasings, answer, follow-ups and linked Primary-evidence STAR.
    private let parentText: [InterviewPackFamilyRef: Set<String>]
    private let idf: [String: Double]
    private let unseenIDF: Double

    public init(pack: InterviewPack) {
        self.pack = pack
        var blocks: [Entry] = []
        var followUps: [Entry] = []
        var parentText: [InterviewPackFamilyRef: Set<String>] = [:]

        for (domain, section) in [(InterviewPackSearchDomain.questions, pack.questions), (.broadQuestions, pack.broadQuestions)] {
            for block in section {
                let family: InterviewPackFamilyRef = domain == .questions ? .question(block.id) : .broad(block.id)
                let texts = [block.title] + block.possiblePhrasings
                blocks.append(Entry(itemID: block.id, family: family, domain: domain, order: blocks.count, texts: texts))
                var own = Set((texts + [block.answer]).flatMap(Self.stems))
                if let star = pack.primaryEvidenceStory(for: block) {
                    own.formUnion(Self.stems(star.title + " " + star.evidenceText))
                }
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

        // A. A genuine parent-scoped turn.
        if let parent = state.currentFamily {
            let own = followUps.filter { $0.family == parent }.map { score(query, $0) }
            if let top = ranked(own).first, top.score >= InterviewPackRetrievalTuning.followUpMinimum {
                let margin = own.filter { $0.entry.itemID != top.entry.itemID }.map(\.score).max().map { top.score - $0 }
                if margin.map({ $0 >= InterviewPackRetrievalTuning.minimumMargin }) ?? true {
                    return resolve(top, .followUp, state, margin: margin, domain: nil, reason: "explicit follow-up of current parent")
                }
            }
            if query.isGeneric {
                return contextual(parent, state, reason: "generic probe stays in current parent")
            }
            if isDeicticProbe(query) {
                // A deictic word alone never outranks a strong, clearly-identified prepared
                // hit ("What about that SAP?" must still switch to Q13): let the normal
                // new-question search prove a real family first, and only fall back to
                // continuity when it finds nothing.
                if let hit = bestBlock(query, in: .questions) {
                    return resolve(hit.top, .exact, state, margin: hit.margin, domain: .questions, reason: "Questions match overrides a weak deictic probe",
                                   newTopic: hit.top.entry.family != parent)
                }
                if let hit = bestBlock(query, in: .broadQuestions) {
                    return resolve(hit.top, .exact, state, margin: hit.margin, domain: .broadQuestions, reason: "Broad Questions match overrides a weak deictic probe",
                                   newTopic: hit.top.entry.family != parent)
                }
                return contextual(parent, state, reason: "deictic reference with no independent topic stays in current parent")
            }
            if isCuedProbe(query, about: parent) {
                return contextual(parent, state, reason: "cued probe about the current parent's topic")
            }
        } else if query.isGeneric {
            return miss(state, "generic probe with no current parent", domain: nil)
        }

        // B–D. New question: Questions -> Broad Questions -> PACK_MISS.
        if let hit = bestBlock(query, in: .questions) {
            return resolve(hit.top, .exact, state, margin: hit.margin, domain: .questions, reason: "Questions match",
                           newTopic: state.currentFamily != nil && hit.top.entry.family != state.currentFamily)
        }
        if let hit = bestBlock(query, in: .broadQuestions) {
            return resolve(hit.top, .exact, state, margin: hit.margin, domain: .broadQuestions, reason: "no Questions match; Broad Questions match",
                           newTopic: state.currentFamily != nil && hit.top.entry.family != state.currentFamily)
        }
        return miss(state, "no Questions or Broad Questions match", domain: .broadQuestions)
    }

    /// Broad Questions wordings (titles and phrasings) that can never be reached because the
    /// `Questions` layer already clears its gates on them. Deterministic authoring check.
    public func shadowedBroadWordings() -> [(broadID: String, wording: String, questionID: String)] {
        pack.broadQuestions.flatMap { block in
            ([block.title] + block.possiblePhrasings).compactMap { wording in
                bestBlock(makeQuery(wording), in: .questions).map { (block.id, wording, $0.top.entry.itemID) }
            }
        }
    }

    /// A turn that *candidates* as a bare deictic reference ("that", "it", "this", "those",
    /// "these") with fewer than `weightedMinimumTokens` non-generic words of its own — e.g.
    /// "How would you learn that quickly?", "Which part of it would you learn first?". This is
    /// only a candidacy check: even a single leftover word can be a strong, specific topic
    /// ("What about that SAP?"), so the caller always lets the normal Questions/Broad Questions
    /// search prove a strong new-family hit first and only falls back to continuity when it
    /// finds nothing (Hotfix 1.1) — a deictic word never pre-empts a real prepared-topic switch.
    private func isDeicticProbe(_ query: Query) -> Bool {
        let padded = " \(query.norm) "
        guard Self.deicticWords.contains(where: { padded.contains(" \($0) ") }) else { return false }
        // "that"/"it"/"this" are already stopwords and never reach `content`; "those"/"these"
        // are not, so they are subtracted explicitly to keep the deictic word itself from
        // counting as independent topic content.
        let topic = query.content.subtracting(Self.genericStems).subtracting(Self.deicticStems)
        return topic.count < InterviewPackRetrievalTuning.weightedMinimumTokens
    }

    /// A probe cue plus topic words the current parent's own text covers.
    private func isCuedProbe(_ query: Query, about parent: InterviewPackFamilyRef) -> Bool {
        let padded = " \(query.norm) "
        guard Self.contextualProbeCues.contains(where: { padded.contains(" \($0) ") }) else { return false }
        let topic = query.content.subtracting(Self.genericStems)
        let total = topic.reduce(0) { $0 + weight($1) }
        let covered = topic.intersection(parentText[parent] ?? []).reduce(0) { $0 + weight($1) }
        return total > 0 && covered / total >= InterviewPackRetrievalTuning.probeParentCoverage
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
            if (1...2).contains(query.content.count), query.content.isSubset(of: text.stems),
               text.stems.count <= InterviewPackRetrievalTuning.topicMaxTextTokens, textWeight > 0 {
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

    /// Bare deictic references ("that", "it", "this", "those", "these") checked as whole words
    /// against `query.norm` (unstemmed), matching how `contextualProbeCues` is matched.
    private static let deicticWords = ["that", "it", "this", "those", "these"]
    private static let deicticStems = Set(deicticWords.map(stem))

    /// Phrases that mark a turn as probing the answer just given rather than asking anew.
    private static let contextualProbeCues = [
        "personally", "your role", "your part", "your contribution", "you yourself",
        "tell me more", "tell us more", "more about", "more detail", "elaborate",
        "about that", "about it", "about this", "on that", "that decision", "that situation",
        "at that point", "at that time", "in that case", "in that situation",
    ]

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
