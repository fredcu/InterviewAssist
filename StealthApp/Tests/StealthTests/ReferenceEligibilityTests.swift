import XCTest
@testable import Stealth

final class ReferenceEligibilityTests: XCTestCase {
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

    private func makeQuestion(_ text: String, isScenario: Bool = false) -> AssembledQuestion {
        AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: isScenario
        )
    }

    // 1. Precise verified ERP question -> no Reference
    func testPreciseVerifiedERPQuestion_returnsNil() {
        let text = "What ERP systems have you worked with?"
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertTrue(retrieved.provenance.hasPreciseVerifiedMatch, "ERP systems question must find precise verified match")
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility, "Precise verified match must not trigger reference generation")
    }

    // 2. SAP explicit boundary -> no Reference
    func testSAPExplicitBoundary_returnsNil() {
        let text = "Tell me about your SAP implementation experience."
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertTrue(
            route.primary == .gapBridge || route.secondary.contains(.gapBridge) || retrieved.provenance.hasExplicitBoundaryTrigger,
            "SAP question must trigger boundary / gapBridge"
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility, "Explicit boundary must not trigger reference generation")
    }

    // 3. Open-ended introduction -> no Reference
    func testOpenEndedIntroduction_returnsNil() {
        let text = "Tell me about yourself and walk me through your resume."
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertEqual(route.primary, .openEnded)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility, "Open-ended introduction must not trigger reference generation")
    }

    // 4. Reused verified follow-up -> no Reference
    func testReusedVerifiedFollowUp_returnsNil() {
        let q1Text = "What ERP systems have you worked with?"
        let q1 = makeQuestion(q1Text)
        let route1 = router.classify(q1Text)
        let retrieved1 = retriever.retrieve(question: q1, route: route1)

        let prevContext = PreviousRetrievalContext(
            itemIDs: retrieved1.itemIDs,
            route: route1,
            questionText: q1Text,
            completedAnswerText: "I worked with Pronto and IFS."
        )

        let q2Text = "Can you elaborate on the outcome of that?"
        let q2 = makeQuestion(q2Text)
        let route2 = router.classify(q2Text)
        let retrieved2 = retriever.retrieve(question: q2, route: route2, previousContext: prevContext)

        XCTAssertEqual(retrieved2.provenance.origin, .reusedPrevious)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q2,
            route: route2,
            retrieved: retrieved2,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility, "Reused previous context must not trigger reference generation")
    }

    // 5. Grouped behavioural fallback -> STAR + groupedBehaviouralFallback
    func testGroupedBehaviouralFallback_returnsSTARWithGroupedBehaviouralFallback() {
        let text = "Tell me about a time you handled an industrial relations dispute on the docks."
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertEqual(route.primary, .behavioural)
        XCTAssertEqual(retrieved.provenance.origin, .groupedBehaviouralFallback)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .star, gapReason: .groupedBehaviouralFallback))
    }

    // 6. Behavioural selected but non-precise -> STAR + noPreciseBehaviouralMatch
    func testBehaviouralSelectedButNonPrecise_returnsSTARWithNoPreciseBehaviouralMatch() {
        let q = makeQuestion("Tell me about a time you led a team through change.")
        let route = QuestionRoute(primary: .behavioural)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["some.item"],
            evidence: ["Some evidence"],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(
                origin: .selected,
                hasPreciseVerifiedMatch: false,
                hasExplicitBoundaryTrigger: false
            )
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .star, gapReason: .noPreciseBehaviouralMatch))
    }

    // 7. Profile fallback behavioural -> STAR + profileFallback
    func testProfileFallbackBehavioural_returnsSTARWithProfileFallback() {
        let q = makeQuestion("Tell me about a time you resolved a conflict.")
        let route = QuestionRoute(primary: .behavioural)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(
                origin: .profileFallback,
                hasPreciseVerifiedMatch: false,
                hasExplicitBoundaryTrigger: false
            )
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .star, gapReason: .profileFallback))
    }

    // 8. Grouped personal fallback -> Answer + groupedPersonalFallback
    func testGroupedPersonalFallback_returnsAnswerWithGroupedPersonalFallback() {
        let text = "How would you describe the way you support operations?"
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertEqual(route.primary, .personalExperience)
        XCTAssertEqual(retrieved.provenance.origin, .groupedPersonalFallback)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .groupedPersonalFallback))
    }

    // 9. Personal selected but non-precise -> Answer + noPrecisePersonalMatch
    func testPersonalSelectedButNonPrecise_returnsAnswerWithNoPrecisePersonalMatch() {
        let q = makeQuestion("What is your working style?")
        let route = QuestionRoute(primary: .personalExperience)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: ["General management background"],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(
                origin: .selected,
                hasPreciseVerifiedMatch: false,
                hasExplicitBoundaryTrigger: false
            )
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .noPrecisePersonalMatch))
    }

    // 10. Profile fallback personal -> Answer + profileFallback
    func testProfileFallbackPersonal_returnsAnswerWithProfileFallback() {
        let q = makeQuestion("What experience do you have with autonomous trucking dispatch?")
        let route = QuestionRoute(primary: .personalExperience)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(
                origin: .profileFallback,
                hasPreciseVerifiedMatch: false,
                hasExplicitBoundaryTrigger: false
            )
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .profileFallback))
    }

    // 11. Unknown hypothetical -> Answer + unsupportedHypothetical
    func testUnknownHypothetical_returnsAnswerWithUnsupportedHypothetical() {
        let text = "How would you handle fatigue risk in a 24/7 underground mining operation?"
        let q = makeQuestion(text)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertEqual(route.primary, .hypothetical)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .unsupportedHypothetical))
    }

    // 12. Unknown scenario -> Answer + unsupportedScenario
    func testUnknownScenario_returnsAnswerWithUnsupportedScenario() {
        let text = "Suppose two doctors disagree on a surgical procedure during an emergency, how would you mediate that?"
        let q = makeQuestion(text, isScenario: true)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: q, route: route)

        XCTAssertEqual(route.primary, .scenario)
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .unsupportedScenario))
    }

    // 13. Scenario primary + behavioural secondary -> Answer (not STAR)
    func testScenarioPrimaryWithBehaviouralSecondary_returnsAnswerWithUnsupportedScenario() {
        let q = makeQuestion("Imagine a crisis occurs where two shift supervisors refuse to talk to each other.")
        let route = QuestionRoute(primary: .scenario, secondary: [.behavioural])
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(
                origin: .profileFallback,
                hasPreciseVerifiedMatch: false,
                hasExplicitBoundaryTrigger: false
            )
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertEqual(eligibility, ReferenceEligibility(kind: .answer, gapReason: .unsupportedScenario))
    }

    // 14. Knowledge unavailable -> nil
    func testKnowledgeUnavailable_returnsNil() {
        let q = makeQuestion("Tell me about a time you handled a crisis.")
        let route = QuestionRoute(primary: .behavioural)
        let retrieved = RetrievedKnowledge(
            itemIDs: [],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(origin: .groupedBehaviouralFallback)
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: false
        )
        XCTAssertNil(eligibility)
    }

    // 15. Empty question -> nil
    func testEmptyQuestion_returnsNil() {
        let q = makeQuestion("   \n\t  ")
        let route = QuestionRoute(primary: .behavioural)
        let retrieved = RetrievedKnowledge(
            itemIDs: [],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(origin: .groupedBehaviouralFallback)
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility)
    }

    // 16. Provenance unknown -> nil
    func testProvenanceUnknown_returnsNil() {
        let q = makeQuestion("Tell me about a time you handled a crisis.")
        let route = QuestionRoute(primary: .behavioural)
        let retrieved = RetrievedKnowledge.empty // has provenance .unknown
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility)
    }

    // 17. Secondary gapBridge -> nil
    func testSecondaryGapBridge_returnsNil() {
        let q = makeQuestion("Can you describe that systems transition?")
        let route = QuestionRoute(primary: .personalExperience, secondary: [.gapBridge])
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(origin: .groupedPersonalFallback)
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility)
    }

    // 18. FactualBackground primary -> nil
    func testFactualBackground_returnsNil() {
        let q = makeQuestion("What is the legal definition of cabotage in Australian maritime law?")
        let route = QuestionRoute(primary: .factualBackground)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            provenance: RetrievalProvenance(origin: .profileFallback)
        )
        let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: q,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: true
        )
        XCTAssertNil(eligibility)
    }
}
