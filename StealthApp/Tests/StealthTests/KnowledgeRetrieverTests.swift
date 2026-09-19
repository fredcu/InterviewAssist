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
        // Route matches questionTypes on multiple items (personalExperience / openEnded)
        let route = QuestionRoute(primary: .personalExperience, secondary: [.openEnded])

        let retrieved = retriever.retrieve(question: question, route: route)

        // Route score (+8) alone must NOT qualify items into the candidate pool...
        XCTAssertEqual(retrieved.itemIDs, ["profile.core"], "Expected only the profile fallback on zero lexical match, got: \(retrieved.itemIDs)")
        // ...but absence of evidence must not leave the answer model with zero personal
        // context: a small verified profile fallback is injected instead of nothing.
        XCTAssertFalse(retrieved.evidence.isEmpty, "Expected non-empty profile fallback evidence")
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

    func testUnknownRailDomainScenarioGetsProfileFallbackNotEmpty() {
        let text = "How would you manage fatigue risk in a rail environment?"
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)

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
}
