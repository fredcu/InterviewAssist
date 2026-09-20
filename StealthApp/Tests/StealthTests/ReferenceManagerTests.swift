import XCTest
@testable import Stealth

@MainActor
final class ReferenceManagerTests: XCTestCase {

    // MARK: - Test Helpers

    private func makeReference(
        id: UUID = UUID(),
        status: ReferenceStatus = .unverified,
        kind: ReferenceKind = .star,
        title: String = "Test Title",
        originalQuestion: String = "Test Question?",
        associatedQuestions: [String] = [],
        route: ReferenceRoute = ReferenceRoute(primary: .behavioural),
        referenceAnswer: String = "Test Answer",
        star: ReferenceSTAR? = ReferenceSTAR(situation: "Sit", task: "Task", action: "Act", result: "Res"),
        sourceKnowledgeItemIDs: [String] = [],
        sourceBoundaryItemIDs: [String] = [],
        profileID: UUID? = nil,
        profileName: String? = nil,
        company: String? = nil,
        roleTitle: String? = nil,
        gapReason: ReferenceGapReason = .groupedBehaviouralFallback,
        occurrenceCount: Int = 1,
        createdAt: Date = Date(timeIntervalSince1970: 1000),
        updatedAt: Date = Date(timeIntervalSince1970: 1000),
        lastSeenAt: Date = Date(timeIntervalSince1970: 1000),
        promotedKnowledgeItemID: String? = nil
    ) -> UnverifiedReference {
        UnverifiedReference(
            id: id,
            status: status,
            kind: kind,
            title: title,
            originalQuestion: originalQuestion,
            associatedQuestions: associatedQuestions,
            route: route,
            referenceAnswer: referenceAnswer,
            star: star,
            sourceKnowledgeItemIDs: sourceKnowledgeItemIDs,
            sourceBoundaryItemIDs: sourceBoundaryItemIDs,
            profileID: profileID,
            profileName: profileName,
            company: company,
            roleTitle: roleTitle,
            gapReason: gapReason,
            occurrenceCount: occurrenceCount,
            createdAt: createdAt,
            updatedAt: updatedAt,
            lastSeenAt: lastSeenAt,
            promotedKnowledgeItemID: promotedKnowledgeItemID
        )
    }

    // MARK: - Section 16: Pure Helper Tests — Filtering

