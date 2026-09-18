import XCTest
@testable import Stealth

final class KnowledgeStoreTests: XCTestCase {
    private func loadRepoKnowledgeData() throws -> Data {
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        if FileManager.default.fileExists(atPath: knowledgeURL.path) {
            return try Data(contentsOf: knowledgeURL)
        }
        if let bundleURL = Bundle.main.url(forResource: "knowledge", withExtension: "json") ?? Bundle(for: Self.self).url(forResource: "knowledge", withExtension: "json") {
            return try Data(contentsOf: bundleURL)
        }
        XCTFail("knowledge.json not found at \(knowledgeURL.path)")
        return Data()
    }

    func testKnowledgeJSONDecodesAndValidates() throws {
        let data = try loadRepoKnowledgeData()
        let store = KnowledgeStore(jsonData: data)

        guard case .ready(let itemCount) = store.state else {
            XCTFail("KnowledgeStore failed to load: \(store.state)")
            return
        }

        XCTAssertGreaterThan(itemCount, 20)
        XCTAssertEqual(store.items.count, itemCount)

        // Validate unique IDs
        let ids = store.items.map { $0.id }
        let uniqueIDs = Set(ids)
        XCTAssertEqual(ids.count, uniqueIDs.count, "All item IDs must be unique")

        // Validate required ERP, planning, procurement, WMS and boundary IDs exist
        let requiredIDs = [
            "profile.core",
            "erp.systems.core",
            "erp.uat-migration",
            "erp.serial-truncation",
            "erp.negative-stock",
            "erp.stocktake-p0",
            "planning.forecast-core",
            "planning.supply-core",
            "planning.forecast-boundaries",
            "procurement.core",
            "procurement.supplier-exit",
            "procurement.paper-cups",
            "procurement.boundaries",
            "inventory.core",
            "warehouse.wms",
            "automation.bom-kit",
            "automation.replenishment-app",
            "analytics.sql-powerquery",
            "logistics.freight",
            "leadership.ufida",
            "boundaries.systems",
            "boundaries.planning",
            "boundaries.procurement",
            "boundaries.warehouse",
            "boundaries.technical-ownership"
        ]

        for reqID in requiredIDs {
            XCTAssertTrue(uniqueIDs.contains(reqID), "Missing required ID: \(reqID)")
            XCTAssertNotNil(store.index.byID[reqID], "Index missing ID: \(reqID)")
        }
    }

    func testUnsupportedSchemaVersionFailsSafely() throws {
        let invalidJSON = """
        {
          "schemaVersion": 999,
          "generatedFrom": "Matrix.md",
          "items": []
        }
        """.data(using: .utf8)!

        let store = KnowledgeStore(jsonData: invalidJSON)
        guard case .failed(let reason) = store.state else {
            XCTFail("Expected failure for unsupported schema version")
            return
        }
        XCTAssertTrue(reason.contains("schemaVersion"), "Expected schemaVersion in failure reason, got: \(reason)")
    }

    func testDuplicateItemIDFailsSafely() throws {
        let duplicateJSON = """
        {
          "schemaVersion": 1,
          "generatedFrom": "Matrix.md",
          "items": [
            {
              "id": "dup.test",
              "title": "Item 1",
              "category": "test",
              "questionTypes": ["personalExperience"],
              "topics": ["test"],
              "aliases": [],
              "evidence": ["test evidence"],
              "outcomes": [],
              "boundaries": [],
              "bridges": [],
              "priority": 50
            },
            {
              "id": "dup.test",
              "title": "Item 2",
              "category": "test",
              "questionTypes": ["personalExperience"],
              "topics": ["test"],
              "aliases": [],
              "evidence": ["test evidence 2"],
              "outcomes": [],
              "boundaries": [],
              "bridges": [],
              "priority": 50
            }
          ]
        }
        """.data(using: .utf8)!

        let store = KnowledgeStore(jsonData: duplicateJSON)
        guard case .failed(let reason) = store.state else {
            XCTFail("Expected failure for duplicate ID")
            return
        }
        XCTAssertTrue(reason.contains("Duplicate item ID"), "Expected duplicate item error, got: \(reason)")
    }
}
