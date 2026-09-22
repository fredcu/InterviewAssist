import XCTest
@testable import Stealth

/// Release evidence for behavioural-primary selection: real bundled knowledge, unchanged,
/// through the production Router + KnowledgeRetriever with no previous-turn context.
final class BehaviouralPrimaryProductionBenchmarkTests: XCTestCase {
    /// Exact "Sydney Trains - Warehouse Manager TFLE" profile context
    /// (profile B4EFD31B-5DAA-45A6-BA8E-4EF3353AA9E1).
    static let sydneyTrains = ActiveInterviewContext(
        profileID: UUID(uuidString: "B4EFD31B-5DAA-45A6-BA8E-4EF3353AA9E1")!,
        profileName: "Sydney Trains - Warehouse Manager TFLE",
        company: "Sydney Trains",
        roleTitle: "Warehouse Manager TFLE (Temporary Opportunity up to 23 months)",
        roleContextLines: [
            "Supply TFLE materials accurately and on time so production stakeholders can achieve work plans.",
            "Supervise warehouse flow, staffing, equipment, safety, inventory accuracy, reporting and continuous improvement."
        ],
        interviewNotes: "Behavioural answers: use one verified STAR only; target an initial 60-90 seconds, then let the panel probe.\nKPI memory: Safety -> Service -> Accuracy -> Productivity -> Cost. TFLE top three: Material availability -> Inventory accuracy -> Safety.\nDo not claim direct SAP or rail/heavy-industry experience, unvalidated freight savings, or technical ownership of ERP fixes.",
        focusItemIDs: [
            "warehouse.safety-priorities",
            "warehouse.resource-allocation",
            "warehouse.stakeholder-allocation",
            "warehouse.batch-picking"
        ],
        supportingItemIDs: [
            "inventory.core", "erp.stocktake-p0", "erp.negative-stock", "erp.uat-migration",
            "logistics.freight", "automation.bom-kit", "planning.supply-core", "warehouse.wms"
        ]
    )

    static let benchmark: [(question: String, expected: String?)] = [
        ("Tell me about a time when you had to deal with a critical system issue that affected inventory operations.", "erp.stocktake-p0"),
        ("Tell me about a time you found a serial number or traceability problem between systems.", "erp.serial-truncation"),
        ("Tell me about a time you investigated a negative stock or inventory transaction problem.", "erp.negative-stock"),
        ("Tell me about a time you supported a major ERP implementation or UAT project.", "erp.uat-migration"),
        ("Tell me about a time you managed a difficult supplier transition or exit.", "procurement.supplier-exit"),
        ("Tell me about a time you negotiated a cost reduction with a supplier.", nil),
        // Two verified automation stories (bom-kit, replenishment-app) fit equally: abstain
        // (f82fb49 expectation). Broad picks among prepared items are PACK_BROAD's job, not
        // the legacy Matrix selector's; a non-automation story must never win on "improve".
        ("Tell me about a time you used automation to improve a manual process.", nil),
        // Verified aliases on forecast-core ("managing stakeholders", "stakeholder
        // expectations", 699cc59) match this wording; the TFLE Q03 wording below selects
        // stakeholder-allocation.
        ("Give us an example of managing stakeholders with different priorities or expectations.", "planning.forecast-core"),
        ("Give me an example of a system problem you found.", nil),
        ("Tell me about a time you dealt with an inventory challenge.", nil),
        ("Tell me about a time when you had to respond to an urgent customer requirement.", nil),

        // Sydney Trains TFLE high-probability behavioural questions from the verified
        // interview training pack. Each must select one real story and never blend events.
        ("Tell us about a time you managed competing priorities while maintaining safety and service delivery.", "warehouse.safety-priorities"),
        ("Tell us about a time you managed stakeholders with conflicting priorities.", "warehouse.stakeholder-allocation"),
        ("Tell us about a time you had limited resources but still had to deliver.", "warehouse.resource-allocation"),
        ("Describe a warehouse process improvement you introduced.", "warehouse.batch-picking"),
        ("Tell us about a difficult operational problem you identified and solved.", "erp.negative-stock"),
        ("Tell us about a time you supported a major system or process change.", "erp.uat-migration"),
        ("Tell us about a time you used financial or performance information to take corrective action.", "logistics.freight"),
        ("Tell us about a time you protected inventory accuracy or audit integrity during a difficult situation.", "erp.stocktake-p0")
    ]

    private var retriever: KnowledgeRetriever!
    private let router = QuestionRouter()

