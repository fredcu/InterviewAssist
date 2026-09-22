import XCTest
@testable import Stealth

/// Release evidence for behavioural-primary selection: real bundled knowledge, unchanged,
/// through the production Router + KnowledgeRetriever with no previous-turn context.
final class BehaviouralPrimaryProductionBenchmarkTests: XCTestCase {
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
        return (route, question, retriever.retrieve(question: question, route: route))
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
