import XCTest
@testable import Stealth

@MainActor
final class MatrixStoreTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// A minimal, valid seed Matrix (bypasses the bundled-knowledge bootstrap so these
    /// tests are self-contained and fast).
    private func makeSeededStore() throws -> (store: MatrixStore, persistence: MatrixPersistence, knowledgeStore: KnowledgeStore) {
        let baseDir = try makeTempDirectory()
        let persistence = MatrixPersistence(baseDirectory: baseDir)

        let items = [
            MatrixRuntimeItem(id: "planning.forecast-core", title: "Forecasting", category: "planning", questionTypes: [.personalExperience], topics: ["forecast"], aliases: [], priority: 90),
            MatrixRuntimeItem(id: "warehouse.wms", title: "WMS", category: "warehouse", questionTypes: [.personalExperience], topics: ["wms"], aliases: [], priority: 90)
        ]
        let facts = [
            MatrixFact(text: "Maintained a rolling forecast model.", kind: .evidence, itemIDs: ["planning.forecast-core"])
        ]
        let seed = EditableMatrixDocument(runtimeItems: items, facts: facts)
        try persistence.saveMatrix(seed)
        let compiled = try MatrixCompiler().compile(seed)
        try persistence.writeRuntimeKnowledge(compiled)

        let knowledgeStore = KnowledgeStore(fileURL: persistence.knowledgeURL)
        let store = MatrixStore(persistence: persistence, knowledgeStore: knowledgeStore)
        return (store, persistence, knowledgeStore)
    }

    // MARK: - Add / edit / delete

    func testAddFactClearsDraftForNewEntry() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectFact(store.facts[0].id)
        store.addFact()

        XCTAssertNil(store.selectedFactID)
        XCTAssertEqual(store.draftText, "")
        XCTAssertEqual(store.draftKind, .evidence)
        XCTAssertTrue(store.draftItemIDs.isEmpty)
    }

    func testSelectFactLoadsExactTextTypeAndItems() throws {
        let (store, _, _) = try makeSeededStore()
        let fact = store.facts[0]

        store.selectFact(fact.id)

        XCTAssertEqual(store.draftText, fact.text)
        XCTAssertEqual(store.draftKind, fact.kind)
        XCTAssertEqual(store.draftItemIDs, Set(fact.itemIDs))
    }

    func testGenerateAfterEditUpdatesExistingFactWithoutDuplicating() throws {
        let (store, _, _) = try makeSeededStore()
        let fact = store.facts[0]
        store.selectFact(fact.id)
        store.draftText = "Maintained a rolling forecast model, updated."
        store.draftItemIDs = ["planning.forecast-core"]

        store.generate()

        XCTAssertNil(store.lastError)
        XCTAssertEqual(store.matrix.facts.count, 1)
        XCTAssertEqual(store.matrix.facts.first?.text, "Maintained a rolling forecast model, updated.")
    }

    func testDeleteFactRemovesItFromInMemoryMatrix() throws {
        let (store, _, _) = try makeSeededStore()
        let fact = store.facts[0]

        store.deleteFact(fact.id)

        XCTAssertTrue(store.matrix.facts.isEmpty)
    }

    /// Regression for the delete-persistence bug: deleting a fact must be persistable
    /// directly via Generate JSON, without requiring the user to add or edit another
    /// fact first — select fact -> Delete -> confirm -> Generate JSON -> persisted.
    func testDeleteCanBePersistedDirectlyWithoutEditingAnotherFact() throws {
        let (store, persistence, knowledgeStore) = try makeSeededStore()
        let fact = store.facts[0]

        // Delete clears selection/draft (as confirmed by the alert flow), so Generate
        // JSON would normally be disabled — this is exactly the bug being fixed.
        store.deleteFact(fact.id)
        XCTAssertEqual(store.draftText, "")
        XCTAssertTrue(store.draftItemIDs.isEmpty)
        XCTAssertTrue(store.canGenerate, "Generate JSON must be enabled for a pending deletion with no draft")

        store.generate()

        XCTAssertNil(store.lastError)
        XCTAssertTrue(store.matrix.facts.isEmpty)

        // Persisted matrix.json no longer contains the deleted fact.
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let onDiskMatrix = try decoder.decode(EditableMatrixDocument.self, from: Data(contentsOf: persistence.matrixURL))
        XCTAssertTrue(onDiskMatrix.facts.isEmpty)

        // Generated runtime knowledge.json no longer carries the deleted fact's text.
        let onDiskKnowledge = try JSONDecoder().decode(KnowledgeDocument.self, from: Data(contentsOf: persistence.knowledgeURL))
        let forecastItem = try XCTUnwrap(onDiskKnowledge.items.first { $0.id == "planning.forecast-core" })
        XCTAssertFalse(forecastItem.evidence.contains(fact.text))

        // KnowledgeStore hot reload: the deleted fact is no longer retrievable.
        XCTAssertFalse(knowledgeStore.items.contains { $0.evidence.contains(fact.text) })
    }

    // MARK: - Generate contract

    func testCanGenerateRequiresTextAndItemSelection() throws {
        let (store, _, _) = try makeSeededStore()
        store.addFact()
        XCTAssertFalse(store.canGenerate)

        store.draftText = "New verified fact."
        XCTAssertFalse(store.canGenerate)

        store.draftItemIDs = ["warehouse.wms"]
        XCTAssertTrue(store.canGenerate)
    }

    func testGenerateAddsNewFactAndPersistsBothFiles() throws {
        let (store, persistence, _) = try makeSeededStore()
        store.addFact()
        store.draftText = "Hands-on WMS experience in IFS and Pronto."
        store.draftKind = .evidence
        store.draftItemIDs = ["warehouse.wms"]

        store.generate()

        XCTAssertNil(store.lastError)
        XCTAssertEqual(store.matrix.facts.count, 2)
        XCTAssertTrue(store.statusMessage.contains("Generated successfully"))

        let onDisk = try JSONDecoder().decode(KnowledgeDocument.self, from: Data(contentsOf: persistence.knowledgeURL))
        let wmsItem = try XCTUnwrap(onDisk.items.first { $0.id == "warehouse.wms" })
        XCTAssertTrue(wmsItem.evidence.contains("Hands-on WMS experience in IFS and Pronto."))
    }

    func testDuplicateFactBlocksGenerateAndKeepsPreviousValidRuntimeKnowledge() throws {
        let (store, persistence, knowledgeStore) = try makeSeededStore()
        let beforeItemCount = knowledgeStore.items.count
        let beforeKnowledgeData = try Data(contentsOf: persistence.knowledgeURL)

        store.addFact()
        // Exact duplicate of the seeded fact for the same item + kind.
        store.draftText = "Maintained a rolling forecast model."
        store.draftItemIDs = ["planning.forecast-core"]

        store.generate()

        XCTAssertNotNil(store.lastError)
        XCTAssertEqual(store.matrix.facts.count, 1, "Matrix must not be mutated on a failed generation")
        XCTAssertEqual(knowledgeStore.items.count, beforeItemCount, "Active KnowledgeStore must not be cleared on failure")

        let afterKnowledgeData = try Data(contentsOf: persistence.knowledgeURL)
        XCTAssertEqual(afterKnowledgeData, beforeKnowledgeData, "Old valid runtime knowledge.json must not be destroyed")
    }

    func testFailedGenerationKeepsUserEditorContents() throws {
        let (store, _, _) = try makeSeededStore()
        store.addFact()
        store.draftText = "Maintained a rolling forecast model."
        store.draftItemIDs = ["planning.forecast-core"]

        store.generate()

        XCTAssertNotNil(store.lastError)
        XCTAssertEqual(store.draftText, "Maintained a rolling forecast model.")
        XCTAssertEqual(store.draftItemIDs, ["planning.forecast-core"])
    }

    // MARK: - Hot reload integration

    func testHotReloadIntegrationRetrieverSeesNewFactWithoutRestart() throws {
        let (store, _, knowledgeStore) = try makeSeededStore()
        let retriever = KnowledgeRetriever(store: knowledgeStore)

        store.addFact()
        store.draftText = "Hands-on WMS experience in IFS and Pronto."
        store.draftKind = .evidence
        store.draftItemIDs = ["warehouse.wms"]
        store.generate()
        XCTAssertNil(store.lastError)

        let question = AssembledQuestion(text: "What WMS systems have you used?", lineCount: 1, startedAt: nil, endedAt: nil, containsScenarioCue: false)
        let route = QuestionRouter().classify(question.text)
        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.evidence.contains("Hands-on WMS experience in IFS and Pronto."))
    }
}
