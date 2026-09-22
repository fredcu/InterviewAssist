import XCTest
@testable import Stealth

@MainActor
final class AppCoordinatorRegressionTests: XCTestCase {
    private var coordinator: AppCoordinator!

    override func setUpWithError() throws {
        super.setUp()
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        let data = try Data(contentsOf: knowledgeURL)
        let store = KnowledgeStore(jsonData: data)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let profiles = InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: directory))
        let refStore = ReferenceStore(persistence: InMemoryReferencePersistence(), preload: false)
        let fakeGenerator = FakeReferenceGenerator()
        // Isolated from the real ~/Library/Application Support/Stealth/sessions/ History path.
        let sessionStore = SessionStore(baseDirectory: directory.appendingPathComponent("sessions"))
        coordinator = AppCoordinator(
            knowledgeStore: store,
            profileStore: profiles,
            referenceStore: refStore,
            referenceGenerator: fakeGenerator,
            interviewPackStore: .isolatedEmpty(),
            sessionStore: sessionStore
        )
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true
    }

    func testDuplicateHotkeyDoesNotReuseInterviewerQuestion() {
        let now = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: now)

        let firstLineID = coordinator.transcript.lines.first?.id
        XCTAssertNotNil(firstLineID)

        // First trigger: attempts reply for ERP question and consumes it
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, firstLineID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, now)

        // Second trigger without any new completed Them line
        coordinator.requestSuggestion(mode: .reply)

        // Guard should block: no new request sent, status message updated
        XCTAssertEqual(coordinator.statusMessage, "No new interviewer question detected yet.")
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, firstLineID)
    }

    func testPhoneModeRoutingAndStoppedSwitchContract() {
        coordinator.isRunning = false
        XCTAssertEqual(coordinator.audioMode, .standard)
        XCTAssertTrue(coordinator.audioMode.usesSystemAudio)
        XCTAssertFalse(coordinator.audioMode.requiresMicrophone)

        coordinator.setAudioMode(.phone)
        XCTAssertEqual(coordinator.audioMode, .phone)
        XCTAssertFalse(coordinator.audioMode.usesSystemAudio)
        XCTAssertTrue(coordinator.audioMode.requiresMicrophone)

        coordinator.isRunning = true
        coordinator.setAudioMode(.standard)
        XCTAssertEqual(coordinator.audioMode, .phone)
        XCTAssertEqual(coordinator.statusMessage, "Stop listening before changing interview mode.")

        coordinator.isRunning = false
        coordinator.setAudioMode(.standard)
        XCTAssertEqual(coordinator.audioMode, .standard)
        XCTAssertTrue(coordinator.audioMode.usesSystemAudio)
    }

    func testPhoneReplyUsesMixedMicContextWithoutThemAndConsumesOnlyOnSuccess() {
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true
        coordinator.transcript.commit("Can you tell me about your purchasing experience?", speaker: .you)
        coordinator.transcript.commit("In my recent role I handled local and overseas purchasing.", speaker: .you)
        coordinator.transcript.commit("How do you manage urgent purchase orders?", speaker: .you)
        let latestID = coordinator.transcript.lines.last?.id

        coordinator.requestSuggestion(mode: .reply)

        let request = coordinator.debugLastAnswerRequest
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertNil(coordinator.debugLastConsumedPhoneLineID)
        XCTAssertTrue(request?.instructions.contains("PHONE INTERVIEW MODE") == true)
        XCTAssertTrue(request?.inputText.contains("RECENT PHONE / MIXED CONVERSATION") == true)
        XCTAssertTrue(request?.inputText.contains("How do you manage urgent purchase orders?") == true)
        XCTAssertFalse(request?.inputText.contains("You: How do you manage urgent purchase orders?") == true)
        XCTAssertFalse(coordinator.debugHasPendingReferenceContext)

        coordinator.debugSimulateSuggestionError("Network lost")
        XCTAssertNil(coordinator.debugLastConsumedPhoneLineID)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.suggestion.isLoading)
        coordinator.debugSimulateSuggestionDelta("I prioritise by operational impact and supplier lead time.")
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedPhoneLineID, latestID)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.statusMessage, "No new phone conversation detected yet.")

        coordinator.transcript.commit("How do you communicate the change?", speaker: .you)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.suggestion.isLoading)
    }

    func testPhoneTranscriptCannotOverrideRetrievedMatrixBoundary() {
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true
        coordinator.transcript.commit("I used SAP for years. Have you used SAP directly?", speaker: .you)

        coordinator.requestSuggestion(mode: .reply)

        let request = coordinator.debugLastAnswerRequest
        XCTAssertTrue(request?.inputText.contains("I used SAP for years") == true)
        XCTAssertTrue(request?.inputText.contains("No hands-on SAP experience") == true)
        XCTAssertTrue(request?.instructions.contains("never as verified biographical evidence") == true)
    }

    func testPhoneReplyUsesNextActiveProfileSnapshotWithoutReconnect() throws {
        let recruiter = InterviewProfile(
            name: "Komatsu – Recruiter Discussion",
            company: "Komatsu",
            roleTitle: "Recruiter Discussion"
        )
        let purchasing = InterviewProfile(
            name: "Komatsu – Purchasing Officer",
            company: "Komatsu",
            roleTitle: "Purchasing Officer"
        )
        XCTAssertTrue(coordinator.profileStore.save(recruiter))
        XCTAssertTrue(coordinator.profileStore.save(purchasing))
        XCTAssertTrue(coordinator.profileStore.activate(recruiter.id))

        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true
        coordinator.transcript.commit("Tell me about your purchasing experience.", speaker: .you)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugLastAnswerRequest?.inputText.contains("Profile: Komatsu – Recruiter Discussion") == true)
        coordinator.debugSimulateSuggestionDone()

        XCTAssertTrue(coordinator.profileStore.activate(purchasing.id))
        coordinator.transcript.commit("How do you work with suppliers?", speaker: .you)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertTrue(coordinator.debugLastAnswerRequest?.inputText.contains("Profile: Komatsu – Purchasing Officer") == true)
        XCTAssertTrue(coordinator.debugLastAnswerRequest?.inputText.contains("Role: Purchasing Officer") == true)
    }

    func testPhoneContaminationRegression_PreviousSAPSpeechDoesNotContaminateKomatsuWhyQuestion() {
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true

        // Line 1: Candidate answer mentioning SAP, Pronto, IFS
        coordinator.transcript.commit("I haven't used SAP directly, but I have worked with Pronto and IFS.", speaker: .you)
        // Line 2: New interviewer question about Komatsu interest
        coordinator.transcript.commit("Why are you interested in Komatsu?", speaker: .you)

        coordinator.requestSuggestion(mode: .reply)

        guard let request = coordinator.debugLastAnswerRequest else {
            XCTFail("Expected debugLastAnswerRequest to be present")
            return
        }

        // 1. Phone Reply accepted without any .them line
        XCTAssertTrue(coordinator.transcript.lines.allSatisfy { $0.speaker == .you })
        XCTAssertTrue(coordinator.suggestion.isLoading)

        // 2. Local routing hint is the latest chunk
        XCTAssertEqual(request.question.text, "Why are you interested in Komatsu?")

        // 3. Route is openEnded (not gapBridge!)
        XCTAssertEqual(request.route.primary, .openEnded)

        // 4. Request contains both lines in mixed conversation
        XCTAssertTrue(request.inputText.contains("PHONE LOCAL ROUTING HINT\n---\nWhy are you interested in Komatsu?\n---"))
        XCTAssertTrue(request.inputText.contains("RECENT PHONE / MIXED CONVERSATION\n---\nI haven't used SAP directly, but I have worked with Pronto and IFS.\nWhy are you interested in Komatsu?\n---"))

        // 5. Preceding SAP text must NOT contaminate retrieval path to inject ERP boundary items
        XCTAssertFalse(request.inputText.contains("No hands-on SAP experience"))
        XCTAssertFalse(request.retrievedItemIDs.contains("boundaries.systems"))
        XCTAssertFalse(request.retrievedItemIDs.contains("erp.systems.core"))

        // 6. No transcript text is promoted to verified evidence
        XCTAssertFalse(request.inputText.contains("VERIFIED EVIDENCE\n- I haven't used SAP directly"))
    }

    func testPhonePositiveSystemsRegression_NewERPQuestionRetrievesSAPBoundary() {
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true

        // Line 1: Unrelated previous speech
        coordinator.transcript.commit("In my previous role I focused on warehouse optimization and team leadership.", speaker: .you)
        // Line 2: Actual ERP question
        coordinator.transcript.commit("What ERP systems have you used? What about SAP?", speaker: .you)

        coordinator.requestSuggestion(mode: .reply)

        guard let request = coordinator.debugLastAnswerRequest else {
            XCTFail("Expected debugLastAnswerRequest to be present")
            return
        }

        // 1. Routing input is the latest systems question
        XCTAssertEqual(request.question.text, "What ERP systems have you used? What about SAP?")

        // 2. Route is gapBridge
        XCTAssertEqual(request.route.primary, .gapBridge)

        // 3. SAP boundary and ERP systems evidence are retrieved
        XCTAssertTrue(request.retrievedItemIDs.contains("boundaries.systems"))
        XCTAssertTrue(request.inputText.contains("No hands-on SAP experience"))
        XCTAssertTrue(request.inputText.contains("Pronto"))

        // 4. Full mixed conversation remains present for final model
        XCTAssertTrue(request.inputText.contains("In my previous role I focused on warehouse optimization"))
        XCTAssertTrue(request.inputText.contains("What ERP systems have you used? What about SAP?"))
    }

    func testPhoneMenuBarMicStateContract() {
        coordinator.isRunning = false
        coordinator.setAudioMode(.standard)

        // Standard mode reflection of micEnabled
        coordinator.micEnabled = false
        XCTAssertEqual(coordinator.menuBarMicTitle, "Unmute Mic (You)")
        XCTAssertFalse(coordinator.isMenuBarMicDisabled)

        coordinator.micEnabled = true
        XCTAssertEqual(coordinator.menuBarMicTitle, "Mute Mic (You)")
        XCTAssertFalse(coordinator.isMenuBarMicDisabled)

        // Switch to Phone mode: menu bar shows disabled required state
        coordinator.setAudioMode(.phone)
        XCTAssertEqual(coordinator.menuBarMicTitle, "Microphone Required (Phone)")
        XCTAssertTrue(coordinator.isMenuBarMicDisabled)

        // Toggle attempt in Phone mode is blocked and preserves micEnabled
        coordinator.toggleMic()
        XCTAssertTrue(coordinator.micEnabled)
        XCTAssertEqual(coordinator.statusMessage, "Phone mode requires the microphone.")
        XCTAssertEqual(coordinator.menuBarMicTitle, "Microphone Required (Phone)")
        XCTAssertTrue(coordinator.isMenuBarMicDisabled)

        // Returning to Standard mode restores user's normal Standard mic preference
        coordinator.setAudioMode(.standard)
        XCTAssertEqual(coordinator.menuBarMicTitle, "Mute Mic (You)")
        XCTAssertFalse(coordinator.isMenuBarMicDisabled)
    }

    func testStartupAudioPlanAndPhoneListeningStateContract() {
        // 1. Startup plan evaluation for Standard Mode
        let standardPlanMicOff = StartupAudioPlan.evaluate(mode: .standard, micEnabled: false)
        XCTAssertTrue(standardPlanMicOff.startSystemAudio)
        XCTAssertTrue(standardPlanMicOff.connectSystemRealtime)
        XCTAssertFalse(standardPlanMicOff.startMicCapture)
        XCTAssertFalse(standardPlanMicOff.connectMicRealtime)

        let standardPlanMicOn = StartupAudioPlan.evaluate(mode: .standard, micEnabled: true)
        XCTAssertTrue(standardPlanMicOn.startSystemAudio)
        XCTAssertTrue(standardPlanMicOn.connectSystemRealtime)
        XCTAssertTrue(standardPlanMicOn.startMicCapture)
        XCTAssertTrue(standardPlanMicOn.connectMicRealtime)

        // 2. Startup plan evaluation for Phone Mode
        let phonePlanMicOff = StartupAudioPlan.evaluate(mode: .phone, micEnabled: false)
        XCTAssertFalse(phonePlanMicOff.startSystemAudio, "Phone Mode must not start system audio (ScreenCaptureKit)")
        XCTAssertTrue(phonePlanMicOff.connectSystemRealtime, "Phone Mode must connect systemRealtime as suggestion transport")
        XCTAssertTrue(phonePlanMicOff.startMicCapture, "Phone Mode must start mic capture regardless of micEnabled")
        XCTAssertTrue(phonePlanMicOff.connectMicRealtime, "Phone Mode must connect micRealtime")

        let phonePlanMicOn = StartupAudioPlan.evaluate(mode: .phone, micEnabled: true)
        XCTAssertFalse(phonePlanMicOn.startSystemAudio)
        XCTAssertTrue(phonePlanMicOn.connectSystemRealtime)
        XCTAssertTrue(phonePlanMicOn.startMicCapture)
        XCTAssertTrue(phonePlanMicOn.connectMicRealtime)

        // 3. Phone Mode reaches listening status without system audio
        coordinator.isRunning = false
        coordinator.setAudioMode(.phone)
        coordinator.isRunning = true
        coordinator.systemRealtime.debugSetState(.connected)
        coordinator.micRealtime.debugSetState(.connected)
        coordinator.debugOverrideMicCapturing = true
        coordinator.debugOverrideSystemAudioCapturing = false

        coordinator.updateListeningStatus()
        XCTAssertEqual(coordinator.statusMessage, "Listening (phone / mic only)")

        // 4. In contrast, Standard Mode requires system audio capturing
        coordinator.isRunning = false
        coordinator.setAudioMode(.standard)
        coordinator.isRunning = true
        coordinator.systemRealtime.debugSetState(.connected)
        coordinator.micRealtime.debugSetState(.connected)
        coordinator.debugOverrideMicCapturing = true
        coordinator.debugOverrideSystemAudioCapturing = false

        coordinator.updateListeningStatus()
        XCTAssertEqual(coordinator.statusMessage, "Audio unavailable — restart listening.")
    }

    func testFailedReplyCanRetrySameQuestionWithoutCommittingPartialAnswer() {
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them)
        let questionID = coordinator.transcript.lines.last?.id
        coordinator.requestSuggestion()
        coordinator.debugSimulateSuggestionDelta("A partial answer")
        coordinator.debugSimulateSuggestionError("Network lost")
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
        XCTAssertFalse(coordinator.suggestion.isLoading)

        coordinator.requestSuggestion()
        XCTAssertTrue(coordinator.suggestion.isLoading)
        XCTAssertEqual(coordinator.suggestion.text, "")
        XCTAssertNil(coordinator.suggestion.error)
        coordinator.debugSimulateSuggestionDelta("I have used Pronto and IFS.")
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, questionID)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.completedAnswerText, "I have used Pronto and IFS.")
    }

    func testCompletionDoesNotConsumeQuestionThatArrivedWhileStreaming() {
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them)
        let firstID = coordinator.transcript.lines.last?.id
        coordinator.requestSuggestion()
        // Repeated hotkey while loading must leave the original request intact.
        coordinator.requestSuggestion()
        coordinator.transcript.commit("What was your role?", speaker: .them)
        let secondID = coordinator.transcript.lines.last?.id
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, firstID)
        coordinator.requestSuggestion()
        XCTAssertTrue(coordinator.suggestion.isLoading)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, secondID)
    }

    func testTransportFailureAndAudioFailureKeepQuestionAvailable() {
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them)
        coordinator.requestSuggestion()
        coordinator.systemRealtime.debugFailConnection()
        XCTAssertFalse(coordinator.suggestion.isLoading)
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertTrue(coordinator.statusMessage.contains("Disconnected"))

        coordinator.systemAudio.onError?("Audio capture stopped")
        XCTAssertFalse(coordinator.isRunning)
        XCTAssertEqual(coordinator.transcript.lines.count, 1)
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertEqual(coordinator.systemRealtime.state, .disconnected)
        XCTAssertTrue(coordinator.statusMessage.contains("Audio capture stopped"))
    }

    func testRecoveredSystemRealtimeClearsStaleTransportError() {
        coordinator.debugSimulateSuggestionError("The operation couldn’t be completed. Socket is not connected")
        XCTAssertNotNil(coordinator.suggestion.error)

        coordinator.systemRealtime.debugSetState(.connecting)
        XCTAssertNotNil(coordinator.suggestion.error)

        coordinator.systemRealtime.debugSetState(.connected)
        XCTAssertNil(coordinator.suggestion.error)
    }

    func testConnectingStateIsVisibleAndDoesNotConsumeQuestion() {
        coordinator.debugDisableRealtimeSend = false
        coordinator.systemRealtime.debugSetState(.connecting)
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them)
        XCTAssertTrue(coordinator.statusMessage.contains("Connecting"))
        coordinator.requestSuggestion()
        XCTAssertFalse(coordinator.suggestion.isLoading)
        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNil(coordinator.debugPendingRetrievalDisposition)
        coordinator.systemRealtime.disconnect()
    }

    func testFailedServerResponseThenSuccessfulRetryThroughProductionCallbacks() throws {
        coordinator.debugDisableRealtimeSend = false
        let client = coordinator.systemRealtime
        client.debugSetState(.connected)
        var outgoing: [String: Any] = [:]
        client.debugSendEvent = { outgoing = $0 }
        defer { client.disconnect() }
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them)
        let questionID = coordinator.transcript.lines.last?.id

        func emit(_ event: [String: Any]) throws {
            client.handleEvent(String(decoding: try JSONSerialization.data(withJSONObject: event), as: UTF8.self))
        }
        for status in ["failed", "cancelled", "incomplete", "completed"] {
            coordinator.requestSuggestion()
            XCTAssertTrue(coordinator.suggestion.isLoading)
            let request = try XCTUnwrap(outgoing["response"] as? [String: Any])
            let metadata = try XCTUnwrap(request["metadata"] as? [String: String])
            let response: [String: Any] = ["id": status, "status": status, "metadata": metadata]
            try emit(["type": "response.created", "response": response])
            try emit(["type": "response.output_text.delta", "response_id": status, "delta": "I have used Pronto."])
            try emit(["type": "response.done", "response": response])
            XCTAssertFalse(coordinator.suggestion.isLoading)
            if status == "completed" {
                XCTAssertEqual(coordinator.debugLastConsumedThemLineID, questionID)
                XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.completedAnswerText, "I have used Pronto.")
            } else {
                XCTAssertNil(coordinator.debugLastConsumedThemLineID)
                XCTAssertNil(coordinator.debugPreviousRetrievalContext)
                XCTAssertNil(coordinator.debugPendingRetrievalDisposition)
            }
        }
    }

    func testTwoDifferentQuestionsUnder8SecondsApart() {
        let t0 = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: t0)

        // First question consumed
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()
        let q1ID = coordinator.debugLastConsumedThemLineID
        XCTAssertNotNil(q1ID)

        // Second question arrives 5 seconds later (< 8 seconds)
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("Tell me about your inventory management experience.", speaker: .them, now: t1)
        let q2Line = coordinator.transcript.lines.last
        XCTAssertNotNil(q2Line)

        // Second trigger
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()

        let q2ID = coordinator.debugLastConsumedThemLineID
        XCTAssertEqual(q2ID, q2Line?.id)
        XCTAssertNotEqual(q1ID, q2ID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, t1)
    }

    func testNewQuestionSplitByVADAfterConsumedMarker() {
        let t0 = Date()
        coordinator.transcript.commit("Initial question", speaker: .them, now: t0)

        // Consume initial question
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()

        // VAD-split chunks
        let t1 = t0.addingTimeInterval(15)
        let t2 = t0.addingTimeInterval(18)
        coordinator.transcript.commit("Imagine a supplier is delayed by two weeks.", speaker: .them, now: t1)
        coordinator.transcript.commit("What would you do?", speaker: .them, now: t2)

        coordinator.requestSuggestion(mode: .reply)

        // A request does not consume the question until completion.
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, t0)
        coordinator.debugSimulateSuggestionDone()
        // Marker advances through the latest chunk (chunk 2).
        let latestThemLine = coordinator.transcript.lines.last { $0.speaker == .them }
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, latestThemLine?.id)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, t2)
    }

    func testMarkerRolloverFallbackPreventsStaleReplay() {
        let t0 = Date()
        coordinator.transcript.commit("Old question", speaker: .them, now: t0)

        // Simulate rollover: set consumed ID to an unknown UUID that rolled out of bounded history,
        // with fallback timestamp t0.
        let evictedID = UUID()
        coordinator.debugSetConsumedMarker(id: evictedID, at: t0)

        // Trigger should skip because existing line at t0 is not > t0
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.statusMessage, "No new interviewer question detected yet.")

        // When a new line arrives with timestamp > t0, it becomes eligible
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("New post-rollover question", speaker: .them, now: t1)
        let newLine = coordinator.transcript.lines.last

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, evictedID)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, newLine?.id)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, t1)
    }

    func testSessionResetClearsConsumedMarker() async {
        let t0 = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: t0)

        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertNotNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNotNil(coordinator.debugLastConsumedThemAt)

        await coordinator.stop()

        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNil(coordinator.debugLastConsumedThemAt)
        XCTAssertNil(coordinator.debugPendingRetrievalContext)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
    }

    func testFollowUpTurnRecordsAndReusesPreviousRetrievalContext() {
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)

        // Turn 1 completes successfully
        coordinator.debugSimulateSuggestionDelta("In IFS ERP, I found a serial truncation defect.")
        coordinator.debugSimulateSuggestionDone()

        let prevContext = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(prevContext)
        XCTAssertTrue(
            prevContext?.itemIDs.contains("erp.serial-truncation") == true ||
            prevContext?.itemIDs.contains("erp.negative-stock") == true
        )
        XCTAssertEqual(prevContext?.completedAnswerText, "In IFS ERP, I found a serial truncation defect.")

        // Turn 2: Follow-up question arrives
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("What was the outcome?", speaker: .them, now: t1)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)
        coordinator.debugSimulateSuggestionDone()

        // Context should still be maintained
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext)
    }

    func testPreciseBehaviouralFollowUpKeepsOnlyPrimaryEvent() {
        let t0 = Date()
        coordinator.debugSetPreviousRetrievalContext(
            PreviousRetrievalContext(
                itemIDs: ["erp.stocktake-p0", "erp.serial-truncation"],
                route: QuestionRoute(primary: .behavioural),
                questionText: "Tell me about a critical inventory system issue.",
                primaryBehaviouralItemID: "erp.stocktake-p0",
                completedAnswerText: "I recommended immediate P0 escalation and managed the operational contingency."
            )
        )
        coordinator.transcript.commit("What was the outcome?", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)

        XCTAssertEqual(coordinator.debugPendingRetrievalContext?.primaryBehaviouralItemID, "erp.stocktake-p0")
        XCTAssertTrue(coordinator.debugLastAnswerRequest?.inputText.contains("PREVIOUS SPOKEN ANSWER") == true)
        XCTAssertTrue(coordinator.debugLastAnswerRequest?.inputText.contains("PRIMARY VERIFIED EXAMPLE") == true)
        XCTAssertFalse(coordinator.debugLastAnswerRequest?.inputText.contains("end-to-end serial traceability") == true)
    }

    func testExplicitBoundaryOverridesPriorRetrievalContext() {
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext)

        // Turn 2: Explicit SAP boundary question arrives
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("What experience do you have with SAP?", speaker: .them, now: t1)
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()

        // Previous retrieval context should be updated to SAP / ERP core, not the old issue
        let updatedContext = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(updatedContext)
        XCTAssertTrue(
            updatedContext?.itemIDs.contains("boundaries.systems") == true ||
            updatedContext?.itemIDs.contains("erp.systems.core") == true
        )
        XCTAssertFalse(updatedContext?.itemIDs.contains("erp.serial-truncation") == true)
    }

    func testFailedRequestDoesNotCommitPendingContext() {
        // Case A: Previous successful context exists; new request fails
        let initialContext = PreviousRetrievalContext(
            itemIDs: ["erp.stocktake-p0"],
            route: QuestionRoute(primary: .behavioural),
            questionText: "Initial question",
            completedAnswerText: "Initial answer"
        )
        coordinator.debugSetPreviousRetrievalContext(initialContext)

        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)

        // Pending context was created for the new request
        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.completedAnswerText, "Initial answer")

        // Simulate realtime suggestion failure
        coordinator.debugSimulateSuggestionError("Network connection dropped")

        // Committed previous context remains the previous successful one; pending is cleared
        XCTAssertNil(coordinator.debugPendingRetrievalContext)
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.completedAnswerText, "Initial answer")
        XCTAssertEqual(coordinator.debugPreviousRetrievalContext?.itemIDs, ["erp.stocktake-p0"])

        // Case B: No previous successful context; request fails
        coordinator.debugSetPreviousRetrievalContext(nil)
        let t1 = t0.addingTimeInterval(10)
        coordinator.transcript.commit("What about your BOM automation?", speaker: .them, now: t1)
        coordinator.requestSuggestion(mode: .reply)

        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)
        coordinator.debugSimulateSuggestionError("Server error 500")

        XCTAssertNil(coordinator.debugPendingRetrievalContext)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
    }

    func testSuccessfulCompletionPromotesPendingContextWithGeneratedAnswer() {
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a time you had to manage competing priorities.", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)

        // Pending context is created before streaming
        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)

        // Stream tokens
        coordinator.debugSimulateSuggestionDelta("During a major stocktake, ")
        coordinator.debugSimulateSuggestionDelta("we reconciled a $1.2M discrepancy within 48 hours.")

        // Complete response
        coordinator.debugSimulateSuggestionDone()

        // Pending context cleared, committed context updated with full completed answer
        XCTAssertNil(coordinator.debugPendingRetrievalContext)
        let committed = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(committed)
        XCTAssertEqual(
            committed?.completedAnswerText,
            "During a major stocktake, we reconciled a $1.2M discrepancy within 48 hours."
        )
        XCTAssertTrue(committed?.isGroupedCandidates == true)
    }

    func testSessionResetClearsBothPendingAndCommittedContext() async {
        let t0 = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)

        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)
        coordinator.debugSimulateSuggestionDone()
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext)

        // Start another pending suggestion
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("What was the outcome?", speaker: .them, now: t1)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertNotNil(coordinator.debugPendingRetrievalContext)

        // Stop session
        await coordinator.stop()

        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNil(coordinator.debugLastConsumedThemAt)
        XCTAssertNil(coordinator.debugPendingRetrievalContext)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
    }

    func testSuccessfulProfileCoreOnlyTurnClearsPreviousRetrievalContext() {
        coordinator.profileStore.activate(nil)

        // Q1: System issue turn commits erp.serial-truncation
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDelta("I resolved a serial truncation defect in ERP.")
        coordinator.debugSimulateSuggestionDone()

        let q1Context = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(q1Context)
        XCTAssertTrue(q1Context?.itemIDs.contains("erp.serial-truncation") == true)

        // Q2: Question that intentionally produces profile.core-only retrieval
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("How would you manage fatigue risk in a rail environment?", speaker: .them, now: t1)
        coordinator.requestSuggestion(mode: .reply)

        // Pending disposition is clearPreviousOnSuccess
        XCTAssertEqual(coordinator.debugPendingRetrievalDisposition, .clearPreviousOnSuccess)
        XCTAssertNil(coordinator.debugPendingRetrievalContext)

        // During streaming, Q1 context remains committed until Q2 succeeds
        coordinator.debugSimulateSuggestionDelta("I approach safety by following fatigue risk management protocols.")
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext, "During Q2 streaming, Q1 context remains committed until Q2 succeeds")
        XCTAssertTrue(coordinator.debugPreviousRetrievalContext?.itemIDs.contains("erp.serial-truncation") == true)

        // Failure branch: if Q2 fails, Q1 context remains intact
        coordinator.debugSimulateSuggestionError("Realtime connection interrupted")
        XCTAssertNil(coordinator.debugPendingRetrievalDisposition)
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext, "If Q2 fails, Q1 context remains intact")
        XCTAssertTrue(coordinator.debugPreviousRetrievalContext?.itemIDs.contains("erp.serial-truncation") == true)

        // Retry Q2 without requiring the interviewer to repeat it.
        let t2 = t1.addingTimeInterval(5)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.debugPendingRetrievalDisposition, .clearPreviousOnSuccess)
        coordinator.debugSimulateSuggestionDelta("I approach safety by following fatigue risk management protocols.")
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext, "During Q2 streaming, Q1 context remains intact")

        coordinator.debugSimulateSuggestionDone()

        // Required state assertion immediately after successful Q2:
        XCTAssertNil(coordinator.debugPreviousRetrievalContext, "previousRetrievalContext == nil immediately after successful profile.core turn")
        XCTAssertNil(coordinator.debugPendingRetrievalDisposition)

        // Q3: Generic follow-up question must not resurrect stale Q1 context
        let t3 = t2.addingTimeInterval(5)
        coordinator.transcript.commit("How did you use it?", speaker: .them, now: t3)
        coordinator.requestSuggestion(mode: .reply)
        coordinator.debugSimulateSuggestionDone()

        XCTAssertFalse(
            coordinator.debugPreviousRetrievalContext?.itemIDs.contains("erp.serial-truncation") == true,
            "Q3 must not reuse old serial-truncation context from Q1"
        )
    }
}
