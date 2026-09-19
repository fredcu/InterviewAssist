import XCTest
@testable import Stealth

@MainActor
final class AppCoordinatorRegressionTests: XCTestCase {
    private var coordinator: AppCoordinator!

    override func setUp() {
        super.setUp()
        coordinator = AppCoordinator()
        coordinator.isRunning = true
    }

    func testDuplicateHotkeyDoesNotReuseInterviewerQuestion() {
        let now = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: now)

        let firstLineID = coordinator.transcript.lines.first?.id
        XCTAssertNotNil(firstLineID)

        // First trigger: attempts reply for ERP question and consumes it
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, firstLineID)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, now)

        // Second trigger without any new completed Them line
        coordinator.requestSuggestion(mode: .reply)

        // Guard should block: no new request sent, status message updated
        XCTAssertEqual(coordinator.statusMessage, "No new interviewer question detected yet.")
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, firstLineID)
    }

    func testTwoDifferentQuestionsUnder8SecondsApart() {
        let t0 = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: t0)

        // First question consumed
        coordinator.requestSuggestion(mode: .reply)
        let q1ID = coordinator.debugLastConsumedThemLineID
        XCTAssertNotNil(q1ID)

        // Second question arrives 5 seconds later (< 8 seconds)
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("Tell me about your inventory management experience.", speaker: .them, now: t1)
        let q2Line = coordinator.transcript.lines.last
        XCTAssertNotNil(q2Line)

        // Second trigger
        coordinator.requestSuggestion(mode: .reply)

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

        // VAD-split chunks
        let t1 = t0.addingTimeInterval(15)
        let t2 = t0.addingTimeInterval(18)
        coordinator.transcript.commit("Imagine a supplier is delayed by two weeks.", speaker: .them, now: t1)
        coordinator.transcript.commit("What would you do?", speaker: .them, now: t2)

        coordinator.requestSuggestion(mode: .reply)

        // Marker must have advanced through the latest chunk (chunk 2)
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
        XCTAssertEqual(coordinator.debugLastConsumedThemLineID, newLine?.id)
        XCTAssertEqual(coordinator.debugLastConsumedThemAt, t1)
    }

    func testSessionResetClearsConsumedMarker() async {
        let t0 = Date()
        coordinator.transcript.commit("What ERP systems have you used?", speaker: .them, now: t0)

        coordinator.requestSuggestion(mode: .reply)
        XCTAssertNotNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNotNil(coordinator.debugLastConsumedThemAt)

        await coordinator.stop()

        XCTAssertNil(coordinator.debugLastConsumedThemLineID)
        XCTAssertNil(coordinator.debugLastConsumedThemAt)
        XCTAssertNil(coordinator.debugPreviousRetrievalContext)
    }

    func testFollowUpTurnRecordsAndReusesPreviousRetrievalContext() {
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)

        coordinator.requestSuggestion(mode: .reply)

        // Previous retrieval context should be set after turn 1
        let prevContext = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(prevContext)
        XCTAssertTrue(
            prevContext?.itemIDs.contains("erp.serial-truncation") == true ||
            prevContext?.itemIDs.contains("erp.negative-stock") == true
        )

        // Turn 2: Follow-up question arrives
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("What was the outcome?", speaker: .them, now: t1)

        coordinator.requestSuggestion(mode: .reply)

        // Context should still be maintained
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext)
    }

    func testExplicitBoundaryOverridesPriorRetrievalContext() {
        let t0 = Date()
        coordinator.transcript.commit("Tell me about a system issue you identified and resolved.", speaker: .them, now: t0)
        coordinator.requestSuggestion(mode: .reply)
        XCTAssertNotNil(coordinator.debugPreviousRetrievalContext)

        // Turn 2: Explicit SAP boundary question arrives
        let t1 = t0.addingTimeInterval(5)
        coordinator.transcript.commit("What experience do you have with SAP?", speaker: .them, now: t1)
        coordinator.requestSuggestion(mode: .reply)

        // Previous retrieval context should be updated to SAP / ERP core, not the old issue
        let updatedContext = coordinator.debugPreviousRetrievalContext
        XCTAssertNotNil(updatedContext)
        XCTAssertTrue(
            updatedContext?.itemIDs.contains("boundaries.systems") == true ||
            updatedContext?.itemIDs.contains("erp.systems.core") == true
        )
        XCTAssertFalse(updatedContext?.itemIDs.contains("erp.serial-truncation") == true)
    }
}
