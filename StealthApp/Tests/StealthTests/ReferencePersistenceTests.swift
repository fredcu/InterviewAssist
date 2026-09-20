import XCTest
@testable import Stealth

final class ReferencePersistenceTests: XCTestCase {
    private var tempDir: URL!
    private var testFileURL: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        testFileURL = tempDir.appendingPathComponent("references.json")
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    private func makeValidReference(
        id: UUID = UUID(),
        status: ReferenceStatus = .unverified,
        kind: ReferenceKind = .star,
        title: String = "Test Reference Title",
        originalQuestion: String = "How do you handle supply chain bottlenecks?",
        associatedQuestions: [String] = [],
        route: ReferenceRoute = ReferenceRoute(primary: .behavioural, secondary: [.personalExperience]),
        referenceAnswer: String = "I analyze root causes and engage vendors proactively.",
        star: ReferenceSTAR? = ReferenceSTAR(situation: "Sit", task: "Tsk", action: "Act", result: "Res"),
        sourceKnowledgeItemIDs: [String] = ["supply.chain.core"],
        sourceBoundaryItemIDs: [String] = [],
        profileID: UUID? = nil,
        profileName: String? = nil,
        company: String? = nil,
        roleTitle: String? = nil,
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

    // 1. Missing file -> empty writable
    func testMissingFile_returnsEmptyWritable() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let result = await persistence.load()

        XCTAssertEqual(result.document, .empty)
        XCTAssertNil(result.warning)
        XCTAssertTrue(result.isWritable)
    }

    // 2. Valid round trip
    func testValidRoundTrip_savesAndLoadsExactDocument() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let starRef = makeValidReference(
            kind: .star,
            title: "STAR Example",
            star: ReferenceSTAR(situation: "Port strike", task: "Reroute cargo", action: "Contracted rail", result: "Zero delay")
        )
        let answerRef = makeValidReference(
            id: UUID(),
            kind: .answer,
            title: "Answer Example",
            star: nil,
            gapReason: .unsupportedHypothetical
        )
        let doc = ReferenceDocument(schemaVersion: 1, references: [starRef, answerRef])

        try await persistence.save(doc)

