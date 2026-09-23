import XCTest
@testable import Stealth

/// Pack-First live Reply routing through the real AppCoordinator (Realtime send disabled).
@MainActor
final class InterviewPackCoordinatorTests: XCTestCase {
    private var directory: URL!
    private var knowledge: KnowledgeStore!
    private var references: ReferenceStore!
    private var packs: InterviewPackStore!
    private var generator: FakeReferenceGenerator!
    private var coordinator: AppCoordinator!
    private var pack: InterviewPack!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("PackCoordinator-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let appDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        knowledge = KnowledgeStore(jsonData: try Data(contentsOf: appDir.appendingPathComponent("Resources/Knowledge/knowledge.json")))
        references = ReferenceStore(persistence: InMemoryReferencePersistence(), preload: false)
        packs = InterviewPackStore(persistence: InterviewPackPersistence(baseDirectory: directory.appendingPathComponent("packs")))
        generator = FakeReferenceGenerator()
        pack = try importPack(InterviewPackRetrievalFixture.markdown, name: "pack.md")
        try packs.activate(packID: pack.id)
        coordinator = makeCoordinator(packs: packs)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeCoordinator(packs: InterviewPackStore) -> AppCoordinator {
        // Isolated from the real ~/Library/Application Support/Stealth/sessions/ History path.
        let sessionStore = SessionStore(baseDirectory: directory.appendingPathComponent("sessions-\(UUID().uuidString)"))
        let coordinator = AppCoordinator(knowledgeStore: knowledge, referenceStore: references,
                                         referenceGenerator: generator, interviewPackStore: packs, sessionStore: sessionStore)
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true
        return coordinator
    }

    @discardableResult
    private func importPack(_ markdown: String, name: String) throws -> InterviewPack {
        let url = directory.appendingPathComponent(name)
        try Data(markdown.utf8).write(to: url)
        try packs.importMarkdown(url: url)
        return try XCTUnwrap(packs.packs.first { $0.sourceFileName == name })
    }

    /// Commits `text` as a new interviewer line and presses Reply.
    @discardableResult
    private func ask(_ text: String, on coordinator: AppCoordinator? = nil, now: Date = Date()) -> AnswerRequest? {
        let target = coordinator ?? self.coordinator!
        target.debugLastAnswerRequest = nil
        target.transcript.commit(text, speaker: .them, now: now)
        target.requestSuggestion(mode: .reply)
        return target.debugLastAnswerRequest
    }

    private func complete(_ answer: String = "Spoken answer.") {
        coordinator.debugSimulateSuggestionDelta(answer)
        coordinator.debugSimulateSuggestionDone()
    }

    private func matrixEvidence(_ id: String) -> [String] {
        knowledge.index.byID[id]?.evidence ?? []
    }

    // MARK: - No active pack

    func testNoActivePackKeepsLegacyPathByteForByte() throws {
        try packs.deactivate()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let legacy = makeCoordinator(packs: .isolatedEmpty())
        let withInactivePack = ask("What ERP systems have you used?", now: now)
        let baseline = ask("What ERP systems have you used?", on: legacy, now: now)

        XCTAssertEqual(withInactivePack?.inputText, baseline?.inputText)
        XCTAssertEqual(withInactivePack?.instructions, baseline?.instructions)
        XCTAssertEqual(withInactivePack?.retrievedItemIDs, baseline?.retrievedItemIDs)
        XCTAssertTrue(withInactivePack?.inputText.contains("QUESTION ROUTE") ?? false)
        XCTAssertEqual(coordinator.suggestion.source, .none)
        XCTAssertNil(coordinator.suggestion.source.badge)
    }

    // MARK: - Pack exact

    func testQuestionHitAnswersFromPreparedBlockOnly() throws {
        let request = try XCTUnwrap(ask("What ERP systems have you used? What about SAP?"))
        let input = request.inputText

        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder: daily ERP and WMS use, no direct SAP."))
        XCTAssertTrue(input.contains("- Do not claim direct SAP experience."), "pack Do Not Overclaim")
        XCTAssertTrue(input.contains("- No hands-on SAP experience."), "VERIFIED no-direct-SAP hard boundary")
        XCTAssertEqual(request.retrievedItemIDs, [])
        for section in ["VERIFIED EVIDENCE", "PRIMARY VERIFIED EXAMPLE", "CANDIDATE", "ACTIVE INTERVIEW ROLE"] {
            XCTAssertFalse(input.contains(section), section)
        }
        for line in matrixEvidence("erp.systems.core") + matrixEvidence("warehouse.safety-priorities") {
            XCTAssertFalse(input.contains(line), "Matrix story leaked: \(line)")
        }
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q13"))
    }

    func testLinkedStarSupportIsPrimaryEvidenceOnly() throws {
        let input = try XCTUnwrap(ask("Tell us about putting safety first.")).inputText
        XCTAssertTrue(input.contains("TITLE: Dock Safety Under Competing Priorities"))
        XCTAssertFalse(input.contains("Short-Staffed Peak Week"), "Backup STAR 3 must not be attached")
    }

    // MARK: - Broad fallback

    func testBroadQuestionFallsBackToBroadBlock() throws {
        let input = try XCTUnwrap(ask("Tell me about a challenge you faced.")).inputText
        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder: one verified event, STAR 5."))
        XCTAssertTrue(input.contains("TITLE: Negative Stock Root Cause"))
        XCTAssertFalse(input.contains("CANDIDATE"))
        XCTAssertFalse(input.contains("VERIFIED EVIDENCE"))
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .broad("B01"))
    }

