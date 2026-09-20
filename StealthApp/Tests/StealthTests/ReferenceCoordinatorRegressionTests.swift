import XCTest
@testable import Stealth

// MARK: - Test Fakes

final class FakeReferenceGenerator: ReferenceGenerating, @unchecked Sendable {
    private let lock = NSLock()
    private var _generateCallCount = 0
    private var _lastRequest: ReferenceGenerationRequest?
    private var _wasCancelled = false
    private var _ignoreCancellation = false
    private var _resultToReturn: Result<ReferenceGeneratedContent, Error>?
    private var _continuation: CheckedContinuation<ReferenceGeneratedContent, Error>?

    var generateCallCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _generateCallCount
    }

    var lastRequest: ReferenceGenerationRequest? {
        lock.lock()
        defer { lock.unlock() }
        return _lastRequest
    }

    var wasCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _wasCancelled
    }

    func setIgnoreCancellation(_ ignore: Bool) {
        lock.lock()
        defer { lock.unlock() }
        _ignoreCancellation = ignore
    }

    func setResult(_ result: Result<ReferenceGeneratedContent, Error>) {
        lock.lock()
        defer { lock.unlock() }
        _resultToReturn = result
    }

    func waitUntilCalled(targetCount: Int = 1) async {
        while generateCallCount < targetCount {
            await Task.yield()
        }
    }

    func releaseSuspended(with result: Result<ReferenceGeneratedContent, Error>) {
        lock.lock()
        _resultToReturn = result
        let cont = _continuation
        _continuation = nil
        lock.unlock()
        cont?.resume(with: result)
    }

    func generate(_ request: ReferenceGenerationRequest) async throws -> ReferenceGeneratedContent {
        lock.lock()
        _generateCallCount += 1
        _lastRequest = request
        let immediateResult = _resultToReturn
        let ignoreCancellation = _ignoreCancellation
        lock.unlock()

        if let immediateResult {
            return try immediateResult.get()
        }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                if Task.isCancelled && !ignoreCancellation {
                    lock.unlock()
                    continuation.resume(throwing: ReferenceGenerationError.cancelled)
                    return
                }
                if let immediateResult = _resultToReturn {
                    lock.unlock()
                    continuation.resume(with: immediateResult)
                    return
                }
                _continuation = continuation
                lock.unlock()
            }
        } onCancel: {
            lock.lock()
            _wasCancelled = true
            let cont = _continuation
            if !ignoreCancellation {
                _continuation = nil
                lock.unlock()
                cont?.resume(throwing: ReferenceGenerationError.cancelled)
            } else {
                lock.unlock()
            }
        }
    }
}

final class SuspendableReferencePersistence: ReferencePersisting, @unchecked Sendable {
    private let inner: InMemoryReferencePersistence
    private let lock = NSLock()
    private var saveContinuation: CheckedContinuation<Void, Error>?
    private var _saveCallCount = 0
    var suspendSave = false

    init(inner: InMemoryReferencePersistence = InMemoryReferencePersistence()) {
        self.inner = inner
    }

    var saveCallCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _saveCallCount
    }

    func waitUntilSaveCalled() async {
        while saveCallCount == 0 {
            await Task.yield()
        }
    }

    func load() async -> ReferenceLoadResult {
        await inner.load()
    }

    func resumeSave() {
        lock.lock()
        let cont = saveContinuation
        saveContinuation = nil
        lock.unlock()
        cont?.resume()
    }

    func save(_ document: ReferenceDocument) async throws {
        lock.lock()
        _saveCallCount += 1
        let shouldSuspend = suspendSave
        lock.unlock()

        if shouldSuspend {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                lock.lock()
                saveContinuation = cont
                lock.unlock()
            }
        }

        try await inner.save(document)
    }
}

// MARK: - ReferenceCoordinatorRegressionTests

@MainActor
final class ReferenceCoordinatorRegressionTests: XCTestCase {
    private var coordinator: AppCoordinator!
    private var fakePersistence: InMemoryReferencePersistence!
    private var fakeGenerator: FakeReferenceGenerator!
    private var profileDir: URL!

    override func setUpWithError() throws {
        super.setUp()
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        let data = try Data(contentsOf: knowledgeURL)
        let store = KnowledgeStore(jsonData: data)

        profileDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: profileDir, withIntermediateDirectories: true)
        addTeardownBlock { [profileDir] in
            if let profileDir {
                try? FileManager.default.removeItem(at: profileDir)
            }
        }

