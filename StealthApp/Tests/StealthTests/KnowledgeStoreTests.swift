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

    func testBundledP0TruthPreservesOwnership() throws {
        let store = KnowledgeStore(jsonData: try loadRepoKnowledgeData())
        let p0 = try XCTUnwrap(store.index.byID["erp.stocktake-p0"])
        let evidence = p0.evidence.joined(separator: " ")
        let outcomes = p0.outcomes.joined(separator: " ")
        let boundary = p0.boundaries.joined(separator: " ")

        XCTAssertFalse(evidence.contains("Reconciled transactions after the fix to restore accurate opening balances."))
        XCTAssertFalse(outcomes.contains("Avoided inventory count distortion while maintaining critical customer deliveries during a major system outage."))
        XCTAssertTrue(evidence.contains("After the technical fix"))
        XCTAssertTrue(evidence.contains("Supply Chain, Finance, and C&I"))
        XCTAssertTrue(evidence.contains("validate affected transactions and balances"))
        XCTAssertTrue(outcomes.contains("about two days"))
        XCTAssertTrue(outcomes.contains("reliable, auditable inventory data"))
        XCTAssertFalse(boundary.contains("managed operational contingency, P0 escalation"))
        XCTAssertTrue(boundary.contains("Did not resolve the backend lock code"))
        XCTAssertTrue(boundary.contains("perform the technical fix"))
        XCTAssertTrue(boundary.contains("recommended P0 escalation"))
        XCTAssertTrue(boundary.contains("supported the operational contingency"))
        XCTAssertFalse(boundary.contains("managed the operational contingency"), "Verified boundary is supported, not managed")
        XCTAssertTrue(boundary.contains("post-fix validation and reconciliation"))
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

    func testPrepareReloadDoesNotMutateLiveStateUntilApply() throws {
        let data = try loadRepoKnowledgeData()
        let store = KnowledgeStore(jsonData: data)
        let initialCount = store.items.count
        XCTAssertGreaterThan(initialCount, 0)
        let initialItemID = store.items[0].id

        let newItem = KnowledgeItem(
            id: "fresh.new.item",
            title: "Fresh Item",
            category: "general",
            questionTypes: [.behavioural],
            topics: ["testing"],
            aliases: [],
            evidence: ["Fresh evidence"],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let newDoc = KnowledgeDocument(schemaVersion: 1, generatedFrom: "Test", items: [newItem])

        // 1. prepareReload validates and builds prepared index but mutates ZERO live state
        let prepared = try store.prepareReload(from: newDoc)
        XCTAssertEqual(prepared.itemCount, 1)
        XCTAssertEqual(store.items.count, initialCount, "Live store items must remain unmutated before apply")
        XCTAssertEqual(store.items[0].id, initialItemID)
        XCTAssertNil(store.index.byID["fresh.new.item"], "Live store index must not contain new item before apply")

        // 2. applyPreparedReload updates live state
        store.applyPreparedReload(prepared, source: "test")
        XCTAssertEqual(store.items.count, 1)
        XCTAssertEqual(store.items[0].id, "fresh.new.item")
        XCTAssertNotNil(store.index.byID["fresh.new.item"])
    }

    func testPrepareReloadWithDuplicateItemIDThrowsAndLeavesActiveStateUntouched() throws {
        let data = try loadRepoKnowledgeData()
        let store = KnowledgeStore(jsonData: data)
        let initialCount = store.items.count

        let dupItem1 = KnowledgeItem(
            id: "dup.item",
            title: "Item 1",
            category: "cat",
            questionTypes: [.behavioural],
            topics: ["t1"],
            aliases: [],
            evidence: ["e1"],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let dupItem2 = KnowledgeItem(
            id: "dup.item",
            title: "Item 2",
            category: "cat",
            questionTypes: [.behavioural],
            topics: ["t2"],
            aliases: [],
            evidence: ["e2"],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let invalidDoc = KnowledgeDocument(schemaVersion: 1, generatedFrom: "Test", items: [dupItem1, dupItem2])

        XCTAssertThrowsError(try store.prepareReload(from: invalidDoc)) { error in
            guard let reloadError = error as? KnowledgeStore.ReloadError,
                  case .invalid(let reason) = reloadError else {
                XCTFail("Expected ReloadError.invalid, got \(error)")
                return
            }
            XCTAssertTrue(reason.contains("Duplicate item ID: dup.item"))
        }

        // Active state untouched
        XCTAssertEqual(store.items.count, initialCount)
        guard case .ready(let count) = store.state else {
            XCTFail("Store state should still be ready")
            return
        }
        XCTAssertEqual(count, initialCount)
    }

    func testInvalidReloadThrowsAndLeavesActiveKnowledgeUntouched() throws {
        let data = try loadRepoKnowledgeData()
        let store = KnowledgeStore(jsonData: data)
        let initialCount = store.items.count

        let invalidDoc = KnowledgeDocument(schemaVersion: 999, generatedFrom: "Test", items: [])
        XCTAssertThrowsError(try store.reload(from: invalidDoc))
        XCTAssertEqual(store.items.count, initialCount)
    }
}
