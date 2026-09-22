import XCTest
@testable import Stealth

@MainActor
final class UnverifiedReferenceIsolationTests: XCTestCase {
    private let sentinel = "UNVERIFIED_SENTINEL_DO_NOT_GROUND_6A"
    private let confirmed = "CONFIRMED_VERIFIED_REPLACEMENT_6A"

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func seedMatrix() -> EditableMatrixDocument {
        EditableMatrixDocument(
            runtimeItems: [MatrixRuntimeItem(
                id: "inventory.verified",
                title: "Verified Inventory Control",
                category: "inventory",
                questionTypes: [.personalExperience, .factualBackground],
                topics: ["inventory", "cycle counting"],
                aliases: ["stock accuracy"],
                priority: 80
            )],
            facts: [
                MatrixFact(text: "I run regular cycle counts and investigate variances.", kind: .evidence, itemIDs: ["inventory.verified"]),
                MatrixFact(text: "Stock accuracy improved after root-cause reviews.", kind: .outcome, itemIDs: ["inventory.verified"])
            ]
        )
    }

    private func makeReference(id: UUID = UUID(), occurrenceCount: Int = 3) -> UnverifiedReference {
        let profileID = UUID()
        return UnverifiedReference(
            id: id,
            kind: .answer,
            title: "\(sentinel) title",
            originalQuestion: "ORIGINAL_QUESTION_SENTINEL_6A",
            route: ReferenceRoute(primary: .hypothetical),
            referenceAnswer: "\(sentinel) answer",
            sourceKnowledgeItemIDs: ["inventory.verified"],
            profileID: profileID,
            profileName: "\(sentinel) profile",
            company: "\(sentinel) company",
            roleTitle: "\(sentinel) role",
            gapReason: .unsupportedHypothetical,
            occurrenceCount: occurrenceCount,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_001),
            lastSeenAt: Date(timeIntervalSince1970: 1_700_000_002)
        )
    }

    private func makeSTARReference() -> UnverifiedReference {
        UnverifiedReference(
            kind: .star,
            title: "\(sentinel) STAR title",
            originalQuestion: "ORIGINAL_STAR_QUESTION_SENTINEL_6A",
            route: ReferenceRoute(primary: .behavioural),
            referenceAnswer: "\(sentinel) STAR answer",
            star: ReferenceSTAR(
                situation: "\(sentinel) situation",
                task: "\(sentinel) task",
                action: "\(sentinel) action",
                result: "\(sentinel) result"
            ),
            sourceKnowledgeItemIDs: ["inventory.verified"],
            gapReason: .groupedBehaviouralFallback,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_001),
            lastSeenAt: Date(timeIntervalSince1970: 1_700_000_002)
        )
    }

    private func makeRuntime(directory: URL) throws -> (MatrixPersistence, KnowledgeStore, MatrixStore) {
        let persistence = MatrixPersistence(baseDirectory: directory)
        let matrix = seedMatrix()
        try persistence.saveMatrix(matrix)
        try persistence.writeRuntimeKnowledge(MatrixCompiler().compile(matrix))
        let knowledge = KnowledgeStore(fileURL: persistence.knowledgeURL)
        return (persistence, knowledge, MatrixStore(persistence: persistence, knowledgeStore: knowledge))
    }

    private func encoded(_ value: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]), as: UTF8.self)
    }

    func testUnverifiedReferenceNeverEntersVerifiedRuntimeProfileOrLiveRequest() async throws {
        let directory = try temporaryDirectory()
        let referenceURL = directory.appendingPathComponent("references.json")
        let referencePersistence = ReferencePersistence(fileURL: referenceURL)
        let reference = makeReference()
        let referenceStore = ReferenceStore(persistence: referencePersistence, preload: false)
        await referenceStore.load()
        let (_, knowledge, matrixStore) = try makeRuntime(directory: directory.appendingPathComponent("matrix"))
        let knowledgeBeforeReferenceSave = knowledge.items
        let starReference = makeSTARReference()
        let answerSaved = await referenceStore.saveGenerated(reference)
        let starSaved = await referenceStore.saveGenerated(starReference)
        XCTAssertTrue(answerSaved)
        XCTAssertTrue(starSaved)
        XCTAssertEqual(knowledge.items, knowledgeBeforeReferenceSave)

        let restartedReferenceStore = ReferenceStore(
            persistence: ReferencePersistence(fileURL: referenceURL),
            preload: false
        )
        await restartedReferenceStore.load()
        let restartedAnswer = try XCTUnwrap(restartedReferenceStore.reference(for: reference.id))
        XCTAssertEqual(restartedAnswer.id, reference.id)
        XCTAssertEqual(restartedAnswer.status, .unverified)
        XCTAssertEqual(restartedAnswer.referenceAnswer, reference.referenceAnswer)
        XCTAssertEqual(restartedAnswer.occurrenceCount, reference.occurrenceCount)
        XCTAssertEqual(restartedAnswer.profileID, reference.profileID)
        XCTAssertEqual(restartedAnswer.profileName, reference.profileName)
        XCTAssertEqual(restartedAnswer.company, reference.company)
        XCTAssertEqual(restartedAnswer.roleTitle, reference.roleTitle)
        let restartedSTAR = try XCTUnwrap(restartedReferenceStore.reference(for: starReference.id))
        XCTAssertEqual(restartedSTAR.status, .unverified)
        XCTAssertEqual(restartedSTAR.referenceAnswer, starReference.referenceAnswer)
        XCTAssertEqual(restartedSTAR.star, starReference.star)
        XCTAssertEqual(restartedSTAR.occurrenceCount, starReference.occurrenceCount)
        XCTAssertEqual(knowledge.items, knowledgeBeforeReferenceSave)

        let compiled = try MatrixCompiler().compile(matrixStore.matrix)
        let compiledText = String(decoding: try JSONEncoder().encode(compiled), as: UTF8.self)
        XCTAssertFalse(String(describing: knowledge.items).contains(sentinel))
        XCTAssertFalse(String(describing: knowledge.index.byID).contains(sentinel))
        XCTAssertFalse(String(describing: matrixStore.runtimeItems).contains(sentinel))
        XCTAssertFalse(String(describing: matrixStore.facts).contains(sentinel))
        XCTAssertFalse(compiledText.contains(sentinel))

        let question = AssembledQuestion(text: "How do you manage inventory cycle counting?", lineCount: 1, startedAt: nil, endedAt: nil, containsScenarioCue: false)
        let route = QuestionRouter().classify(question.text)
        let retrieved = KnowledgeRetriever(store: knowledge).retrieve(question: question, route: route)
        let prompt = PromptBuilder().buildRequest(question: question, route: route, retrieved: retrieved, recentContext: "", tone: .professional)
        XCTAssertFalse(String(describing: retrieved).contains(sentinel))
        XCTAssertFalse(prompt.instructions.contains(sentinel))
        XCTAssertFalse(prompt.inputText.contains(sentinel))

        let profileDirectory = directory.appendingPathComponent("profiles")
        let profileStore = InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: profileDirectory))
        var profile = InterviewProfile(name: "Inventory role", company: "Acme", roleTitle: "Manager")
        profile.focusItemIDs = ["inventory.verified"]
        XCTAssertTrue(profileStore.saveAndActivate(profile))
        XCTAssertFalse(String(describing: profileStore.runtimeSnapshot()).contains(sentinel))
        XCTAssertFalse(knowledge.items.contains { $0.title.contains(sentinel) })

        let coordinator = AppCoordinator(
            knowledgeStore: knowledge,
            profileStore: profileStore,
            referenceStore: restartedReferenceStore,
            referenceGenerator: FakeReferenceGenerator(),
            interviewPackStore: .isolatedEmpty(),
            sessionStore: SessionStore(baseDirectory: directory.appendingPathComponent("sessions"))
        )
        coordinator.isRunning = true
        coordinator.systemRealtime.debugSetState(.connected)
        var outgoing: [String: Any] = [:]
        coordinator.systemRealtime.debugSendEvent = { outgoing = $0 }
        coordinator.transcript.commit(question.text, speaker: .them)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertFalse(try encoded(outgoing).contains(sentinel))
        coordinator.systemRealtime.disconnect()
    }

    func testConfirmedReplacementPromotesAndSurvivesRestartWithoutOriginalAIText() async throws {
        let directory = try temporaryDirectory()
        let referenceURL = directory.appendingPathComponent("references.json")
        let referencePersistence = ReferencePersistence(fileURL: referenceURL)
        let reference = makeReference()
        try await referencePersistence.save(ReferenceDocument(references: [reference]))
        let referenceStore = ReferenceStore(persistence: referencePersistence, preload: false)
        await referenceStore.load()
        let (matrixPersistence, knowledge, matrixStore) = try makeRuntime(directory: directory.appendingPathComponent("matrix"))
        let service = ReferencePromotionService(referenceStore: referenceStore, matrixStore: matrixStore, knowledgeStore: knowledge)

        guard case .answer(var draft) = ReferenceVerificationDraft.initial(from: reference) else {
            return XCTFail("Expected Answer draft")
        }
        draft.title = "Confirmed inventory response"
        draft.verifiedWording = confirmed
        draft.isConfirmed = true
        let stableID = ReferencePromotionNaming.runtimeItemID(for: reference.id)
        let result = await service.promote(referenceID: reference.id, draft: .answer(draft))
        XCTAssertEqual(result, .success(promotedItemID: stableID))

        let restartedKnowledge = KnowledgeStore(fileURL: matrixPersistence.knowledgeURL)
        let restartedMatrix = MatrixStore(persistence: matrixPersistence, knowledgeStore: restartedKnowledge)
        let restartedReferences = ReferenceStore(persistence: ReferencePersistence(fileURL: referenceURL), preload: false)
        await restartedReferences.load()
        let promoted = try XCTUnwrap(restartedKnowledge.index.byID[stableID])
        XCTAssertEqual(promoted.evidence, [confirmed])
        XCTAssertFalse(String(describing: promoted).contains(sentinel))
        XCTAssertFalse(String(describing: promoted).contains("ORIGINAL_QUESTION_SENTINEL_6A"))
        XCTAssertEqual(restartedMatrix.runtimeItems.filter { $0.id == stableID }.count, 1)
        XCTAssertEqual(restartedMatrix.facts.filter { $0.itemIDs.contains(stableID) }.count, 1)
        XCTAssertEqual(restartedReferences.reference(for: reference.id)?.status, .promoted)
        XCTAssertEqual(restartedReferences.reference(for: reference.id)?.promotedKnowledgeItemID, stableID)

        let question = AssembledQuestion(text: "What would you say about a confirmed inventory response?", lineCount: 1, startedAt: nil, endedAt: nil, containsScenarioCue: true)
        let route = QuestionRouter().classify(question.text)
        let retrieved = KnowledgeRetriever(store: restartedKnowledge).retrieve(question: question, route: route)
        XCTAssertTrue(retrieved.itemIDs.contains(stableID))
        XCTAssertTrue(retrieved.evidence.contains(confirmed))

        let deleted = await restartedReferences.delete(id: reference.id)
        XCTAssertTrue(deleted)
        XCTAssertNotNil(restartedKnowledge.index.byID[stableID])
        XCTAssertTrue(restartedMatrix.runtimeItems.contains { $0.id == stableID })
    }

    func testCorruptReferenceStorageIsReadOnlyAndCannotAffectVerifiedLiveFlow() async throws {
        let directory = try temporaryDirectory()
        let corrupt = Data("{ malformed reference bytes \(sentinel)".utf8)
        let referenceURL = directory.appendingPathComponent("references.json")
        try corrupt.write(to: referenceURL)
        let referenceStore = ReferenceStore(persistence: ReferencePersistence(fileURL: referenceURL), preload: false)
        await referenceStore.load()
        XCTAssertFalse(referenceStore.isWritable)
        XCTAssertNotNil(referenceStore.lastError)

        let (_, knowledge, matrixStore) = try makeRuntime(directory: directory.appendingPathComponent("matrix"))
        let matrixBefore = matrixStore.matrix
        let knowledgeBefore = knowledge.items
        let coordinator = AppCoordinator(
            knowledgeStore: knowledge,
            profileStore: InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: directory.appendingPathComponent("profiles"))),
            referenceStore: referenceStore,
            referenceGenerator: FakeReferenceGenerator(),
            interviewPackStore: .isolatedEmpty(),
            sessionStore: SessionStore(baseDirectory: directory.appendingPathComponent("sessions"))
        )
        coordinator.isRunning = true
        coordinator.systemRealtime.debugSetState(.connected)
        var outgoing: [String: Any] = [:]
        coordinator.systemRealtime.debugSendEvent = { outgoing = $0 }
        coordinator.transcript.commit("How do you manage inventory cycle counting?", speaker: .them)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertFalse(outgoing.isEmpty)
        XCTAssertFalse(try encoded(outgoing).contains(sentinel))
        XCTAssertEqual(knowledge.state, .ready(itemCount: knowledgeBefore.count))
        XCTAssertEqual(knowledge.items, knowledgeBefore)
        XCTAssertEqual(matrixStore.matrix, matrixBefore)

        let saved = await referenceStore.saveGenerated(makeReference())
        XCTAssertFalse(saved)
        XCTAssertFalse(referenceStore.isWritable)
        XCTAssertEqual(try Data(contentsOf: referenceURL), corrupt)
        XCTAssertNil(coordinator.debugReferenceTask)
        XCTAssertEqual(coordinator.referencePresentation, .idle)
        coordinator.systemRealtime.disconnect()
    }
}
