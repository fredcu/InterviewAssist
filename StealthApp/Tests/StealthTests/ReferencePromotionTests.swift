import XCTest
@testable import Stealth

@MainActor
final class ReferencePromotionTests: XCTestCase {
    private struct Environment {
        let referencePersistence: InMemoryReferencePersistence
        let referenceStore: ReferenceStore
        let matrixPersistence: MatrixPersistence
        let matrixStore: MatrixStore
        let knowledgeStore: KnowledgeStore
        let service: ReferencePromotionService
    }

    private enum TestError: Error { case injected }

    private func makeReference(
        id: UUID = UUID(),
        status: ReferenceStatus = .unverified,
        kind: ReferenceKind = .star,
        promotedKnowledgeItemID: String? = nil
    ) -> UnverifiedReference {
        UnverifiedReference(
            id: id,
            status: status,
            kind: kind,
            title: "AI generated title",
            originalQuestion: "Original AI question must not become a fact",
            route: ReferenceRoute(primary: kind == .star ? .behavioural : .hypothetical),
            referenceAnswer: "Original AI answer must not become a fact",
            star: kind == .star ? ReferenceSTAR(
                situation: "Original situation",
                task: "Original task",
                action: "Original action",
                result: "Original result"
            ) : nil,
            gapReason: kind == .star ? .groupedBehaviouralFallback : .unsupportedHypothetical,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            lastSeenAt: Date(timeIntervalSince1970: 1_700_000_000),
            promotedKnowledgeItemID: promotedKnowledgeItemID
        )
    }

    private func seedMatrix(extraItemID: String? = nil) -> EditableMatrixDocument {
        var items = [
            MatrixRuntimeItem(
                id: "existing.item",
                title: "Existing Item",
                category: "existing",
                questionTypes: [.personalExperience],
                topics: ["existing"],
                aliases: [],
                priority: 50
            )
        ]
        if let extraItemID {
            items.append(MatrixRuntimeItem(
                id: extraItemID,
                title: "Existing Collision",
                category: "existing",
                questionTypes: [.personalExperience],
                topics: ["collision"],
                aliases: [],
                priority: 50
            ))
        }
        return EditableMatrixDocument(
            runtimeItems: items,
            facts: [
                MatrixFact(text: "Existing evidence", kind: .evidence, itemIDs: ["existing.item"]),
                MatrixFact(text: "Existing boundary", kind: .boundary, itemIDs: ["existing.item"])
            ]
        )
    }

    private func makeEnvironment(
        reference: UnverifiedReference,
        matrix: EditableMatrixDocument? = nil,
        knowledgeDocument: KnowledgeDocument? = nil,
        isLiveRunning: @escaping () -> Bool = { false }
    ) async throws -> Environment {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }

        let matrixPersistence = MatrixPersistence(baseDirectory: directory)
        let seed = matrix ?? seedMatrix()
        try matrixPersistence.saveMatrix(seed)
        let compiled: KnowledgeDocument
        if let knowledgeDocument {
            compiled = knowledgeDocument
        } else {
            compiled = try MatrixCompiler().compile(seed)
        }
        try matrixPersistence.writeRuntimeKnowledge(compiled)