    // MARK: - Follow-ups

    func testFollowUpsResolveInsideTheCommittedParent() throws {
        ask("Tell us about a time you used financial or performance information to take corrective action.")
        XCTAssertNil(coordinator.debugPackState.currentFamily, "family advances only after response.done")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q08"))

        let input = try XCTUnwrap(ask("How much did you save?")).inputText
        XCTAssertTrue(input.contains("PREPARED FOLLOW-UP ANSWER\nFollow-up: How much did you save?\n---\nPlaceholder: no validated savings figure."))
        XCTAssertEqual(coordinator.debugPendingPackState?.lastMatchedItemID, "Q08.F01")
        complete()
        XCTAssertEqual(coordinator.debugPackState.lastMatchedItemID, "Q08.F01")

        ask("Tell me about a challenge you faced.")
        complete()
        let learned = try XCTUnwrap(ask("What did you learn?")).inputText
        XCTAssertTrue(learned.contains("Follow-up: What did you learn?\n---\nPlaceholder B01 lesson."))
    }

    func testGenericProbeStaysInCurrentParent() throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()
        let input = try XCTUnwrap(ask("Why?")).inputText
        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder STAR 5 answer about negative stock."))
        XCTAssertTrue(input.contains("OTHER PREPARED FOLLOW-UPS FOR THIS ANSWER"))
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q06"))
    }

    /// UAT hotfix 1: a deictic follow-up ("that") to the just-committed Pack parent must stay
    /// in the Pack, not fall through to Verified Matrix.
    func testDeicticFollowUpAfterSAPQuestionStaysInPreparedPack() throws {
        ask("Do you have SAP experience?")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q13"))

        let input = try XCTUnwrap(ask("How would you learn that quickly?")).inputText

        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q13"))
        XCTAssertEqual(coordinator.debugPendingPackState?.lastMatchKind, .contextualFollowUp)
        XCTAssertTrue(input.contains("PREPARED ANSWER"), input)
        XCTAssertFalse(input.contains("VERIFIED EVIDENCE"), "must not take the Matrix fallback path")
        XCTAssertFalse(input.contains("AI REFERENCE"), input)
        XCTAssertFalse(coordinator.debugHasPendingReferenceContext, "no AI Reference pending context on a Pack hit")
    }

    /// UAT hotfix 1.1: a short, strong topic switch phrased with a deictic word ("that") must
    /// still switch family through the normal Questions search, not stay parked in Q06.
    func testShortDeicticTopicSwitchStillSwitchesFamily() throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q06"))

        let input = try XCTUnwrap(ask("What about that SAP?")).inputText

        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q13"))
        XCTAssertEqual(coordinator.debugPendingPackState?.lastMatchKind, .question)
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder: daily ERP and WMS use, no direct SAP."), input)
    }

    // MARK: - Topic switch

    func testTopicSwitchCommitsOnlyAfterSuccess() throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()

        ask("SAP?")
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q13"))
        coordinator.debugSimulateSuggestionError("socket dropped")
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q06"), "failed answer never advances the family")
        XCTAssertNil(coordinator.debugPendingPackState)

        // Retry: the unconsumed line is asked again and now commits.
        coordinator.debugLastAnswerRequest = nil
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.debugPendingPackState?.currentFamily, .question("Q13"))
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q13"))

        ask("How do you manage priorities?")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .broad("B02"))
    }

    // MARK: - Pack miss

    func testMissWithVerifiedMatrixExampleUsesVerifiedFallback() throws {
        let input = try XCTUnwrap(ask("Tell me about a time when you had to deal with a critical system issue that affected inventory operations.")).inputText
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertTrue(input.contains("PRIMARY VERIFIED EXAMPLE\nID: erp.stocktake-p0"), input)
        XCTAssertFalse(input.contains("PREPARED ANSWER"))
    }

    /// Phase 6A: no Interview Profile relevance layer exists anymore — a no-Pack open-ended
    /// question gets only the global `profile.core` Matrix anchor, with no role/company section.
    func testNoPackOpenEndedFallbackHasNoRoleSectionAndUsesGeneralAnchorOnly() throws {
        try packs.deactivate()

        let request = try XCTUnwrap(ask("Tell me about yourself."))
        for section in ["ACTIVE INTERVIEW ROLE", "INTERVIEW NOTES", "ROLE CONTEXT"] {
            XCTAssertFalse(request.inputText.contains(section), section)
        }
        XCTAssertEqual(request.retrievedItemIDs, ["profile.core"])
    }

    func testPackMissOpenEndedFallbackUsesGeneralAnchorOnlyNoRoleSection() throws {
        let narrowPack = try importPack("""
        # Example - Warehouse Manager
        ## Questions
        ### Q01. What ERP systems have you used?
        **Possible phrasings:** Which ERP software have you used?
        #### Answer
        I have used Pronto.
        ## Broad Questions
        """, name: "narrow.md")
        try packs.activate(packID: narrowPack.id)

        let request = try XCTUnwrap(ask("Tell me about yourself."))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        for section in ["ACTIVE INTERVIEW ROLE", "INTERVIEW NOTES", "ROLE CONTEXT"] {
            XCTAssertFalse(request.inputText.contains(section), section)
        }
        XCTAssertTrue(request.retrievedItemIDs.contains("profile.core"))
    }

    /// P0 truth safety: PACK_MISS with no usable verified example never invents a first-person
    /// past sample — it answers from the normal VERIFIED Matrix / professional-reasoning path,
    /// and that path stays eligible for background Unverified Reference preparation.
    func testMissWithoutUsableVerifiedExampleUsesMatrixFallbackNotFiction() throws {
        let request = try XCTUnwrap(ask("Tell me about a time you painted a fence purple during an unexpected hailstorm."))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertNil(coordinator.suggestion.source.badge)
        XCTAssertFalse(request.instructions.contains("private sample"))
        XCTAssertFalse(request.inputText.contains("PREPARED ANSWER"))
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext, "personal-history miss remains eligible for background Reference preparation")
    }

    func testMatrixFallbackPersonalMissAllowsBackgroundReferenceGeneration() async throws {
        generator.setResult(.success(ReferenceGeneratedContent(title: "Title", referenceAnswer: "Answer")))
        ask("Tell me about a time you painted a fence purple during an unexpected hailstorm.")
        XCTAssertTrue(coordinator.debugHasPendingReferenceContext)
        complete("I once helped a small team finish a job in bad weather.")
        _ = await coordinator.debugReferenceTask?.result
        await Task.yield()
        XCTAssertEqual(generator.generateCallCount, 1, "matrixFallback success starts background Reference generation")
    }

    func testScenarioMissUsesProfessionalAnswerNotFictionalStory() throws {
        let request = try XCTUnwrap(ask("What would you do if a supplier failed at the last minute?"))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertFalse(request.instructions.contains("private sample"))
        XCTAssertNil(coordinator.suggestion.source.badge)
    }

    func testMissClearsFamilyOnlyAfterSuccessfulFallback() throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()
        ask("What would you do if a supplier failed at the last minute?")
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q06"))
        XCTAssertNil(coordinator.debugPendingPackState?.currentFamily)
        complete()
        XCTAssertNil(coordinator.debugPackState.currentFamily)
    }

    // MARK: - Matrix fallback safety (formerly AI reference safety)

    func testMatrixFallbackPersonalMissStaysUnbadgedAndIsClearedByNextReply() async throws {
        let packBefore = try XCTUnwrap(packs.activePack())

        ask("Tell me about a time you painted a fence purple during an unexpected hailstorm.")
        complete("I once helped a small team finish a job in bad weather.")
        XCTAssertEqual(coordinator.suggestion.text, "I once helped a small team finish a job in bad weather.", "answer body has no warning boilerplate")
        XCTAssertFalse(coordinator.suggestion.text.contains("UNVERIFIED"))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertNil(coordinator.suggestion.source.badge)

        await Task.yield()
        XCTAssertEqual(packs.activePack(), packBefore)

        ask("SAP?")
        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertNil(coordinator.suggestion.source.badge)
    }

    func testSourceNeverLeaksToRecapFollowUpModeOrError() throws {
        ask("Tell me about a time you painted a fence purple during an unexpected hailstorm.")
        complete()
        coordinator.requestSuggestion(mode: .recap)
        XCTAssertEqual(coordinator.suggestion.source, .none)
        coordinator.debugSimulateSuggestionDone()

        ask("Tell me about a time you painted a boat purple during an unexpected hailstorm.")
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        coordinator.debugSimulateSuggestionError("dropped")
        XCTAssertEqual(coordinator.suggestion.source, .none)
    }

    func testSavedUnverifiedReferencesNeverReachLiveReply() async throws {
        let sentinel = "SAVED_REFERENCE_SENTINEL_P3"
        let saved = UnverifiedReference(
            id: UUID(), kind: .star, title: "\(sentinel) title",
            originalQuestion: "Tell me about a time you painted a fence purple during an unexpected hailstorm.",
            route: ReferenceRoute(primary: .behavioural), referenceAnswer: "\(sentinel) answer",
            sourceKnowledgeItemIDs: [], profileID: nil, profileName: nil, company: nil, roleTitle: nil,
            gapReason: .noPreciseBehaviouralMatch, occurrenceCount: 1,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000), updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            lastSeenAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        references = ReferenceStore(persistence: InMemoryReferencePersistence(document: ReferenceDocument(references: [saved])), preload: false)
        await references.load()
        XCTAssertEqual(references.references.count, 1)
        coordinator = makeCoordinator(packs: packs)

        for question in ["Tell me about a time you painted a fence purple during an unexpected hailstorm.", "SAP?",
                         "Tell me about a time when you had to deal with a critical system issue that affected inventory operations."] {
            let request = try XCTUnwrap(ask(question))
            XCTAssertFalse(request.inputText.contains(sentinel), question)
            XCTAssertFalse(request.instructions.contains(sentinel), question)
            coordinator.debugSimulateSuggestionError("reset")
        }
    }

    // MARK: - Previous Matrix context isolation

    func testPreviousMatrixStoryCannotLeakIntoPackHit() throws {
        coordinator.debugSetPreviousRetrievalContext(PreviousRetrievalContext(
            itemIDs: ["erp.stocktake-p0"], route: QuestionRoute(primary: .behavioural), questionText: "old",
            exampleCandidateIDs: [], isGroupedCandidates: false, boundaryItemIDs: [],
            primaryBehaviouralItemID: "erp.stocktake-p0", completedAnswerText: "OLD MATRIX STORY SENTINEL"
        ))
        let input = try XCTUnwrap(ask("SAP?")).inputText
        XCTAssertFalse(input.contains("OLD MATRIX STORY SENTINEL"))
        XCTAssertFalse(input.contains("PREVIOUS SPOKEN ANSWER"))
        for line in matrixEvidence("erp.stocktake-p0") { XCTAssertFalse(input.contains(line)) }
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext, "cleared transactionally, not on send")
        complete()
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
    }

    // MARK: - Active pack switch

    func testActivePackSwitchResetsFamilyForNextRequest() throws {
        ask("Tell us about a time you used financial or performance information to take corrective action.")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q08"))

        let other = try importPack(InterviewPackRetrievalFixture.markdown + "\n", name: "other.md")
        try packs.activate(packID: other.id)
        ask("How much did you save?")
        XCTAssertEqual(coordinator.debugPackState, InterviewPackRuntimeState(activePackID: other.id), "old pack family does not leak")
        XCTAssertNotEqual(coordinator.suggestion.source, .preparedPack, "no parent in the new pack, so no follow-up hit")

        try packs.deactivate()
        coordinator.debugSimulateSuggestionError("reset")
        ask("SAP?")
        XCTAssertEqual(coordinator.suggestion.source, .none, "no active pack -> legacy path")
    }

    // MARK: - Boundaries

    func testTechnicalOwnershipBoundaryReachesPackHit() throws {
        ask("Tell us about a time you supported a major system or process change.")
        complete()
        let input = try XCTUnwrap(ask("Did you personally code the fix?")).inputText
        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertEqual(coordinator.debugPendingPackState?.lastMatchKind, .contextualFollowUp)
        XCTAssertTrue(input.contains("- Do not claim database administration (DBA)."))
    }

    // MARK: - Phase 3.1: verified boundaries beat fictional stories

    func testSAPBoundaryPersonalMissUsesMatrixFallbackNotAIReference() throws {
        let request = try XCTUnwrap(ask("Tell me about a time you led an SAP implementation."))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertNil(coordinator.suggestion.source.badge)
        XCTAssertFalse(request.instructions.contains("private sample"))
        XCTAssertTrue(request.inputText.contains("No hands-on SAP experience."), "the verified limitation is available to state")
    }

    func testTenderBoundaryPersonalMissUsesMatrixFallback() throws {
        let request = try XCTUnwrap(ask("Give me an example of a formal RFP or tender you led."))
        XCTAssertEqual(coordinator.suggestion.source, .matrixFallback)
        XCTAssertFalse(request.instructions.contains("private sample"))
        XCTAssertTrue(request.inputText.contains("No formal tender, RFT, or RFP leadership."))
    }

    // MARK: - Phase 3.1: no rolling transcript in standard pack / AI-reference prompts

    private func seedPriorConversationSentinel() {
        coordinator.transcript.commit("PRIOR_TURN_SENTINEL what is your favourite colour?", speaker: .them)
        coordinator.transcript.commit("PRIOR_ANSWER_SENTINEL my favourite colour is blue.", speaker: .you)
        coordinator.requestSuggestion(mode: .reply)
        complete("PRIOR_REPLY_SENTINEL blue.")
    }

    func testStandardPackPromptsCarryNoRollingTranscript() throws {
        seedPriorConversationSentinel()
        for (text, marker) in [("What ERP systems have you used? What about SAP?", "PREPARED ANSWER"),
                               ("Tell us about a time you used financial or performance information to take corrective action.", "PREPARED ANSWER"),
                               ("How much did you save?", "PREPARED FOLLOW-UP ANSWER")] {
            let input = try XCTUnwrap(ask(text)).inputText
            XCTAssertEqual(coordinator.suggestion.source, .preparedPack, text)
            XCTAssertTrue(input.contains(marker), text)
            XCTAssertTrue(input.contains("CURRENT INTERVIEWER TURN\n---\n\(text)"), "current turn stays: \(text)")
            XCTAssertFalse(input.contains("RECENT CONVERSATION CONTEXT"), text)
            XCTAssertFalse(input.contains("SENTINEL"), text)
            complete()
        }
    }

    func testPhoneModePackHitKeepsMixedConversation() throws {
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true
        coordinator.transcript.commit("Thanks for joining us today.", speaker: .you)
        coordinator.transcript.commit("What ERP systems have you used? What about SAP?", speaker: .you)
        coordinator.requestSuggestion(mode: .reply)
        let request = try XCTUnwrap(coordinator.debugLastAnswerRequest)
        XCTAssertEqual(coordinator.suggestion.source, .preparedPack)
        XCTAssertTrue(request.inputText.contains("RECENT PHONE / MIXED CONVERSATION"))
        XCTAssertTrue(request.inputText.contains("Thanks for joining us today."))
        XCTAssertTrue(request.instructions.contains("conversational routing context, never personal evidence"))
    }

    // MARK: - Phase 3.1: transactional semantics preserved

    func testRecapAndFollowUpModesNeverMutatePackFamily() throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()
        for mode in [SuggestionMode.recap, .followUp] {
            coordinator.requestSuggestion(mode: mode)
            XCTAssertNil(coordinator.debugPendingPackState)
            coordinator.debugSimulateSuggestionDone()
            XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q06"), "\(mode)")
        }
    }

    func testMatrixFallbackKeepsItsPreviousContextRules() throws {
        ask("Tell me about a time when you had to deal with a critical system issue that affected inventory operations.")
        complete("Verified answer.")
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.primaryBehaviouralItemID, "erp.stocktake-p0",
                       "a verified Matrix fallback still records its continuity context")
    }

    func testStopClearsPackFamily() async throws {
        ask("Tell us about a difficult operational problem you identified and solved.")
        complete()
        XCTAssertEqual(coordinator.debugPackState.currentFamily, .question("Q06"))
        await coordinator.stop()
        XCTAssertNil(coordinator.debugPackState.currentFamily)
        XCTAssertNil(coordinator.debugPendingPackState)
    }

    // MARK: - UAT hotfix 1.2: Sydney Trains career-paraphrase group (§11)

    /// Structural proof for the installed-app 1A–1J UAT wording: whatever route a broad
    /// career-summary paraphrase gets, no route may unlock `aiReferenceUnverified`.
    func testSydneyTrainsCareerParaphrasesNeverUnlockFictionalHistory() throws {
        let wordings = [
            "Hi Fred, thanks for joining us today. To start with, could you tell me a little bit about yourself and walk me through your background?",
            "Could you give us an overview of your career so far, and highlight the experience that you think is most relevant to this position?",
            "Fred, before we get into the detailed questions, can you briefly talk us through your experience and what you've been doing in your recent roles?",
            "Can you start by giving us a bit of background about yourself professionally?",
            "Could you give us an overview of your career so far?",
            "Could you briefly introduce yourself and explain which parts of your experience are most relevant to this role?",
            "Can you talk us through what you've been doing in your most recent roles?",
            "Before we move into the formal questions, could you give the panel a quick summary of your professional experience?",
            "Could you give us a quick summary of your professional experience?",
            "Could you briefly describe your career history and the main areas you've worked in?",
        ]
        for wording in wordings {
            let request = try XCTUnwrap(ask(wording), wording)
            XCTAssertNotEqual(coordinator.suggestion.source, .aiReferenceUnverified, wording)
            XCTAssertNil(coordinator.suggestion.source.badge, wording)
            XCTAssertFalse(request.instructions.contains("private sample"), wording)
            coordinator.debugSimulateSuggestionError("reset")
        }
    }
}
