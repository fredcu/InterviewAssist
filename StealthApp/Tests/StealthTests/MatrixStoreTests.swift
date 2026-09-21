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

    // MARK: - Runtime items

    private func fillNewRuntimeItem(_ store: MatrixStore, id: String = "service.customer") {
        store.addRuntimeItem()
        store.runtimeDraft.id = id
        store.runtimeDraft.title = "Customer service"
        store.runtimeDraft.category = "behavioural"
        store.runtimeDraft.questionTypes = [.behavioural, .personalExperience]
        store.runtimeDraft.topicsText = "customer service\nstock transfer"
        store.runtimeDraft.aliasesText = "customer request"
        store.runtimeDraft.priority = 60
    }

    private func loadPersistedMatrix(_ persistence: MatrixPersistence) throws -> EditableMatrixDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(EditableMatrixDocument.self, from: Data(contentsOf: persistence.matrixURL))
    }

    func testAddRuntimeItemResetsCleanNewDraft() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectRuntimeItem("warehouse.wms")
        store.addRuntimeItem()
        XCTAssertNil(store.selectedRuntimeItemID)
        XCTAssertEqual(store.runtimeDraft, RuntimeItemDraft())
        XCTAssertTrue(store.isRuntimeItemDraftClean)
    }

    func testSelectingRuntimeItemLoadsExactMetadata() throws {
        let (store, _, _) = try makeSeededStore()
        let item = try XCTUnwrap(store.runtimeItems.first { $0.id == "warehouse.wms" })
        store.selectRuntimeItem(item.id)
        XCTAssertEqual(store.runtimeDraft.id, item.id)
        XCTAssertEqual(store.runtimeDraft.title, item.title)
        XCTAssertEqual(store.runtimeDraft.questionTypes, Set(item.questionTypes))
        XCTAssertEqual(store.runtimeDraft.topicsText, item.topics.joined(separator: "\n"))
    }

    func testDirtyRuntimeNavigationCancelPreservesDraftExactly() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectRuntimeItem("warehouse.wms")
        store.runtimeDraft.title = "Unsaved title"
        store.runtimeDraft.topicsText = "unsaved topic"
        let selected = store.selectedRuntimeItemID
        let draft = store.runtimeDraft

        XCTAssertTrue(KnowledgeManagerView.requiresRuntimeItemDiscardConfirmation(isDraftClean: store.isRuntimeItemDraftClean))
        // Cancel performs no store transition.
        XCTAssertEqual(store.selectedRuntimeItemID, selected)
        XCTAssertEqual(store.runtimeDraft, draft)
    }

    func testDiscardThenSelectLoadsTargetAndDiscardThenAddResetsCleanDraft() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectRuntimeItem("warehouse.wms")
        store.runtimeDraft.title = "Discard me"
        XCTAssertFalse(store.isRuntimeItemDraftClean)

        store.selectRuntimeItem("planning.forecast-core")
        XCTAssertEqual(store.selectedRuntimeItemID, "planning.forecast-core")
        XCTAssertEqual(store.runtimeDraft.title, "Forecasting")
        XCTAssertTrue(store.isRuntimeItemDraftClean)

        store.runtimeDraft.title = "Discard again"
        store.addRuntimeItem()
        XCTAssertNil(store.selectedRuntimeItemID)
        XCTAssertEqual(store.runtimeDraft, RuntimeItemDraft())
        XCTAssertTrue(store.isRuntimeItemDraftClean)
    }

    func testCleanRuntimeNavigationNeedsNoConfirmation() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectRuntimeItem("warehouse.wms")
        XCTAssertFalse(KnowledgeManagerView.requiresRuntimeItemDiscardConfirmation(isDraftClean: store.isRuntimeItemDraftClean))
        store.selectRuntimeItem("planning.forecast-core")
        XCTAssertEqual(store.selectedRuntimeItemID, "planning.forecast-core")
    }

    func testRuntimeItemValidationLeavesMatrixAndKnowledgeUnchanged() throws {
        let (store, _, knowledgeStore) = try makeSeededStore()
        let before = store.matrix
        let beforeItems = knowledgeStore.items
        fillNewRuntimeItem(store, id: "Bad ID")
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.matrix, before)
        XCTAssertEqual(knowledgeStore.items, beforeItems)
        XCTAssertEqual(store.lastError, "ID must be lowercase, start with a letter or number, contain only a-z, 0-9, dot, underscore, or hyphen, and be at most 200 characters.")
    }

    func testNewRuntimeItemIDRejectsWhitespaceUppercasePunctuationAndLengthWithoutRewriting() throws {
        let (store, _, _) = try makeSeededStore()
        let invalidIDs = [
            " service.customer",
            "service.customer ",
            "service customer",
            "Service.customer",
            "service/customer",
            String(repeating: "a", count: 201)
        ]
        for id in invalidIDs {
            fillNewRuntimeItem(store, id: id)
            store.saveRuntimeItemAndGenerate()
            XCTAssertEqual(store.lastError, "ID must be lowercase, start with a letter or number, contain only a-z, 0-9, dot, underscore, or hyphen, and be at most 200 characters.")
            XCTAssertEqual(store.runtimeDraft.id, id)
        }

        fillNewRuntimeItem(store, id: "")
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Runtime item ID is required.")
        XCTAssertEqual(store.runtimeDraft.id, "")
    }

    func testNewRuntimeItemAcceptsValidTwoHundredCharacterID() throws {
        let (store, _, _) = try makeSeededStore()
        let id = String(repeating: "a", count: 200)
        fillNewRuntimeItem(store, id: id)
        store.saveRuntimeItemAndGenerate()
        XCTAssertNil(store.lastError)
        XCTAssertTrue(store.runtimeItems.contains { $0.id == id })
    }

    func testNewRuntimeItemRejectsActiveKnowledgeStoreCollision() throws {
        let (store, _, knowledgeStore) = try makeSeededStore()
        let activeOnly = KnowledgeItem(
            id: "active.only", title: "Active only", category: "test",
            questionTypes: [.behavioural], topics: [], aliases: [], evidence: [], outcomes: [], boundaries: [], bridges: [], priority: 50
        )
        let activeDocument = KnowledgeDocument(
            schemaVersion: KnowledgeStore.currentSchemaVersion,
            generatedFrom: "test",
            items: knowledgeStore.items + [activeOnly]
        )
        try knowledgeStore.reload(from: activeDocument)
        fillNewRuntimeItem(store, id: "active.only")
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Runtime item 'active.only' already exists.")
        XCTAssertEqual(store.runtimeDraft.id, "active.only")
    }

    func testRuntimeItemRequiredFieldAndRangeValidation() throws {
        let (store, _, _) = try makeSeededStore()
        fillNewRuntimeItem(store)
        store.runtimeDraft.title = " "
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Title is required.")
        store.runtimeDraft.title = "Customer service"
        store.runtimeDraft.category = " "
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Category is required.")
        store.runtimeDraft.category = "behavioural"
        store.runtimeDraft.questionTypes = []
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Select at least one question type.")
        store.runtimeDraft.questionTypes = [.behavioural]
        store.runtimeDraft.priority = -1
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Priority must be between 0 and 100.")
        store.runtimeDraft.priority = 101
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Priority must be between 0 and 100.")
    }

    func testRuntimeItemRejectsDuplicateIDTopicsAndAliases() throws {
        let (store, _, _) = try makeSeededStore()
        fillNewRuntimeItem(store, id: "warehouse.wms")
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Runtime item 'warehouse.wms' already exists.")
        fillNewRuntimeItem(store)
        store.runtimeDraft.topicsText = "Customer service\ncustomer   service"
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Topics contains duplicate entries.")
        store.runtimeDraft.topicsText = "customer service"
        store.runtimeDraft.aliasesText = "Request\nrequest"
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.lastError, "Aliases contains duplicate entries.")
    }

    func testRuntimeItemCreationPersistsHotReloadsAndAppearsInSelectors() throws {
        let (store, persistence, knowledgeStore) = try makeSeededStore()
        fillNewRuntimeItem(store)
        store.saveRuntimeItemAndGenerate()
        let item = try XCTUnwrap(store.runtimeItems.first { $0.id == "service.customer" })
        XCTAssertEqual(item.priority, 60)
        XCTAssertEqual(store.selectedRuntimeItemID, item.id)
        XCTAssertTrue(knowledgeStore.items.contains { $0.id == item.id })
        let disk = try loadPersistedMatrix(persistence)
        XCTAssertTrue(disk.runtimeItems.contains { $0.id == item.id })
        XCTAssertTrue(RuntimeItemSelectorView.matches(item, query: "stock transfer"))
    }

    func testRuntimeItemEditKeepsIDFactsMappingsAndOrdering() throws {
        let (store, persistence, knowledgeStore) = try makeSeededStore()
        let beforeFacts = store.matrix.facts
        let beforeOrder = store.runtimeItems.map(\.id)
        store.selectRuntimeItem("planning.forecast-core")
        store.runtimeDraft.id = "attempted.rename"
        store.runtimeDraft.title = "Forecasting updated"
        store.runtimeDraft.aliasesText = "demand plan"
        store.saveRuntimeItemAndGenerate()
        XCTAssertNil(store.lastError)
        XCTAssertEqual(store.runtimeItems.map(\.id), beforeOrder)
        XCTAssertEqual(store.matrix.facts, beforeFacts)
        XCTAssertEqual(store.runtimeItems.first?.id, "planning.forecast-core")
        XCTAssertEqual(store.runtimeItems.first?.title, "Forecasting updated")
        XCTAssertTrue(knowledgeStore.items.contains { $0.id == "planning.forecast-core" && $0.title == "Forecasting updated" })
        let disk = try loadPersistedMatrix(persistence)
        XCTAssertEqual(disk.facts, beforeFacts)
    }

    func testProfileSelectorMetadataRefreshKeepsExistingIDs() throws {
        let (store, _, _) = try makeSeededStore()
        let before = InterviewProfileManagerView.profileItems(from: store.runtimeItems)
        fillNewRuntimeItem(store)
        store.saveRuntimeItemAndGenerate()
        let after = InterviewProfileManagerView.profileItems(from: store.runtimeItems)
        XCTAssertTrue(after.contains { $0.id == "service.customer" })
        XCTAssertTrue(after.contains { $0.id == "planning.forecast-core" })
        XCTAssertEqual(before.first { $0.id == "planning.forecast-core" }?.id, after.first { $0.id == "planning.forecast-core" }?.id)
    }

    func testFailedRuntimeItemPrevalidationAndPersistenceLeaveActiveKnowledgeUnchanged() throws {
        let (store, persistence, knowledgeStore) = try makeSeededStore()
        let beforeMatrix = store.matrix
        let beforeItems = knowledgeStore.items
        fillNewRuntimeItem(store)
        store.prepareKnowledgeReload = { _ in throw KnowledgeStore.ReloadError.invalid("blocked") }
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.matrix, beforeMatrix)
        XCTAssertEqual(knowledgeStore.items, beforeItems)
        store.prepareKnowledgeReload = { try knowledgeStore.prepareReload(from: $0) }
        persistence.replaceItem = { _, _ in throw NSError(domain: "test", code: 1) }
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.matrix, beforeMatrix)
        XCTAssertEqual(knowledgeStore.items, beforeItems)
    }

    func testRuntimeDraftDirtyBlocksFactGenerationAndReferencePromotion() throws {
        let (store, _, _) = try makeSeededStore()
        store.selectRuntimeItem("warehouse.wms")
        store.runtimeDraft.title = "Changed"
        XCTAssertFalse(store.isRuntimeItemDraftClean)
        XCTAssertFalse(store.isEditorClean)
        XCTAssertFalse(store.canGenerate)
        XCTAssertThrowsError(try store.promoteReference(
            candidateItem: MatrixRuntimeItem(id: "new", title: "New", category: "cat", questionTypes: [.behavioural], topics: [], aliases: [], priority: 50),
            candidateFacts: []
        )) { error in
            XCTAssertEqual(error as? MatrixPromotionError, .dirtyEditor)
        }
    }

    func testCrossEditorBlockerMessagesAreDerivedWithoutOverwritingErrors() throws {
        let (store, _, _) = try makeSeededStore()
        store.addFact()
        store.draftText = "Ready fact"
        store.draftItemIDs = ["warehouse.wms"]
        store.selectRuntimeItem("warehouse.wms")
        store.runtimeDraft.title = "Unsaved runtime title"
        XCTAssertEqual(store.factGenerationBlockerMessage, "Unsaved changes exist in Runtime Items. Save or discard them before generating Verified Facts.")

        store.selectRuntimeItem("warehouse.wms")
        store.addFact()
        store.draftText = "Unsaved fact"
        store.draftItemIDs = ["warehouse.wms"]
        store.runtimeDraft.title = "Unsaved runtime title"
        XCTAssertEqual(store.runtimeItemGenerationBlockerMessage, "Unsaved changes exist in Verified Facts. Save or discard them before generating Runtime Items.")
        XCTAssertNil(store.lastError)
    }

    func testFactAndRuntimeDraftsDoNotCommitEachOther() throws {
        let (store, _, _) = try makeSeededStore()
        store.addFact()
        store.draftText = "Unsaved fact"
        store.draftItemIDs = ["warehouse.wms"]
        fillNewRuntimeItem(store)
        store.saveRuntimeItemAndGenerate()
        XCTAssertEqual(store.runtimeItems.count, 2)
        XCTAssertEqual(store.facts.count, 1)
        store.addFact()
        store.draftText = "Another unsaved fact"
        store.draftItemIDs = ["warehouse.wms"]
        store.selectRuntimeItem("warehouse.wms")
        store.runtimeDraft.title = "Unsaved runtime change"
        store.generate()
        XCTAssertEqual(store.facts.count, 1)
        XCTAssertEqual(store.runtimeItems.first { $0.id == "warehouse.wms" }?.title, "WMS")
    }
}
