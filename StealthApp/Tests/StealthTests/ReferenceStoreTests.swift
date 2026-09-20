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
}

extension InMemoryReferencePersistence {
    func setSaveError(_ error: (any Error)?) {
        self.saveError = error
    }
}
