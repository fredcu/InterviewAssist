import XCTest
@testable import Stealth

final class KnowledgeRetrieverTests: XCTestCase {
    private var store: KnowledgeStore!
    private var retriever: KnowledgeRetriever!
    private var router: QuestionRouter!

    override func setUpWithError() throws {
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        let data = try Data(contentsOf: knowledgeURL)
        store = KnowledgeStore(jsonData: data)
        retriever = KnowledgeRetriever(store: store)
        router = QuestionRouter()
    }

    func testERPSAPRetrieval() {
        let text = "What ERP systems have you used? What about SAP?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 2,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .gapBridge)
        XCTAssertTrue(route.secondary.contains(.personalExperience))

        let retrieved = retriever.retrieve(question: question, route: route)

        // Must include erp.systems.core and boundaries.systems
        XCTAssertTrue(retrieved.itemIDs.contains("erp.systems.core"), "Expected erp.systems.core in \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.systems"), "Expected boundaries.systems in \(retrieved.itemIDs)")

        // Retrieved evidence must contain verified systems
        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("Pronto"), "Expected Pronto in evidence")
        XCTAssertTrue(joinedEvidence.contains("IFS"), "Expected IFS in evidence")
        XCTAssertTrue(joinedEvidence.contains("Salesforce"), "Expected Salesforce in evidence")
        XCTAssertTrue(joinedEvidence.contains("UFIDA") || joinedEvidence.contains("Yonyou"), "Expected UFIDA/Yonyou in evidence")

        // Retrieved boundaries must contain explicit negative constraints
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(joinedBoundaries.contains("No hands-on SAP"), "Expected 'No hands-on SAP' in boundaries")
        XCTAssertTrue(joinedBoundaries.contains("No Oracle ERP"), "Expected 'No Oracle ERP' in boundaries")
        XCTAssertTrue(joinedBoundaries.contains("No Microsoft Dynamics"), "Expected 'No Microsoft Dynamics' in boundaries")

        // Must NOT claim Oracle, Dynamics, or hands-on SAP in evidence
        XCTAssertFalse(joinedEvidence.contains("hands-on SAP"), "Evidence must not claim hands-on SAP")
        XCTAssertFalse(joinedEvidence.contains("Oracle ERP experience"), "Evidence must not claim Oracle")
        XCTAssertFalse(joinedEvidence.contains("Microsoft Dynamics experience"), "Evidence must not claim Dynamics")
    }

    func testDemandPlanningRetrieval() {
        let text = "Tell me about your demand planning experience."
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("planning.forecast-core"), "Expected planning.forecast-core in \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("planning.forecast-boundaries") || retrieved.itemIDs.contains("boundaries.planning"), "Expected planning boundaries in \(retrieved.itemIDs)")

        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("12-month"), "Expected 12-month in evidence")
        XCTAssertTrue(joinedEvidence.contains("60+"), "Expected 60+ SKUs in evidence")
        XCTAssertTrue(joinedEvidence.contains("Head of Sales"), "Expected Head of Sales in evidence")
        XCTAssertTrue(joinedEvidence.contains("Forecast Accuracy"), "Expected Forecast Accuracy in evidence")

        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(joinedBoundaries.contains("S&OP") || joinedBoundaries.contains("IBP"), "Expected S&OP/IBP in boundaries")
        XCTAssertTrue(joinedBoundaries.contains("MAPE") || joinedBoundaries.contains("WAPE") || joinedBoundaries.contains("Bias"), "Expected MAPE/WAPE/Bias in boundaries")
    }

    func testDemandPlanningSOPGapRetrieval() {
        let text = "Tell me about your demand planning experience. Have you owned an S&OP or IBP process?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 2,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        // Assert: primary == gapBridge, secondary contains personalExperience
        XCTAssertEqual(route.primary, .gapBridge, "Expected primary to be gapBridge, got \(route.primary)")
        XCTAssertTrue(route.secondary.contains(.personalExperience), "Expected secondary to contain personalExperience, got \(route.secondary)")

        let retrieved = retriever.retrieve(question: question, route: route)

        // Assert: planning.forecast-core retrieved
        XCTAssertTrue(retrieved.itemIDs.contains("planning.forecast-core"), "Expected planning.forecast-core in \(retrieved.itemIDs)")

        // Assert: planning.forecast-boundaries or boundaries.planning retrieved
        let hasPlanningBoundaries = retrieved.itemIDs.contains("planning.forecast-boundaries") || retrieved.itemIDs.contains("boundaries.planning")
        XCTAssertTrue(hasPlanningBoundaries, "Expected planning.forecast-boundaries or boundaries.planning in \(retrieved.itemIDs)")

        // Assert: evidence contains 12-month forecast / 60+ SKUs
        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("12-month"), "Expected 12-month forecast in evidence")
        XCTAssertTrue(joinedEvidence.contains("60+"), "Expected 60+ SKUs in evidence")

        // Assert: boundaries contain no formal S&OP or IBP ownership
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        let containsSOPBoundary = joinedBoundaries.contains("No formal S&OP or IBP") || joinedBoundaries.contains("No formal S&OP")
        XCTAssertTrue(containsSOPBoundary, "Expected no formal S&OP or IBP boundary, got: \(joinedBoundaries)")

        // Assert: retrieved evidence/bridges do NOT contain:
        // "running monthly", "coordinated monthly demand review", "led the forecast review"
        let joinedEvidenceAndBridges = (retrieved.evidence + retrieved.bridges).joined(separator: " ")
        XCTAssertFalse(joinedEvidenceAndBridges.contains("running monthly"), "Must not contain 'running monthly'")
        XCTAssertFalse(joinedEvidenceAndBridges.contains("coordinated monthly demand review"), "Must not contain 'coordinated monthly demand review'")
        XCTAssertFalse(joinedEvidenceAndBridges.contains("led the forecast review"), "Must not contain 'led the forecast review'")

        // Assert: retrieved content DOES contain participation/contribution language
        let containsParticipationOrContribution = joinedEvidenceAndBridges.contains("participated") ||
            joinedEvidenceAndBridges.contains("Participated") ||
            joinedEvidenceAndBridges.contains("contributing") ||
            joinedEvidenceAndBridges.contains("Contributing") ||
            joinedEvidenceAndBridges.contains("participate")
        XCTAssertTrue(containsParticipationOrContribution, "Expected participation/contribution language in evidence/bridges, got: \(joinedEvidenceAndBridges)")
    }

    func testForecastingMetricsGapRetrieval() {
        let text = "What forecasting metrics have you used? Have you worked with MAPE, WAPE or forecast bias?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 2,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        // Assert: route.primary == .gapBridge
        XCTAssertEqual(route.primary, .gapBridge, "Expected primary to be gapBridge, got \(route.primary)")

        // Assert: route.secondary contains .personalExperience
        XCTAssertTrue(route.secondary.contains(.personalExperience), "Expected secondary to contain personalExperience, got \(route.secondary)")

        let retrieved = retriever.retrieve(question: question, route: route)

        // Assert: retrieved contains planning.forecast-core
        XCTAssertTrue(retrieved.itemIDs.contains("planning.forecast-core"), "Expected planning.forecast-core in \(retrieved.itemIDs)")

        // Assert: retrieved contains planning.forecast-boundaries or boundaries.planning
        let hasPlanningBoundaries = retrieved.itemIDs.contains("planning.forecast-boundaries") || retrieved.itemIDs.contains("boundaries.planning")
        XCTAssertTrue(hasPlanningBoundaries, "Expected planning.forecast-boundaries or boundaries.planning in \(retrieved.itemIDs)")

        // Assert: evidence contains Forecast Accuracy
        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("Forecast Accuracy"), "Expected Forecast Accuracy in evidence, got: \(joinedEvidence)")

        // Assert: boundaries explicitly prohibit claiming MAPE/WAPE/Bias without confirmed formula
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        let prohibitsMapeWapeBias = joinedBoundaries.contains("MAPE") &&
            joinedBoundaries.contains("WAPE") &&
            joinedBoundaries.contains("Bias") &&
            (joinedBoundaries.contains("without confirmed formula") || joinedBoundaries.contains("unless separately confirmed"))
        XCTAssertTrue(prohibitsMapeWapeBias, "Expected boundaries to explicitly prohibit claiming MAPE/WAPE/Bias without confirmed formula, got: \(joinedBoundaries)")

        // Assert: no evidence claims Fred used MAPE, WAPE or Bias
        let joinedEvidenceLower = joinedEvidence.lowercased()
        XCTAssertFalse(joinedEvidenceLower.contains("used mape"), "Evidence must not claim used MAPE")
        XCTAssertFalse(joinedEvidenceLower.contains("used wape"), "Evidence must not claim used WAPE")
        XCTAssertFalse(joinedEvidenceLower.contains("used bias"), "Evidence must not claim used bias")
        XCTAssertFalse(joinedEvidenceLower.contains("mape"), "Evidence must not contain MAPE")
        XCTAssertFalse(joinedEvidenceLower.contains("wape"), "Evidence must not contain WAPE")

        // Assert: does not force unrelated planning.supply-core
        XCTAssertFalse(retrieved.itemIDs.contains("planning.supply-core"), "Must not force unrelated planning.supply-core")
    }

    func testGenericBiasDoesNotTriggerPlanningGapBridge() {
        let text = "Do you have experience managing cognitive bias in team decision making?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        // Assert: generic bias does NOT trigger gapBridge
        XCTAssertNotEqual(route.primary, .gapBridge, "Generic 'bias' without forecasting context must not route primary to gapBridge")
        XCTAssertFalse(route.secondary.contains(.gapBridge), "Generic 'bias' without forecasting context must not contain gapBridge in secondary")

        let retrieved = retriever.retrieve(question: question, route: route)
        // Assert: planning hard boundaries are not triggered
        XCTAssertFalse(retrieved.itemIDs.contains("boundaries.planning"), "Generic 'bias' must not force boundaries.planning")
    }

    func testBehaviouralSystemIssueRetrieval() {
        let text = "Tell me about a system issue you identified and resolved."
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        let retrieved = retriever.retrieve(question: question, route: route)

        let hasDefectRecord = retrieved.itemIDs.contains("erp.serial-truncation") || retrieved.itemIDs.contains("erp.negative-stock")
        XCTAssertTrue(hasDefectRecord, "Expected serial-truncation or negative-stock in \(retrieved.itemIDs)")
    }

    func testSyntheticWACustomerTransferWinsUrgentCustomerQuestionWithoutHijackingSystemDefect() throws {
        let waEvidence = [
            "A WA customer urgently needed a machine.",
            "WA had no available stock.",
            "Stock and material availability was checked across the network.",
            "An interstate transfer and dispatch solution was coordinated.",
            "The machine arrived before the required date and the customer opening remained on time."
        ]
        let waItem = MatrixRuntimeItem(
            id: "behavioural.wa-customer-transfer",
            title: "Urgent WA Customer Interstate Stock Transfer",
            category: "behavioural",
            questionTypes: [.behavioural, .personalExperience],
            topics: [
                "urgent customer requirement", "customer service", "stock shortage", "interstate stock transfer",
                "material availability", "warehouse coordination", "inventory", "service support"
            ],
            aliases: [
                "urgent customer request", "urgent customer need", "customer requirement", "customer service example",
                "no stock available", "interstate transfer", "stock transfer", "urgent material request"
            ],
            priority: 60
        )
        let stocktake = MatrixRuntimeItem(
            id: "erp.stocktake-p0", title: "Stocktake P0 Recovery", category: "behavioural",
            questionTypes: [.behavioural, .personalExperience], topics: ["inventory", "stocktake", "warehouse coordination"],
            aliases: ["stock issue", "inventory incident"], priority: 90
        )
        let systemDefect = MatrixRuntimeItem(
            id: "erp.transaction-defect", title: "System Transaction Defect", category: "behavioural",
            questionTypes: [.behavioural, .personalExperience], topics: ["system transaction defect", "ERP defect"],
            aliases: ["transaction issue", "system defect"], priority: 50
        )
        let matrix = EditableMatrixDocument(
            runtimeItems: [stocktake, waItem, systemDefect],
            facts: waEvidence.map { MatrixFact(text: $0, kind: .evidence, itemIDs: [waItem.id]) } + [
                MatrixFact(text: "Resolved a stocktake P0 discrepancy.", kind: .evidence, itemIDs: [stocktake.id]),
                MatrixFact(text: "Found and resolved a system transaction defect.", kind: .evidence, itemIDs: [systemDefect.id])
            ]
        )
        let data = try JSONEncoder().encode(MatrixCompiler().compile(matrix))
        let syntheticRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))

        let urgentText = "Tell me about a time when you had to respond to an urgent customer requirement."
        let urgentQuestion = AssembledQuestion(text: urgentText, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let urgentResult = syntheticRetriever.retrieve(question: urgentQuestion, route: router.classify(urgentText))
        XCTAssertEqual(urgentResult.provenance.origin, .selected)
        XCTAssertTrue(urgentResult.provenance.hasPreciseVerifiedMatch)
        XCTAssertTrue(urgentResult.itemIDs.contains(waItem.id), "Expected WA item over competing P0 fixture: \(urgentResult.itemIDs)")
        XCTAssertTrue(waEvidence.allSatisfy(urgentResult.evidence.contains))
        XCTAssertEqual(urgentResult.primaryBehaviouralItemID, waItem.id, "Broad inventory/procurement items must not displace the WA event via priority alone")

        let defectText = "Tell me about a time you found a system transaction defect."
        let defectQuestion = AssembledQuestion(text: defectText, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let defectResult = syntheticRetriever.retrieve(question: defectQuestion, route: router.classify(defectText))
        XCTAssertTrue(defectResult.itemIDs.contains(systemDefect.id), "Expected system incident: \(defectResult.itemIDs)")
        XCTAssertFalse(defectResult.itemIDs.contains(waItem.id), "WA item must not be priority-forced into unrelated defect retrieval")
    }

    func testWMSRetrieval() {
        let text = "What WMS have you used?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .personalExperience, "Expected primary route to be personalExperience")

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("warehouse.wms"), "Expected warehouse.wms in \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.warehouse"), "Expected boundaries.warehouse in \(retrieved.itemIDs)")

        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("IFS"), "Expected IFS in evidence")
        XCTAssertTrue(joinedEvidence.contains("Pronto"), "Expected Pronto in evidence")
        XCTAssertTrue(joinedEvidence.contains("scanner") || joinedEvidence.contains("handheld"), "Expected scanner/handheld in evidence")

        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(
            joinedBoundaries.contains("IFS and Pronto may be named as confirmed warehouse/WMS platforms") ||
            joinedBoundaries.contains("Do not invent another standalone WMS product name"),
            "Expected updated WMS boundary in: \(joinedBoundaries)"
        )
    }

    func testWMSConfigImplementationGapRetrieval() {
        let text = "What WMS systems have you used, and did you have any experience configuring or implementing the WMS?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        // Assert: primary == gapBridge, secondary contains personalExperience
        XCTAssertEqual(route.primary, .gapBridge, "Expected primary route to be gapBridge, got \(route.primary)")
        XCTAssertTrue(route.secondary.contains(.personalExperience), "Expected secondary to contain personalExperience, got \(route.secondary)")

        let retrieved = retriever.retrieve(question: question, route: route)

        // Assert: warehouse.wms and boundaries.warehouse are retrieved, erp.systems.core is absent
        XCTAssertTrue(retrieved.itemIDs.contains("warehouse.wms"), "Expected warehouse.wms in \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.warehouse"), "Expected boundaries.warehouse in \(retrieved.itemIDs)")
        XCTAssertFalse(retrieved.itemIDs.contains("erp.systems.core"), "erp.systems.core must be absent for WMS-only questions")

        // Assert: retrieved evidence includes IFS, Pronto, scanner/handheld operational use
        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("IFS"), "Expected IFS in evidence: \(joinedEvidence)")
        XCTAssertTrue(joinedEvidence.contains("Pronto"), "Expected Pronto in evidence: \(joinedEvidence)")
        XCTAssertTrue(
            joinedEvidence.contains("scanner") || joinedEvidence.contains("handheld"),
            "Expected scanner / handheld operational use in evidence: \(joinedEvidence)"
        )

        // Assert: boundaries prohibit WMS configuration / implementation ownership
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(
            joinedBoundaries.contains("configuration"),
            "Expected WMS configuration boundary in: \(joinedBoundaries)"
        )
        XCTAssertTrue(
            joinedBoundaries.contains("implementation"),
            "Expected WMS implementation boundary in: \(joinedBoundaries)"
        )

        // Assert: answer context must not require a fabricated standalone WMS brand
        XCTAssertTrue(
            joinedBoundaries.contains("Do not invent another standalone WMS") ||
            joinedBoundaries.contains("confirmed warehouse/WMS platforms"),
            "Expected boundary prohibiting invented standalone WMS brand in: \(joinedBoundaries)"
        )

        // Ensure unrelated ERP systems are not dominating evidence
        XCTAssertFalse(joinedEvidence.contains("NetSuite"), "NetSuite should not appear in WMS-only evidence")
        XCTAssertFalse(joinedEvidence.contains("Salesforce"), "Salesforce should not appear in WMS-only evidence")
        XCTAssertFalse(joinedEvidence.contains("UFIDA"), "UFIDA should not appear in WMS-only evidence")
    }

    func testERPAndWMSSystemsRetrieval() {
        let text = "What ERP and WMS systems have you used?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)

        let retrieved = retriever.retrieve(question: question, route: route)

        // Verify can still retrieve both warehouse.wms and erp.systems.core
        XCTAssertTrue(retrieved.itemIDs.contains("warehouse.wms"), "Expected warehouse.wms in \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("erp.systems.core"), "Expected erp.systems.core in \(retrieved.itemIDs)")

        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("IFS"), "Expected IFS in evidence")
        XCTAssertTrue(joinedEvidence.contains("Pronto"), "Expected Pronto in evidence")
    }

    func testProductionSchedulingGapRetrieval() {
        let text = "Do you have production scheduling experience?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)
        XCTAssertTrue(route.primary == .gapBridge || route.secondary.contains(.gapBridge))

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.planning") || retrieved.itemIDs.contains("planning.forecast-boundaries"), "Expected planning boundary in \(retrieved.itemIDs)")
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(joinedBoundaries.contains("production scheduling") || joinedBoundaries.contains("factory"), "Expected production scheduling boundary")
    }

    func testProcurementTenderGapRetrieval() {
        let text = "Have you led formal tenders or RFPs?"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)
        XCTAssertTrue(route.primary == .gapBridge || route.secondary.contains(.gapBridge))

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.procurement") || retrieved.itemIDs.contains("procurement.boundaries"), "Expected procurement boundaries in \(retrieved.itemIDs)")
        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(joinedBoundaries.contains("tender") || joinedBoundaries.contains("RFP") || joinedBoundaries.contains("RFT"), "Expected tender boundary in boundaries")
    }

    func testRouteMatchAloneDoesNotQualifyItemIntoCandidatesButGetsProfileFallback() {
        // Query has zero lexical overlap with any knowledge items or triggers
        let text = "xyzzy qux zebra alpha beta"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        // Route matches questionTypes on multiple items (gapBridge)
        let route = QuestionRoute(primary: .gapBridge, secondary: [])

        let retrieved = retriever.retrieve(question: question, route: route)

        // Route score (+8) alone must NOT qualify items into the candidate pool...
        XCTAssertEqual(retrieved.itemIDs, ["profile.core"], "Expected only the profile fallback on zero lexical match, got: \(retrieved.itemIDs)")
        // ...but absence of evidence must not leave the answer model with zero personal
        // context: a small verified profile fallback is injected instead of nothing.
        XCTAssertFalse(retrieved.evidence.isEmpty, "Expected non-empty profile fallback evidence")
    }

    func testPersonalExperienceZeroLexicalMatchProvidesPersonalFallbackCandidates() {
        let text = "xyzzy qux zebra alpha beta"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .personalExperience, secondary: [])

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertFalse(retrieved.exampleCandidates.isEmpty, "Expected personal fallback candidates on zero lexical match, not empty")
        XCTAssertFalse(retrieved.itemIDs.contains("profile.core"), "Must not fall back to bare profile.core")
        for candidate in retrieved.exampleCandidates {
            guard let item = store.index.byID[candidate.itemID] else {
                XCTFail("Candidate \(candidate.itemID) not found in store")
                continue
            }
            XCTAssertTrue(item.questionTypes.contains(.personalExperience))
            XCTAssertFalse(item.isBoundary)
        }
    }

    func testLexicalSeparationExcludesUnrelatedRouteMatchingItems() {
        // Question matches automation.bom-kit lexically and routes to personalExperience
        let text = "Tell me about your Python script and BOM updates"
        let question = AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: question, route: route)

        // Item with strong lexical match must be present
        XCTAssertTrue(retrieved.itemIDs.contains("automation.bom-kit"), "Expected automation.bom-kit in \(retrieved.itemIDs)")

        // Unrelated items sharing the personalExperience questionType must not be admitted
        XCTAssertFalse(retrieved.itemIDs.contains("procurement.paper-cups"), "Unrelated item procurement.paper-cups must not be retrieved")
        XCTAssertFalse(retrieved.itemIDs.contains("procurement.supplier-exit"), "Unrelated item procurement.supplier-exit must not be retrieved")
    }

    // MARK: - No-retrieval profile fallback (Answer Policy upgrade)

    func testExplicitBoundaryTriggerStillWinsOverProfileFallback() {
        let text = "What about SAP?"
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.systems"), "Expected explicit boundary trigger to win, got \(retrieved.itemIDs)")
        XCTAssertFalse(retrieved.itemIDs.contains("profile.core"), "An explicit boundary trigger must not also fall back to the generic profile anchor")
    }

    func testUnknownRailDomainHypotheticalGetsProfileFallbackNotEmpty() {
        let text = "How would you manage fatigue risk in a rail environment?"
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .hypothetical, "Contextual-setting rail question must classify as hypothetical")

        let retrieved = retriever.retrieve(question: question, route: route)

        // No knowledge item matches "fatigue" / "rail" — retrieval must not come back
        // completely empty (that would leave the answer model with zero personal
        // context) and must not fabricate a rail-specific item either.
        XCTAssertEqual(retrieved.itemIDs, ["profile.core"], "Expected the compact profile fallback, got \(retrieved.itemIDs)")
        XCTAssertFalse(retrieved.evidence.isEmpty)
    }

    func testSupplierDelayScenarioRetrieval() {
        let text = """
        Imagine a key supplier tells you production will be delayed by two weeks. \
        You have customer orders due next week and inventory is already low. \
        What would you do?
        """
        let question = AssembledQuestion(
            text: text,
            lineCount: 3,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: true
        )
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .scenario, "Expected route primary to be .scenario, got: \(route.primary)")

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(
            retrieved.itemIDs.contains("planning.supply-core"),
            "Expected planning.supply-core in retrieved items: \(retrieved.itemIDs)"
        )

        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        let containsRecoveryOption = joinedEvidence.contains("refurbishment") ||
            joinedEvidence.contains("reallocation") ||
            joinedEvidence.contains("Temporary substitutes") ||
            joinedEvidence.contains("Selective air freight") ||
            joinedEvidence.contains("corrective actions")
        XCTAssertTrue(
            containsRecoveryOption,
            "Expected retrieved evidence to contain at least one verified supply-continuity recovery option, got: \(retrieved.evidence)"
        )

        // Ensure no unverified claims exist in evidence
        XCTAssertFalse(joinedEvidence.contains("SAP"), "Must not claim SAP in evidence")
        XCTAssertFalse(joinedEvidence.contains("Oracle"), "Must not claim Oracle in evidence")
    }

    // MARK: - Retriever Generalization v2 Tests

    func testLiveFailureCompetingPrioritiesRetrievesGroupedCandidatesNotOnlyProfileCore() {
        let text = "Tell me about a time you had to manage competing priorities."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .behavioural, "QuestionRouter must classify competing priorities as behavioural")

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertFalse(retrieved.exampleCandidates.isEmpty, "Grouped behavioural candidates must be non-empty")
        XCTAssertFalse(retrieved.itemIDs.contains("profile.core"), "Must not return only profile.core on behavioural question")
        XCTAssertLessThanOrEqual(retrieved.exampleCandidates.count, 8, "Must cap candidates to at most 8")

        for candidate in retrieved.exampleCandidates {
            guard let item = store.index.byID[candidate.itemID] else {
                XCTFail("Candidate \(candidate.itemID) must exist in store")
                continue
            }
            XCTAssertTrue(item.questionTypes.contains(.behavioural), "Candidate \(item.id) must contain behavioural questionType")
            XCTAssertFalse(item.isBoundary, "Candidate \(item.id) must not be a boundary item")
            XCTAssertFalse(candidate.evidence.isEmpty, "Candidate \(item.id) must retain verified evidence")
        }
    }

    func testAbstractBehaviouralParaphrasesRetrieveBoundedCandidates() {
        let paraphrases = [
            "Describe a situation where you had to make a difficult decision.",
            "Tell me about a time you had to adapt to a sudden change.",
            "Give me an example of when you worked under pressure.",
            "Tell me about a time things did not go to plan.",
            "Recall an occasion when you had to balance different demands."
        ]

        for text in paraphrases {
            let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
            let route = router.classify(text)
            XCTAssertEqual(route.primary, .behavioural, "Prompt '\(text)' must route to behavioural")

            let retrieved1 = retriever.retrieve(question: question, route: route)
            let retrieved2 = retriever.retrieve(question: question, route: route)

            XCTAssertFalse(retrieved1.exampleCandidates.isEmpty, "Candidates must not be empty for '\(text)'")
            XCTAssertFalse(retrieved1.itemIDs.contains("profile.core"), "Must not return bare profile.core for '\(text)'")
            XCTAssertLessThanOrEqual(retrieved1.exampleCandidates.count, 8)
            XCTAssertEqual(retrieved1.itemIDs, retrieved2.itemIDs, "Candidate order must be deterministic")

            for candidate in retrieved1.exampleCandidates {
                let item = store.index.byID[candidate.itemID]!
                XCTAssertTrue(item.questionTypes.contains(.behavioural))
                XCTAssertFalse(item.isBoundary)
            }
        }
    }

    func testWeakLexicalBehaviouralDifficultDecisionFallsBackToGroupedCandidates() {
        let text = "Describe a situation where you had to make a difficult decision."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural, "Question must route to behavioural")

        let retrieved1 = retriever.retrieve(question: question, route: route)
        let retrieved2 = retriever.retrieve(question: question, route: route)

        // Weak single-word overlap ("decision" in automation.replenishment-app) must NOT count as precise
        XCTAssertFalse(retrieved1.exampleCandidates.isEmpty, "Weak generic lexical overlap must not suppress grouped behavioural fallback")
        XCTAssertFalse(retrieved1.itemIDs.contains("profile.core"), "Must not return bare profile.core")
        XCTAssertLessThanOrEqual(retrieved1.exampleCandidates.count, 8)
        XCTAssertEqual(retrieved1.itemIDs, retrieved2.itemIDs, "Candidate ordering must be deterministic")

        // Must not collapse to a single hard-coded story
        XCTAssertGreaterThan(retrieved1.exampleCandidates.count, 1, "Must return multiple bounded behavioural candidates")
        for candidate in retrieved1.exampleCandidates {
            let item = store.index.byID[candidate.itemID]!
            XCTAssertTrue(item.questionTypes.contains(.behavioural))
            XCTAssertFalse(item.isBoundary)
        }
    }

    func testSpecificBehaviouralRetainsPreciseRetrieval() {
        let text = "Tell me about a system issue you identified and resolved."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        let retrieved = retriever.retrieve(question: question, route: route)

        // Specific match must use precise retrieval: exampleCandidates is empty, evidence list is populated
        XCTAssertTrue(retrieved.exampleCandidates.isEmpty, "Specific match must not trigger broad candidate fallback")
        let hasSystemIssue = retrieved.itemIDs.contains("erp.serial-truncation") || retrieved.itemIDs.contains("erp.negative-stock")
        XCTAssertTrue(hasSystemIssue, "Expected specific system defect items, got: \(retrieved.itemIDs)")
        XCTAssertFalse(retrieved.evidence.isEmpty, "Expected precise verified evidence")
    }

    func testAbstractPersonalExperienceRetrievesBoundedCandidates() {
        let questions = [
            "How do you normally work across different teams?",
            "How do you manage stakeholders?",
            "How do you organise your work when several areas need attention?",
            "How would you describe the way you support operations?",
            "How do you coordinate with different functions and teams?"
        ]

        for text in questions {
            let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
            let route = router.classify(text)
            XCTAssertEqual(route.primary, .personalExperience, "Working-style prompt '\(text)' must classify as personalExperience via QuestionRouter")

            let retrieved = retriever.retrieve(question: question, route: route)

            XCTAssertFalse(retrieved.exampleCandidates.isEmpty, "Expected personal fallback candidates for '\(text)'")
            XCTAssertFalse(retrieved.itemIDs.contains("profile.core"), "Must not return bare profile.core")
            XCTAssertLessThanOrEqual(retrieved.exampleCandidates.count, 6, "Must cap personal fallback to at most 6")

            for candidate in retrieved.exampleCandidates {
                guard let item = store.index.byID[candidate.itemID] else {
                    XCTFail("Candidate \(candidate.itemID) must exist in store")
                    continue
                }
                XCTAssertTrue(item.questionTypes.contains(.personalExperience))
                XCTAssertFalse(item.isBoundary)
            }
        }
    }

    func testWeakLexicalPersonalExperienceSupportOperationsFallsBackToGroupedCandidates() {
        let text = "How would you describe the way you support operations?"
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .personalExperience, "Prompt must classify as personalExperience via QuestionRouter")

        let retrieved1 = retriever.retrieve(question: question, route: route)
        let retrieved2 = retriever.retrieve(question: question, route: route)

        // Weak single-word overlap ("support" in replenishment-app, "operations" in wms) must NOT collapse to arbitrary single item
        XCTAssertFalse(retrieved1.exampleCandidates.isEmpty, "Weak generic lexical overlap must not suppress grouped personal fallback")
        XCTAssertFalse(retrieved1.itemIDs.contains("profile.core"), "Must not return bare profile.core")
        XCTAssertLessThanOrEqual(retrieved1.exampleCandidates.count, 6, "Must cap personal fallback to at most 6")
        XCTAssertEqual(retrieved1.itemIDs, retrieved2.itemIDs, "Candidate ordering must be deterministic")

        for candidate in retrieved1.exampleCandidates {
            let item = store.index.byID[candidate.itemID]!
            XCTAssertTrue(item.questionTypes.contains(.personalExperience))
            XCTAssertFalse(item.isBoundary)
        }
    }

    func testProductionPathRouterToRetrieverWorkingStyleIntegration() {
        let testPrompts = [
            "How do you manage stakeholders?",
            "How would you manage stakeholders?",
            "How do you manage different stakeholders?",
            "How do you communicate with different stakeholders?",
            "How do you manage conflict between team members?",
            "How would you describe the way you support operations?",
            "How do you normally work across different teams?",
            "How do you manage suppliers?",
            "How do you manage inventory?",
            "How do you manage customer orders?"
        ]

        for text in testPrompts {
            let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
            let route = router.classify(text)
            XCTAssertEqual(route.primary, .personalExperience, "Production route for '\(text)' must be personalExperience")

            let retrieved1 = retriever.retrieve(question: question, route: route)
            let retrieved2 = retriever.retrieve(question: question, route: route)

            let hasCandidates = !retrieved1.exampleCandidates.isEmpty
            let hasPreciseItems = !retrieved1.itemIDs.isEmpty && !retrieved1.itemIDs.contains("profile.core")
            XCTAssertTrue(hasCandidates || hasPreciseItems, "Retriever must provide verified personalExperience grounding for '\(text)'")

            XCTAssertFalse(retrieved1.itemIDs.contains("profile.core"), "Must not return only profile.core for '\(text)'")
            XCTAssertEqual(retrieved1.itemIDs, retrieved2.itemIDs, "Item order must be deterministic for '\(text)'")

            if hasCandidates {
                XCTAssertLessThanOrEqual(retrieved1.exampleCandidates.count, 6, "Must cap candidates to at most 6 for '\(text)'")
                for candidate in retrieved1.exampleCandidates {
                    guard let item = store.index.byID[candidate.itemID] else {
                        XCTFail("Candidate \(candidate.itemID) must exist in store")
                        continue
                    }
                    XCTAssertTrue(item.questionTypes.contains(.personalExperience), "Candidate \(candidate.itemID) must support personalExperience")
                    XCTAssertFalse(item.isBoundary, "Candidate \(candidate.itemID) must not be a boundary item")
                }
            } else {
                for itemID in retrieved1.itemIDs {
                    guard let item = store.index.byID[itemID] else {
                        XCTFail("Item \(itemID) must exist in store")
                        continue
                    }
                    XCTAssertTrue(item.questionTypes.contains(.personalExperience), "Item \(itemID) must support personalExperience")
                    XCTAssertFalse(item.isBoundary, "Item \(itemID) must not be a boundary item")
                }
            }
        }
    }

    func testFollowUpContinuityReusesPriorVerifiedEvidence() {
        let q1Text = "Tell me about a system issue you identified and resolved."
        let q1 = AssembledQuestion(text: q1Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route1 = router.classify(q1Text)
        let retrieved1 = retriever.retrieve(question: q1, route: route1)

        XCTAssertTrue(retrieved1.itemIDs.contains("erp.serial-truncation") || retrieved1.itemIDs.contains("erp.negative-stock"))

        let previousContext = PreviousRetrievalContext(
            itemIDs: retrieved1.itemIDs,
            route: route1,
            questionText: q1Text
        )

        let q2Text = "What was the outcome?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: previousContext)

        // Follow-up must reuse the verified items from turn 1
        XCTAssertTrue(
            retrieved2.itemIDs.contains("erp.serial-truncation") || retrieved2.itemIDs.contains("erp.negative-stock"),
            "Follow-up must retain prior verified items, got: \(retrieved2.itemIDs)"
        )
        XCTAssertFalse(retrieved2.outcomes.isEmpty, "Follow-up must contain outcomes from previous item")
    }

    func testFollowUpOverriddenByExplicitBoundaryTrigger() {
        let previousContext = PreviousRetrievalContext(
            itemIDs: ["erp.serial-truncation"],
            route: QuestionRoute(primary: .behavioural),
            questionText: "Tell me about a system issue."
        )

        let q2Text = "What experience do you have with SAP?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: previousContext)

        XCTAssertTrue(retrieved2.itemIDs.contains("boundaries.systems"), "SAP boundary trigger must win")
        XCTAssertFalse(retrieved2.itemIDs.contains("erp.serial-truncation"), "Prior serial-truncation must not contaminate SAP question")
    }

    func testFollowUpOverriddenByStrongLexicalMatch() {
        let previousContext = PreviousRetrievalContext(
            itemIDs: ["erp.serial-truncation"],
            route: QuestionRoute(primary: .behavioural),
            questionText: "Tell me about the serial-number defect."
        )

        let q2Text = "Tell me about your Python script and BOM updates."
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: previousContext)

        XCTAssertTrue(retrieved2.itemIDs.contains("automation.bom-kit"), "Strong lexical match must win over prior context")
        XCTAssertFalse(retrieved2.itemIDs.contains("erp.serial-truncation"), "Prior serial-truncation must not leak into unrelated question")
    }

    func testFollowUpNotUsedWhenPreviousContextIsNilOrEmpty() {
        let q2Text = "What was the outcome?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrievedWithNil = retriever.retrieve(question: q2, route: route2, previousContext: nil)
        XCTAssertFalse(retrievedWithNil.itemIDs.contains("erp.serial-truncation"))

        let emptyContext = PreviousRetrievalContext(itemIDs: [])
        let retrievedWithEmpty = retriever.retrieve(question: q2, route: route2, previousContext: emptyContext)
        XCTAssertFalse(retrievedWithEmpty.itemIDs.contains("erp.serial-truncation"))
    }

    func testFollowUpDroppedWhenPreviousIDsNotExist() {
        let invalidContext = PreviousRetrievalContext(
            itemIDs: ["invalid.nonexistent.id"],
            route: QuestionRoute(primary: .behavioural),
            questionText: "Old question"
        )

        let q2Text = "What did you learn from that?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved = retriever.retrieve(question: q2, route: route2, previousContext: invalidContext)
        XCTAssertFalse(retrieved.itemIDs.contains("invalid.nonexistent.id"))
    }

    func testMultiPartQuestionCoversERPAndUAT() {
        let text = "Tell me about your ERP experience, your role in UAT, and what you did after go-live."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("erp.systems.core"), "Multi-part question must cover ERP systems: \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("erp.uat-migration"), "Multi-part question must cover UAT role: \(retrieved.itemIDs)")

        let joinedEvidence = retrieved.evidence.joined(separator: " ")
        XCTAssertTrue(joinedEvidence.contains("Pronto") || joinedEvidence.contains("IFS"), "Expected ERP system evidence")
        XCTAssertTrue(joinedEvidence.contains("UAT"), "Expected UAT evidence")
    }

    func testMultiPartQuestionPreservesExplicitSAPBoundary() {
        let text = "Tell me about your ERP experience, your role in UAT, and whether you have used SAP."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)

        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("erp.systems.core"), "Expected ERP systems in multi-part: \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("erp.uat-migration"), "Expected UAT in multi-part: \(retrieved.itemIDs)")
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.systems"), "Expected SAP boundary in multi-part: \(retrieved.itemIDs)")

        let joinedBoundaries = retrieved.boundaries.joined(separator: " ")
        XCTAssertTrue(joinedBoundaries.contains("No hands-on SAP"), "Expected SAP boundary in boundaries: \(joinedBoundaries)")
    }

    // MARK: - Follow-Up Hardening (Retriever v2 Hardening)

    func testGroupedBehaviouralFollowUpPreservesCandidatesAndPreviousSpokenAnswer() {
        let q1Text = "Tell me about a time you had to manage competing priorities."
        let q1 = AssembledQuestion(text: q1Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route1 = router.classify(q1Text)
        let retrieved1 = retriever.retrieve(question: q1, route: route1)

        XCTAssertFalse(retrieved1.exampleCandidates.isEmpty, "Turn 1 must retrieve grouped candidates")
        XCTAssertLessThanOrEqual(retrieved1.exampleCandidates.count, 8)

        let completedSpokenAnswer = "During a major ERP stocktake, I investigated a $1.2M inventory discrepancy while maintaining daily dispatch operations."

        let q1Context = PreviousRetrievalContext(
            itemIDs: retrieved1.itemIDs,
            route: route1,
            questionText: q1Text,
            exampleCandidateIDs: retrieved1.exampleCandidates.map(\.itemID),
            isGroupedCandidates: true,
            boundaryItemIDs: [],
            completedAnswerText: completedSpokenAnswer
        )

        let q2Text = "What was the outcome?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: q1Context)

        // Grouped candidate structure must remain intact
        XCTAssertFalse(retrieved2.exampleCandidates.isEmpty, "Follow-up must keep grouped candidates")
        XCTAssertEqual(retrieved2.exampleCandidates.count, retrieved1.exampleCandidates.count, "Follow-up candidate count must match turn 1")
        XCTAssertTrue(retrieved2.evidence.isEmpty, "Grouped candidates must not be flattened into shared evidence list")
        XCTAssertTrue(retrieved2.outcomes.isEmpty, "Grouped candidates must not be flattened into shared outcomes list")
        XCTAssertEqual(retrieved2.previousSpokenAnswer, completedSpokenAnswer, "Previous completed spoken answer must be passed through")

        // Validate that PromptBuilder formats the follow-up with previous answer and policy
        let builder = PromptBuilder()
        let request = builder.buildRequest(question: q2, route: route2, retrieved: retrieved2)
        XCTAssertTrue(request.inputText.contains("PREVIOUS SPOKEN ANSWER"))
        XCTAssertTrue(request.inputText.contains(completedSpokenAnswer))
        XCTAssertTrue(request.inputText.contains("VERIFIED EXAMPLE CANDIDATES"))
        XCTAssertTrue(request.instructions.contains("PREVIOUS SPOKEN ANSWER is present, it is conversational context only (not evidence)"))
        XCTAssertTrue(request.instructions.contains("continue that same verified candidate without switching candidates"))
        XCTAssertTrue(request.instructions.contains("never combine facts across candidates into one event"))
    }

    func testBoundaryOnlyFollowUpPreservesProcurementBoundary() {
        let q1Text = "Have you led formal tenders?"
        let q1 = AssembledQuestion(text: q1Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route1 = router.classify(q1Text)
        let retrieved1 = retriever.retrieve(question: q1, route: route1)

        XCTAssertTrue(retrieved1.itemIDs.contains("boundaries.procurement"), "Expected procurement boundary in turn 1: \(retrieved1.itemIDs)")
        let hasTenderBoundary = retrieved1.boundaries.contains { $0.contains("No formal tender") || $0.contains("tender") }
        XCTAssertTrue(hasTenderBoundary, "Expected tender boundary text in turn 1")

        let completedAnswer = "I have not led formal tenders or RFPs; my procurement experience has focused on operational purchasing and supplier execution."
        let q1Context = PreviousRetrievalContext(
            itemIDs: retrieved1.itemIDs,
            route: route1,
            questionText: q1Text,
            exampleCandidateIDs: [],
            isGroupedCandidates: false,
            boundaryItemIDs: ["boundaries.procurement"],
            completedAnswerText: completedAnswer
        )

        let q2Text = "What exactly was your role in that?"
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: q1Context)

        // Procurement boundary must survive into Q2
        XCTAssertTrue(retrieved2.itemIDs.contains("boundaries.procurement"), "Procurement boundary must be preserved in follow-up, got: \(retrieved2.itemIDs)")
        let q2HasTenderBoundary = retrieved2.boundaries.contains { $0.contains("No formal tender") || $0.contains("tender") }
        XCTAssertTrue(q2HasTenderBoundary, "Boundary text must survive into follow-up")
    }

    func testFollowUpOverriddenByStocktakeVsBOMAutomation() {
        let previousContext = PreviousRetrievalContext(
            itemIDs: ["erp.stocktake-p0"],
            route: QuestionRoute(primary: .behavioural),
            questionText: "Tell me about a stocktake issue.",
            exampleCandidateIDs: [],
            isGroupedCandidates: false,
            boundaryItemIDs: [],
            completedAnswerText: "We reconciled the stock variance."
        )

        let q2Text = "Tell me about your BOM automation."
        let q2 = AssembledQuestion(text: q2Text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route2 = router.classify(q2Text)

        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: previousContext)

        XCTAssertTrue(retrieved2.itemIDs.contains("automation.bom-kit"), "BOM automation must win as strong current lexical topic: \(retrieved2.itemIDs)")
        XCTAssertFalse(retrieved2.itemIDs.contains("erp.stocktake-p0"), "Old stocktake context must not leak into BOM question")
    }

    func testNormalLexicalThresholdRestoredToEightAndSyntheticItemQualifies() {
        let json = """
        {
          "schemaVersion": 1,
          "generatedFrom": "test",
          "items": [
            {
              "id": "synthetic.widget",
              "title": "Custom Widget Implementation",
              "category": "automation",
              "questionTypes": ["behavioural"],
              "topics": ["widget dev"],
              "aliases": ["widget tool"],
              "evidence": ["Built widget logic for manufacturing lines."],
              "outcomes": ["Improved widget throughput."],
              "boundaries": [],
              "bridges": [],
              "priority": 50
            }
          ]
        }
        """
        let syntheticStore = KnowledgeStore(jsonData: Data(json.utf8))
        XCTAssertEqual(syntheticStore.items.count, 1)

        let retriever = KnowledgeRetriever(
            store: syntheticStore,
            minPrePriorityScore: 8.0,
            strongCurrentLexicalThreshold: 10.0
        )
        XCTAssertEqual(retriever.minPrePriorityScore, 8.0)
        XCTAssertEqual(retriever.strongCurrentLexicalThreshold, 10.0)

        // Query: "Tell me about widget" -> tokens: ["widget"]
        // Title overlap: 1 token ("widget") -> 6 points.
        // Evidence overlap: 1 token ("widget") -> 2 points.
        // Total lexical score = 8 points.
        let question = AssembledQuestion(text: "Tell me about widget", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = QuestionRoute(primary: .behavioural)

        let retrieved = retriever.retrieve(question: question, route: route)
        XCTAssertTrue(retrieved.itemIDs.contains("synthetic.widget"), "Item with lexical score 8 must qualify under minPrePriorityScore 8.0")
        XCTAssertFalse(retrieved.evidence.isEmpty, "Item must have verified evidence retrieved")
    }

    // MARK: - Provenance & Retrieval Parity Tests

    func testProvenanceAndRetrievalParityAcrossPaths() {
        // 1. WMS path
        let wmsQ = AssembledQuestion(text: "What experience do you have with warehouse management systems?", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let wmsRoute = router.classify(wmsQ.text)
        let wmsRetrieved = retriever.retrieve(question: wmsQ, route: wmsRoute)
        XCTAssertTrue(wmsRetrieved.itemIDs.contains("warehouse.wms"))
        XCTAssertEqual(wmsRetrieved.provenance.origin, .selected)
        XCTAssertTrue(wmsRetrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertFalse(wmsRetrieved.provenance.hasExplicitBoundaryTrigger)

        // 2. Explicit boundary path
        let sapQ = AssembledQuestion(text: "Tell me about your SAP implementation experience.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let sapRoute = router.classify(sapQ.text)
        let sapRetrieved = retriever.retrieve(question: sapQ, route: sapRoute)
        XCTAssertTrue(sapRetrieved.itemIDs.contains("boundaries.systems"))
        XCTAssertEqual(sapRetrieved.provenance.origin, .selected)
        XCTAssertTrue(sapRetrieved.provenance.hasExplicitBoundaryTrigger)

        // 3. Grouped behavioural fallback
        let behQ = AssembledQuestion(text: "Tell me about a time you handled an industrial relations dispute on the docks.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let behRoute = router.classify(behQ.text)
        let behRetrieved = retriever.retrieve(question: behQ, route: behRoute)
        XCTAssertEqual(behRoute.primary, .behavioural)
        XCTAssertEqual(behRetrieved.provenance.origin, .groupedBehaviouralFallback)
        XCTAssertFalse(behRetrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertFalse(behRetrieved.provenance.hasExplicitBoundaryTrigger)
        XCTAssertFalse(behRetrieved.exampleCandidates.isEmpty)
        XCTAssertTrue(behRetrieved.evidence.isEmpty) // grouped fallback evidence list is empty

        // 4. Grouped personal fallback
        let persQ = AssembledQuestion(text: "How would you describe the way you support operations?", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let persRoute = router.classify(persQ.text)
        let persRetrieved = retriever.retrieve(question: persQ, route: persRoute)
        XCTAssertEqual(persRoute.primary, .personalExperience)
        XCTAssertEqual(persRetrieved.provenance.origin, .groupedPersonalFallback)
        XCTAssertFalse(persRetrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertFalse(persRetrieved.provenance.hasExplicitBoundaryTrigger)
        XCTAssertFalse(persRetrieved.exampleCandidates.isEmpty)

        // 5. Previous-context reuse
        let prevContext = PreviousRetrievalContext(
            itemIDs: wmsRetrieved.itemIDs,
            route: wmsRoute,
            questionText: wmsQ.text,
            exampleCandidateIDs: wmsRetrieved.itemIDs,
            isGroupedCandidates: true,
            completedAnswerText: "Spoken WMS answer"
        )
        let followUpQ = AssembledQuestion(text: "Can you elaborate on that outcome?", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let followUpRoute = router.classify(followUpQ.text)
        let followUpRetrieved = retriever.retrieve(question: followUpQ, route: followUpRoute, previousContext: prevContext)
        XCTAssertEqual(followUpRetrieved.provenance.origin, .reusedPrevious)
        XCTAssertFalse(followUpRetrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertFalse(followUpRetrieved.provenance.hasExplicitBoundaryTrigger)
        XCTAssertEqual(followUpRetrieved.previousSpokenAnswer, "Spoken WMS answer")

        // 6. Profile fallback (zero lexical match)
        let zeroQ = AssembledQuestion(text: "What is the capital of Western Australia?", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let zeroRoute = router.classify(zeroQ.text)
        let zeroRetrieved = retriever.retrieve(question: zeroQ, route: zeroRoute)
        XCTAssertEqual(zeroRetrieved.itemIDs, ["profile.core"])
        XCTAssertEqual(zeroRetrieved.provenance.origin, .profileFallback)
        XCTAssertFalse(zeroRetrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertFalse(zeroRetrieved.provenance.hasExplicitBoundaryTrigger)

        // 7. Selected precise
        let erpQ = AssembledQuestion(text: "What ERP systems have you worked with?", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let erpRoute = router.classify(erpQ.text)
        let erpRetrieved = retriever.retrieve(question: erpQ, route: erpRoute)
        XCTAssertEqual(erpRetrieved.provenance.origin, .selected)
        XCTAssertTrue(erpRetrieved.provenance.hasPreciseVerifiedMatch)

        // 8. Deterministic ordering and old-field parity check
        let erpRetrievedAgain = retriever.retrieve(question: erpQ, route: erpRoute)
        XCTAssertEqual(erpRetrieved.itemIDs, erpRetrievedAgain.itemIDs)
        XCTAssertEqual(erpRetrieved.evidence, erpRetrievedAgain.evidence)
        XCTAssertEqual(erpRetrieved.outcomes, erpRetrievedAgain.outcomes)
        XCTAssertEqual(erpRetrieved.boundaries, erpRetrievedAgain.boundaries)
        XCTAssertEqual(erpRetrieved.bridges, erpRetrievedAgain.bridges)
        XCTAssertEqual(erpRetrieved.exampleCandidates, erpRetrievedAgain.exampleCandidates)
        XCTAssertEqual(erpRetrieved.previousSpokenAnswer, erpRetrievedAgain.previousSpokenAnswer)
        XCTAssertEqual(erpRetrieved.provenance, erpRetrievedAgain.provenance)
    }

    func testPreciseBehaviouralSelectionPreservesOrderedItemBoundaries() throws {
        let p0 = KnowledgeItem(
            id: "erp.stocktake-p0",
            title: "Critical Inventory System Stocktake Incident",
            category: "erp",
            questionTypes: [.behavioural],
            topics: ["critical inventory system incident", "stocktake operations"],
            aliases: ["critical system issue inventory operations"],
            evidence: ["Recommended immediate P0 escalation.", "Established temporary manual tracking."],
            outcomes: ["Participated in post-fix validation."],
            boundaries: ["Did not resolve backend code or perform the technical fix."],
            bridges: [],
            priority: 90
        )
        let serial = KnowledgeItem(
            id: "erp.serial-truncation",
            title: "Critical Inventory System Serial Incident",
            category: "erp",
            questionTypes: [.behavioural],
            topics: ["critical inventory system incident", "serial operations"],
            aliases: ["critical system issue inventory operations"],
            evidence: ["Restored serial traceability between Pronto and Salesforce."],
            outcomes: ["Corrected serial records."],
            boundaries: [],
            bridges: [],
            priority: 80
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [p0, serial]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let text = "Tell me about a critical inventory system issue that affected operations."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = QuestionRoute(primary: .behavioural)

        let initial = localRetriever.retrieve(question: question, route: route)

        XCTAssertEqual(Array(initial.itemIDs.prefix(2)), [p0.id, serial.id])
        XCTAssertEqual(initial.selectedItems.map(\.itemID), [p0.id, serial.id])
        XCTAssertEqual(initial.selectedItems[0].evidence, p0.evidence)
        XCTAssertFalse(initial.selectedItems[0].evidence.contains(serial.evidence[0]))
        XCTAssertEqual(initial.primaryBehaviouralItemID, p0.id)
        XCTAssertTrue(initial.provenance.hasPreciseVerifiedMatch)

        let context = PreviousRetrievalContext(
            itemIDs: initial.itemIDs,
            route: route,
            questionText: text,
            boundaryItemIDs: [],
            primaryBehaviouralItemID: initial.primaryBehaviouralItemID,
            completedAnswerText: "I recommended P0 escalation and managed the operational contingency."
        )
        let followUpText = "What was the outcome?"
        let followUp = localRetriever.retrieve(
            question: AssembledQuestion(text: followUpText, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false),
            route: router.classify(followUpText),
            previousContext: context
        )

        XCTAssertEqual(followUp.itemIDs, [p0.id])
        XCTAssertEqual(followUp.selectedItems.map(\.itemID), [p0.id])
        XCTAssertEqual(followUp.primaryBehaviouralItemID, p0.id)
        XCTAssertFalse(followUp.evidence.contains(serial.evidence[0]))
        XCTAssertEqual(followUp.previousSpokenAnswer, context.completedAnswerText)
    }

    func testPreciseBehaviouralPrimarySkipsHigherRankedWeakMatch() throws {
        let weak = KnowledgeItem(
            id: "behavioural.weak-ranked", title: "Quartz Example", category: "operations",
            questionTypes: [.behavioural], topics: [], aliases: [],
            evidence: ["Handled quartz under pressure."], outcomes: [], boundaries: [], bridges: [], priority: 100
        )
        let precise = KnowledgeItem(
            id: "behavioural.precise-match", title: "Verified Response", category: "operations",
            questionTypes: [.behavioural], topics: [], aliases: ["quartz beacon"],
            evidence: ["Resolved the verified incident."], outcomes: ["Completed the verified response."], boundaries: [], bridges: [], priority: 0
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [weak, precise]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let text = "Tell me about a time involving a quartz beacon."
        let result = localRetriever.retrieve(
            question: AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false),
            route: QuestionRoute(primary: .behavioural)
        )

        XCTAssertEqual(Array(result.itemIDs.prefix(2)), [weak.id, precise.id])
        XCTAssertEqual(result.selectedItems.map(\.itemID), [weak.id, precise.id])
        XCTAssertTrue(result.provenance.hasPreciseVerifiedMatch)
        XCTAssertEqual(result.primaryBehaviouralItemID, precise.id)
    }

    // MARK: - Behavioural-primary reliability hardening (see next-execute-prompt.md)

    /// Reproduces the exact live defect: `isPreciseMatch` is broad enough that a single
    /// generic topic word ("inventory") lets a broad responsibility item outrank a real
    /// specific event for behavioural-primary purposes, even though retrieval itself is
    /// working correctly (both items are legitimately retrieved).
    func testBehaviouralPrimaryRejectsBroadInventoryOverP0LiveDefectRegression() throws {
        let inventoryCore = KnowledgeItem(
            id: "inventory.core",
            title: "Inventory Control, Stocktake and Accuracy",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["inventory"],
            aliases: [],
            evidence: ["Owned cycle counts and stock accuracy reporting across the DC network."],
            outcomes: ["Maintained inventory accuracy above target."],
            boundaries: [],
            bridges: [],
            priority: 100
        )
        let stocktakeP0 = KnowledgeItem(
            id: "erp.stocktake-p0",
            title: "Stocktake P0 Critical Transaction Incident",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["critical system issue", "stocktake incident"],
            aliases: ["critical inventory transaction lock"],
            evidence: [
                "Recommended immediate escalation to restore transaction processing.",
                "Established temporary manual tracking during the outage."
            ],
            outcomes: ["Transaction processing was restored and stocktake completed on schedule."],
            boundaries: [],
            bridges: [],
            priority: 60
        )
        let serialTruncation = KnowledgeItem(
            id: "erp.serial-truncation",
            title: "Serial Number Truncation Defect",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["inventory"],
            aliases: [],
            evidence: ["Restored serial traceability between Pronto and Salesforce after a truncation defect."],
            outcomes: ["Corrected serial records across both systems."],
            boundaries: [],
            bridges: [],
            priority: 55
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [inventoryCore, stocktakeP0, serialTruncation]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let text = "Tell me about a time when you had to deal with a critical system issue that affected inventory operations."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural, "Live P0 question must route to behavioural")

        let result = localRetriever.retrieve(question: question, route: route)

        XCTAssertEqual(result.itemIDs.first, inventoryCore.id, "Fixture reproduces the live ranking: inventory.core ranked ahead of the specific P0 event")
        XCTAssertTrue(result.itemIDs.contains(stocktakeP0.id))
        XCTAssertEqual(result.primaryBehaviouralItemID, stocktakeP0.id, "A single generic topic token on inventory.core must not crown it as the behavioural primary")
        XCTAssertTrue(result.provenance.hasPreciseVerifiedMatch)

        let request = PromptBuilder().buildRequest(question: question, route: route, retrieved: result)
        XCTAssertTrue(request.inputText.contains("PRIMARY VERIFIED EXAMPLE"))
        XCTAssertTrue(request.inputText.contains(stocktakeP0.id))
        XCTAssertFalse(request.inputText.contains("Owned cycle counts"), "inventory.core evidence must not leak into the primary example")
        XCTAssertFalse(request.inputText.contains("Restored serial traceability"), "serial-truncation evidence must not leak into the primary example")
    }

    /// A one-token exact topic match ("inventory") is sufficient for general retrieval
    /// candidacy but must never alone establish behavioural-primary event identity.
    func testBehaviouralPrimaryOneGenericTopicTokenCannotEstablishStory() throws {
        let broadResponsibility = KnowledgeItem(
            id: "inventory.broad-responsibility",
            title: "Inventory Operations Oversight",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["inventory"],
            aliases: [],
            evidence: ["Owned inventory accuracy targets across three warehouses."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 90
        )
        let unrelatedEvent = KnowledgeItem(
            id: "behavioural.unrelated-event",
            title: "Supplier Contract Renewal Negotiation",
            category: "procurement",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["supplier contract renewal"],
            aliases: [],
            evidence: ["Negotiated renewal terms with a key supplier."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 20
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [broadResponsibility, unrelatedEvent]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let text = "Tell me about a time you dealt with an inventory challenge."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        let result = localRetriever.retrieve(question: question, route: route)

        XCTAssertTrue(result.itemIDs.contains(broadResponsibility.id))
        XCTAssertNil(result.primaryBehaviouralItemID, "A single generic topic token must never alone establish behavioural-primary identity")
    }

    /// Several ERP items could each legitimately relate to a generic "system problem"
    /// question. When none carries a genuine event-specific anchor, the selector must
    /// stay conservative (no forced primary) rather than overfit to any one candidate.
    func testBehaviouralPrimaryGenericSystemProblemAmbiguityStaysConservative() throws {
        let serialIssue = KnowledgeItem(
            id: "erp.serial-issue",
            title: "Serial Number Traceability Defect",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["system"],
            aliases: [],
            evidence: ["Restored serial traceability between two platforms."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let negativeStock = KnowledgeItem(
            id: "erp.negative-stock-2",
            title: "Negative Stock Transaction Discrepancy",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["problem"],
            aliases: [],
            evidence: ["Corrected a negative stock transaction discrepancy."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let p0 = KnowledgeItem(
            id: "erp.p0-2",
            title: "Stocktake Critical Incident Response",
            category: "erp",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["found"],
            aliases: [],
            evidence: ["Escalated a critical production incident during stocktake."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [serialIssue, negativeStock, p0]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let text = "Give me an example of a system problem you found."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        let result = localRetriever.retrieve(question: question, route: route)

        XCTAssertNil(result.primaryBehaviouralItemID, "No candidate here carries a genuine event-specific anchor; must not force a primary")
        XCTAssertFalse(result.exampleCandidates.isEmpty, "No-primary behavioural answers must still expose separated candidates, never flattened merged evidence")

        // PromptBuilder must prefer the separated candidate blocks over the flattened
        // arrays whenever exampleCandidates is populated — this is what actually
        // prevents cross-event merging in the prompt seen by the model.
        let question2 = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let request = PromptBuilder().buildRequest(question: question2, route: route, retrieved: result)
        XCTAssertTrue(request.inputText.contains("VERIFIED EXAMPLE CANDIDATES"))
        XCTAssertTrue(request.inputText.contains("NO HIGH-CONFIDENCE PRIMARY EXAMPLE"))
        XCTAssertFalse(request.inputText.contains("PRIMARY VERIFIED EXAMPLE"))
    }

    /// Interview Profile Focus/Support boosts are ranking-only. They may still put a
    /// broad, high-priority item first in `itemIDs`, but must never be able to make that
    /// broad item the chosen behavioural-primary event over a lower-priority item that
    /// actually anchors to the question via an exact multi-token phrase.
    func testBehaviouralPrimaryProfileBoostCannotCreateEventIdentity() throws {
        let leadershipCore = KnowledgeItem(
            id: "leadership.core",
            title: "Leadership and People Management",
            category: "leadership",
            questionTypes: [.behavioural, .personalExperience],
            topics: ["leadership"],
            aliases: [],
            evidence: ["Led cross-functional teams across multiple sites."],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 20
        )
        let teamConflict = KnowledgeItem(
            id: "behavioural.team-conflict",
            title: "Colleague Disagreement Case File",
            category: "behavioural",
            questionTypes: [.behavioural],
            topics: ["team conflict resolution"],
            aliases: [],
            evidence: [
                "Mediated a workplace disagreement between two colleagues.",
                "Facilitated an agreement both accepted."
            ],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 10
        )
        let data = try JSONEncoder().encode(KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [leadershipCore, teamConflict]))
        let localRetriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
        let interviewContext = ActiveInterviewContext(
            profileID: UUID(),
            profileName: "Sydney Trains - Warehouse Manager TFLE",
            company: "Sydney Trains",
            roleTitle: "Warehouse Manager TFLE",
            roleContextLines: [],
            interviewNotes: "",
            focusItemIDs: [leadershipCore.id],
            supportingItemIDs: []
        )
        let text = "Tell me about a time your leadership skills helped you resolve a team conflict resolution issue."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        let result = localRetriever.retrieve(question: question, route: route, interviewContext: interviewContext)

        XCTAssertEqual(result.itemIDs.first, leadershipCore.id, "Profile Focus boost may still rank the broad item first")
        XCTAssertTrue(result.itemIDs.contains(teamConflict.id))
        XCTAssertEqual(result.primaryBehaviouralItemID, teamConflict.id, "Profile boost must never decide which historical event happened")
    }
}
