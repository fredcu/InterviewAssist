import Foundation

/// Deterministic, in-memory retriever for personal Matrix evidence and boundaries.
public final class KnowledgeRetriever: Sendable {
    public let store: KnowledgeStore
    public let maxCoreItems: Int
    public let maxSupportingItems: Int
    public let minPrePriorityScore: Int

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
        minPrePriorityScore: Int = 8,
        profileFallbackItemID: String = "profile.core"
    ) {
        self.store = store
        self.maxCoreItems = maxCoreItems
        self.maxSupportingItems = maxSupportingItems
        self.minPrePriorityScore = minPrePriorityScore
        self.profileFallbackItemID = profileFallbackItemID
    }

    /// Small, deterministic, non-empty fallback used when no useful match is found.
    /// Returns `.empty` only if the fallback item itself isn't present in the store.
    private func profileFallback() -> RetrievedKnowledge {
        guard let item = store.index.byID[profileFallbackItemID] else { return .empty }
        return RetrievedKnowledge(
            itemIDs: [item.id],
            evidence: item.evidence,
            outcomes: item.outcomes,
            boundaries: item.boundaries,
            bridges: item.bridges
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
        interviewContext: ActiveInterviewContext? = nil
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
        func buildRetrievedKnowledge(from items: [KnowledgeItem]) -> RetrievedKnowledge {
            var itemIDs = [String]()
            var evidenceList = [String]()
            var outcomesList = [String]()
            var boundariesList = [String]()
            var bridgesList = [String]()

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
                bridges: bridgesList
            )
        }

        /// Interview Profile fallback used when normal retrieval finds no useful lexical
        /// candidate at all: `profile.core` (if available) plus up to `maxFocusToAdd` Focus
        /// (then Support) items, bounded and deterministic.
        func knowledgeWithProfileAugmentation(context: ActiveInterviewContext, maxFocusToAdd: Int) -> RetrievedKnowledge {
            var items = [KnowledgeItem]()
            var itemMap = [String: KnowledgeItem]()
            applyProfileAugmentation(items: &items, selectedItemMap: &itemMap, context: context, maxFocusToAdd: maxFocusToAdd)
            guard !items.isEmpty else { return .empty }
            return buildRetrievedKnowledge(from: items)
        }

        // Step 1: Detect explicit boundary triggers
        var forceIncludedIDs = Set<String>()
        for entry in Self.boundaryTriggers {
            if TextNormalizer.phraseMatches(phrase: entry.trigger, in: normQuestion) {
                for id in entry.itemIDs {
                    forceIncludedIDs.insert(id)
                }
            }
        }

        // Step 2: Score all items deterministically
        struct ScoredItem {
            let item: KnowledgeItem
            let lexicalScore: Int
            let routeScore: Int
            let totalScore: Double
            let profileBoost: Int
        }

        var scoredItems = [ScoredItem]()

        for item in store.items {
            var lexicalScore = 0

            // Exact topic phrase match: +12 each
            for topic in item.topics {
                if TextNormalizer.phraseMatches(phrase: topic, in: normQuestion) {
                    // WMS-domain relevance guard: generic "systems" in erp.systems.core does not score
                    // as a domain topic match for WMS-only questions.
                    if item.id == "erp.systems.core" && (topic == "systems" || topic == "business systems") && isWMSOnlyQuestion {
                        continue
                    }
                    lexicalScore += 12
                }
            }

            // Exact alias phrase match: +10 each
            for alias in item.aliases {
                if TextNormalizer.phraseMatches(phrase: alias, in: normQuestion) {
                    lexicalScore += 10
                }
            }

            // Title token overlap: +6 per distinct token
            let titleTokens = Set(TextNormalizer.tokenize(item.title))
            let titleOverlap = titleTokens.intersection(questionTokens).count
            lexicalScore += titleOverlap * 6

            // Category token match: +5
            let catNorm = TextNormalizer.normalize(item.category)
            if TextNormalizer.phraseMatches(phrase: catNorm, in: normQuestion) || questionTokens.contains(catNorm) {
                lexicalScore += 5
            }

            // Evidence token overlap: +2 per distinct token, cap +12
            var itemEvidenceTokens = Set<String>()
            for ev in item.evidence {
                for tok in TextNormalizer.tokenize(ev) {
                    itemEvidenceTokens.insert(tok)
                }
            }
            let evOverlap = itemEvidenceTokens.intersection(questionTokens).count
            lexicalScore += min(evOverlap * 2, 12)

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
            return !isBoundary(scored.item) && (scored.lexicalScore >= minPrePriorityScore || forceIncludedIDs.contains(scored.item.id))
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

        // No useful lexical/route match: fall back to a small verified profile anchor
        // rather than leaving the answer model with zero personal context. Absence of a
        // match is not evidence Fred has never done the activity — see profileFallback().
        // With an active Interview Profile, broad/no-premise routes (openEnded) and
        // future/scenario routes with genuinely no candidates get a small, bounded
        // profile-relevant top-up instead of the bare single-item fallback; behavioural/
        // personalExperience/gapBridge no-match never gets forced role items.
        if candidates.isEmpty && selectedIDs.isEmpty {
            let endTime = DispatchTime.now()
            let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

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

        let result = buildRetrievedKnowledge(from: finalItems)

        let endTime = DispatchTime.now()
        let durationMs = Double(endTime.uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0

        InterviewDiagnostics.logRetrieval(
            itemIDs: result.itemIDs,
            evidenceCount: result.evidence.count,
            boundariesCount: result.boundaries.count,
            durationMs: durationMs
        )

        return result
    }
}
