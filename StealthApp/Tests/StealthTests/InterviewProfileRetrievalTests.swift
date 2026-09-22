import XCTest
@testable import Stealth

final class InterviewProfileRetrievalTests: XCTestCase {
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

    private func question(_ text: String) -> AssembledQuestion {
        AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
    }

    private func context(focus: [String] = [], support: [String] = []) -> ActiveInterviewContext {
        ActiveInterviewContext(
            profileID: UUID(),
            profileName: "Test Profile",
            company: "Acme",
            roleTitle: "Warehouse Manager",
            roleContextLines: ["Own warehouse operations end to end."],
            interviewNotes: "",
            focusItemIDs: focus,
            supportingItemIDs: support
        )
    }

    // MARK: - No active profile preserves existing behavior

    func testNoActiveProfilePreservesExistingBehavior() {
        let text = "What ERP systems have you used? What about SAP?"
        let route = router.classify(text)
        let withoutParam = retriever.retrieve(question: question(text), route: route)
        let withNilContext = retriever.retrieve(question: question(text), route: route, interviewContext: nil)
        XCTAssertEqual(withoutParam, withNilContext)
    }

    // MARK: - openEnded profile injection

    func testOpenEndedGetsProfileCoreAndMissingFocusItems() {
        let text = "Tell me about yourself."
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .openEnded)

        let ctx = context(focus: ["automation.bom-kit", "analytics.sql-powerquery"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertTrue(retrieved.itemIDs.contains("profile.core"))
        XCTAssertTrue(retrieved.itemIDs.contains("automation.bom-kit"))
        XCTAssertTrue(retrieved.itemIDs.contains("analytics.sql-powerquery"))
    }

    func testOpenEndedFillsFromSupportOnlyWhenFocusIsShort() {
        let text = "Tell me about yourself."
        let route = router.classify(text)

        let ctx = context(focus: [], support: ["automation.bom-kit"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertTrue(retrieved.itemIDs.contains("automation.bom-kit"), "Support should fill when Focus has fewer usable items")
    }

    // MARK: - Tie-break boost never qualifies an irrelevant item

    func testProfileBoostDoesNotQualifyIrrelevantItemForUnrelatedQuestion() {
        let text = "What ERP systems have you used?"
        let route = router.classify(text)

        let ctx = context(focus: ["logistics.freight"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertFalse(retrieved.itemIDs.contains("logistics.freight"), "A +4 tie-break boost must never let an irrelevant item cross the relevance threshold")
    }

    // MARK: - Direct ERP/SAP question stays ERP/SAP under an unrelated (warehouse) profile

    func testDirectERPSAPQuestionUnderWarehouseProfileRemainsERPFocused() {
        let text = "What ERP systems have you used? What about SAP?"
        let route = router.classify(text)

        let ctx = context(focus: ["warehouse.wms"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertTrue(retrieved.itemIDs.contains("erp.systems.core"))
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.systems"))
    }

    // MARK: - Boundaries always win regardless of active profile

    func testSAPBoundaryWinsUnderActiveProfile() {
        let text = "Have you used SAP?"
        let route = router.classify(text)
        let ctx = context(focus: ["warehouse.wms"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.systems"))
    }

    func testWMSBoundaryWinsUnderActiveProfile() {
        let text = "Have you done WMS configuration before?"
        let route = router.classify(text)
        let ctx = context(focus: ["planning.forecast-core"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)
        XCTAssertTrue(retrieved.itemIDs.contains("boundaries.warehouse"))
    }

    // MARK: - Behavioural/personalExperience/gapBridge no-match never forces non-route role items

    func testBehaviouralNoMatchDoesNotForceNonBehaviouralRoleItems() {
        let text = "Tell me about a time you painted a fence purple during an unexpected hailstorm."
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .behavioural)

        // Use a non-behavioural item; forecast-core now supports verified behavioural evidence.
        XCTAssertFalse(store.index.byID["planning.supply-core"]!.questionTypes.contains(.behavioural))
        let ctx = context(focus: ["planning.supply-core"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertFalse(retrieved.itemIDs.contains("planning.supply-core"), "Non-behavioural item must never be admitted into behavioural fallback pool")
        XCTAssertFalse(retrieved.exampleCandidates.isEmpty, "Behavioural candidates must be returned, not bare profile.core")
        XCTAssertFalse(retrieved.itemIDs.contains("profile.core"))
    }

    func testGapBridgeNoMatchDoesNotForceRoleItems() {
        let text = "Have you managed an alien spacecraft bridge system?"
        let ctx = context(focus: ["automation.bom-kit"])
        let retrieved = retriever.retrieve(question: question(text), route: QuestionRoute(primary: .gapBridge), interviewContext: ctx)

        XCTAssertFalse(retrieved.itemIDs.contains("automation.bom-kit"))
        XCTAssertEqual(retrieved.itemIDs, ["profile.core"])
    }

    // MARK: - Hypothetical no-match gets profile.core + at most one Focus item

    func testHypotheticalNoMatchAddsAtMostOneFocusItem() {
        let text = "How would you approach negotiating with an alien delegation about weather on Neptune?"
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .hypothetical)

        let ctx = context(focus: ["automation.bom-kit", "analytics.sql-powerquery"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertTrue(retrieved.itemIDs.contains("profile.core"))
        let addedFocusCount = retrieved.itemIDs.filter { $0 == "automation.bom-kit" || $0 == "analytics.sql-powerquery" }.count
        XCTAssertLessThanOrEqual(addedFocusCount, 1)
    }

    // MARK: - Strong scenario candidate is not polluted by profile forcing

    func testStrongScenarioCandidateIsNotPollutedByProfile() {
        let text = "Imagine a key supplier tells you they will be two weeks late on a critical shipment needed for production — what would you do?"
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .scenario)

        let ctx = context(focus: ["automation.bom-kit"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertFalse(retrieved.itemIDs.isEmpty, "A strong scenario candidate should be found lexically")
        XCTAssertFalse(retrieved.itemIDs.contains("automation.bom-kit"), "Profile must not inject items when real candidates already exist")
    }

    // MARK: - Stale item IDs are ignored safely

    func testStaleItemIDsAreIgnoredSafely() {
        let text = "Tell me about yourself."
        let route = router.classify(text)
        let ctx = context(focus: ["nonexistent.made.up.id"])
        let retrieved = retriever.retrieve(question: question(text), route: route, interviewContext: ctx)

        XCTAssertFalse(retrieved.itemIDs.contains("nonexistent.made.up.id"))
        XCTAssertTrue(retrieved.itemIDs.contains("profile.core"))
    }
}