    override func setUpWithError() throws {
        let appDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: appDir.appendingPathComponent("Resources/Knowledge/knowledge.json"))
        retriever = KnowledgeRetriever(store: KnowledgeStore(jsonData: data))
    }

    private func run(_ text: String) -> (QuestionRoute, AssembledQuestion, RetrievedKnowledge) {
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        return (route, question, retriever.retrieve(question: question, route: route, interviewContext: Self.sydneyTrains))
    }

    func testBundledBehaviouralBenchmark() {
        for (text, expected) in Self.benchmark {
            let (route, _, result) = run(text)
            XCTAssertEqual(route.primary, .behavioural, text)
            XCTAssertEqual(result.primaryBehaviouralItemID, expected, "\(text) items=\(result.itemIDs)")
        }
    }

    func testTFLEHighProbabilityQuestionsSelectDistinctVerifiedStories() {
        let expected = Array(Self.benchmark.suffix(8)).map(\.expected)
        XCTAssertEqual(Set(expected.compactMap { $0 }).count, 8)

        for (text, expectedID) in Self.benchmark.suffix(8) {
            let (route, _, result) = run(text)
            XCTAssertEqual(route.primary, .behavioural, text)
            XCTAssertEqual(result.primaryBehaviouralItemID, expectedID, "\(text) items=\(result.itemIDs)")
        }
    }

    func testTFLEStrongBehaviouralPromptCarriesTimingGuidanceButNotLongRoleContext() {
        let (route, question, result) = run("Tell us about a time you managed competing priorities while maintaining safety and service delivery.")
        XCTAssertEqual(result.primaryBehaviouralItemID, "warehouse.safety-priorities")

        let request = PromptBuilder().buildRequest(
            question: question,
            route: route,
            retrieved: result,
            interviewContext: Self.sydneyTrains
        )
        XCTAssertTrue(request.inputText.contains("PRIMARY VERIFIED EXAMPLE\nID: warehouse.safety-priorities"))
        XCTAssertTrue(request.inputText.contains("target an initial 60-90 seconds"))
        XCTAssertFalse(request.inputText.contains("ROLE CONTEXT — JOB-SIDE INFORMATION"), "Strong specific story should not carry the longer role context")
    }

    func testTFLEPanelNonBehaviouralQuestionsUseProfileContextAndRelevantEvidence() {
        let q01 = run("Tell us about yourself and why are you interested in the Warehouse Manager TFLE role?")
        XCTAssertEqual(q01.0.primary, .openEnded)
        XCTAssertTrue(q01.2.itemIDs.contains("profile.core"))
        XCTAssertTrue(q01.2.itemIDs.contains("warehouse.safety-priorities"))
        let q01Prompt = PromptBuilder().buildRequest(
            question: q01.1,
            route: q01.0,
            retrieved: q01.2,
            interviewContext: Self.sydneyTrains
        ).inputText
        XCTAssertTrue(q01Prompt.contains("ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE"))
        XCTAssertTrue(q01Prompt.contains("KPI memory: Safety -> Service -> Accuracy -> Productivity -> Cost"))

        let q10 = run("What KPIs would you use to manage warehouse performance?")
        XCTAssertEqual(q10.0.primary, .factualBackground)
        let q10Prompt = PromptBuilder().buildRequest(
            question: q10.1,
            route: q10.0,
            retrieved: q10.2,
            interviewContext: Self.sydneyTrains
        ).inputText
        XCTAssertTrue(q10Prompt.contains("KPI memory: Safety -> Service -> Accuracy -> Productivity -> Cost"))
        XCTAssertTrue(q10Prompt.contains("TFLE top three: Material availability -> Inventory accuracy -> Safety"))

        let q11 = run("What would you do if a critical material was not available when production needed it?")
        XCTAssertEqual(q11.0.primary, .scenario)
        XCTAssertTrue(q11.2.itemIDs.contains("warehouse.stakeholder-allocation"))
        let q11Prompt = PromptBuilder().buildRequest(
            question: q11.1,
            route: q11.0,
            retrieved: q11.2,
            interviewContext: Self.sydneyTrains
        ).inputText
        XCTAssertTrue(q11Prompt.contains("ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE"))

        let q12 = run("What would you do if production pressure conflicted with a safety requirement?")
        XCTAssertEqual(q12.0.primary, .scenario)
        XCTAssertTrue(q12.2.itemIDs.contains("warehouse.safety-priorities"))
        let q12Prompt = PromptBuilder().buildRequest(
            question: q12.1,
            route: q12.0,
            retrieved: q12.2,
            interviewContext: Self.sydneyTrains
        ).inputText
        XCTAssertTrue(q12Prompt.contains("Fred stopped the conflicting aisle"))
        XCTAssertTrue(q12Prompt.contains("Do not claim direct SAP or rail/heavy-industry experience"))
    }

    func testBundledP0BeatsSerialAndIsolatesPrompt() {
        let (route, question, result) = run(Self.benchmark[0].question)

        XCTAssertTrue(result.itemIDs.contains("inventory.core"))
        XCTAssertTrue(result.itemIDs.contains("erp.stocktake-p0"))
        XCTAssertTrue(result.itemIDs.contains("erp.serial-truncation"))
        XCTAssertEqual(result.primaryBehaviouralItemID, "erp.stocktake-p0")

        let input = PromptBuilder().buildRequest(question: question, route: route, retrieved: result).inputText
        XCTAssertTrue(input.contains("PRIMARY VERIFIED EXAMPLE\nID: erp.stocktake-p0"))
        XCTAssertTrue(input.contains("critical ERP issue affected inventory transactions"))
        XCTAssertFalse(input.contains("end-to-end serial traceability"))
        XCTAssertFalse(input.contains("Primary responsibility for approximately AUD 3 million"))
    }
}