    func testFiltering_defaultExcludesPromoted() {
        let unverified = makeReference(status: .unverified, title: "Unverified Record")
        let promoted = makeReference(status: .promoted, title: "Promoted Record", promotedKnowledgeItemID: "item-1")

        let result = ReferenceManagerFilter.filterAndSort(
            references: [unverified, promoted],
            query: "",
            showPromoted: false
        )

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, unverified.id)
    }

    func testFiltering_showPromotedIncludesBoth() {
        let unverified = makeReference(status: .unverified, title: "Unverified Record")
        let promoted = makeReference(status: .promoted, title: "Promoted Record", promotedKnowledgeItemID: "item-1")

        let result = ReferenceManagerFilter.filterAndSort(
            references: [unverified, promoted],
            query: "",
            showPromoted: true
        )

        XCTAssertEqual(result.count, 2)
        XCTAssertTrue(result.contains(where: { $0.id == unverified.id }))
        XCTAssertTrue(result.contains(where: { $0.id == promoted.id }))
    }

    func testFiltering_matchesTitle() {
        let ref = makeReference(title: "Warehouse Inventory Optimization")
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "inventory"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "warehouse"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "aviation"))
    }

    func testFiltering_matchesOriginalQuestion() {
        let ref = makeReference(originalQuestion: "How do you manage supplier disruptions in supply chain?")
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "supplier disruptions"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "supply chain"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "software compile"))
    }

    func testFiltering_matchesAssociatedQuestions() {
        let ref = makeReference(associatedQuestions: ["What about vendor delays?", "Alternative shipping routes?"])
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "vendor delays"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "alternative shipping"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "unrelated query"))
    }

    func testFiltering_matchesReferenceAnswer() {
        let ref = makeReference(referenceAnswer: "I established an expedited buffer stock protocol.")
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "buffer stock"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "expedited"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "unrelated"))
    }

    func testFiltering_matchesSTARFields() {
        let star = ReferenceSTAR(
            situation: "Peak season inventory surge",
            task: "Prevent warehouse bottlenecks",
            action: "Implemented cross-docking workflow",
            result: "Reduced dock-to-stock time by 40%"
        )
        let ref = makeReference(star: star)

        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "inventory surge"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "bottlenecks"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "cross-docking"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "dock-to-stock"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "cloud migration"))
    }

    func testFiltering_matchesProfileMetadata() {
        let ref = makeReference(
            profileName: "Supply Chain Manager Lead",
            company: "Culligan Australia",
            roleTitle: "Operations Planner"
        )

        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "supply chain manager"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "culligan"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "operations planner"))
        XCTAssertFalse(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "hospitality"))
    }

    func testFiltering_normalizedCaseAndWhitespaceInsensitive() {
        let ref = makeReference(title: "ERP Migration Lead")
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "erp migration"))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "   ERP   MIGRATION  "))
        XCTAssertTrue(ReferenceManagerFilter.matches(reference: ref, normalizedQuery: "LEAD"))
    }

    func testFiltering_noMatchReturnsEmpty() {
        let ref1 = makeReference(title: "Title 1")
        let ref2 = makeReference(title: "Title 2")

        let result = ReferenceManagerFilter.filterAndSort(
            references: [ref1, ref2],
            query: "completely unrelated search phrase",
            showPromoted: true
        )

        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - Section 16: Pure Helper Tests — Sorting

    func testSorting_lastSeenAtDescending() {
        let olderSeen = makeReference(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 100),
            lastSeenAt: Date(timeIntervalSince1970: 200)
        )
        let newerSeen = makeReference(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 100),
            lastSeenAt: Date(timeIntervalSince1970: 500)
        )

        let sorted = ReferenceManagerFilter.sort(references: [olderSeen, newerSeen])
        XCTAssertEqual(sorted.map(\.id), [newerSeen.id, olderSeen.id])
    }

    func testSorting_tieBreaksByCreatedAtDescending() {
        let sameLastSeen = Date(timeIntervalSince1970: 1000)
        let olderCreated = makeReference(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 100),
            lastSeenAt: sameLastSeen
        )
        let newerCreated = makeReference(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 200),
            lastSeenAt: sameLastSeen
        )

        let sorted = ReferenceManagerFilter.sort(references: [olderCreated, newerCreated])
        XCTAssertEqual(sorted.map(\.id), [newerCreated.id, olderCreated.id])
    }

    func testSorting_fullTieBreaksByLowercaseUUIDAscending() {
        let sameDate = Date(timeIntervalSince1970: 1000)
        let smallerUUID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let largerUUID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!

        let refSmall = makeReference(id: smallerUUID, createdAt: sameDate, lastSeenAt: sameDate)
        let refLarge = makeReference(id: largerUUID, createdAt: sameDate, lastSeenAt: sameDate)

        let sorted = ReferenceManagerFilter.sort(references: [refLarge, refSmall])
        XCTAssertEqual(sorted.map(\.id), [smallerUUID, largerUUID])
    }

    // MARK: - Section 16: Pure Helper Tests — Count & Status Badges

    func testCount_unverifiedCountExcludesPromoted() async {
        let records = [
            makeReference(status: .unverified),
            makeReference(status: .unverified),
            makeReference(status: .promoted, promotedKnowledgeItemID: "promoted.1")
        ]
        let doc = ReferenceDocument(schemaVersion: 1, references: records)
        let persistence = InMemoryReferencePersistence(document: doc)
        let store = ReferenceStore(persistence: persistence, preload: false)

        await store.load()
        XCTAssertEqual(store.references.count, 3)
        XCTAssertEqual(store.unverifiedCount, 2)
        XCTAssertEqual(store.promotedCount, 1)
    }

    func testStatusBadges_textual() {
        XCTAssertEqual(ReferenceManagerFilter.statusBadge(for: .unverified), "UNVERIFIED")
        XCTAssertEqual(ReferenceManagerFilter.statusBadge(for: .promoted), "PROMOTED")
    }

    func testPromotedDetailWording_matchesApprovedDesign() {
        let bannerText = ReferenceDetailView.bannerText(for: .promoted)
        XCTAssertTrue(bannerText.contains("A verified edited version exists in Knowledge."))
        XCTAssertTrue(bannerText.contains("This view shows the original AI-generated reference draft."))
        XCTAssertFalse(bannerText.lowercased().contains("verified reference draft"))
    }

    func testSourceItemDisplay_resolvesOrGivesSourceNoLongerAvailable() {
        let fixtureJSON = """
        {
            "schemaVersion": 1,
            "generatedFrom": "testFixture.md",
            "items": [
                {
                    "id": "warehouse.ops.core",
                    "title": "Warehouse Operations Core",
                    "category": "warehouse",
                    "questionTypes": ["behavioural"],
                    "topics": ["dock"],
                    "aliases": [],
                    "evidence": ["Led warehouse team."],
                    "outcomes": [],
                    "boundaries": [],
                    "bridges": [],
                    "priority": 80
                }
            ]
        }
        """
        let knowledgeStore = KnowledgeStore(jsonData: Data(fixtureJSON.utf8))
        XCTAssertEqual(knowledgeStore.items.count, 1)

        // Existing source item
        let resolved = ReferenceManagerFilter.resolveSourceTitle(for: "warehouse.ops.core", in: knowledgeStore)
        XCTAssertEqual(resolved, "Warehouse Operations Core (warehouse.ops.core)")

        // Missing source item
        let missing = ReferenceManagerFilter.resolveSourceTitle(for: "missing.item.id", in: knowledgeStore)
        XCTAssertEqual(missing, "Source no longer available (missing.item.id)")

        // Nil knowledge store
        let nilStore = ReferenceManagerFilter.resolveSourceTitle(for: "any.id", in: nil)
        XCTAssertEqual(nilStore, "Source no longer available (any.id)")
    }

    // MARK: - Section 17: Delete Regression Tests

    func testUnverifiedDeleteSuccess_removesRecordAndClearsSelection() async throws {
        let persistence = InMemoryReferencePersistence()
        let store = ReferenceStore(persistence: persistence, preload: false)
        await store.load()

        let ref1 = makeReference(id: UUID(), title: "Ref 1", originalQuestion: "Original Question 1?")
        let ref2 = makeReference(id: UUID(), title: "Ref 2", originalQuestion: "Original Question 2?")
        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)
        XCTAssertEqual(store.references.count, 2)

        store.selectedReferenceID = ref1.id
        let deleted = await store.delete(id: ref1.id)
        XCTAssertTrue(deleted)
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.id, ref2.id)
        XCTAssertNil(store.selectedReferenceID, "Selected reference ID must be cleared upon deletion")
    }

    private func makeSeededMatrixStore() throws -> (store: MatrixStore, persistence: MatrixPersistence, knowledgeStore: KnowledgeStore, tempDir: URL) {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("RefMgrTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let persistence = MatrixPersistence(baseDirectory: tempDir)
        let items = [
            MatrixRuntimeItem(id: "warehouse.ops.core", title: "Warehouse Operations Core", category: "warehouse", questionTypes: [.behavioural], topics: ["dock"], aliases: [], priority: 80)
        ]
        let facts = [
            MatrixFact(text: "Led warehouse team.", kind: .evidence, itemIDs: ["warehouse.ops.core"])
        ]
        let seed = EditableMatrixDocument(runtimeItems: items, facts: facts)
        try persistence.saveMatrix(seed)
        let compiled = try MatrixCompiler().compile(seed)
        try persistence.writeRuntimeKnowledge(compiled)
        let knowledgeStore = KnowledgeStore(fileURL: persistence.knowledgeURL)
        let store = MatrixStore(persistence: persistence, knowledgeStore: knowledgeStore)
        return (store, persistence, knowledgeStore, tempDir)
    }

    func testPromotedDeleteSuccess_doesNotMutateMatrixStore() async throws {
        let (matrixStore, _, _, tempDir) = try makeSeededMatrixStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        XCTAssertEqual(matrixStore.facts.count, 1)

        let initialDoc = ReferenceDocument(schemaVersion: 1, references: [
            makeReference(id: UUID(), status: .promoted, title: "Promoted 1", promotedKnowledgeItemID: "fact.1")
        ])
        let persistence = InMemoryReferencePersistence(document: initialDoc)
        let store = ReferenceStore(persistence: persistence, preload: false)
        await store.load()
        XCTAssertEqual(store.references.count, 1)

        let promotedID = store.references.first!.id
        store.selectedReferenceID = promotedID

        // Delete the promoted reference
        let deleted = await store.delete(id: promotedID)
        XCTAssertTrue(deleted)
        XCTAssertEqual(store.references.count, 0)
        XCTAssertNil(store.selectedReferenceID)

        // Verify MatrixStore is completely untouched
        XCTAssertEqual(matrixStore.facts.count, 1)
        XCTAssertEqual(matrixStore.facts.first?.text, "Led warehouse team.")
    }

    func testDeletePersistenceFailure_preservesRecordAndSelectionAndSetsLastError() async throws {
        enum TestError: LocalizedError {
            case diskFailure
            var errorDescription: String? { "Simulated disk failure" }
        }

        let ref = makeReference(title: "Protected Reference")
        let persistence = InMemoryReferencePersistence(
            document: ReferenceDocument(schemaVersion: 1, references: [ref])
        )
        let store = ReferenceStore(persistence: persistence, preload: false)
        await store.load()
        XCTAssertEqual(store.references.count, 1)

        store.selectedReferenceID = ref.id

        // Inject save error using existing test helper
        await persistence.setSaveError(TestError.diskFailure)

        let deleted = await store.delete(id: ref.id)
        XCTAssertFalse(deleted)
        XCTAssertEqual(store.references.count, 1, "Published record must remain on failure")
        XCTAssertEqual(store.selectedReferenceID, ref.id, "Selection must remain on failure")
        XCTAssertNotNil(store.lastError)
        XCTAssertTrue(store.lastError?.contains("Simulated disk failure") == true)
    }

    func testBusyDelete_rejectedImmediatelyWithoutQueuing() async throws {
        let ref1 = makeReference(id: UUID(), title: "Ref 1", originalQuestion: "Question 1?")
        let ref2 = makeReference(id: UUID(), title: "Ref 2", originalQuestion: "Question 2?")

        let gate = BusyTestGate()
        let persistence = BusyControlledPersistence(
            document: ReferenceDocument(schemaVersion: 1, references: [ref1, ref2]),
            gate: gate
        )
        let store = ReferenceStore(persistence: persistence, preload: false)
        await store.load()
        XCTAssertEqual(store.references.count, 2)

        // Launch first delete in background Task
        let firstDeleteTask = Task { @MainActor in
            await store.delete(id: ref1.id)
        }

        // Wait until first delete reaches persistence save and pauses
        await gate.waitTillStarted()
        XCTAssertTrue(store.isBusy)

        // Attempt second delete while store is busy
        let secondDelete = await store.delete(id: ref2.id)
        XCTAssertFalse(secondDelete, "Second delete must be rejected immediately while store is busy")
        XCTAssertEqual(store.lastError, ReferenceStoreError.busy.localizedDescription)

        // Assert second delete was not queued to persistence
        let saveCountWhileBusy = await persistence.saveCallCount
        XCTAssertEqual(saveCountWhileBusy, 1)

        // Release first delete
        gate.release()
        let firstSuccess = await firstDeleteTask.value
        XCTAssertTrue(firstSuccess)
        XCTAssertFalse(store.isBusy)

        // Only ref1 was deleted
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.id, ref2.id)
    }

    // MARK: - Section 18: Verified-Facts State Preservation Tests

    func testKnowledgeManagerVerifiedFactsStatePreservation() throws {
        let (matrixStore, _, knowledgeStore, tempDir) = try makeSeededMatrixStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let initialFactID = try XCTUnwrap(matrixStore.facts.first?.id)
        matrixStore.selectFact(initialFactID)
        matrixStore.draftText = "Unsaved draft edits in fact editor"
        matrixStore.draftKind = .outcome
        matrixStore.draftItemIDs = ["warehouse.ops.core"]

        // Simulate KnowledgeManagerView instantiation with shared stores
        let refStore = ReferenceStore(persistence: InMemoryReferencePersistence(), preload: false)
        _ = KnowledgeManagerView(
            store: matrixStore,
            referenceStore: refStore,
            knowledgeStore: knowledgeStore
        )

        // Assert state remains completely untouched
        XCTAssertEqual(matrixStore.selectedFactID, initialFactID)
        XCTAssertEqual(matrixStore.draftText, "Unsaved draft edits in fact editor")
        XCTAssertEqual(matrixStore.draftKind, .outcome)
        XCTAssertEqual(matrixStore.draftItemIDs, ["warehouse.ops.core"])
        XCTAssertEqual(matrixStore.facts.count, 1)
        XCTAssertEqual(matrixStore.facts.first?.text, "Led warehouse team.")
    }

    // MARK: - Section 19: File Isolation Proof

    func testReferenceDeletionDoesNotMutateMatrixPersistenceOrFiles() async throws {
        let (matrixStore, matrixPersistence, _, tempDir) = try makeSeededMatrixStore()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let matrixBytesBefore = try Data(contentsOf: matrixPersistence.matrixURL)
        let knowledgeBytesBefore = try Data(contentsOf: matrixPersistence.knowledgeURL)

        let refID = UUID()
        let refStore = ReferenceStore(
            persistence: InMemoryReferencePersistence(
                document: ReferenceDocument(schemaVersion: 1, references: [
                    makeReference(id: refID, title: "Reference To Delete")
                ])
            ),
            preload: false
        )
        await refStore.load()
        XCTAssertEqual(refStore.references.count, 1)

        // Delete reference
        let deleted = await refStore.delete(id: refID)
        XCTAssertTrue(deleted)
        XCTAssertEqual(refStore.references.count, 0)

        // Assert matrix and knowledge files are 100% byte-for-byte identical
        let matrixBytesAfter = try Data(contentsOf: matrixPersistence.matrixURL)
        let knowledgeBytesAfter = try Data(contentsOf: matrixPersistence.knowledgeURL)
        XCTAssertEqual(matrixBytesBefore, matrixBytesAfter)
        XCTAssertEqual(knowledgeBytesBefore, knowledgeBytesAfter)
        XCTAssertEqual(matrixStore.facts.count, 1)
        XCTAssertEqual(matrixStore.facts.first?.text, "Led warehouse team.")
    }

    // MARK: - Phase 4 Hardening: Selection Visibility Synchronization

    func testSelectionVisibility_selectedUnverifiedWithDefaultFilter_retained() {
        let unverified = makeReference(status: .unverified, title: "Unverified Reference")
        let promoted = makeReference(status: .promoted, title: "Promoted Reference", promotedKnowledgeItemID: "item-1")

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: unverified.id,
            references: [unverified, promoted],
            query: "",
            showPromoted: false
        )
        XCTAssertEqual(synchronized, unverified.id, "Selected unverified record must be retained under default filter")
    }

    func testSelectionVisibility_selectedPromotedWithShowPromotedFalse_cleared() {
        let unverified = makeReference(status: .unverified, title: "Unverified Reference")
        let promoted = makeReference(status: .promoted, title: "Promoted Reference", promotedKnowledgeItemID: "item-1")

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: promoted.id,
            references: [unverified, promoted],
            query: "",
            showPromoted: false
        )
        XCTAssertNil(synchronized, "Selected promoted record must be cleared when showPromoted is false")
    }

    func testSelectionVisibility_selectedPromotedWithShowPromotedTrue_retained() {
        let unverified = makeReference(status: .unverified, title: "Unverified Reference")
        let promoted = makeReference(status: .promoted, title: "Promoted Reference", promotedKnowledgeItemID: "item-1")

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: promoted.id,
            references: [unverified, promoted],
            query: "",
            showPromoted: true
        )
        XCTAssertEqual(synchronized, promoted.id, "Selected promoted record must be retained when showPromoted is true")
    }

    func testSelectionVisibility_selectedRecordHiddenBySearch_cleared() {
        let ref1 = makeReference(title: "Warehouse Inventory Management")
        let ref2 = makeReference(title: "Flight Crew Logistics")

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: ref1.id,
            references: [ref1, ref2],
            query: "Flight",
            showPromoted: false
        )
        XCTAssertNil(synchronized, "Selected record hidden by search must be cleared")
    }

    func testSelectionVisibility_selectedRecordVisibleBySearch_retained() {
        let ref1 = makeReference(title: "Warehouse Inventory Management")
        let ref2 = makeReference(title: "Flight Crew Logistics")

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: ref1.id,
            references: [ref1, ref2],
            query: "Inventory",
            showPromoted: false
        )
        XCTAssertEqual(synchronized, ref1.id, "Selected record visible by search must be retained")
    }

    func testSelectionVisibility_selectedIDNoLongerExistsAfterDeletion_cleared() {
        let ref1 = makeReference(title: "Existing Record")
        let deletedID = UUID()

        let synchronized = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: deletedID,
            references: [ref1],
            query: "",
            showPromoted: false
        )
        XCTAssertNil(synchronized, "Selected ID that was deleted must be cleared")
    }

    // MARK: - Phase 4 Hardening: Re-entry Scenario

    func testReEntryScenario_storedPromotedSelectionWithDefaultShowPromotedFalse_clearsSelection() async {
        let unverified = makeReference(status: .unverified, title: "Unverified 1")
        let promoted = makeReference(status: .promoted, title: "Promoted 1", promotedKnowledgeItemID: "fact-1")

        let store = ReferenceStore(
            persistence: InMemoryReferencePersistence(
                document: ReferenceDocument(schemaVersion: 1, references: [unverified, promoted])
            ),
            preload: false
        )
        await store.load()

        // 1. User had selected promoted record while showPromoted was true
        store.selectedReferenceID = promoted.id

        // 2. User switched away to Verified Facts and back to References:
        // A new ReferenceManagerView starts with default showPromoted = false, query = ""
        let defaultShowPromoted = false
        let defaultSearchText = ""

        // Synchronization on appearance:
        let synchronizedID = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: store.selectedReferenceID,
            references: store.references,
            query: defaultSearchText,
            showPromoted: defaultShowPromoted
        )

        // Must clear stale promoted selection
        XCTAssertNil(synchronizedID, "Stale promoted selection must be cleared on re-entry with default showPromoted = false")
    }

    // MARK: - Phase 4 Hardening: Error Banner Behavior

    func testErrorBanner_localDeleteErrorCanBeDismissed() {
        let failureError = "Simulated delete failure"
        var localError = ReferenceManagerFilter.updatedLocalError(
            success: false,
            storeLastError: failureError
        )
        XCTAssertEqual(localError, failureError)

        // Banner state shows local mutation error
        var state = ReferenceManagerFilter.bannerState(
            isWritable: true,
            storeLastError: failureError,
            localError: localError
        )
        XCTAssertEqual(state.localMutationError, failureError)
        XCTAssertNil(state.readOnlyWarning)

        // User clicks dismiss button -> sets localError to nil
        localError = nil
        state = ReferenceManagerFilter.bannerState(
            isWritable: true,
            storeLastError: failureError,
            localError: localError
        )
        XCTAssertNil(state.localMutationError, "Dismissing local error removes the mutation banner even if store.lastError persists")
    }

    func testErrorBanner_readOnlyStoreWarningShownIndependently() {
        let storeError = "Storage is read-only due to permissions"
        let mutationError = "Delete could not proceed"

        // Both read-only and local mutation errors present
        let stateWithBoth = ReferenceManagerFilter.bannerState(
            isWritable: false,
            storeLastError: storeError,
            localError: mutationError
        )
        XCTAssertEqual(stateWithBoth.readOnlyWarning, storeError)
        XCTAssertEqual(stateWithBoth.localMutationError, mutationError)

        // When local mutation error is dismissed
        let stateAfterDismiss = ReferenceManagerFilter.bannerState(
            isWritable: false,
            storeLastError: storeError,
            localError: nil
        )
        XCTAssertEqual(stateAfterDismiss.readOnlyWarning, storeError, "Read-only warning must remain visible independently after local error dismiss")
        XCTAssertNil(stateAfterDismiss.localMutationError)
    }

    func testErrorBanner_successfulDeleteClearsLocalMutationError() {
        // Initial state had an error
        let storeLastError = "Previous failure message"

        // Mutation succeeds
        let updatedError = ReferenceManagerFilter.updatedLocalError(
            success: true,
            storeLastError: storeLastError
        )
        XCTAssertNil(updatedError, "Successful delete must clear local mutation error")
    }
}

