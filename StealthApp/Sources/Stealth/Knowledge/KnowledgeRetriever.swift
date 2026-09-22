import Foundation

/// Deterministic, in-memory retriever for personal Matrix evidence and boundaries.
public final class KnowledgeRetriever: Sendable {
    public let store: KnowledgeStore
    public let maxCoreItems: Int
    public let maxSupportingItems: Int
    public let minPrePriorityScore: Double
    public let strongCurrentLexicalThreshold: Double
    public let maxBehaviouralFallbackItems: Int
    public let maxPersonalExperienceFallbackItems: Int

    /// Deterministic fallback item used when normal retrieval finds no useful match, so
    /// the answer model still gets a small verified personal-background anchor instead of
    /// zero context. Absence of a lexical match must never be treated as evidence Fred has
    /// never done something — this fallback keeps answers grounded without injecting the
    /// entire knowledge base or adding another model call.
    public let profileFallbackItemID: String

    /// Explicit trigger keyword mapping to force-included item IDs.
    public static let boundaryTriggers: [(trigger: String, itemIDs: [String])] = [
        ("sap", ["boundaries.systems", "erp.systems.core"]),
        ("oracle", ["boundaries.systems"]),
        ("dynamics", ["boundaries.systems"]),
        ("ibp", ["boundaries.planning"]),
        ("s&op", ["boundaries.planning"]),
        ("sop", ["boundaries.planning"]),
        ("production scheduling", ["boundaries.planning"]),
        ("factory scheduling", ["boundaries.planning"]),
        ("mape", ["boundaries.planning", "planning.forecast-boundaries", "planning.forecast-core"]),
        ("wape", ["boundaries.planning", "planning.forecast-boundaries", "planning.forecast-core"]),
        ("forecast bias", ["boundaries.planning", "planning.forecast-boundaries", "planning.forecast-core"]),
        ("tender", ["boundaries.procurement"]),
        ("tenders", ["boundaries.procurement"]),
        ("rfp", ["boundaries.procurement"]),
        ("rfps", ["boundaries.procurement"]),
        ("rft", ["boundaries.procurement"]),
        ("contract award", ["boundaries.procurement"]),
        ("wms implementation", ["boundaries.warehouse", "warehouse.wms"]),
        ("implementing wms", ["boundaries.warehouse", "warehouse.wms"]),
        ("wms configuration", ["boundaries.warehouse", "warehouse.wms"]),
        ("configuring wms", ["boundaries.warehouse", "warehouse.wms"]),
        ("wms administration", ["boundaries.warehouse", "warehouse.wms"]),
        ("wms admin", ["boundaries.warehouse", "warehouse.wms"]),
        ("warehouse scanner", ["boundaries.warehouse", "warehouse.wms"]),
        ("handheld scanner", ["boundaries.warehouse", "warehouse.wms"]),
        ("rf scanner", ["boundaries.warehouse", "warehouse.wms"]),
        ("warehouse system", ["boundaries.warehouse", "warehouse.wms"]),
        ("wms", ["boundaries.warehouse", "warehouse.wms"]),
        ("database admin", ["boundaries.technical-ownership"]),
        ("database administrator", ["boundaries.technical-ownership"]),
        ("code the fix", ["boundaries.technical-ownership"])
    ]

    public init(
        store: KnowledgeStore,
        maxCoreItems: Int = 4,
        maxSupportingItems: Int = 2,
        minPrePriorityScore: Double = 8.0,
        strongCurrentLexicalThreshold: Double = 10.0,
        maxBehaviouralFallbackItems: Int = 8,
        maxPersonalExperienceFallbackItems: Int = 6,
        profileFallbackItemID: String = "profile.core"
    ) {
        self.store = store
        self.maxCoreItems = maxCoreItems
        self.maxSupportingItems = maxSupportingItems
        self.minPrePriorityScore = minPrePriorityScore
        self.strongCurrentLexicalThreshold = strongCurrentLexicalThreshold
        self.maxBehaviouralFallbackItems = maxBehaviouralFallbackItems
        self.maxPersonalExperienceFallbackItems = maxPersonalExperienceFallbackItems
        self.profileFallbackItemID = profileFallbackItemID
    }

    /// Item IDs force-included by `boundaryTriggers` phrases in the question or any subquery.
    static func triggeredItemIDs(normQuestion: String, subqueryNorms: [String]) -> Set<String> {
        var ids = Set<String>()
        for entry in boundaryTriggers
        where ([normQuestion] + subqueryNorms).contains(where: { TextNormalizer.phraseMatches(phrase: entry.trigger, in: $0) }) {
            ids.formUnion(entry.itemIDs)
        }
        return ids
    }

