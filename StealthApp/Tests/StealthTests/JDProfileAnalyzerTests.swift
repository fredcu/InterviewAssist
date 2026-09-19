import XCTest
@testable import Stealth

final class JDProfileAnalyzerTests: XCTestCase {
    private func item(
        id: String,
        title: String,
        category: String = "general",
        topics: [String] = [],
        aliases: [String] = [],
        evidence: [String] = []
    ) -> KnowledgeItem {
        KnowledgeItem(
            id: id,
            title: title,
            category: category,
            questionTypes: [.factualBackground],
            topics: topics,
            aliases: aliases,
            evidence: evidence,
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 0
        )
    }

    private var sampleItems: [KnowledgeItem] {
        [
            item(id: "profile.core", title: "Fred Cao Professional Profile", category: "profile", topics: ["profile", "background"]),
            item(
                id: "warehouse.wms",
                title: "Warehouse Operations and WMS Execution",
                category: "warehouse",
                topics: ["warehouse", "wms", "inventory accuracy"],
                aliases: ["warehouse operations"]
            ),
            item(
                id: "planning.forecast-core",
                title: "Rolling Demand Forecasting and Review Process",
                category: "planning",
                topics: ["forecasting", "demand planning"],
                aliases: ["demand plan"]
            ),
            item(
                id: "procurement.paper-cups",
                title: "Paper Cup Consumables Cost Optimization",
                category: "procurement",
                topics: ["paper cups", "cost saving"],
                aliases: ["consumables procurement"],
                evidence: ["Initiated supplier price review and negotiation for high-volume paper cup consumables."]
            ),
            item(id: "boundaries.systems", title: "Systems Experience Hard Boundaries", category: "boundaries", topics: ["sap", "oracle"])
        ]
    }

    func testDeterministicOutput() {
        let jd = "We need a Warehouse Manager with strong WMS and inventory accuracy experience, plus demand planning exposure."
        let a = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "Warehouse Manager", items: sampleItems)
        let b = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "Warehouse Manager", items: sampleItems)
        XCTAssertEqual(a, b)
    }

    func testMetadataOnlyScoringEvidenceKeywordAloneDoesNotScore() {
        // JD echoes procurement.paper-cups' evidence wording almost verbatim, but never its
        // title/category/topic/alias wording — must not score from evidence alone.
        let jd = "Responsible for supplier price review and negotiation on selected consumable lines."
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "", items: [item(
            id: "procurement.paper-cups",
            title: "Paper Cup Consumables Cost Optimization",
            category: "procurement",
            topics: ["paper cups", "cost saving", "price reduction", "cost reduction", "savings"],
            aliases: ["consumables procurement", "landed cost reduction", "price negotiation"],
            evidence: ["Initiated supplier price review and negotiation for high-volume paper cup consumables."]
        )])
        XCTAssertTrue(result.focusSuggestions.isEmpty)
        XCTAssertTrue(result.supportingSuggestions.isEmpty)
    }

    func testBoundaryItemsExcludedFromSuggestions() {
        let jd = "SAP and Oracle experience preferred."
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "", items: sampleItems)
        let allIDs = (result.focusSuggestions + result.supportingSuggestions).map(\.itemID)
        XCTAssertFalse(allIDs.contains("boundaries.systems"))
    }

    func testProfileCoreExcludedFromSuggestions() {
        let jd = "Looking for someone with a strong professional background and profile."
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "", items: sampleItems)
        let allIDs = (result.focusSuggestions + result.supportingSuggestions).map(\.itemID)
        XCTAssertFalse(allIDs.contains("profile.core"))
    }

    func testExtractedRoleContextOriginatesInJD() {
        let jd = """
        Warehouse Manager — Operations
        - Own warehouse operations and WMS execution end to end.
        - Maintain inventory accuracy across all locations.
        - Support demand planning and forecasting reviews.
        - Unrelated line about office snacks and parking.
        """
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "Warehouse Manager", items: sampleItems)
        XCTAssertFalse(result.roleContextLines.isEmpty)
        for line in result.roleContextLines {
            XCTAssertTrue(jd.contains(line), "Role context line must be exact JD wording: \(line)")
        }
    }

    func testRoleContextPreservesSourceOrder() {
        let jd = """
        First, own warehouse operations and WMS execution end to end.
        Second, maintain inventory accuracy across all locations.
        Third, support demand planning and forecasting reviews.
        """
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "Warehouse Manager", items: sampleItems)
        let indices = result.roleContextLines.map { line in
            (jd as NSString).range(of: line).location
        }
        XCTAssertEqual(indices, indices.sorted(), "Context lines must be restored to their original JD order")
    }

    func testCapsAreEnforced() {
        var manyTopics: [String] = []
        var items: [KnowledgeItem] = []
        for i in 0..<12 {
            let topic = "uniquetopic\(i)"
            manyTopics.append(topic)
            items.append(item(id: "item.\(i)", title: "Item \(i)", category: "general", topics: [topic]))
        }
        let jd = manyTopics.map { "Requirement about \($0)." }.joined(separator: "\n")
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "", items: items)

        XCTAssertLessThanOrEqual(result.focusSuggestions.count, JDProfileAnalyzer.maxFocusSuggestions)
        XCTAssertLessThanOrEqual(result.supportingSuggestions.count, JDProfileAnalyzer.maxSupportingSuggestions)
        XCTAssertLessThanOrEqual(result.roleContextLines.count, JDProfileAnalyzer.maxRoleContextLines)
    }

    func testEmptyJDReturnsEmptyAnalysis() {
        let result = JDProfileAnalyzer.analyze(fullJobDescription: "   \n  ", roleTitle: "Warehouse Manager", items: sampleItems)
        XCTAssertEqual(result, .empty)
    }

    func testUnusableJDWithNoMatchingKeywordsReturnsNoInventedContent() {
        let jd = "Zzyx qplor vint fjord nubble crimsty."
        let result = JDProfileAnalyzer.analyze(fullJobDescription: jd, roleTitle: "", items: sampleItems)
        XCTAssertTrue(result.focusSuggestions.isEmpty)
        XCTAssertTrue(result.supportingSuggestions.isEmpty)
        XCTAssertTrue(result.roleContextLines.isEmpty)
    }
}