        let knowledgeStore = KnowledgeStore(fileURL: matrixPersistence.knowledgeURL)
        let matrixStore = MatrixStore(persistence: matrixPersistence, knowledgeStore: knowledgeStore)
        let referencePersistence = InMemoryReferencePersistence(
            document: ReferenceDocument(references: [reference])
        )
        let referenceStore = ReferenceStore(persistence: referencePersistence, preload: false)
        await referenceStore.load()
        let service = ReferencePromotionService(
            referenceStore: referenceStore,
            matrixStore: matrixStore,
            knowledgeStore: knowledgeStore,
            isLiveRunning: isLiveRunning
        )
        return Environment(
            referencePersistence: referencePersistence,
            referenceStore: referenceStore,
            matrixPersistence: matrixPersistence,
            matrixStore: matrixStore,
            knowledgeStore: knowledgeStore,
            service: service
        )
    }

    private func confirmedSTAR(from reference: UnverifiedReference) -> ReferenceVerificationDraft {
        guard case .star(var draft) = ReferenceVerificationDraft.initial(from: reference) else {
            fatalError("Expected STAR draft")
        }
        draft.title = "Managing Competing Priorities"
        draft.situation = "Two urgent customer orders competed for limited stock."
        draft.task = "I had to protect service while keeping allocation fair."
        draft.action = "I ranked demand, checked supply, and agreed the allocation with stakeholders."
        draft.result = "Both customers accepted the plan and critical deliveries stayed on time."
        draft.isConfirmed = true
        return .star(draft)
    }

    private func confirmedAnswer(from reference: UnverifiedReference) -> ReferenceVerificationDraft {
        guard case .answer(var draft) = ReferenceVerificationDraft.initial(from: reference) else {
            fatalError("Expected Answer draft")
        }
        draft.title = "Inventory Cycle Counting"
        draft.verifiedWording = "I review count variance, confirm the cause, and correct the stock record."
        draft.isConfirmed = true
        return .answer(draft)
    }

    func testInitialDraftsMirrorReferenceAndEveryContentEditClearsConfirmation() {
        let starReference = makeReference()
        guard case .star(var star) = ReferenceVerificationDraft.initial(from: starReference) else {
            return XCTFail("Expected STAR draft")
        }
        XCTAssertEqual(star.title, starReference.title)
        XCTAssertEqual(star.situation, starReference.star?.situation)
        XCTAssertFalse(star.isConfirmed)

        let starEdits: [(inout VerifiedSTARDraft) -> Void] = [
            { $0.title += " edit" },
            { $0.situation += " edit" },
            { $0.task += " edit" },
            { $0.action += " edit" },
            { $0.result += " edit" }
        ]
        for edit in starEdits {
            var candidate = star
            candidate.isConfirmed = true
            edit(&candidate)
            XCTAssertFalse(candidate.isConfirmed)
        }

        let answerReference = makeReference(kind: .answer)
        guard case .answer(var answer) = ReferenceVerificationDraft.initial(from: answerReference) else {
            return XCTFail("Expected Answer draft")
        }
        XCTAssertEqual(answer.verifiedWording, answerReference.referenceAnswer)
        XCTAssertFalse(answer.isConfirmed)
        answer.isConfirmed = true
        answer.verifiedWording += " edit"
        XCTAssertFalse(answer.isConfirmed)
        answer.isConfirmed = true
        answer.title += " edit"
        XCTAssertFalse(answer.isConfirmed)
    }

    func testVerificationEditorLocksInFlightAndForCleanupButUnlocksAfterOrdinaryFailure() {
        let reference = makeReference(kind: .answer)
        let submitted = confirmedAnswer(from: reference)

        XCTAssertTrue(ReferenceVerificationView.editingLocked(isSubmitting: true, isCleanupNeeded: false))
        XCTAssertTrue(ReferenceVerificationView.editingLocked(isSubmitting: false, isCleanupNeeded: true))

        var displayed = submitted
        if !ReferenceVerificationView.editingLocked(isSubmitting: false, isCleanupNeeded: true),
           case .answer(var answer) = displayed {
            answer.verifiedWording = "Must not replace committed truth"
            displayed = .answer(answer)
        }
        XCTAssertEqual(displayed, submitted)

        XCTAssertFalse(ReferenceVerificationView.editingLocked(isSubmitting: false, isCleanupNeeded: false))
        XCTAssertEqual(displayed, submitted)
        XCTAssertTrue(displayed.isConfirmed)
    }

    func testMatrixLoadFailureBlocksPromotionWithoutMutatingEitherStoreAndReloadRepairsReadiness() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }

        let persistence = MatrixPersistence(baseDirectory: directory)
        let validMatrix = seedMatrix()
        let validKnowledge = try MatrixCompiler().compile(validMatrix)
        try persistence.writeRuntimeKnowledge(validKnowledge)
        let malformedMatrix = Data("{ malformed matrix".utf8)
        try malformedMatrix.write(to: persistence.matrixURL)

        let knowledgeStore = KnowledgeStore(fileURL: persistence.knowledgeURL)
        let activeItems = knowledgeStore.items
        let matrixStore = MatrixStore(persistence: persistence, knowledgeStore: knowledgeStore)
        XCTAssertFalse(matrixStore.isMatrixReady)
        XCTAssertEqual(
            ReferencePromotionService.verifyBlockedReason(
                isLiveRunning: false,
                matrixStore: matrixStore,
                isReferenceBusy: false,
                isPromoting: false,
                isWritable: true
            ),
            "Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference."
        )
        let inMemoryMatrix = matrixStore.matrix

        let reference = makeReference()
        let referencePersistence = InMemoryReferencePersistence(document: ReferenceDocument(references: [reference]))
        let referenceStore = ReferenceStore(persistence: referencePersistence, preload: false)
        await referenceStore.load()
        let service = ReferencePromotionService(
            referenceStore: referenceStore,
            matrixStore: matrixStore,
            knowledgeStore: knowledgeStore
        )
        let knowledgeBytes = try Data(contentsOf: persistence.knowledgeURL)
        let draft = confirmedSTAR(from: reference)
        let draftBefore = draft

        let result = await service.promote(referenceID: reference.id, draft: draft)
        XCTAssertEqual(
            result,
            .failed("Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference.")
        )
        XCTAssertEqual(try Data(contentsOf: persistence.matrixURL), malformedMatrix)
        XCTAssertEqual(try Data(contentsOf: persistence.knowledgeURL), knowledgeBytes)
        XCTAssertEqual(knowledgeStore.items, activeItems)
        XCTAssertEqual(matrixStore.matrix, inMemoryMatrix)
        XCTAssertEqual(referenceStore.reference(for: reference.id)?.status, .unverified)
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        XCTAssertFalse(matrixStore.runtimeItems.contains { $0.id == stableID })
        XCTAssertNil(knowledgeStore.index.byID[stableID])
        XCTAssertEqual(draft, draftBefore)

        try persistence.saveMatrix(validMatrix)
        matrixStore.reloadFromDisk()
        XCTAssertTrue(matrixStore.isMatrixReady)
        XCTAssertNil(matrixStore.lastError)

        let validEmptyMatrix = EditableMatrixDocument()
        try persistence.saveMatrix(validEmptyMatrix)
        let validEmptyStore = MatrixStore(persistence: persistence, knowledgeStore: knowledgeStore)
        XCTAssertTrue(validEmptyStore.isMatrixReady)
        XCTAssertTrue(validEmptyStore.runtimeItems.isEmpty)

        try malformedMatrix.write(to: persistence.matrixURL)
        let loadedMatrix = validEmptyStore.matrix
        validEmptyStore.reloadFromDisk()
        XCTAssertFalse(validEmptyStore.isMatrixReady)
        XCTAssertEqual(validEmptyStore.matrix, loadedMatrix)
    }

    func testUncheckedAndInvalidDraftsAreRejectedWithoutMutation() async throws {
        let reference = makeReference()
        let environment = try await makeEnvironment(reference: reference)
        XCTAssertTrue(environment.matrixStore.isMatrixReady)
        let before = environment.matrixStore.matrix

        let unchecked = ReferenceVerificationDraft.initial(from: reference)
        let uncheckedResult = await environment.service.promote(referenceID: reference.id, draft: unchecked)
        XCTAssertEqual(uncheckedResult, .failed("Verification confirmation is required."))

        guard case .star(var duplicate) = confirmedSTAR(from: reference) else {
            return XCTFail("Expected STAR draft")
        }
        duplicate.task = duplicate.situation
        duplicate.isConfirmed = true
        guard case .failed(let message) = await environment.service.promote(referenceID: reference.id, draft: .star(duplicate)) else {
            return XCTFail("Expected duplicate failure")
        }
        XCTAssertTrue(message.contains("pairwise distinct"))
        XCTAssertEqual(environment.matrixStore.matrix, before)
        XCTAssertEqual(environment.referenceStore.reference(for: reference.id)?.status, .unverified)
    }

    func testEmptyAndOversizedFieldsAreRejected() async throws {
        let starReference = makeReference()
        let starEnvironment = try await makeEnvironment(reference: starReference)
        guard case .star(var star) = confirmedSTAR(from: starReference) else {
            return XCTFail("Expected STAR draft")
        }
        star.result = "   "
        star.isConfirmed = true
        guard case .failed(let emptyMessage) = await starEnvironment.service.promote(referenceID: starReference.id, draft: .star(star)) else {
            return XCTFail("Expected empty field rejection")
        }
        XCTAssertEqual(emptyMessage, "Result is required.")

        let answerReference = makeReference(kind: .answer)
        let answerEnvironment = try await makeEnvironment(reference: answerReference)
        guard case .answer(var answer) = confirmedAnswer(from: answerReference) else {
            return XCTFail("Expected Answer draft")
        }
        answer.verifiedWording = String(repeating: "x", count: ReferenceValidator.maxAnswerChars + 1)
        answer.isConfirmed = true
        guard case .failed(let oversizedMessage) = await answerEnvironment.service.promote(referenceID: answerReference.id, draft: .answer(answer)) else {
            return XCTFail("Expected oversized field rejection")
        }
        XCTAssertTrue(oversizedMessage.contains("exceeds maximum length"))
    }

    func testConfirmedSTARUsesExactEditedMappingAndStableIdentity() async throws {
        let reference = makeReference()
        let environment = try await makeEnvironment(reference: reference)
        let result = await environment.service.promote(referenceID: reference.id, draft: confirmedSTAR(from: reference))
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        XCTAssertEqual(result, .success(promotedItemID: stableID))

        let item = try XCTUnwrap(environment.matrixStore.runtimeItems.first { $0.id == stableID })
        XCTAssertEqual(item.title, "Managing Competing Priorities")
        XCTAssertEqual(item.category, "behavioural")
        XCTAssertEqual(item.questionTypes, [.behavioural, .personalExperience])
        XCTAssertEqual(item.topics, ["managing competing priorities"])
        XCTAssertTrue(item.aliases.isEmpty)
        XCTAssertEqual(item.priority, 50)

        let facts = environment.matrixStore.facts.filter { $0.itemIDs == [stableID] }
        XCTAssertEqual(facts.filter { $0.kind == .evidence }.map(\.text), [
            "Two urgent customer orders competed for limited stock.",
            "I had to protect service while keeping allocation fair.",
            "I ranked demand, checked supply, and agreed the allocation with stakeholders."
        ])
        XCTAssertEqual(facts.filter { $0.kind == .outcome }.map(\.text), [
            "Both customers accepted the plan and critical deliveries stayed on time."
        ])
        XCTAssertFalse(facts.contains { $0.text.contains("Original AI") })
        XCTAssertEqual(environment.referenceStore.reference(for: reference.id)?.promotedKnowledgeItemID, stableID)
    }

    func testConfirmedAnswerUsesExactMappingAndRetrieverSeesIt() async throws {
        let reference = makeReference(kind: .answer)
        let environment = try await makeEnvironment(reference: reference)
        let draft = confirmedAnswer(from: reference)
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)

        let result = await environment.service.promote(referenceID: reference.id, draft: draft)
        XCTAssertEqual(result, .success(promotedItemID: stableID))
        let item = try XCTUnwrap(environment.knowledgeStore.index.byID[stableID])
        XCTAssertEqual(item.category, "verified-reference")
        XCTAssertEqual(item.questionTypes, [.personalExperience, .hypothetical, .scenario])
        XCTAssertEqual(item.topics, ["inventory cycle counting"])
        XCTAssertEqual(item.evidence, ["I review count variance, confirm the cause, and correct the stock record."])
        XCTAssertTrue(item.outcomes.isEmpty)
        XCTAssertTrue(item.boundaries.isEmpty)
        XCTAssertTrue(item.bridges.isEmpty)
        XCTAssertFalse(item.evidence.contains(reference.referenceAnswer))

        let question = AssembledQuestion(
            text: "How do you handle inventory cycle counting variance?",
            lineCount: 1,
            startedAt: nil,
            endedAt: nil,
            containsScenarioCue: false
        )
        let route = QuestionRouter().classify(question.text)
        let retrieved = KnowledgeRetriever(store: environment.knowledgeStore).retrieve(question: question, route: route)
        XCTAssertTrue(retrieved.itemIDs.contains(stableID))
        XCTAssertTrue(retrieved.evidence.contains(item.evidence[0]))
    }

    func testLiveDirtyEditorAndBusyGuardsPreserveState() async throws {
        let reference = makeReference()
        let live = try await makeEnvironment(reference: reference, isLiveRunning: { true })
        let draft = confirmedSTAR(from: reference)
        let liveResult = await live.service.promote(referenceID: reference.id, draft: draft)
        XCTAssertEqual(liveResult, .failed("Stop listening before verifying a Reference."))

        let dirty = try await makeEnvironment(reference: reference)
        dirty.matrixStore.deleteFact(dirty.matrixStore.facts[0].id)
        let dirtySnapshot = dirty.matrixStore.matrix
        guard case .failed = await dirty.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected dirty Matrix rejection")
        }
        XCTAssertEqual(dirty.matrixStore.matrix, dirtySnapshot)

        let edited = try await makeEnvironment(reference: reference)
        edited.matrixStore.addFact()
        edited.matrixStore.draftText = "Unsaved text"
        edited.matrixStore.draftItemIDs = ["existing.item"]
        guard case .failed = await edited.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected editor rejection")
        }
        XCTAssertEqual(edited.matrixStore.draftText, "Unsaved text")

        let selectedItems = try await makeEnvironment(reference: reference)
        selectedItems.matrixStore.addFact()
        selectedItems.matrixStore.draftItemIDs = ["existing.item"]
        guard case .failed = await selectedItems.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected selected-item rejection")
        }

        let changedKind = try await makeEnvironment(reference: reference)
        changedKind.matrixStore.addFact()
        changedKind.matrixStore.draftKind = .outcome
        guard case .failed = await changedKind.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected changed-kind rejection")
        }

        let busy = try await makeEnvironment(reference: reference)
        busy.matrixStore.isMutating = true
        let busyResult = await busy.service.promote(referenceID: reference.id, draft: draft)
        XCTAssertEqual(busyResult, .failed("Matrix is currently busy with another operation."))
        XCTAssertEqual(busy.referenceStore.reference(for: reference.id)?.status, .unverified)
    }

    func testCleanSelectedFactAllowsPromotionWithoutChangingEditor() async throws {
        let reference = makeReference(kind: .answer)
        let environment = try await makeEnvironment(reference: reference)
        let selected = environment.matrixStore.facts[0]
        environment.matrixStore.selectFact(selected.id)

        _ = await environment.service.promote(referenceID: reference.id, draft: confirmedAnswer(from: reference))

        XCTAssertEqual(environment.matrixStore.selectedFactID, selected.id)
        XCTAssertEqual(environment.matrixStore.draftText, selected.text)
        XCTAssertEqual(environment.matrixStore.draftKind, selected.kind)
        XCTAssertEqual(environment.matrixStore.draftItemIDs, Set(selected.itemIDs))
    }

    func testMatrixAndKnowledgeCollisionsFailWithoutSuffixOrMutation() async throws {
        let reference = makeReference()
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        let matrixCollision = try await makeEnvironment(reference: reference, matrix: seedMatrix(extraItemID: stableID))
        guard case .failed(let matrixMessage) = await matrixCollision.service.promote(referenceID: reference.id, draft: confirmedSTAR(from: reference)) else {
            return XCTFail("Expected Matrix collision")
        }
        XCTAssertTrue(matrixMessage.contains(stableID))
        XCTAssertEqual(matrixCollision.matrixStore.runtimeItems.filter { $0.id.hasPrefix(stableID) }.count, 1)

        let knowledgeCollisionItem = KnowledgeItem(
            id: stableID,
            title: "Collision",
            category: "existing",
            questionTypes: [.personalExperience],
            topics: [],
            aliases: [],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            priority: 50
        )
        let knowledgeOnly = KnowledgeDocument(schemaVersion: 1, generatedFrom: "test", items: [knowledgeCollisionItem])
        let knowledgeCollision = try await makeEnvironment(reference: reference, knowledgeDocument: knowledgeOnly)
        guard case .failed(let knowledgeMessage) = await knowledgeCollision.service.promote(referenceID: reference.id, draft: confirmedSTAR(from: reference)) else {
            return XCTFail("Expected KnowledgeStore collision")
        }
        XCTAssertTrue(knowledgeMessage.contains(stableID))
        XCTAssertFalse(knowledgeCollision.matrixStore.runtimeItems.contains { $0.id.hasPrefix(stableID) })
    }

    func testAlreadyPromotedIsIdempotentAndMissingLinkFails() async throws {
        let id = UUID()
        let stableID = ReferencePromotionNaming.runtimeItemID(for: id)
        let promoted = makeReference(id: id, status: .promoted, promotedKnowledgeItemID: stableID)
        let valid = try await makeEnvironment(reference: promoted, matrix: seedMatrix(extraItemID: stableID))
        let beforeFacts = valid.matrixStore.facts
        let validResult = await valid.service.promote(referenceID: id, draft: confirmedSTAR(from: promoted))
        XCTAssertEqual(validResult, .alreadyPromoted(promotedItemID: stableID))
        XCTAssertEqual(valid.matrixStore.facts, beforeFacts)

        let missing = try await makeEnvironment(reference: promoted)
        let missingResult = await missing.service.promote(referenceID: id, draft: confirmedSTAR(from: promoted))
        XCTAssertEqual(missingResult, .failed("Verified item missing."))
    }

    func testRetryAlreadyPromotedRequiresCorrectLinkAndBothVerifiedStores() async throws {
        let id = UUID()
        let stableID = ReferencePromotionNaming.runtimeItemID(for: id)
        let promoted = makeReference(id: id, status: .promoted, promotedKnowledgeItemID: stableID)

        let valid = try await makeEnvironment(reference: promoted, matrix: seedMatrix(extraItemID: stableID))
        let validResult = await valid.service.retryStatusUpdate(referenceID: id)
        XCTAssertEqual(
            validResult,
            .alreadyPromoted(promotedItemID: stableID)
        )

        let knowledgeWithStableID = try MatrixCompiler().compile(seedMatrix(extraItemID: stableID))
        let matrixMissing = try await makeEnvironment(
            reference: promoted,
            matrix: seedMatrix(),
            knowledgeDocument: knowledgeWithStableID
        )
        let matrixMissingResult = await matrixMissing.service.retryStatusUpdate(referenceID: id)
        XCTAssertEqual(
            matrixMissingResult,
            .failed("Verified item missing.")
        )

        let knowledgeWithoutStableID = try MatrixCompiler().compile(seedMatrix())
        let knowledgeMissing = try await makeEnvironment(
            reference: promoted,
            matrix: seedMatrix(extraItemID: stableID),
            knowledgeDocument: knowledgeWithoutStableID
        )
        let knowledgeMissingResult = await knowledgeMissing.service.retryStatusUpdate(referenceID: id)
        XCTAssertEqual(
            knowledgeMissingResult,
            .failed("Verified item missing.")
        )

        let wrongLink = makeReference(id: id, status: .promoted, promotedKnowledgeItemID: "wrong.id")
        let inconsistent = try await makeEnvironment(reference: wrongLink, matrix: seedMatrix(extraItemID: stableID))
        let inconsistentResult = await inconsistent.service.retryStatusUpdate(referenceID: id)
        XCTAssertEqual(
            inconsistentResult,
            .failed("Promoted reference has inconsistent linkage ID.")
        )
    }

    func testCompilePrevalidationAndPersistenceFailuresAreAtomic() async throws {
        let reference = makeReference()
        let draft = confirmedSTAR(from: reference)

        let prevalidation = try await makeEnvironment(reference: reference)
        let prevalidationMatrix = prevalidation.matrixStore.matrix
        let prevalidationDisk = try Data(contentsOf: prevalidation.matrixPersistence.matrixURL)
        prevalidation.matrixStore.prepareKnowledgeReload = { _ in throw TestError.injected }
        guard case .failed = await prevalidation.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected prevalidation failure")
        }
        XCTAssertEqual(prevalidation.matrixStore.matrix, prevalidationMatrix)
        XCTAssertEqual(try Data(contentsOf: prevalidation.matrixPersistence.matrixURL), prevalidationDisk)
        XCTAssertEqual(prevalidation.referenceStore.reference(for: reference.id)?.status, .unverified)

        let persistence = try await makeEnvironment(reference: reference)
        let persistenceMatrix = persistence.matrixStore.matrix
        let persistenceKnowledge = persistence.knowledgeStore.items
        let matrixBytes = try Data(contentsOf: persistence.matrixPersistence.matrixURL)
        let knowledgeBytes = try Data(contentsOf: persistence.matrixPersistence.knowledgeURL)
        persistence.matrixPersistence.replaceItem = { _, _ in throw TestError.injected }
        guard case .failed = await persistence.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected persistence failure")
        }
        XCTAssertEqual(persistence.matrixStore.matrix, persistenceMatrix)
        XCTAssertEqual(persistence.knowledgeStore.items, persistenceKnowledge)
        XCTAssertEqual(try Data(contentsOf: persistence.matrixPersistence.matrixURL), matrixBytes)
        XCTAssertEqual(try Data(contentsOf: persistence.matrixPersistence.knowledgeURL), knowledgeBytes)
        XCTAssertEqual(persistence.referenceStore.reference(for: reference.id)?.status, .unverified)
    }

    func testRetryKeepsCandidateFactIDs() async throws {
        let reference = makeReference()
        let environment = try await makeEnvironment(reference: reference)
        let draft = confirmedSTAR(from: reference)
        let normalReplace = environment.matrixPersistence.replaceItem
        environment.matrixPersistence.replaceItem = { _, _ in throw TestError.injected }

        guard case .failed = await environment.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected first attempt to fail")
        }
        environment.matrixPersistence.replaceItem = normalReplace
        guard case .success = await environment.service.promote(referenceID: reference.id, draft: draft) else {
            return XCTFail("Expected retry to succeed")
        }

        guard case .star(let star) = draft, let expectedIDs = star.candidateFactIDs else {
            return XCTFail("Expected retained candidate IDs")
        }
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        XCTAssertEqual(environment.matrixStore.facts.filter { $0.itemIDs == [stableID] }.map(\.id), expectedIDs)
    }

    func testStatusCleanupRetryOnlyUpdatesReferenceStatus() async throws {
        let reference = makeReference(kind: .answer)
        let environment = try await makeEnvironment(reference: reference)
        await environment.referencePersistence.setSaveError(TestError.injected)
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)

        guard case .statusCleanupNeeded = await environment.service.promote(referenceID: reference.id, draft: confirmedAnswer(from: reference)) else {
            return XCTFail("Expected cleanup-needed result")
        }
        XCTAssertNotNil(environment.matrixStore.runtimeItems.first { $0.id == stableID })
        XCTAssertNotNil(environment.knowledgeStore.index.byID[stableID])
        XCTAssertEqual(environment.referenceStore.reference(for: reference.id)?.status, .unverified)
        let matrixBytes = try Data(contentsOf: environment.matrixPersistence.matrixURL)
        let knowledgeBytes = try Data(contentsOf: environment.matrixPersistence.knowledgeURL)

        await environment.referencePersistence.setSaveError(nil)
        let retryResult = await environment.service.retryStatusUpdate(referenceID: reference.id)
        XCTAssertEqual(retryResult, .success(promotedItemID: stableID))
        XCTAssertEqual(environment.referenceStore.reference(for: reference.id)?.status, .promoted)
        XCTAssertEqual(try Data(contentsOf: environment.matrixPersistence.matrixURL), matrixBytes)
        XCTAssertEqual(try Data(contentsOf: environment.matrixPersistence.knowledgeURL), knowledgeBytes)
        XCTAssertEqual(environment.matrixStore.runtimeItems.filter { $0.id == stableID }.count, 1)
    }

    func testRestartStyleUnverifiedCollisionDoesNotGuessCleanupState() async throws {
        let reference = makeReference()
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        let environment = try await makeEnvironment(reference: reference, matrix: seedMatrix(extraItemID: stableID))
        XCTAssertEqual(
            ReferencePromotionService.linkState(
                for: reference,
                matrix: environment.matrixStore.matrix,
                knowledgeStore: environment.knowledgeStore
            ),
            .unverified
        )
        guard case .failed = await environment.service.promote(referenceID: reference.id, draft: confirmedSTAR(from: reference)) else {
            return XCTFail("Expected collision instead of inferred repair")
        }
        XCTAssertEqual(environment.referenceStore.reference(for: reference.id)?.status, .unverified)
    }

    func testPromotionPreservesBoundariesAndDeletingReferenceLeavesVerifiedTruth() async throws {
        let reference = makeReference(kind: .answer)
        let environment = try await makeEnvironment(reference: reference)
        let boundaryBefore = try XCTUnwrap(environment.matrixStore.facts.first { $0.kind == .boundary })
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)

        _ = await environment.service.promote(referenceID: reference.id, draft: confirmedAnswer(from: reference))
        XCTAssertEqual(environment.matrixStore.facts.first { $0.id == boundaryBefore.id }, boundaryBefore)
        XCTAssertFalse(environment.matrixStore.facts.contains { $0.kind == .boundary && $0.itemIDs.contains(stableID) })

        let deleted = await environment.referenceStore.delete(id: reference.id)
        XCTAssertTrue(deleted)
        XCTAssertNil(environment.referenceStore.reference(for: reference.id))
        XCTAssertNotNil(environment.matrixStore.runtimeItems.first { $0.id == stableID })
        XCTAssertNotNil(environment.knowledgeStore.index.byID[stableID])
    }
}