private final class BusyTestGate: @unchecked Sendable {
    private let lock = NSLock()
    private var hasStarted = false
    private var startedContinuation: CheckedContinuation<Void, Never>?
    private var hasReleased = false
    private var releaseContinuation: CheckedContinuation<Void, Never>?

    func waitTillStarted() async {
        await withCheckedContinuation { cont in
            lock.lock()
            if hasStarted {
                lock.unlock()
                cont.resume()
            } else {
                startedContinuation = cont
                lock.unlock()
            }
        }
    }

    func signalStarted() {
        lock.lock()
        hasStarted = true
        let cont = startedContinuation
        startedContinuation = nil
        lock.unlock()
        cont?.resume()
    }

    func waitTillReleased() async {
        await withCheckedContinuation { cont in
            lock.lock()
            if hasReleased {
                lock.unlock()
                cont.resume()
            } else {
                releaseContinuation = cont
                lock.unlock()
            }
        }
    }

    func release() {
        lock.lock()
        hasReleased = true
        let cont = releaseContinuation
        releaseContinuation = nil
        lock.unlock()
        cont?.resume()
    }
}

private actor BusyControlledPersistence: ReferencePersisting {
    private var document: ReferenceDocument
    let gate: BusyTestGate
    private(set) var saveCallCount: Int = 0

    init(document: ReferenceDocument, gate: BusyTestGate) {
        self.document = document
        self.gate = gate
    }

    func load() async -> ReferenceLoadResult {
        ReferenceLoadResult(document: document, warning: nil, isWritable: true)
    }

    func save(_ document: ReferenceDocument) async throws {
        saveCallCount += 1
        gate.signalStarted()
        await gate.waitTillReleased()
        self.document = document
    }
}