        let loadedResult = await persistence.load()
        XCTAssertNil(loadedResult.warning)
        XCTAssertTrue(loadedResult.isWritable)
        XCTAssertEqual(loadedResult.document.references.count, 2)
        XCTAssertEqual(loadedResult.document.references[0].id, starRef.id)
        XCTAssertEqual(loadedResult.document.references[0].title, starRef.title)
        XCTAssertEqual(loadedResult.document.references[0].star?.situation, "Port strike")
        XCTAssertEqual(loadedResult.document.references[1].id, answerRef.id)
        XCTAssertEqual(loadedResult.document.references[1].title, answerRef.title)
        XCTAssertNil(loadedResult.document.references[1].star)
    }

    // 3. ISO8601 dates whole seconds precision
    func testISO8601Dates_persistsAndRestoresWholeSeconds() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let fixedDate = Date(timeIntervalSince1970: 1726800000) // exact second
        let ref = makeValidReference(createdAt: fixedDate, updatedAt: fixedDate, lastSeenAt: fixedDate)
        let doc = ReferenceDocument(schemaVersion: 1, references: [ref])

        try await persistence.save(doc)

        let loaded = await persistence.load()
        XCTAssertEqual(loaded.document.references.first?.createdAt, fixedDate)
        XCTAssertEqual(loaded.document.references.first?.updatedAt, fixedDate)
        XCTAssertEqual(loaded.document.references.first?.lastSeenAt, fixedDate)
    }

    // 4. Unsupported schema -> read-only empty document, preserves file
    func testUnsupportedSchema_returnsReadOnlyEmptyDocumentAndPreservesFile() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let rawJSON = """
        {
          "schemaVersion": 99,
          "references": []
        }
        """
        try rawJSON.write(to: testFileURL, atomically: true, encoding: .utf8)

        let result = await persistence.load()
        XCTAssertEqual(result.document, .empty)
        XCTAssertFalse(result.isWritable)
        XCTAssertNotNil(result.warning)
        XCTAssertTrue(result.warning!.contains("Unsupported reference schema version"))

        // Disk content must remain untouched
        let diskContent = try String(contentsOf: testFileURL, encoding: .utf8)
        XCTAssertEqual(diskContent, rawJSON)
    }

    // 5. Malformed JSON -> read-only empty document, preserves file
    func testMalformedJSON_returnsReadOnlyEmptyDocumentAndPreservesFile() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let corruptData = "{ this is completely corrupt json !!!".data(using: .utf8)!
        try corruptData.write(to: testFileURL)

        let result = await persistence.load()
        XCTAssertEqual(result.document, .empty)
        XCTAssertFalse(result.isWritable)
        XCTAssertNotNil(result.warning)

        let diskData = try Data(contentsOf: testFileURL)
        XCTAssertEqual(diskData, corruptData)
    }

    // 6. Duplicate UUID -> rejects document
    func testDuplicateUUID_rejectsDocument() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let sharedID = UUID()
        let ref1 = makeValidReference(id: sharedID, title: "Ref 1")
        let ref2 = makeValidReference(id: sharedID, title: "Ref 2")
        let doc = ReferenceDocument(schemaVersion: 1, references: [ref1, ref2])

        do {
            try await persistence.save(doc)
            XCTFail("Should have thrown duplicateID error")
        } catch let err as ReferenceValidationError {
            XCTAssertEqual(err, .duplicateID(sharedID))
        }
    }

    // 7. Oversized file (> 32 MiB) -> read-only without loading
    func testOversizedFile_returnsReadOnlyWithoutLoading() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        // Create an empty file truncated to 33 MiB without allocating 33MB memory
        FileManager.default.createFile(atPath: testFileURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: testFileURL)
        try handle.truncate(atOffset: UInt64(33 * 1024 * 1024))
        try handle.close()

        let result = await persistence.load()
        XCTAssertEqual(result.document, .empty)
        XCTAssertFalse(result.isWritable)
        XCTAssertNotNil(result.warning)
        XCTAssertTrue(result.warning!.contains("exceeds 32 MiB limit"))
    }

    // 8. Invalid field bounds -> rejects save
    func testInvalidFieldBounds_rejectsSave() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)

        // Title empty
        let emptyTitleRef = makeValidReference(title: "   ")
        do {
            try await persistence.save(ReferenceDocument(references: [emptyTitleRef]))
            XCTFail("Empty title must be rejected")
        } catch is ReferenceValidationError {}

        // Title > 160 chars
        let longTitleRef = makeValidReference(title: String(repeating: "A", count: 161))
        do {
            try await persistence.save(ReferenceDocument(references: [longTitleRef]))
            XCTFail("Title > 160 must be rejected")
        } catch is ReferenceValidationError {}

        // Original question empty
        let emptyQRef = makeValidReference(originalQuestion: "   ")
        do {
            try await persistence.save(ReferenceDocument(references: [emptyQRef]))
            XCTFail("Empty question must be rejected")
        } catch is ReferenceValidationError {}

        // Associated questions > 5
        let tooManyAssocRef = makeValidReference(associatedQuestions: ["Q1", "Q2", "Q3", "Q4", "Q5", "Q6"])
        do {
            try await persistence.save(ReferenceDocument(references: [tooManyAssocRef]))
            XCTFail("Associated questions > 5 must be rejected")
        } catch is ReferenceValidationError {}

        // Answer kind with non-nil star
        let answerWithStarRef = makeValidReference(
            kind: .answer,
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )
        do {
            try await persistence.save(ReferenceDocument(references: [answerWithStarRef]))
            XCTFail("Answer kind with STAR must be rejected")
        } catch is ReferenceValidationError {}

        // Star kind with nil star
        let starWithNilStarRef = makeValidReference(kind: .star, star: nil)
        do {
            try await persistence.save(ReferenceDocument(references: [starWithNilStarRef]))
            XCTFail("Star kind with nil STAR must be rejected")
        } catch is ReferenceValidationError {}

        // Source boundary item not subset of source knowledge item IDs
        let boundaryNotSubsetRef = makeValidReference(
            sourceKnowledgeItemIDs: ["item.1"],
            sourceBoundaryItemIDs: ["item.2"]
        )
        do {
            try await persistence.save(ReferenceDocument(references: [boundaryNotSubsetRef]))
            XCTFail("Boundary not subset must be rejected")
        } catch is ReferenceValidationError {}

        // Profile metadata without profileID
        let orphanProfileMetadataRef = makeValidReference(
            profileID: nil,
            profileName: "Acme Profile"
        )
        do {
            try await persistence.save(ReferenceDocument(references: [orphanProfileMetadataRef]))
            XCTFail("Profile metadata without profileID must be rejected")
        } catch is ReferenceValidationError {}
    }

    // 9. Promoted linkage validation
    func testPromotedLinkageValidation() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)

        // Unverified with non-nil promotedKnowledgeItemID -> rejected
        let badUnverified = makeValidReference(
            status: .unverified,
            promotedKnowledgeItemID: "some.item.id"
        )
        do {
            try await persistence.save(ReferenceDocument(references: [badUnverified]))
            XCTFail("Unverified reference with promotedKnowledgeItemID must be rejected")
        } catch is ReferenceValidationError {}

        // Promoted with nil promotedKnowledgeItemID -> rejected
        let badPromoted = makeValidReference(
            status: .promoted,
            promotedKnowledgeItemID: nil
        )
        do {
            try await persistence.save(ReferenceDocument(references: [badPromoted]))
            XCTFail("Promoted reference with nil promotedKnowledgeItemID must be rejected")
        } catch is ReferenceValidationError {}

        // Promoted with valid promotedKnowledgeItemID -> accepted
        let goodPromoted = makeValidReference(
            status: .promoted,
            promotedKnowledgeItemID: "verified-reference.123"
        )
        try await persistence.save(ReferenceDocument(references: [goodPromoted]))
        let loaded = await persistence.load()
        XCTAssertEqual(loaded.document.references.first?.promotedKnowledgeItemID, "verified-reference.123")
    }

    // 10. Failed save preserves prior file
    func testFailedSavePreservesPriorFile() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)
        let goodDoc = ReferenceDocument(references: [makeValidReference(title: "Good Title")])
        try await persistence.save(goodDoc)

        let badDoc = ReferenceDocument(references: [makeValidReference(title: "")]) // invalid empty title
        do {
            try await persistence.save(badDoc)
            XCTFail("Expected save of badDoc to throw")
        } catch {}

        let reloaded = await persistence.load()
        XCTAssertEqual(reloaded.document.references.count, 1)
        XCTAssertEqual(reloaded.document.references.first?.title, "Good Title")
    }

    // 11. Record cap 200
    func testRecordCap200_enforcesLimit() async throws {
        let persistence = ReferencePersistence(fileURL: testFileURL)

        var references200: [UnverifiedReference] = []
        for i in 1...200 {
            references200.append(makeValidReference(
                id: UUID(),
                title: "Ref \(i)",
                originalQuestion: "Question number \(i) about operations"
            ))
        }
        let doc200 = ReferenceDocument(references: references200)
        try await persistence.save(doc200)

        // 201 records must be rejected
        var references201 = references200
        references201.append(makeValidReference(
            id: UUID(),
            title: "Ref 201",
            originalQuestion: "Question number 201 about operations"
        ))
        let doc201 = ReferenceDocument(references: references201)
        do {
            try await persistence.save(doc201)
            XCTFail("Document with 201 records must exceed record cap")
        } catch let err as ReferenceValidationError {
            XCTAssertEqual(err, .recordCapExceeded(count: 201, limit: 200))
        }
    }
}