        let profiles = InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: profileDir))
        fakePersistence = InMemoryReferencePersistence()
        let refStore = ReferenceStore(persistence: fakePersistence, preload: false)
        fakeGenerator = FakeReferenceGenerator()

        coordinator = AppCoordinator(
            knowledgeStore: store,
            profileStore: profiles,
            referenceStore: refStore,
            referenceGenerator: fakeGenerator
        )
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true
    }

    private func awaitReferenceTask() async {
        _ = await coordinator.debugReferenceTask?.result
        // Yield to allow any subsequent Task hopping to MainActor to settle
        await Task.yield()
    }

    // MARK: - Section 18: Live Success / Failure

    func testSuccessfulEligibleLiveGeneratesAndSavesReference() async throws {
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Handling dock industrial relations",
            referenceAnswer: "I mediated the situation by establishing open communication with union reps.",
            star: ReferenceSTAR(
                situation: "Port dispute threatened operations",
                task: "Maintain safety and de-escalate",
                action: "Convened daily alignment sessions with shift stewards",
                result: "Zero lost-time incidents and avoided walkouts"
            )
        )))

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)
        let questionID = coordinator.transcript.lines.last?.id

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

        coordinator.debugSimulateSuggestionDelta("In that scenario, I worked closely with shift leadership.")
        coordinator.debugSimulateSuggestionDone()

        // Normal live state is committed
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, questionID)
        XCTAssertFalse(coordinator.debugHasPendingReferenceContext)

        await awaitReferenceTask()

        // Verify generator called once
        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        XCTAssertEqual(fakeGenerator.lastRequest?.originalQuestion, question)
        XCTAssertEqual(fakeGenerator.lastRequest?.kind, .star)
        XCTAssertEqual(fakeGenerator.lastRequest?.gapReason, .groupedBehaviouralFallback)

        // Verify Reference saved in store
        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        let saved = try XCTUnwrap(coordinator.referenceStore.references.first)
        XCTAssertEqual(saved.title, "Handling dock industrial relations")
        XCTAssertEqual(saved.status, .unverified)
        XCTAssertEqual(saved.kind, .star)
        XCTAssertEqual(saved.originalQuestion, question)
        XCTAssertNotNil(saved.star)

        // Verify presentation state
        XCTAssertEqual(coordinator.referencePresentation, .saved(attemptID: fakeGenerator.lastRequest!.attemptID, referenceID: saved.id))
    }

    func testFailedLiveResponseDoesNotGenerateReferenceAndClearsSnapshot() async {
        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

        // Error during streaming
        coordinator.debugSimulateSuggestionDelta("Partial start...")
        coordinator.debugSimulateSuggestionError("Server connection dropped")

        XCTAssertFalse(coordinator.debugHasPendingReferenceContext)
        XCTAssertEqual(fakeGenerator.generateCallCount, 0)
        XCTAssertEqual(coordinator.referenceStore.references.count, 0)
        XCTAssertEqual(coordinator.referencePresentation, .idle)

        // Question remains retryable
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)
    }

    func testEmptyLiveCompletionDoesNotGenerateReference() async {
        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

        // Suggestion finishes with whitespace only
        coordinator.debugSimulateSuggestionDelta("   \n\t  ")
        coordinator.debugSimulateSuggestionDone()

        XCTAssertFalse(coordinator.debugHasPendingReferenceContext)
        XCTAssertEqual(fakeGenerator.generateCallCount, 0)
        XCTAssertEqual(coordinator.referenceStore.references.count, 0)
        XCTAssertEqual(coordinator.referencePresentation, .idle)
    }

    func testRetryAfterFailureGeneratesAtMostOneReference() async throws {
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Dock IR dispute",
            referenceAnswer: "I resolved it through dialogue.",
            star: ReferenceSTAR(
                situation: "Dispute",
                task: "De-escalate",
                action: "Talked",
                result: "Resolved"
            )
        )))

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)

        // Attempt 1: fails
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionError("Timeout")
        XCTAssertEqual(fakeGenerator.generateCallCount, 0)
        XCTAssertEqual(coordinator.referenceStore.references.count, 0)

        // Attempt 2 on same question: succeeds
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("I negotiated directly with the union delegate.")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        XCTAssertEqual(coordinator.referenceStore.references.first?.occurrenceCount, 1)
    }

    // MARK: - Section 19: Frozen Live State

    func testFrozenLiveStateUnaffectedByReferenceSuccessFailureOrCancel() async throws {
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "IR dispute",
            referenceAnswer: "Handled IR successfully.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)
        let qID = coordinator.transcript.lines.last?.id

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live answer for interviewer.")
        coordinator.debugSimulateSuggestionDone()

        // Capture live state immediately after live completion
        let frozenConsumedID = coordinator.debugLastConsumedThemLineID
        let frozenConsumedAt = coordinator.debugLastConsumedThemAt
        let frozenPendingDisp = coordinator.debugPendingRetrievalDisposition
        let frozenPrevContext = coordinator.debugPreviousRetrievalContext
        let frozenSuggestionText = coordinator.suggestion.text
        let frozenSuggestionMode = coordinator.suggestion.mode
        let frozenSuggestionError = coordinator.suggestion.error
        let frozenSuggestionIsLoading = coordinator.suggestion.isLoading

        XCTAssertEqual(frozenConsumedID, qID)
        XCTAssertEqual(frozenSuggestionText, "Live answer for interviewer.")
        XCTAssertFalse(frozenSuggestionIsLoading)

        // Wait for Reference generation to succeed
        await awaitReferenceTask()

        // Assert all live states are strictly frozen
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, frozenConsumedID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, frozenConsumedAt)
        XCTAssertEqual(coordinator.debugPendingRetrievalDisposition, frozenPendingDisp)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext, frozenPrevContext)
        XCTAssertEqual(coordinator.suggestion.text, frozenSuggestionText)
        XCTAssertEqual(coordinator.suggestion.mode, frozenSuggestionMode)
        XCTAssertEqual(coordinator.suggestion.error, frozenSuggestionError)
        XCTAssertEqual(coordinator.suggestion.isLoading, frozenSuggestionIsLoading)
    }

    // MARK: - Section 20: Concurrency / Priority

    func testSuspendedReferenceDoesNotBlockNewLiveReply() async throws {
        // fakeGenerator has no result set, so it suspends indefinitely
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 live answer.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()

        // Q1 reference is suspended in .preparing
        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        if case .preparing = coordinator.referencePresentation {
            // expected
        } else {
            XCTFail("Expected .preparing, got \(coordinator.referencePresentation)")
        }

        // Q2 arrives
        let q2 = "What ERP systems have you worked with?"
        coordinator.transcript.commit(q2, speaker: .them)

        // Press Reply for Q2 — must proceed immediately without awaiting Q1 reference
        coordinator.requestSuggestion(mode: .reply)

        // Assert Q1 generator was cancelled
        XCTAssertTrue(fakeGenerator.wasCancelled)
        // Assert Q2 live reply is loading and overlay presentation was cleared
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertEqual(coordinator.suggestion.mode, .reply)
        XCTAssertEqual(coordinator.referencePresentation, .idle)
    }

    func testNewInterviewerSpeechAloneDoesNotCancelActiveReference() async {
        // fakeGenerator suspends indefinitely
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 answer.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()

        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        XCTAssertFalse(fakeGenerator.wasCancelled)

        // Interviewer starts speaking new words
        coordinator.transcript.appendDelta("And also ", speaker: .them)
        XCTAssertFalse(fakeGenerator.wasCancelled)

        // Completed interviewer line arrives
        coordinator.transcript.commit("Can you add more details?", speaker: .them)
        XCTAssertFalse(fakeGenerator.wasCancelled)

        if case .preparing = coordinator.referencePresentation {
            // still preparing
        } else {
            XCTFail("Expected .preparing, got \(coordinator.referencePresentation)")
        }
    }

    func testNewAcceptedRecapOrFollowUpPreemptsActiveReference() async {
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 answer.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()

        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        XCTAssertFalse(fakeGenerator.wasCancelled)

        // User triggers Recap
        coordinator.requestSuggestion(mode: .recap)

        // Reference generation was immediately cancelled without awaiting
        XCTAssertTrue(fakeGenerator.wasCancelled)
        XCTAssertEqual(coordinator.referencePresentation, .idle)
        XCTAssertEqual(coordinator.suggestion.mode, .recap)
        XCTAssertTrue(coordinator.suggestion.isLoading)
    }

    func testNoNewQuestionReplyDoesNotCancelActiveReference() async {
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 answer.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()

        XCTAssertEqual(fakeGenerator.generateCallCount, 1)
        XCTAssertFalse(fakeGenerator.wasCancelled)

        // User presses Reply without any new question
        coordinator.requestSuggestion(mode: .reply)

        XCTAssertEqual(coordinator.statusMessage, "No new interviewer question detected yet.")
        // Reference remains running
        XCTAssertFalse(fakeGenerator.wasCancelled)
        if case .preparing = coordinator.referencePresentation {
            // expected
        } else {
            XCTFail("Expected .preparing, got \(coordinator.referencePresentation)")
        }
    }

    // MARK: - Section 21: Stale Completion Protection

    func testGeneratorIgnoresCancellationAndCompletesLateWithoutMutatingOverlay() async {
        fakeGenerator.setIgnoreCancellation(true)

        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 answer.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()
        XCTAssertEqual(fakeGenerator.generateCallCount, 1)

        // New accepted action preempts Q1 reference
        coordinator.transcript.commit("What was your role?", speaker: .them)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(fakeGenerator.wasCancelled)
        XCTAssertEqual(coordinator.referencePresentation, .idle)

        // Old generator finishes late
        fakeGenerator.releaseSuspended(with: .success(ReferenceGeneratedContent(
            title: "Late Title",
            referenceAnswer: "Late answer.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        await awaitReferenceTask()

        // Assert overlay was NOT overwritten by late Q1 output
        XCTAssertEqual(coordinator.referencePresentation, .idle)
        XCTAssertEqual(coordinator.referenceStore.references.count, 0)
    }

    func testAdmittedPersistenceMayFinishWithoutOverwritingNewerOverlay() async throws {
        let suspendablePersistence = SuspendableReferencePersistence(inner: fakePersistence)
        let refStore = ReferenceStore(persistence: suspendablePersistence, preload: false)
        coordinator = AppCoordinator(
            knowledgeStore: coordinator.knowledgeStore,
            profileStore: coordinator.profileStore,
            referenceStore: refStore,
            referenceGenerator: fakeGenerator
        )
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true

        suspendablePersistence.suspendSave = true
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Admitted Title",
            referenceAnswer: "Admitted answer.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 answer.")
        coordinator.debugSimulateSuggestionDone()

        // Wait until save is called and suspended
        await suspendablePersistence.waitUntilSaveCalled()
        let oldTask = coordinator.debugReferenceTask

        // While save is in flight, start a new accepted live action
        coordinator.transcript.commit("Tell me about a time you resolved conflict.", speaker: .them)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.referencePresentation, .idle)

        // Now release the old suspended save
        suspendablePersistence.resumeSave()
        _ = await oldTask?.result
        while coordinator.referenceStore.references.isEmpty {
            await Task.yield()
        }

        // Old record was saved into store with original question
        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        XCTAssertEqual(coordinator.referenceStore.references.first?.originalQuestion, q1)

        // But overlay was NOT overwritten with old record!
        XCTAssertEqual(coordinator.referencePresentation, .idle)
    }

    // MARK: - Section 22: Newer Completed Line Suppression

    func testNewerCompletedInterviewerLineBeforeOldLiveCompletionSuppressesReference() async {
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 streaming answer...")

        // Interviewer asks Q2 BEFORE Q1 completes!
        let q2 = "What was the specific outcome?"
        coordinator.transcript.commit(q2, speaker: .them)

        // Q1 Live finishes successfully with non-empty text
        coordinator.debugSimulateSuggestionDone()

        // Q1 live markers are properly committed
        XCTAssertNotNil(coordinator.debugLastConsumedThemLineID)
        // Q2 is still unconsumed in transcript
        let unconsumed = QuestionAssembler.unconsumedLines(
            from: coordinator.transcript.lines,
            lastConsumedID: coordinator.debugLastConsumedThemLineID,
            lastConsumedAt: coordinator.debugLastConsumedThemAt
        )
        XCTAssertTrue(unconsumed.contains(where: { $0.content == q2 }))

        // But Q1 Reference generation was SUPPRESSED!
        XCTAssertEqual(fakeGenerator.generateCallCount, 0)
        XCTAssertEqual(coordinator.referenceStore.references.count, 0)
        XCTAssertEqual(coordinator.referencePresentation, .idle)
    }

    // MARK: - Section 23: Profile Snapshot Semantics

    func testProfileSnapshotPreservedWhenProfileSwitchesDuringGeneration() async throws {
        let profileA = InterviewProfile(name: "Profile Alpha", company: "Company A", roleTitle: "Role A")
        let profileB = InterviewProfile(name: "Profile Beta", company: "Company B", roleTitle: "Role B")
        coordinator.profileStore.save(profileA)
        coordinator.profileStore.save(profileB)
        coordinator.profileStore.activate(profileA.id)

        let q = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Answer under Profile A.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGenerator.waitUntilCalled()

        // Switch to Profile B while reference generation is suspended
        coordinator.profileStore.activate(profileB.id)

        // Now release generator
        fakeGenerator.releaseSuspended(with: .success(ReferenceGeneratedContent(
            title: "Profile A IR",
            referenceAnswer: "Profile A answer.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        await awaitReferenceTask()

        // Saved reference must retain Profile A metadata
        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        let saved = try XCTUnwrap(coordinator.referenceStore.references.first)
        XCTAssertEqual(saved.profileID, profileA.id)
        XCTAssertEqual(saved.profileName, "Profile Alpha")
        XCTAssertEqual(saved.company, "Company A")
        XCTAssertEqual(saved.roleTitle, "Role A")
    }

    func testNoActiveProfileLeavesReferenceProfileMetadataNil() async throws {
        coordinator.profileStore.activate(nil)

        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "No Profile Title",
            referenceAnswer: "No profile answer.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let q = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("No profile live answer.")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        let saved = try XCTUnwrap(coordinator.referenceStore.references.first)
        XCTAssertNil(saved.profileID)
        XCTAssertNil(saved.profileName)
        XCTAssertNil(saved.company)
        XCTAssertNil(saved.roleTitle)
    }

    // MARK: - Section 24: Overlay / Presentation Transitions & Dedupe Winner

    func testPresentationTransitionsAndDedupeWinnerResolution() async throws {
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Title 1",
            referenceAnswer: "Answer 1",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let q = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q, speaker: .them)

        // 1. Initial trigger -> preparing -> saved
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live 1")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        let firstRecord = try XCTUnwrap(coordinator.referenceStore.references.first)
        let firstID = firstRecord.id
        XCTAssertEqual(firstRecord.occurrenceCount, 1)
        XCTAssertEqual(coordinator.referencePresentation, .saved(attemptID: fakeGenerator.lastRequest!.attemptID, referenceID: firstID))

        // 2. Second trigger on exact same question (simulate duplicate arrival after marker reset)
        coordinator.resetConsumedMarker()
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live 2")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        // Dedupe winner remains firstID, occurrenceCount incremented
        XCTAssertEqual(coordinator.referenceStore.references.count, 1)
        let dedupeRecord = try XCTUnwrap(coordinator.referenceStore.references.first)
        XCTAssertEqual(dedupeRecord.id, firstID)
        XCTAssertEqual(dedupeRecord.occurrenceCount, 2)
        // Presentation must resolve the existing winner ID!
        XCTAssertEqual(coordinator.referencePresentation, .saved(attemptID: fakeGenerator.lastRequest!.attemptID, referenceID: firstID))

        // 3. Failed reference generation sets .failed
        coordinator.resetConsumedMarker()
        fakeGenerator.setResult(.failure(ReferenceGenerationError.timeout))
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live 3")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        if case .failed(_, let message) = coordinator.referencePresentation {
            XCTAssertTrue(message.contains("timed out"))
        } else {
            XCTFail("Expected .failed, got \(coordinator.referencePresentation)")
        }
    }

    // MARK: - Phase 3 Hardening: Promoted Overlay & Detail Semantics

    func testPromotedReferenceOverlayAndDetailSemantics() async throws {
        // 1. Pure helper semantics
        XCTAssertEqual(OverlayView.savedHeaderTitle(for: ReferenceStatus.unverified), "Reference saved · Unverified")
        XCTAssertEqual(OverlayView.savedHeaderTitle(for: ReferenceStatus.promoted), "Reference already promoted")
        XCTAssertEqual(OverlayView.savedHeaderTitle(for: nil as ReferenceStatus?), "Reference saved · Unverified")

        let unverifiedBanner = ReferenceDetailView.bannerText(for: .unverified)
        XCTAssertEqual(unverifiedBanner, "UNVERIFIED — AI-generated from verified background — for preparation only")

        let promotedBanner = ReferenceDetailView.bannerText(for: .promoted)
        XCTAssertTrue(promotedBanner.contains("A verified edited version exists in Knowledge."))
        XCTAssertTrue(promotedBanner.contains("This view shows the original AI-generated reference draft."))
        XCTAssertFalse(promotedBanner.contains("VERIFIED — AI-generated"))
        XCTAssertFalse(promotedBanner.hasPrefix("VERIFIED"))

        // 2. Integration with ReferenceStore dedupe
        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let promotedRef = UnverifiedReference(
            id: UUID(),
            status: .promoted,
            kind: .star,
            title: "Promoted Dock IR Reference",
            originalQuestion: question,
            associatedQuestions: [],
            route: ReferenceRoute(primary: .behavioural),
            referenceAnswer: "Original AI draft for promoted question.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R"),
            sourceKnowledgeItemIDs: [],
            sourceBoundaryItemIDs: [],
            profileID: nil,
            profileName: nil,
            company: nil,
            roleTitle: nil,
            gapReason: .groupedBehaviouralFallback,
            occurrenceCount: 1,
            createdAt: now,
            updatedAt: now,
            lastSeenAt: now,
            promotedKnowledgeItemID: UUID().uuidString
        )
        let savedToStore = await coordinator.referenceStore.saveGenerated(promotedRef)
        XCTAssertTrue(savedToStore)

        // 3. New Live request for the exact same question
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Newer Title",
            referenceAnswer: "Newer Draft",
            star: ReferenceSTAR(situation: "S2", task: "T2", action: "A2", result: "R2")
        )))

        coordinator.transcript.commit(question, speaker: .them)
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live response.")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        // Verify dedupe winner is the promotedRef.id
        XCTAssertEqual(coordinator.referencePresentation, .saved(attemptID: fakeGenerator.lastRequest!.attemptID, referenceID: promotedRef.id))

        // Retrieve the resolved reference from the store
        let resolved = try XCTUnwrap(coordinator.referenceStore.reference(for: promotedRef.id))
        XCTAssertEqual(resolved.status, .promoted)
        XCTAssertEqual(resolved.occurrenceCount, 2)

        // OverlayView header derives "Reference already promoted"
        let header = OverlayView.savedHeaderTitle(for: resolved.status)
        XCTAssertEqual(header, "Reference already promoted")

        // Detail view banner derives promoted wording
        let banner = ReferenceDetailView.bannerText(for: resolved.status)
        XCTAssertTrue(banner.contains("A verified edited version exists in Knowledge."))
        XCTAssertTrue(banner.contains("This view shows the original AI-generated reference draft."))
        XCTAssertFalse(banner.contains("VERIFIED — AI-generated"))
    }

    // MARK: - Phase 3 Hardening: Production Realtime Failure Regressions

    func testProductionRealtimeFailuresForEligibleQuestion() async throws {
        coordinator.debugDisableRealtimeSend = false
        let client = coordinator.systemRealtime
        client.debugSetState(.connected)
        var outgoing: [String: Any] = [:]
        client.debugSendEvent = { outgoing = $0 }
        defer { client.disconnect() }

        func emit(_ event: [String: Any]) throws {
            client.handleEvent(String(decoding: try JSONSerialization.data(withJSONObject: event), as: UTF8.self))
        }

        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Resolved Title",
            referenceAnswer: "Resolved Answer",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."

        for status in ["failed", "cancelled", "incomplete"] {
            let initialCallCount = fakeGenerator.generateCallCount
            // Fresh state for each iteration
            coordinator.transcript.clear()
            coordinator.resetConsumedMarker()
            coordinator.transcript.commit(question, speaker: .them)
            let questionID = coordinator.transcript.lines.last?.id

            coordinator.requestSuggestion(mode: .reply)
            XCTAssertTrue(coordinator.suggestion.isLoading)
            XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

            let request = try XCTUnwrap(outgoing["response"] as? [String: Any])
            let metadata = try XCTUnwrap(request["metadata"] as? [String: String])
            let responseObj: [String: Any] = ["id": "resp-\(status)", "status": status, "metadata": metadata]
            try emit(["type": "response.created", "response": responseObj])
            try emit(["type": "response.output_text.delta", "response_id": "resp-\(status)", "delta": "Partial output."])
            try emit(["type": "response.done", "response": responseObj])

            // Assert failure handling
            XCTAssertFalse(coordinator.suggestion.isLoading)
            XCTAssertFalse(coordinator.debugHasPendingReferenceContext)
            XCTAssertEqual(fakeGenerator.generateCallCount, initialCallCount)
            XCTAssertTrue(coordinator.referenceStore.references.isEmpty)
            XCTAssertNil(coordinator.debugLastConsumedThemLineID)
            XCTAssertEqual(coordinator.referencePresentation, .idle)

            // Assert question remains retryable
            coordinator.requestSuggestion(mode: .reply)
            XCTAssertTrue(coordinator.suggestion.isLoading)
            XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

            // Complete the retry to prove successful recovery through production callbacks
            let retryReq = try XCTUnwrap(outgoing["response"] as? [String: Any])
            let retryMeta = try XCTUnwrap(retryReq["metadata"] as? [String: String])
            let retryResp: [String: Any] = ["id": "retry-\(status)", "status": "completed", "metadata": retryMeta]
            try emit(["type": "response.created", "response": retryResp])
            try emit(["type": "response.output_text.delta", "response_id": "retry-\(status)", "delta": "Retry completed answer."])
            try emit(["type": "response.done", "response": retryResp])

            XCTAssertFalse(coordinator.suggestion.isLoading)
            XCTAssertEqual(coordinator.debugLastConsumedThemLineID, questionID)

            await awaitReferenceTask()
            XCTAssertEqual(coordinator.referenceStore.references.count, 1)

            // Clean up store for next loop iteration
            if let savedRef = coordinator.referenceStore.references.first {
                _ = await coordinator.referenceStore.delete(id: savedRef.id)
            }
        }
    }

    func testProductionRealtimeTransportFailureForEligibleQuestion() throws {
        coordinator.debugDisableRealtimeSend = false
        let client = coordinator.systemRealtime
        client.debugSetState(.connected)
        var outgoing: [String: Any] = [:]
        client.debugSendEvent = { outgoing = $0 }
        defer { client.disconnect() }

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)

        // Simulate transport connection drop
        client.debugFailConnection()

        XCTAssertFalse(coordinator.suggestion.isLoading)
        XCTAssertFalse(coordinator.debugHasPendingReferenceContext)
        XCTAssertEqual(fakeGenerator.generateCallCount, 0)
        XCTAssertTrue(coordinator.referenceStore.references.isEmpty)
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertEqual(coordinator.referencePresentation, .idle)

        // Question remains retryable once reconnected
        client.debugSetState(.connected)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
    }

    // MARK: - Phase 3 Hardening: Frozen Live State on Reference Failure

    func testFrozenLiveStateWhenReferenceGenerationFails() async throws {
        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)
        let qID = coordinator.transcript.lines.last?.id

        fakeGenerator.setResult(.failure(ReferenceGenerationError.timeout))

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)
        let attemptID = try XCTUnwrap(coordinator.debugPendingReferenceAttemptID)

        coordinator.debugSimulateSuggestionDelta("Live response negotiating settlement.")
        coordinator.debugSimulateSuggestionDone()

        // Capture live state immediately after live success
        let frozenConsumedID = coordinator.debugLastConsumedThemLineID
        let frozenConsumedAt = coordinator.debugLastConsumedThemAt
        let frozenPendingDisp = coordinator.debugPendingRetrievalDisposition
        let frozenPrevContext = coordinator.debugPreviousRetrievalContext
        let frozenSuggestionText = coordinator.suggestion.text
        let frozenSuggestionMode = coordinator.suggestion.mode
        let frozenSuggestionError = coordinator.suggestion.error
        let frozenSuggestionIsLoading = coordinator.suggestion.isLoading
        let frozenStatusMessage = coordinator.statusMessage

        XCTAssertEqual(frozenConsumedID, qID)
        XCTAssertEqual(frozenSuggestionText, "Live response negotiating settlement.")
        XCTAssertFalse(frozenSuggestionIsLoading)

        // Wait for Reference generation to fail and settle
        await awaitReferenceTask()

        // Assert all live fields remain strictly frozen
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, frozenConsumedID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, frozenConsumedAt)
        XCTAssertEqual(coordinator.debugPendingRetrievalDisposition, frozenPendingDisp)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext, frozenPrevContext)
        XCTAssertEqual(coordinator.suggestion.text, frozenSuggestionText)
        XCTAssertEqual(coordinator.suggestion.mode, frozenSuggestionMode)
        XCTAssertEqual(coordinator.suggestion.error, frozenSuggestionError)
        XCTAssertEqual(coordinator.suggestion.isLoading, frozenSuggestionIsLoading)
        XCTAssertEqual(coordinator.statusMessage, frozenStatusMessage)

        // Only referencePresentation changed to .failed
        XCTAssertEqual(
            coordinator.referencePresentation,
            .failed(attemptID: attemptID, message: ReferenceGenerationError.timeout.localizedDescription)
        )

        // Terminal bookkeeping was safely cleared
        XCTAssertNil(coordinator.debugReferenceTask)
        XCTAssertNil(coordinator.debugActiveReferenceJobID)
    }

    // MARK: - Phase 3 Hardening: Frozen Live State on Reference Cancellation / Preemption

    func testFrozenLiveStateWhenReferenceIsCancelledOrPreempted() async throws {
        let q1 = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(q1, speaker: .them)
        let q1ID = coordinator.transcript.lines.last?.id

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 live answer.")
        coordinator.debugSimulateSuggestionDone()

        // Reference generator suspends by default
        await fakeGenerator.waitUntilCalled()

        // Capture Q1 completed Live state while Reference is suspended in background
        let q1ConsumedID = coordinator.debugLastConsumedThemLineID
        let q1ConsumedAt = coordinator.debugLastConsumedThemAt
        let q1Context = coordinator.debugPreviousRetrievalContext
        let q1Text = coordinator.suggestion.text
        let q1Mode = coordinator.suggestion.mode
        let q1Error = coordinator.suggestion.error
        let q1IsLoading = coordinator.suggestion.isLoading

        XCTAssertEqual(q1ConsumedID, q1ID)
        XCTAssertEqual(q1Text, "Q1 live answer.")
        XCTAssertFalse(q1IsLoading)
        if case .preparing = coordinator.referencePresentation {
            // expected
        } else {
            XCTFail("Expected .preparing, got \(coordinator.referencePresentation)")
        }

        // Test direct cancellation: only Reference-owned state changes
        coordinator.debugCancelActiveReferenceJob(clearPresentation: true)

        XCTAssertEqual(coordinator.referencePresentation, .idle)
        XCTAssertNil(coordinator.debugReferenceTask)
        XCTAssertNil(coordinator.debugActiveReferenceJobID)
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, q1ConsumedID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, q1ConsumedAt)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext, q1Context)
        XCTAssertEqual(coordinator.suggestion.text, q1Text)
        XCTAssertEqual(coordinator.suggestion.mode, q1Mode)
        XCTAssertEqual(coordinator.suggestion.error, q1Error)
        XCTAssertEqual(coordinator.suggestion.isLoading, q1IsLoading)

        // Late completion from suspended generator cannot alter Live state or overlay
        fakeGenerator.releaseSuspended(with: .success(ReferenceGeneratedContent(
            title: "Late Q1",
            referenceAnswer: "Late Answer",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))
        await Task.yield()

        XCTAssertEqual(coordinator.referencePresentation, .idle)
        XCTAssertEqual(coordinator.suggestion.text, q1Text)
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, q1ConsumedID)
        XCTAssertTrue(coordinator.referenceStore.references.isEmpty)

        // Now test Q2 preemption flow:
        // Set generator to suspend again on next call
        let fakeGen2 = FakeReferenceGenerator()
        coordinator = AppCoordinator(
            knowledgeStore: coordinator.knowledgeStore,
            profileStore: coordinator.profileStore,
            referenceStore: coordinator.referenceStore,
            referenceGenerator: fakeGen2
        )
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true

        coordinator.transcript.commit(q1, speaker: .them)
        let q1SecondID = coordinator.transcript.lines.last?.id
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Q1 live answer again.")
        coordinator.debugSimulateSuggestionDone()

        await fakeGen2.waitUntilCalled()
        let q1CommittedContext = coordinator.debugPreviousRetrievalContext

        // Q2 arrives
        let q2 = "Tell me about another challenging project."
        coordinator.transcript.commit(q2, speaker: .them)

        // Accepted Q2 reply preempts Q1 Reference without awaiting
        coordinator.requestSuggestion(mode: .reply)

        // Reference presentation reset to idle immediately
        XCTAssertEqual(coordinator.referencePresentation, .idle)

        // Committed Q1 consumed marker was preserved until Q2 completes
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, q1SecondID)

        // Q1 committed retrieval context was available for Q2 routing
        XCTAssertNotNil(q1CommittedContext)

        // Suggestion was begun for Q2, never corrupted by reference cancellation
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertEqual(coordinator.suggestion.text, "")
    }

    // MARK: - Phase 3 Hardening: Terminal Bookkeeping Cleanup

    func testTerminalReferenceBookkeepingClearedOnCompletion() async throws {
        fakeGenerator.setResult(.success(ReferenceGeneratedContent(
            title: "Dock Dispute",
            referenceAnswer: "Resolved dock dispute.",
            star: ReferenceSTAR(situation: "S", task: "T", action: "A", result: "R")
        )))

        let question = "Tell me about a time you handled an industrial relations dispute on the docks."
        coordinator.transcript.commit(question, speaker: .them)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("Live reply.")
        coordinator.debugSimulateSuggestionDone()

        await awaitReferenceTask()

        // Terminal success clears task and activeJobID
        XCTAssertNil(coordinator.debugReferenceTask)
        XCTAssertNil(coordinator.debugActiveReferenceJobID)
        if case .saved = coordinator.referencePresentation {
            // expected
        } else {
            XCTFail("Expected .saved, got \(coordinator.referencePresentation)")
        }
    }
}
