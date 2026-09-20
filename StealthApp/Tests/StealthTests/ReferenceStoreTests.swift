import XCTest
@testable import Stealth

@MainActor
final class ReferenceStoreTests: XCTestCase {
    private var persistence: InMemoryReferencePersistence!
    private var store: ReferenceStore!

    override func setUp() async throws {
        persistence = InMemoryReferencePersistence()
        store = ReferenceStore(persistence: persistence, preload: false)
        await store.load()
    }

    private func makeReference(
        id: UUID = UUID(),
        status: ReferenceStatus = .unverified,
        kind: ReferenceKind = .star,
        title: String = "Scope Management",
        originalQuestion: String = "How do you handle scope creep?",
        associatedQuestions: [String] = [],
        route: ReferenceRoute = ReferenceRoute(primary: .behavioural),
        referenceAnswer: String = "I define strict change controls.",
        star: ReferenceSTAR? = ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R"),
        sourceKnowledgeItemIDs: [String] = ["item.1"],
        sourceBoundaryItemIDs: [String] = [],
        profileID: UUID? = nil,
        gapReason: ReferenceGapReason = .groupedBehaviouralFallback,
        occurrenceCount: Int = 1,
        createdAt: Date = Date(timeIntervalSince1970: 1700000000),
        updatedAt: Date = Date(timeIntervalSince1970: 1700000000),
        lastSeenAt: Date = Date(timeIntervalSince1970: 1700000000),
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
            profileName: nil,
            company: nil,
            roleTitle: nil,
            gapReason: gapReason,
            occurrenceCount: occurrenceCount,
            createdAt: createdAt,
            updatedAt: updatedAt,
            lastSeenAt: lastSeenAt,
            promotedKnowledgeItemID: promotedKnowledgeItemID
        )
    }

    // 1. Exact duplicate increments count and updates timestamps
    func testExactDuplicate_incrementsCountAndUpdatesTimestamps() async throws {
        let original = makeReference(
            occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 1700000000),
            updatedAt: Date(timeIntervalSince1970: 1700000000),
            lastSeenAt: Date(timeIntervalSince1970: 1700000000)
        )
        let saved = await store.saveGenerated(original)
        XCTAssertTrue(saved)
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.occurrenceCount, 1)

        // Record occurrence of exact same question
        let recorded = await store.recordOccurrence(
            question: "How do you handle scope creep?",
            route: original.route,
            kind: original.kind,
            profileID: original.profileID
        )
        XCTAssertTrue(recorded)
        XCTAssertEqual(store.references.count, 1)
        let updated = store.references.first!
        XCTAssertEqual(updated.occurrenceCount, 2)
        XCTAssertGreaterThanOrEqual(updated.updatedAt, original.updatedAt)
        XCTAssertGreaterThanOrEqual(updated.lastSeenAt, original.lastSeenAt)
    }

    // 2. Exact duplicate does not overwrite generated content
    func testExactDuplicate_doesNotOverwriteGeneratedContent() async throws {
        let original = makeReference(
            title: "Original Title",
            referenceAnswer: "Original Answer",
            star: ReferenceSTAR(situation: "OrigS", task: "OrigT", action: "OrigA", result: "OrigR")
        )
        await store.saveGenerated(original)

        // Duplicate candidate with different title and answer
        let duplicateCandidate = makeReference(
            id: UUID(),
            title: "New AI Title",
            referenceAnswer: "New AI Answer",
            star: ReferenceSTAR(situation: "NewS", task: "NewT", action: "NewA", result: "NewR")
        )
        let saved = await store.saveGenerated(duplicateCandidate)
        XCTAssertTrue(saved)

        XCTAssertEqual(store.references.count, 1)
        let existing = store.references.first!
        XCTAssertEqual(existing.title, "Original Title")
        XCTAssertEqual(existing.referenceAnswer, "Original Answer")
        XCTAssertEqual(existing.star?.situation, "OrigS")
        XCTAssertEqual(existing.occurrenceCount, 2)
    }

    // 3. Paraphrase remains separate
    func testParaphrase_remainsSeparate() async throws {
        let ref1 = makeReference(originalQuestion: "How do you manage team conflicts?")
        let ref2 = makeReference(id: UUID(), originalQuestion: "What is your approach to handling disputes between colleagues?")

        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)

        XCTAssertEqual(store.references.count, 2)
    }

    // 4. Negation-distinct question remains separate
    func testNegationDistinctQuestion_remainsSeparate() async throws {
        let ref1 = makeReference(originalQuestion: "Have you worked with distributed teams?")
        let ref2 = makeReference(id: UUID(), originalQuestion: "Have you not worked with distributed teams?")

        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)

        XCTAssertEqual(store.references.count, 2)
    }

    // 5. Different profile separate
    func testDifferentProfile_remainsSeparate() async throws {
        let profileA = UUID()
        let profileB = UUID()
        let ref1 = makeReference(profileID: profileA)
        let ref2 = makeReference(id: UUID(), profileID: profileB)

        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)

        XCTAssertEqual(store.references.count, 2)
    }

    // 6. Different route separate
    func testDifferentRoute_remainsSeparate() async throws {
        let ref1 = makeReference(route: ReferenceRoute(primary: .behavioural))
        let ref2 = makeReference(id: UUID(), route: ReferenceRoute(primary: .personalExperience))

        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)

        XCTAssertEqual(store.references.count, 2)
    }

    // 7. Different kind separate
    func testDifferentKind_remainsSeparate() async throws {
        let ref1 = makeReference(kind: .star, star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R"))
        let ref2 = makeReference(id: UUID(), kind: .answer, star: nil)

        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)

        XCTAssertEqual(store.references.count, 2)
    }

    // 8. Promoted duplicate remains promoted
    func testPromotedDuplicate_remainsPromoted() async throws {
        let promotedRef = makeReference(
            status: .promoted,
            promotedKnowledgeItemID: "verified-reference.item-1"
        )
        await store.saveGenerated(promotedRef)

        let duplicate = makeReference(id: UUID())
        await store.saveGenerated(duplicate)

        XCTAssertEqual(store.references.count, 1)
        let ref = store.references.first!
        XCTAssertEqual(ref.status, .promoted)
        XCTAssertEqual(ref.promotedKnowledgeItemID, "verified-reference.item-1")
        XCTAssertEqual(ref.occurrenceCount, 2)
    }

    // 9. Count saturates at 1,000,000
    func testCountSaturatesAtOneMillion() async throws {
        let ref = makeReference(occurrenceCount: 1_000_000)
        await store.saveGenerated(ref)

        let recorded = await store.recordOccurrence(
            question: ref.originalQuestion,
            route: ref.route,
            kind: ref.kind,
            profileID: ref.profileID
        )
        XCTAssertTrue(recorded)
        XCTAssertEqual(store.references.first?.occurrenceCount, 1_000_000)
    }

    // 10. Failed mutation does not publish
    func testFailedMutationDoesNotPublish() async throws {
        let original = makeReference(title: "Initial Reference")
        await store.saveGenerated(original)
        XCTAssertEqual(store.references.count, 1)

        // Configure persistence to fail subsequent saves
        enum TestSaveError: Error, LocalizedError {
            case diskFull
            var errorDescription: String? { "Disk full" }
        }
        await persistence.setSaveError(TestSaveError.diskFull)

        let secondRef = makeReference(id: UUID(), title: "Second Reference", originalQuestion: "Different question?")
        let success = await store.saveGenerated(secondRef)
        XCTAssertFalse(success)
        XCTAssertNotNil(store.lastError)
        XCTAssertTrue(store.lastError!.contains("Disk full"))

        // Published references must remain unchanged
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.title, "Initial Reference")
    }

    // 11. Read-only store rejects mutation
    func testReadOnlyStore_rejectsMutation() async throws {
        let readOnlyPersistence = InMemoryReferencePersistence(
            warning: "Corrupt file",
            isWritable: false
        )
        let roStore = ReferenceStore(persistence: readOnlyPersistence, preload: false)
        await roStore.load()

        XCTAssertFalse(roStore.isWritable)
        XCTAssertEqual(roStore.references.count, 0)

        let candidate = makeReference()
        let saved = await roStore.saveGenerated(candidate)
        XCTAssertFalse(saved)
        XCTAssertNotNil(roStore.lastError)
        XCTAssertEqual(roStore.references.count, 0)

        let deleted = await roStore.delete(id: candidate.id)
        XCTAssertFalse(deleted)

        let promoted = await roStore.markPromoted(id: candidate.id, promotedKnowledgeItemID: "some.id")
        XCTAssertFalse(promoted)
    }

    // 12. Delete only changes references document
    func testDelete_removesTargetReference() async throws {
        let ref1 = makeReference(id: UUID(), title: "Ref 1", originalQuestion: "Question 1?")
        let ref2 = makeReference(id: UUID(), title: "Ref 2", originalQuestion: "Question 2?")
        await store.saveGenerated(ref1)
        await store.saveGenerated(ref2)
        XCTAssertEqual(store.references.count, 2)

        store.selectedReferenceID = ref1.id
        let deleted = await store.delete(id: ref1.id)
        XCTAssertTrue(deleted)
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.id, ref2.id)
        XCTAssertNil(store.selectedReferenceID, "Selected ID must be cleared when deleted")
    }

    // 13. Mark promoted
    func testMarkPromoted_updatesStatusAndID() async throws {
        let ref = makeReference()
        await store.saveGenerated(ref)
        XCTAssertEqual(store.references.first?.status, .unverified)

        let promoted = await store.markPromoted(id: ref.id, promotedKnowledgeItemID: "verified-reference.123")
        XCTAssertTrue(promoted)
        XCTAssertEqual(store.references.first?.status, .promoted)
        XCTAssertEqual(store.references.first?.promotedKnowledgeItemID, "verified-reference.123")
    }

    // 14. recordOccurrence: deterministic legacy duplicate winner by earliest createdAt
    func testRecordOccurrence_deterministicLegacyDuplicateWinner_earliestCreatedAtWins() async throws {
        let q = "What is your conflict resolution process?"
        let older = makeReference(
            id: UUID(),
            title: "Older Ref",
            originalQuestion: q,
            occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 1000)
        )
        let newer = makeReference(
            id: UUID(),
            title: "Newer Ref",
            originalQuestion: q,
            occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 2000)
        )

        // Seed persistence with newer first (index 0) to verify firstIndex is NOT used
        let initialDoc = ReferenceDocument(schemaVersion: 1, references: [newer, older])
        let customPersistence = InMemoryReferencePersistence(document: initialDoc)
        let customStore = ReferenceStore(persistence: customPersistence, preload: false)
        await customStore.load()

        let recorded = await customStore.recordOccurrence(
            question: q,
            route: older.route,
            kind: older.kind,
            profileID: older.profileID
        )
        XCTAssertTrue(recorded)
        XCTAssertEqual(customStore.references.count, 2)

        let updatedOlder = customStore.references.first(where: { $0.id == older.id })!
        let updatedNewer = customStore.references.first(where: { $0.id == newer.id })!

        XCTAssertEqual(updatedOlder.occurrenceCount, 2, "Earliest createdAt must win and increment")
        XCTAssertEqual(updatedNewer.occurrenceCount, 1, "Newer duplicate must remain untouched")
    }

    // 15. recordOccurrence: deterministic legacy duplicate winner tie-breaks by smallest lowercase UUID
    func testRecordOccurrence_deterministicLegacyDuplicateWinner_tieBreaksBySmallestLowercaseUUID() async throws {
        let q = "How do you handle technical debt?"
        let smallerUUID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let largerUUID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let sameDate = Date(timeIntervalSince1970: 1000)

        let refSmall = makeReference(
            id: smallerUUID,
            title: "Small UUID Ref",
            originalQuestion: q,
            occurrenceCount: 1,
            createdAt: sameDate
        )
        let refLarge = makeReference(
            id: largerUUID,
            title: "Large UUID Ref",
            originalQuestion: q,
            occurrenceCount: 1,
            createdAt: sameDate
        )

        // Seed with larger UUID first (index 0) to verify firstIndex is NOT used
        let initialDoc = ReferenceDocument(schemaVersion: 1, references: [refLarge, refSmall])
        let customPersistence = InMemoryReferencePersistence(document: initialDoc)
        let customStore = ReferenceStore(persistence: customPersistence, preload: false)
        await customStore.load()

        let recorded = await customStore.recordOccurrence(
            question: q,
            route: refSmall.route,
            kind: refSmall.kind,
            profileID: refSmall.profileID
        )
        XCTAssertTrue(recorded)
        XCTAssertEqual(customStore.references.count, 2)

        let updatedSmall = customStore.references.first(where: { $0.id == smallerUUID })!
        let updatedLarge = customStore.references.first(where: { $0.id == largerUUID })!

        XCTAssertEqual(updatedSmall.occurrenceCount, 2, "Smallest lowercase UUID must win on date tie")
        XCTAssertEqual(updatedLarge.occurrenceCount, 1, "Larger UUID duplicate must remain untouched")
    }

    // 16. saveGenerated: deterministic legacy duplicate winner updated, content not overwritten, other unchanged
    func testSaveGenerated_deterministicLegacyDuplicateWinner_earliestCreatedAtWinsAndDoesNotOverwrite() async throws {
        let q = "Describe a situation where you had to pivot quickly."
        let older = makeReference(
            id: UUID(),
            title: "Original Older Title",
            originalQuestion: q,
            referenceAnswer: "Original Older Answer",
            star: ReferenceSTAR(situation: "OlderS", task: "OlderT", action: "OlderA", result: "OlderR"),
            occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 1000)
        )
        let newer = makeReference(
            id: UUID(),
            title: "Original Newer Title",
            originalQuestion: q,
            referenceAnswer: "Original Newer Answer",
            star: ReferenceSTAR(situation: "NewerS", task: "NewerT", action: "NewerA", result: "NewerR"),
            occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 2000)
        )

        // Place newer at index 0
        let initialDoc = ReferenceDocument(schemaVersion: 1, references: [newer, older])
        let customPersistence = InMemoryReferencePersistence(document: initialDoc)
        let customStore = ReferenceStore(persistence: customPersistence, preload: false)
        await customStore.load()

        // Candidate with different content
        let candidate = makeReference(
            id: UUID(),
            title: "Generated Candidate Title",
            originalQuestion: q,
            referenceAnswer: "Generated Candidate Answer",
            star: ReferenceSTAR(situation: "GenS", task: "GenT", action: "GenA", result: "GenR")
        )

        let saved = await customStore.saveGenerated(candidate)
        XCTAssertTrue(saved)
        XCTAssertEqual(customStore.references.count, 2)

        let updatedOlder = customStore.references.first(where: { $0.id == older.id })!
        let updatedNewer = customStore.references.first(where: { $0.id == newer.id })!

        XCTAssertEqual(updatedOlder.occurrenceCount, 2, "Winner must increment")
        XCTAssertEqual(updatedOlder.title, "Original Older Title", "Generated title must not overwrite existing content")
        XCTAssertEqual(updatedOlder.referenceAnswer, "Original Older Answer", "Generated answer must not overwrite")
        XCTAssertEqual(updatedOlder.star?.situation, "OlderS", "Generated STAR must not overwrite")

        XCTAssertEqual(updatedNewer.occurrenceCount, 1, "Other duplicate must remain unchanged")
        XCTAssertEqual(updatedNewer.title, "Original Newer Title")
        XCTAssertEqual(updatedNewer.referenceAnswer, "Original Newer Answer")
    }

    // 17. saveGenerated: invalid duplicate candidate fails, count unchanged, write count unchanged, state unchanged
    func testSaveGenerated_invalidDuplicateCandidate_failsWithoutMutatingOrPersisting() async throws {
        let original = makeReference(
            title: "Valid Original Title",
            originalQuestion: "What is your greatest accomplishment?",
            occurrenceCount: 1
        )
        let initialSave = await store.saveGenerated(original)
        XCTAssertTrue(initialSave)
        XCTAssertEqual(store.references.count, 1)

        let writesAfterValidSave = await persistence.saveCallCount
        XCTAssertEqual(writesAfterValidSave, 1)

        // Duplicate candidate with matching question, but invalid content (kind is .star, but star is nil)
        let invalidDuplicate = makeReference(
            id: UUID(),
            kind: .star,
            title: "Some Title",
            originalQuestion: original.originalQuestion,
            star: nil
        )

        let saved = await store.saveGenerated(invalidDuplicate)
        XCTAssertFalse(saved)
        XCTAssertNotNil(store.lastError)

        // Assert original occurrenceCount unchanged
        XCTAssertEqual(store.references.first?.occurrenceCount, 1)

        // Assert persistence write count unchanged for that failed attempt
        let currentWrites = await persistence.saveCallCount
        XCTAssertEqual(currentWrites, writesAfterValidSave)

        // Assert published state unchanged
        XCTAssertEqual(store.references.count, 1)
        XCTAssertEqual(store.references.first?.id, original.id)
        XCTAssertEqual(store.references.first?.title, "Valid Original Title")
    }

    // 18. Concurrency: busy mutation rejects immediately without queuing
    func testDeterministicConcurrency_busyMutationRejectsImmediatelyWithoutQueuing() async throws {
        let controlledPersistence = ControlledDelayedPersistence()
        let controlledStore = ReferenceStore(persistence: controlledPersistence, preload: false)
        await controlledStore.load()

        let firstRef = makeReference(id: UUID(), title: "First Ref", originalQuestion: "First question?")
        let secondRef = makeReference(id: UUID(), title: "Second Ref", originalQuestion: "Second question?")

        // 1. Launch first mutation asynchronously
        let firstTask = Task { @MainActor in
            await controlledStore.saveGenerated(firstRef)
        }

        // Wait deterministically until first mutation enters persistence and suspends
        await controlledPersistence.gate.waitTillStarted()

        // 2. While ReferenceStore.isBusy == true, attempt a second mutation
        XCTAssertTrue(controlledStore.isBusy)
        let secondSuccess = await controlledStore.saveGenerated(secondRef)

        // 3. Second mutation returns false / busy result immediately
        XCTAssertFalse(secondSuccess)
        XCTAssertEqual(controlledStore.lastError, ReferenceStoreError.busy.localizedDescription)

        // 4. Second mutation was not queued
        let countWhileBusy = await controlledPersistence.saveCallCount
        XCTAssertEqual(countWhileBusy, 1)

        // 5. Release first persistence operation
        controlledPersistence.gate.release()

        // 6. First mutation succeeds
        let firstSuccess = await firstTask.value
        XCTAssertTrue(firstSuccess)
        XCTAssertFalse(controlledStore.isBusy)
        XCTAssertNil(controlledStore.lastError)

        // 7. Final published document contains only the first accepted mutation
        XCTAssertEqual(controlledStore.references.count, 1)
        XCTAssertEqual(controlledStore.references.first?.id, firstRef.id)
        XCTAssertEqual(controlledStore.references.first?.title, "First Ref")

        // 8. No stale or double publish occurs
        let finalCount = await controlledPersistence.saveCallCount
        XCTAssertEqual(finalCount, 1)
    }
}

extension InMemoryReferencePersistence {
    func setSaveError(_ error: (any Error)?) {
        self.saveError = error
    }
}

private final class TestGate: @unchecked Sendable {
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

private actor ControlledDelayedPersistence: ReferencePersisting {
    private var document: ReferenceDocument = .empty
    let gate = TestGate()
    public private(set) var saveCallCount: Int = 0

    init(document: ReferenceDocument = .empty) {
        self.document = document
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