    /// Boundary-only guard for Interview Pack hits: the boundary lines of dedicated VERIFIED
    /// hard-boundary items (`boundaries.*`) that `boundaryTriggers` fires on for `text`.
    /// Never returns evidence, never scores stories, never changes which prepared block answers.
    public func boundaryGuard(for text: String) -> (itemIDs: [String], boundaries: [String]) {
        let norms = Self.extractSubqueries(from: text).map(TextNormalizer.normalize)
        let ids = Self.triggeredItemIDs(normQuestion: TextNormalizer.normalize(text), subqueryNorms: norms)
        let items = ids.sorted().compactMap { store.index.byID[$0] }.filter(\.isBoundary)
        var lines: [String] = []
        for line in items.flatMap(\.boundaries) where !lines.contains(line) { lines.append(line) }
        return (items.map(\.id), lines)
    }

    /// Splits an assembled question into subqueries based on lines, sentences, and major clause delimiters.
    public static func extractSubqueries(from text: String) -> [String] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var subqueries: [String] = []

        for line in lines {
            let sentenceDelimiters = CharacterSet(charactersIn: ".!?;")
            let sentences = line.components(separatedBy: sentenceDelimiters)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            for sentence in sentences {
                let commaClauses = sentence.components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { $0.count >= 3 }

                if commaClauses.count > 1 {
                    for clause in commaClauses {
                        var cleaned = clause
                        for conj in ["and ", "or ", "but ", "so ", "also "] {
                            if cleaned.lowercased().hasPrefix(conj) {
                                cleaned = String(cleaned.dropFirst(conj.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                                break
                            }
                        }
                        if cleaned.count >= 3 && !subqueries.contains(cleaned) {
                            subqueries.append(cleaned)
                        }
                    }
                } else if !subqueries.contains(sentence) {
                    subqueries.append(sentence)
                }
            }
        }

        return subqueries
    }

    /// Checks whether the question represents a generic follow-up continuation of a prior topic.
    public static func isGenericFollowUp(questionText: String) -> Bool {
        let norm = TextNormalizer.normalize(questionText)
        let tokens = TextNormalizer.tokenize(questionText)

        // Standalone introductory narrative prompts are NOT follow-ups
        let standaloneNarrativeStarters = [
            "tell me about a time",
            "tell me about an occasion",
            "tell me about your",
            "describe a situation",
            "describe a time",
            "describe your",
            "give me an example",
            "give an example",
            "recall an occasion",
            "can you share an example",
            "walk me through a time",
            "walk me through your",
            "how do you normally",
            "how do you work",
            "how do you manage",
            "how would you describe",
            "what is your approach"
        ]
        for starter in standaloneNarrativeStarters {
            if norm.contains(starter) {
                return false
            }
        }

        // Generic follow-up cues
        let followUpPhrases = [
            "what was the outcome",
            "what was the result",
            "what happened next",
            "what did you learn",
            "what was your role",
            "your specific role",
            "what was your specific role",
            "what was your contribution",
            "how did that turn out",
            "how did that go",
            "how did it turn out",
            "how did it go",
            "tell me more about that",
            "tell me more about it",
            "can you elaborate on that",
            "can you elaborate",
            "what was the impact",
            "what was the biggest challenge",
            "what challenges did you face",
            "why did you choose that",
            "why did you do that",
            "what happened after that",
            "and then what happened"
        ]
        for phrase in followUpPhrases {
            if norm.contains(phrase) {
                return true
            }
        }

        // Anaphoric / demonstrative reference to previous topic in short turns
        let hasDemonstrative = tokens.contains("that") || tokens.contains("this") || tokens.contains("it")
        let hasFollowUpTerm = tokens.contains("outcome") || tokens.contains("result") || tokens.contains("learn") ||
            tokens.contains("learned") || tokens.contains("role") || tokens.contains("next") ||
            tokens.contains("impact") || tokens.contains("challenge") || tokens.contains("challenges")

        if hasDemonstrative && (hasFollowUpTerm || tokens.count <= 10) {
            return true
        }

        if tokens.count <= 5 && hasFollowUpTerm {
            return true
        }

        return false
    }

    /// Small, deterministic, non-empty fallback used when no useful match is found.
    /// Returns `.empty` only if the fallback item itself isn't present in the store.
    private func profileFallback() -> RetrievedKnowledge {
        let provenance = RetrievalProvenance(origin: .profileFallback, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false)
        guard let item = store.index.byID[profileFallbackItemID] else {
            return RetrievedKnowledge(
                itemIDs: [],
                evidence: [],
                outcomes: [],
                boundaries: [],
                bridges: [],
                provenance: provenance
            )
        }
        return RetrievedKnowledge(
            itemIDs: [item.id],
            evidence: item.evidence,
            outcomes: item.outcomes,
            boundaries: item.boundaries,
            bridges: item.bridges,
            provenance: provenance
        )
    }

    /// Small, deterministic augmentation used for Interview Profile relevance: ensures
    /// `profile.core` is present (if available) and adds up to `maxFocusToAdd` items not
    /// already selected, preferring Focus order and falling back to Support only if Focus
    /// doesn't fill the budget. Never touches boundary items.
    private func applyProfileAugmentation(
        items: inout [KnowledgeItem],
        selectedItemMap: inout [String: KnowledgeItem],
        context: ActiveInterviewContext,
        maxFocusToAdd: Int
    ) {
        if !selectedItemMap.keys.contains(profileFallbackItemID), let coreItem = store.index.byID[profileFallbackItemID] {
            items.append(coreItem)
            selectedItemMap[profileFallbackItemID] = coreItem
        }

        var added = 0
        for id in context.focusItemIDs {
            guard added < maxFocusToAdd else { break }
            guard let item = store.index.byID[id], !item.isBoundary, !selectedItemMap.keys.contains(id) else { continue }
            items.append(item)
            selectedItemMap[id] = item
            added += 1
        }
        guard added < maxFocusToAdd else { return }
        for id in context.supportingItemIDs {
            guard added < maxFocusToAdd else { break }
            guard let item = store.index.byID[id], !item.isBoundary, !selectedItemMap.keys.contains(id) else { continue }
            items.append(item)
            selectedItemMap[id] = item
            added += 1
        }
    }

    public func retrieve(
        question: AssembledQuestion,
        route: QuestionRoute,
        interviewContext: ActiveInterviewContext? = nil,
        previousContext: PreviousRetrievalContext? = nil
    ) -> RetrievedKnowledge {
        let startTime = DispatchTime.now()

        let normQuestion = TextNormalizer.normalize(question.text)
        let questionTokens = Set(TextNormalizer.tokenize(question.text))

        let isWMSFocusedQuestion = normQuestion.contains("wms") ||
            normQuestion.contains("warehouse management system") ||
            normQuestion.contains("warehouse system")

        let erpSpecificSignals: [String] = [
            "erp",
            "sap",
            "oracle",
            "dynamics",
            "netsuite",
            "salesforce",
            "tsm",
            "ufida",
            "yonyou",
            "pronto erp",
            "ifs erp",
            "enterprise resource planning"
        ]
        let hasERPSpecificReference = erpSpecificSignals.contains { signal in
            TextNormalizer.phraseMatches(phrase: signal, in: normQuestion) || normQuestion.contains(signal)
        }

        let isWMSOnlyQuestion = isWMSFocusedQuestion && !hasERPSpecificReference

        // Shared item-list -> RetrievedKnowledge assembly (string dedup + WMS-domain
        // guards), used by both the normal selection path and the Interview Profile
        // fallback/augmentation paths so they can never diverge in behavior.
        func buildRetrievedKnowledge(
            from items: [KnowledgeItem],
            provenance: RetrievalProvenance = RetrievalProvenance(origin: .selected, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false),
            primaryBehaviouralItemID: String? = nil,
            exampleCandidates overrideExampleCandidates: [RetrievedExampleCandidate]? = nil,
            previousSpokenAnswer: String? = nil
        ) -> RetrievedKnowledge {
            var itemIDs = [String]()
            var evidenceList = [String]()
            var outcomesList = [String]()
            var boundariesList = [String]()
            var bridgesList = [String]()
            let selectedItems = items
                .filter { !$0.isBoundary && $0.id != profileFallbackItemID }
                .map { RetrievedExampleCandidate(item: $0) }
            let exampleCandidates = overrideExampleCandidates ?? []
            var hardBoundaries = [String]()

            var seenEvidence = Set<String>()
            var seenOutcomes = Set<String>()
            var seenBoundaries = Set<String>()
            var seenBridges = Set<String>()

            for item in items {
                itemIDs.append(item.id)

                for ev in item.evidence {
                    // WMS-domain relevance guard:
                    // For a WMS-only question, do not allow unrelated ERP platforms (NetSuite, Salesforce, UFIDA, Yonyou, TSM) to dominate.
                    // Do NOT suppress IFS or Pronto names from the answer.
                    if isWMSOnlyQuestion {
                        let evLower = ev.lowercased()
                        let isUnrelatedERP = evLower.contains("netsuite") ||
                            evLower.contains("salesforce") ||
                            evLower.contains("ufida") ||
                            evLower.contains("yonyou") ||
                            evLower.contains("tsm")
                        if isUnrelatedERP {
                            continue
                        }
                    }

                    if !seenEvidence.contains(ev) {
                        seenEvidence.insert(ev)
                        evidenceList.append(ev)
                    }
                }

                for outcome in item.outcomes {
                    if !seenOutcomes.contains(outcome) {
                        seenOutcomes.insert(outcome)
                        outcomesList.append(outcome)
                    }
                }

                for boundary in item.boundaries {
                    if item.id == "erp.systems.core" && isWMSOnlyQuestion {
                        let bLower = boundary.lowercased()
                        if bLower.contains("sap") || bLower.contains("oracle") || bLower.contains("dynamics") {
                            continue
                        }
                    }
                    if !seenBoundaries.contains(boundary) {
                        seenBoundaries.insert(boundary)
                        boundariesList.append(boundary)
                    }
                    if item.isBoundary && !hardBoundaries.contains(boundary) {
                        hardBoundaries.append(boundary)
                    }
                }

                for bridge in item.bridges {
                    if item.id == "erp.systems.core" && isWMSOnlyQuestion {
                        continue
                    }
                    if !seenBridges.contains(bridge) {
                        seenBridges.insert(bridge)
                        bridgesList.append(bridge)
                    }
                }
            }

            return RetrievedKnowledge(
                itemIDs: itemIDs,
                evidence: evidenceList,
                outcomes: outcomesList,
                boundaries: boundariesList,
                bridges: bridgesList,
                selectedItems: selectedItems,
                hardBoundaries: hardBoundaries,
                primaryBehaviouralItemID: primaryBehaviouralItemID,
                exampleCandidates: exampleCandidates,
                previousSpokenAnswer: previousSpokenAnswer,
                provenance: provenance
            )
        }

        /// Interview Profile fallback used when normal retrieval finds no useful lexical
        /// candidate at all: `profile.core` (if available) plus up to `maxFocusToAdd` Focus
        /// (then Support) items, bounded and deterministic.
        func knowledgeWithProfileAugmentation(context: ActiveInterviewContext, maxFocusToAdd: Int) -> RetrievedKnowledge {
            let provenance = RetrievalProvenance(origin: .profileFallback, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false)
            var items = [KnowledgeItem]()
            var itemMap = [String: KnowledgeItem]()
            applyProfileAugmentation(items: &items, selectedItemMap: &itemMap, context: context, maxFocusToAdd: maxFocusToAdd)
            guard !items.isEmpty else {
                return RetrievedKnowledge(
                    itemIDs: [],
                    evidence: [],
                    outcomes: [],
                    boundaries: [],
                    bridges: [],
                    provenance: provenance
                )
            }
            return buildRetrievedKnowledge(from: items, provenance: provenance)
        }

        let subqueries = Self.extractSubqueries(from: question.text)
        let subqueryData: [(norm: String, tokens: Set<String>)] = subqueries.map { sub in
            (norm: TextNormalizer.normalize(sub), tokens: Set(TextNormalizer.tokenize(sub)))
        }

        // Step 1: Detect explicit boundary triggers
        let forceIncludedIDs = Self.triggeredItemIDs(normQuestion: normQuestion, subqueryNorms: subqueryData.map(\.norm))

        // Step 2: Score all items deterministically
        struct ScoredItem {
            let item: KnowledgeItem
            let lexicalScore: Int
            let routeScore: Int
            let totalScore: Double
            let profileBoost: Int
        }

        func computeLexical(item: KnowledgeItem, norm: String, tokens: Set<String>) -> Int {
            var score = 0

            // Exact topic phrase match: +12 each
            for topic in item.topics {
                if TextNormalizer.phraseMatches(phrase: topic, in: norm) {
                    // WMS-domain relevance guard: generic "systems" in erp.systems.core does not score
                    // as a domain topic match for WMS-only questions.
                    if item.id == "erp.systems.core" && (topic == "systems" || topic == "business systems") && isWMSOnlyQuestion {
                        continue
                    }
                    score += 12
                }
            }

            // Exact alias phrase match: +10 each
            for alias in item.aliases {
                if TextNormalizer.phraseMatches(phrase: alias, in: norm) {
                    score += 10
                }
            }

            // Title token overlap: +6 per distinct token
            let titleTokens = Set(TextNormalizer.tokenize(item.title))
            let titleOverlap = titleTokens.intersection(tokens).count
            score += titleOverlap * 6

            // Category token match: +5
            let catNorm = TextNormalizer.normalize(item.category)
            if TextNormalizer.phraseMatches(phrase: catNorm, in: norm) || tokens.contains(catNorm) {
                score += 5
            }

            // Evidence token overlap: +2 per distinct token, cap +12
            var itemEvidenceTokens = Set<String>()
            for ev in item.evidence {
                for tok in TextNormalizer.tokenize(ev) {
                    itemEvidenceTokens.insert(tok)
                }
            }
            let evOverlap = itemEvidenceTokens.intersection(tokens).count
            score += min(evOverlap * 2, 12)

            return score
        }

        var scoredItems = [ScoredItem]()

        for item in store.items {
            var lexicalScore = computeLexical(item: item, norm: normQuestion, tokens: questionTokens)
            for sub in subqueryData {
                let subScore = computeLexical(item: item, norm: sub.norm, tokens: sub.tokens)
                if subScore > lexicalScore {
                    lexicalScore = subScore
                }
            }

            // Explicit boundary trigger match: +15
            if forceIncludedIDs.contains(item.id) {
                lexicalScore += 15
            }

            // Question route match: +8 per matching type
            var routeScore = 0
            if item.questionTypes.contains(route.primary) {
                routeScore += 8
            }
            for sec in route.secondary {
                if item.questionTypes.contains(sec) {
                    routeScore += 8
                }
            }

            let priorityBoost = Double(item.priority) / 20.0
            let total = Double(lexicalScore + routeScore) + priorityBoost

            // Interview Profile tie-break boost: ranking only, applied after normal
            // candidacy — it must never let an otherwise irrelevant item cross
            // minPrePriorityScore (that threshold check below uses raw lexicalScore).
            var profileBoost = 0
            if let interviewContext {
                if interviewContext.focusItemIDs.contains(item.id) {
                    profileBoost = 4
                } else if interviewContext.supportingItemIDs.contains(item.id) {
                    profileBoost = 2
                }
            }

            scoredItems.append(ScoredItem(item: item, lexicalScore: lexicalScore, routeScore: routeScore, totalScore: total, profileBoost: profileBoost))
        }

        // Step 3: Filter and separate boundary vs regular content items
        let isBoundary = { (item: KnowledgeItem) -> Bool in
            item.category == "boundaries" || item.id.hasPrefix("boundaries.")
        }

        let hasCurrentBoundary = !forceIncludedIDs.isEmpty
        let hasStrongCurrentTopic = scoredItems.contains { scored in
            !isBoundary(scored.item)
            && scored.item.id != profileFallbackItemID
            && Double(scored.lexicalScore) >= strongCurrentLexicalThreshold
        }

        // Generic follow-up continuity: only when current question does not introduce
        // an explicit boundary trigger and does not match a strong independent topic.
        let isFollowUp = !hasCurrentBoundary && !hasStrongCurrentTopic && Self.isGenericFollowUp(questionText: question.text)
        if isFollowUp, let previousContext, (!previousContext.itemIDs.isEmpty || !previousContext.boundaryItemIDs.isEmpty) {
            let endTime = DispatchTime.now()
            let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

            let followUpProvenance = RetrievalProvenance(
                origin: .reusedPrevious,
                hasPreciseVerifiedMatch: previousContext.primaryBehaviouralItemID != nil,
                hasExplicitBoundaryTrigger: false
            )

            if previousContext.isGroupedCandidates {
                let idsToLookup = !previousContext.exampleCandidateIDs.isEmpty ? previousContext.exampleCandidateIDs : previousContext.itemIDs
                let validItems = idsToLookup.compactMap { store.index.byID[$0] }
                    .filter { !$0.isBoundary && $0.id != profileFallbackItemID }
                if !validItems.isEmpty {
                    let exampleCandidates = validItems.map { RetrievedExampleCandidate(item: $0) }
                    var priorBoundaries = [String]()
                    var seenBoundaries = Set<String>()
                    for bID in previousContext.boundaryItemIDs {
                        if let bItem = store.index.byID[bID] {
                            for bnd in bItem.boundaries {
                                if !seenBoundaries.contains(bnd) {
                                    seenBoundaries.insert(bnd)
                                    priorBoundaries.append(bnd)
                                }
                            }
                        }
                    }
                    let fallback = RetrievedKnowledge(
                        itemIDs: validItems.map(\.id) + previousContext.boundaryItemIDs,
                        evidence: [],
                        outcomes: [],
                        boundaries: priorBoundaries,
                        bridges: [],
                        exampleCandidates: exampleCandidates,
                        previousSpokenAnswer: previousContext.completedAnswerText,
                        provenance: followUpProvenance
                    )
                    InterviewDiagnostics.logRetrieval(
                        itemIDs: fallback.itemIDs,
                        evidenceCount: fallback.evidence.count,
                        boundariesCount: fallback.boundaries.count,
                        durationMs: durationMs
                    )
                    return fallback
                }
            } else {
                // Precise single-item or boundary-only follow-up: reconstruct previous items (including boundaries)
                var allPreviousIDs = [String]()
                var seenIDs = Set<String>()
                let continuationIDs = previousContext.primaryBehaviouralItemID.map { [$0] } ?? previousContext.itemIDs
                for id in (continuationIDs + previousContext.boundaryItemIDs) {
                    if !seenIDs.contains(id) && id != profileFallbackItemID {
                        seenIDs.insert(id)
                        allPreviousIDs.append(id)
                    }
                }
                let validItems = allPreviousIDs.compactMap { store.index.byID[$0] }
                if !validItems.isEmpty {
                    let result = buildRetrievedKnowledge(
                        from: validItems,
                        provenance: followUpProvenance,
                        primaryBehaviouralItemID: previousContext.primaryBehaviouralItemID,
                        previousSpokenAnswer: previousContext.completedAnswerText
                    )
                    InterviewDiagnostics.logRetrieval(
                        itemIDs: result.itemIDs,
                        evidenceCount: result.evidence.count,
                        boundariesCount: result.boundaries.count,
                        durationMs: durationMs
                    )
                    return result
                }
            }
        }

        // Force-included items
        var selectedIDs = [String]()
        var selectedItemMap = [String: KnowledgeItem]()

        // Add force-included boundary items first (sorted deterministically)
        for id in forceIncludedIDs.sorted() {
            if let item = store.index.byID[id], isBoundary(item) {
                if !selectedItemMap.keys.contains(id) {
                    selectedIDs.append(id)
                    selectedItemMap[id] = item
                }
            }
        }

        // Regular candidate items clearing threshold or force-included
        let candidates = scoredItems.filter { scored in
            if isWMSOnlyQuestion && (scored.item.id == "profile.core" || scored.item.id == "erp.systems.core") {
                return false
            }
            return !isBoundary(scored.item) && (Double(scored.lexicalScore) >= minPrePriorityScore || forceIncludedIDs.contains(scored.item.id))
        }.sorted { (a, b) -> Bool in
            // For a WMS-only question, prefer warehouse.wms
            if isWMSOnlyQuestion {
                if a.item.id == "warehouse.wms" && b.item.id != "warehouse.wms" {
                    return true
                }
                if b.item.id == "warehouse.wms" && a.item.id != "warehouse.wms" {
                    return false
                }
            }
            // Interview Profile ranking boost applies only here — after the threshold
            // filter above already decided candidacy using the un-boosted lexicalScore.
            let aRank = a.totalScore + Double(a.profileBoost)
            let bRank = b.totalScore + Double(b.profileBoost)
            if aRank != bRank {
                return aRank > bRank
            }
            if a.item.priority != b.item.priority {
                return a.item.priority > b.item.priority
            }
            return a.item.id < b.item.id
        }

        // Distinguish weak lexical candidacy (score >= 8) from true precise match confidence.
        // A specific/precise match requires stronger deterministic signals than a single generic
        // shared word, preventing weak overlaps from suppressing broad route-aware fallbacks.
        func isPreciseMatch(scored: ScoredItem) -> Bool {
            let item = scored.item

            // Force-included items are explicit boundary triggers
            if forceIncludedIDs.contains(item.id) {
                return true
            }

            // Signal 1: Lexical score meets or exceeds strongCurrentLexicalThreshold (10.0)
            if Double(scored.lexicalScore) >= strongCurrentLexicalThreshold {
                return true
            }

            // Signal 2: Explicit topic phrase match in question or subqueries
            for topic in item.topics {
                if item.id == "erp.systems.core" && (topic == "systems" || topic == "business systems") && isWMSOnlyQuestion {
                    continue
                }
                if TextNormalizer.phraseMatches(phrase: topic, in: normQuestion) {
                    return true
                }
                for sub in subqueryData {
                    if TextNormalizer.phraseMatches(phrase: topic, in: sub.norm) {
                        return true
                    }
                }
            }

            // Signal 3: Explicit alias phrase match in question or subqueries
            for alias in item.aliases {
                if TextNormalizer.phraseMatches(phrase: alias, in: normQuestion) {
                    return true
                }
                for sub in subqueryData {
                    if TextNormalizer.phraseMatches(phrase: alias, in: sub.norm) {
                        return true
                    }
                }
            }

            // Signal 4: Multiple meaningful token overlaps across title and evidence
            let titleTokens = Set(TextNormalizer.tokenize(item.title))
            var itemEvidenceTokens = Set<String>()
            for ev in item.evidence {
                for tok in TextNormalizer.tokenize(ev) {
                    itemEvidenceTokens.insert(tok)
                }
            }
            let allItemTokens = titleTokens.union(itemEvidenceTokens)
            var allQueryTokens = questionTokens
            for sub in subqueryData {
                allQueryTokens.formUnion(sub.tokens)
            }
            let overlappingTokens = allQueryTokens.intersection(allItemTokens)
            if overlappingTokens.count >= 2 {
                return true
            }

            // Signal 5: Overlapping token matches the item's specific identifier slug
            let slug = item.id.components(separatedBy: ".").dropFirst().joined(separator: ".")
            let slugTokens = Set(TextNormalizer.tokenize(slug.isEmpty ? item.id : slug))
            if !overlappingTokens.intersection(slugTokens).isEmpty {
                return true
            }

            return false
        }

        let hasPreciseCandidate = candidates.contains { isPreciseMatch(scored: $0) }

        // Broad route-aware fallback:
        // When there is no explicit boundary trigger (selectedIDs.isEmpty)
        // and no candidate item has precise/specific lexical confidence:
        // - behavioural route falls back to grouped behavioural candidates
        // - personalExperience route falls back to bounded grouped personal candidates
        if selectedIDs.isEmpty && !hasPreciseCandidate {
            let endTime = DispatchTime.now()
            let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

            // Step 5: Route == .behavioural fallback
            if route.primary == .behavioural {
                let behaviouralPool = store.items.filter { item in
                    item.questionTypes.contains(.behavioural)
                    && !item.isBoundary
                    && item.id != profileFallbackItemID
                }
                let sorted = behaviouralPool.sorted { a, b in
                    let aFocus = interviewContext?.focusItemIDs.contains(a.id) ?? false
                    let bFocus = interviewContext?.focusItemIDs.contains(b.id) ?? false
                    if aFocus != bFocus { return aFocus }

                    let aSupport = interviewContext?.supportingItemIDs.contains(a.id) ?? false
                    let bSupport = interviewContext?.supportingItemIDs.contains(b.id) ?? false
                    if aSupport != bSupport { return aSupport }

                    if a.priority != b.priority { return a.priority > b.priority }
                    return a.id < b.id
                }
                let selected = Array(sorted.prefix(maxBehaviouralFallbackItems))
                let exampleCandidates = selected.map { RetrievedExampleCandidate(item: $0) }
                let fallback = RetrievedKnowledge(
                    itemIDs: selected.map { $0.id },
                    evidence: [],
                    outcomes: [],
                    boundaries: [],
                    bridges: [],
                    exampleCandidates: exampleCandidates,
                    provenance: RetrievalProvenance(
                        origin: .groupedBehaviouralFallback,
                        hasPreciseVerifiedMatch: false,
                        hasExplicitBoundaryTrigger: false
                    )
                )
                InterviewDiagnostics.logRetrieval(
                    itemIDs: fallback.itemIDs,
                    evidenceCount: fallback.evidence.count,
                    boundariesCount: fallback.boundaries.count,
                    durationMs: durationMs
                )
                InterviewDiagnostics.logBehaviouralPrimary(.none)
                return fallback
            }

            // Step 6: Route == .personalExperience fallback
            if route.primary == .personalExperience {
                let personalPool = store.items.filter { item in
                    item.questionTypes.contains(.personalExperience)
                    && !item.isBoundary
                    && item.id != profileFallbackItemID
                }
                let sorted = personalPool.sorted { a, b in
                    let aFocus = interviewContext?.focusItemIDs.contains(a.id) ?? false
                    let bFocus = interviewContext?.focusItemIDs.contains(b.id) ?? false
                    if aFocus != bFocus { return aFocus }

                    let aSupport = interviewContext?.supportingItemIDs.contains(a.id) ?? false
                    let bSupport = interviewContext?.supportingItemIDs.contains(b.id) ?? false
                    if aSupport != bSupport { return aSupport }

                    if a.priority != b.priority { return a.priority > b.priority }
                    return a.id < b.id
                }
                let selected = Array(sorted.prefix(maxPersonalExperienceFallbackItems))
                let exampleCandidates = selected.map { RetrievedExampleCandidate(item: $0) }
                let fallback = RetrievedKnowledge(
                    itemIDs: selected.map { $0.id },
                    evidence: [],
                    outcomes: [],
                    boundaries: [],
                    bridges: [],
                    exampleCandidates: exampleCandidates,
                    provenance: RetrievalProvenance(
                        origin: .groupedPersonalFallback,
                        hasPreciseVerifiedMatch: false,
                        hasExplicitBoundaryTrigger: false
                    )
                )
                InterviewDiagnostics.logRetrieval(
                    itemIDs: fallback.itemIDs,
                    evidenceCount: fallback.evidence.count,
                    boundariesCount: fallback.boundaries.count,
                    durationMs: durationMs
                )
                return fallback
            }
        }

        // No useful lexical/boundary match at all: apply profile fallback hierarchy
        // (openEnded / scenario / hypothetical / profile.core)
        if candidates.isEmpty && selectedIDs.isEmpty {
            let endTime = DispatchTime.now()
            let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

            // Step 7 & 8: Profile fallback / Profile core
            let fallback: RetrievedKnowledge
            if let interviewContext, route.primary == .openEnded {
                fallback = knowledgeWithProfileAugmentation(context: interviewContext, maxFocusToAdd: 3)
            } else if let interviewContext, route.primary == .hypothetical || route.primary == .scenario {
                fallback = knowledgeWithProfileAugmentation(context: interviewContext, maxFocusToAdd: 1)
            } else {
                fallback = profileFallback()
            }

            InterviewDiagnostics.logRetrieval(
                itemIDs: fallback.itemIDs,
                evidenceCount: fallback.evidence.count,
                boundariesCount: fallback.boundaries.count,
                durationMs: durationMs
            )
            return fallback
        }

        // Select up to maxCoreItems core items
        var regularSelected = [KnowledgeItem]()
        var coveredCategories = Set<String>()

        for candidate in candidates {
            if regularSelected.count < maxCoreItems {
                regularSelected.append(candidate.item)
                coveredCategories.insert(candidate.item.category)
            } else {
                break
            }
        }

        // Select up to maxSupportingItems if they add a different category or outcome
        let remainingCandidates = candidates.dropFirst(regularSelected.count)
        var supportingSelected = [KnowledgeItem]()

        for candidate in remainingCandidates {
            guard supportingSelected.count < maxSupportingItems else { break }
            if !coveredCategories.contains(candidate.item.category) || !candidate.item.outcomes.isEmpty {
                supportingSelected.append(candidate.item)
                coveredCategories.insert(candidate.item.category)
            }
        }

        // Combine regular items (core + supporting)
        var finalItems = [KnowledgeItem]()
        for item in (regularSelected + supportingSelected) {
            if !selectedItemMap.keys.contains(item.id) {
                finalItems.append(item)
                selectedItemMap[item.id] = item
            }
        }

        // Interview Profile broad/open-ended injection: genuine lexical matches above are
        // untouched; this only tops up profile.core and a few Focus/Support items so
        // "Tell me about yourself" etc. become role-tailored. Never applied to specific
        // questions (that's the tie-break boost above, not this).
        if let interviewContext, route.primary == .openEnded {
            applyProfileAugmentation(items: &finalItems, selectedItemMap: &selectedItemMap, context: interviewContext, maxFocusToAdd: 3)
        }

        // Append boundary items (both force-included and any high-scoring boundary items)
        for id in selectedIDs {
            if let bItem = selectedItemMap[id] {
                finalItems.append(bItem)
            }
        }

        let scoredItemsByID = Dictionary(uniqueKeysWithValues: scoredItems.map { ($0.item.id, $0) })
        let hasPreciseVerifiedMatch = finalItems.contains { item in
            guard item.id != profileFallbackItemID, !isBoundary(item) else { return false }
            guard !item.evidence.isEmpty || !item.outcomes.isEmpty else { return false }
            guard let scored = scoredItemsByID[item.id] else { return false }
            return isPreciseMatch(scored: scored)
        }
        let hasExplicitBoundaryTrigger = !forceIncludedIDs.isEmpty

        // Behavioural-primary eligibility pool: candidates already selected by normal
        // retrieval (finalItems, in that order) that are behavioural-capable, non-boundary,
        // and carry actual evidence/outcomes. Priority, profile boost, and route score
        // already shaped `finalItems`'s order — they play no further role in deciding
        // event identity below.
        let behaviouralEligiblePool: [KnowledgeItem] = route.primary == .behavioural
            ? finalItems.filter { item in
                item.id != profileFallbackItemID
                && !isBoundary(item)
                && item.questionTypes.contains(.behavioural)
                && (!item.evidence.isEmpty || !item.outcomes.isEmpty)
            }
            : []

        // Retrieval precision (`isPreciseMatch` above) answers "is this a useful
        // candidate at all?" and stays broad on purpose. Behavioural-primary confidence
        // answers a stricter question — "does this one item describe THE specific event
        // the question asked about?" — via `BehaviouralPrimarySelector`, so a single
        // generic topic token (e.g. "inventory") can never alone crown a broad
        // responsibility item as the primary past-event story.
        let behaviouralOutcome: BehaviouralPrimarySelector.Outcome = route.primary == .behavioural
            ? BehaviouralPrimarySelector.select(
                candidates: behaviouralEligiblePool,
                query: BehaviouralPrimarySelector.Query(norm: normQuestion, tokens: questionTokens),
                subqueries: subqueryData.map { BehaviouralPrimarySelector.Query(norm: $0.norm, tokens: $0.tokens) }
            )
            : .none
        let primaryBehaviouralItemID = behaviouralOutcome.itemID

        // Provenance reflects `isPreciseMatch` only; the behavioural primary is an
        // independent signal carried by `primaryBehaviouralItemID`.
        let finalProvenance = RetrievalProvenance(
            origin: .selected,
            hasPreciseVerifiedMatch: hasPreciseVerifiedMatch,
            hasExplicitBoundaryTrigger: hasExplicitBoundaryTrigger
        )

        // No high-confidence primary for a behavioural question: never fall back to
        // flattened, mergeable evidence. Expose the eligible items as separated
        // candidate blocks instead (same shape PromptBuilder already uses for grouped
        // fallbacks), so the model can use at most one and never blend facts across them.
        let noPrimaryExampleCandidates: [RetrievedExampleCandidate]? = (route.primary == .behavioural && primaryBehaviouralItemID == nil && !behaviouralEligiblePool.isEmpty)
            ? behaviouralEligiblePool.map { RetrievedExampleCandidate(item: $0) }
            : nil

        let result = buildRetrievedKnowledge(
            from: finalItems,
            provenance: finalProvenance,
            primaryBehaviouralItemID: primaryBehaviouralItemID,
            exampleCandidates: noPrimaryExampleCandidates
        )

        let endTime = DispatchTime.now()
        let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

        InterviewDiagnostics.logRetrieval(
            itemIDs: result.itemIDs,
            evidenceCount: result.evidence.count,
            boundariesCount: result.boundaries.count,
            durationMs: durationMs
        )

        if route.primary == .behavioural {
            InterviewDiagnostics.logBehaviouralPrimary(behaviouralOutcome)
        }

        return result
    }
}
