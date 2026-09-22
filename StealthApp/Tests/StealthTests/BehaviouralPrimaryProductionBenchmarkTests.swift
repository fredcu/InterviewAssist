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
        roleContextLines: [],
        interviewNotes: "",
        focusItemIDs: ["planning.supply-core", "procurement.core", "inventory.core", "warehouse.wms"],
        supportingItemIDs: [
            "planning.forecast-core", "erp.systems.core", "erp.uat-migration", "erp.stocktake-p0",
            "procurement.supplier-exit", "automation.bom-kit", "automation.replenishment-app",
            "analytics.sql-powerquery", "logistics.freight", "leadership.ufida"
        ]
    )

    static let benchmark: [(question: String, expected: String?)] = [
        ("Tell me about a time when you had to deal with a critical system issue that affected inventory operations.", "erp.stocktake-p0"),
        ("Tell me about a time you found a serial number or traceability problem between systems.", "erp.serial-truncation"),
        ("Tell me about a time you investigated a negative stock or inventory transaction problem.", "erp.negative-stock"),
        ("Tell me about a time you supported a major ERP implementation or UAT project.", "erp.uat-migration"),
        ("Tell me about a time you managed a difficult supplier transition or exit.", "procurement.supplier-exit"),
        ("Tell me about a time you negotiated a cost reduction with a supplier.", nil),
        ("Tell me about a time you used automation to improve a manual process.", nil),
        ("Give us an example of managing stakeholders with different priorities or expectations.", "planning.forecast-core"),
        ("Give me an example of a system problem you found.", nil),
        ("Tell me about a time you dealt with an inventory challenge.", nil),
        ("Tell me about a time when you had to respond to an urgent customer requirement.", nil)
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

    func testBundledP0BeatsSerialAndIsolatesPrompt() {
        let (route, question, result) = run(Self.benchmark[0].question)

        XCTAssertTrue(result.itemIDs.contains("inventory.core"))
        XCTAssertTrue(result.itemIDs.contains("erp.stocktake-p0"))
        XCTAssertTrue(result.itemIDs.contains("erp.serial-truncation"))
        XCTAssertEqual(result.primaryBehaviouralItemID, "erp.stocktake-p0")

        let input = PromptBuilder().buildRequest(question: question, route: route, retrieved: result).inputText
        XCTAssertTrue(input.contains("PRIMARY VERIFIED EXAMPLE\nID: erp.stocktake-p0"))
        XCTAssertTrue(input.contains("Encountered a critical ERP system lock"))
        XCTAssertFalse(input.contains("end-to-end serial traceability"))
        XCTAssertFalse(input.contains("Primary responsibility for approximately AUD 3 million"))
    }
}
