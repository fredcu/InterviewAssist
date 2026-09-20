import XCTest
@testable import Stealth

final class QuestionAssemblerTests: XCTestCase {
    private var assembler: QuestionAssembler!

    override func setUp() {
        super.setUp()
        assembler = QuestionAssembler()
    }

    func testMultiLineERPAssembly() {
        let now = Date()
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-4), content: "What ERP systems have you used?"),
            TranscriptLine(speaker: .them, at: now, content: "What about SAP?")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 2)
        XCTAssertTrue(assembled.text.contains("What ERP systems have you used?"))
        XCTAssertTrue(assembled.text.contains("What about SAP?"))
    }

    func testScenarioAssemblyPreservesConstraints() {
        let now = Date()
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-10), content: "Imagine a key supplier tells you production will be delayed by two weeks."),
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-5), content: "You have customer orders due next week and inventory is already low."),
            TranscriptLine(speaker: .them, at: now, content: "What would you do?")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 3)
        XCTAssertTrue(assembled.containsScenarioCue)
        XCTAssertTrue(assembled.text.contains("Imagine a key supplier"))
        XCTAssertTrue(assembled.text.contains("customer orders due next week"))
        XCTAssertTrue(assembled.text.contains("What would you do?"))
    }

    func testStopsOnYouLine() {
        let now = Date()
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-12), content: "Earlier question that should be excluded?"),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(-8), content: "My previous answer here."),
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-3), content: "What ERP systems have you used?"),
            TranscriptLine(speaker: .them, at: now, content: "What about SAP?")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 2)
        XCTAssertFalse(assembled.text.contains("Earlier question"))
        XCTAssertFalse(assembled.text.contains("My previous answer"))
        XCTAssertTrue(assembled.text.contains("What ERP systems have you used?"))
        XCTAssertTrue(assembled.text.contains("What about SAP?"))
    }

    func testPreservesInterviewerTurnAcrossLargeTimeGaps() {
        let now = Date()
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-20), content: "First part of the interviewer statement."),
            // Gap > 8 seconds between -20 and -5 (15 seconds)
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-5), content: "Second part after a pause."),
            TranscriptLine(speaker: .them, at: now, content: "Follow-up question.")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 3)
        XCTAssertTrue(assembled.text.contains("First part of the interviewer statement."))
        XCTAssertTrue(assembled.text.contains("Second part after a pause."))
        XCTAssertTrue(assembled.text.contains("Follow-up question."))
    }

    func testEmptyTranscriptReturnsEmpty() {
        let assembled = assembler.assemble(from: [])
        XCTAssertEqual(assembled, AssembledQuestion.empty)
    }

    func testPhoneConversationUsesOnlyMicLinesAndKeepsMixedOrder() {
        let now = Date()
        let assembled = assembler.assemblePhoneConversation(from: [
            TranscriptLine(speaker: .them, at: now, content: "Ignored system audio"),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(1), content: "Can you tell me about purchasing?"),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(2), content: "I handled local and overseas purchasing."),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(3), content: "How do you manage urgent purchase orders?")
        ])

        XCTAssertEqual(assembled.lineCount, 3)
        XCTAssertFalse(assembled.text.contains("Ignored system audio"))
        XCTAssertEqual(
            assembled.text,
            "Can you tell me about purchasing?\nI handled local and overseas purchasing.\nHow do you manage urgent purchase orders?"
        )
    }

    func testPhoneRoutingHintUsesOnlyLatestMicLine() {
        let now = Date()
        let hint = assembler.assemblePhoneRoutingHint(from: [
            TranscriptLine(speaker: .them, at: now, content: "Ignored system audio"),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(1), content: "Can you tell me about purchasing?"),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(2), content: "I handled local and overseas purchasing."),
            TranscriptLine(speaker: .you, at: now.addingTimeInterval(3), content: "How do you manage urgent purchase orders?")
        ])

        XCTAssertEqual(hint.lineCount, 1)
        XCTAssertEqual(hint.text, "How do you manage urgent purchase orders?")
        XCTAssertEqual(hint.startedAt, now.addingTimeInterval(3))
        XCTAssertEqual(hint.endedAt, now.addingTimeInterval(3))
        XCTAssertFalse(hint.text.contains("purchasing experience"))
    }

    func testPhoneRoutingHintWithNoMicLinesReturnsEmpty() {
        let now = Date()
        let hint = assembler.assemblePhoneRoutingHint(from: [
            TranscriptLine(speaker: .them, at: now, content: "Ignored system audio")
        ])
        XCTAssertEqual(hint, AssembledQuestion.empty)
    }

    // MARK: - Long-Scenario & Long-Question Regression Tests

    func testLongScenarioWithLargePausesPreserved() {
        let t0 = Date()
        // Spans roughly 80 seconds with multiple adjacent pauses > 8s (18s, 20s, 20s, 22s)
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: t0, content: "You are responsible for two urgent requests from different managers."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(18), content: "One affects a customer commitment."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(38), content: "The other affects an internal reporting deadline."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(58), content: "There are dependencies on Finance and warehouse operations."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(80), content: "How do you choose which to tackle first?")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 5)
        XCTAssertTrue(assembled.text.contains("You are responsible for two urgent requests from different managers."))
        XCTAssertTrue(assembled.text.contains("One affects a customer commitment."))
        XCTAssertTrue(assembled.text.contains("The other affects an internal reporting deadline."))
        XCTAssertTrue(assembled.text.contains("There are dependencies on Finance and warehouse operations."))
        XCTAssertTrue(assembled.text.contains("How do you choose which to tackle first?"))
        XCTAssertEqual(assembled.startedAt, t0)
        XCTAssertEqual(assembled.endedAt, t0.addingTimeInterval(80))
    }

    func testLongOrdinaryMultiPartQuestionPreservedWithoutScenarioCues() {
        let t0 = Date()
        // Spans 55 seconds (> 45s normal lookback) without any scenario cues
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: t0, content: "I'd like to understand your background."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(15), content: "First, talk me through the ERP systems you have used."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(35), content: "Then explain your role in UAT."),
            TranscriptLine(speaker: .them, at: t0.addingTimeInterval(55), content: "Finally, what was your involvement after go-live?")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 4)
        XCTAssertTrue(assembled.text.contains("I'd like to understand your background."))
        XCTAssertTrue(assembled.text.contains("First, talk me through the ERP systems you have used."))
        XCTAssertTrue(assembled.text.contains("Then explain your role in UAT."))
        XCTAssertTrue(assembled.text.contains("Finally, what was your involvement after go-live?"))
    }

    func testMaxCharacterLimitEnforcesSafetyCap() {
        let now = Date()
        // Create an excessively long turn (> 4000 characters)
        let longPreamble = String(repeating: "Detailed background context on operational workflows. ", count: 85) // ~4675 chars
        let finalQuestion = "Given all this, what is your first step?"
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-10), content: longPreamble),
            TranscriptLine(speaker: .them, at: now, content: finalQuestion)
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.text.count, QuestionAssembler.maxCharacterLimit)
        XCTAssertTrue(assembled.text.contains(finalQuestion))
    }

    // MARK: - Consumed Marker Regression Tests

    func testTwoDifferentQuestionsUnder8SecondsApartAssembly() {
        let t0 = Date()
        let q1 = TranscriptLine(speaker: .them, at: t0, content: "What ERP systems have you used?")
        let q2 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(5), content: "Tell me about your inventory management experience.")
        let lines = [q1, q2]

        // Without marker, contiguous unconsumed them lines are merged as current turn
        let merged = assembler.assemble(from: lines)
        XCTAssertEqual(merged.lineCount, 2)

        // With marker consumed through q1:
        let secondAssembly = assembler.assemble(from: lines, afterConsumedID: q1.id, afterConsumedAt: q1.at)

        XCTAssertEqual(secondAssembly.lineCount, 1)
        XCTAssertEqual(secondAssembly.text, "Tell me about your inventory management experience.")
        XCTAssertFalse(secondAssembly.text.contains("What ERP systems have you used?"))
        XCTAssertFalse(secondAssembly.text.contains("ERP"))
    }

    func testNewQuestionSplitByVADAfterConsumedMarker() {
        let t0 = Date()
        let q1 = TranscriptLine(speaker: .them, at: t0, content: "What ERP systems have you used?")
        let chunk1 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(15), content: "Imagine a supplier is delayed by two weeks.")
        let chunk2 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(18), content: "What would you do?")
        let lines = [q1, chunk1, chunk2]

        let secondAssembly = assembler.assemble(from: lines, afterConsumedID: q1.id, afterConsumedAt: q1.at)

        XCTAssertEqual(secondAssembly.lineCount, 2)
        XCTAssertTrue(secondAssembly.text.contains("Imagine a supplier is delayed by two weeks."))
        XCTAssertTrue(secondAssembly.text.contains("What would you do?"))
        XCTAssertFalse(secondAssembly.text.contains("ERP"))
    }

    func testMarkerRolloverFallbackPreventsOlderLinesFromBecomingEligible() {
        let t0 = Date()
        let q1 = TranscriptLine(speaker: .them, at: t0, content: "Old question 1")
        let q2 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(2), content: "Old question 2")
        let lines = [q1, q2]

        // Consumed line ID is evicted from history (unknown UUID), but timestamp fallback is t0 + 2
        let evictedID = UUID()
        let consumedAt = t0.addingTimeInterval(2)

        let assemblyWithNoNewLines = assembler.assemble(from: lines, afterConsumedID: evictedID, afterConsumedAt: consumedAt)
        XCTAssertEqual(assemblyWithNoNewLines, AssembledQuestion.empty)

        // Now a genuinely new line arrives strictly after consumedAt
        let newLine = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(5), content: "Brand new interviewer question")
        let updatedLines = [q1, q2, newLine]

        let newAssembly = assembler.assemble(from: updatedLines, afterConsumedID: evictedID, afterConsumedAt: consumedAt)
        XCTAssertEqual(newAssembly.lineCount, 1)
        XCTAssertEqual(newAssembly.text, "Brand new interviewer question")
    }

    func testUnconsumedLinesHelper() {
        let t0 = Date()
        let line1 = TranscriptLine(speaker: .them, at: t0, content: "L1")
        let line2 = TranscriptLine(speaker: .you, at: t0.addingTimeInterval(1), content: "L2")
        let line3 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(2), content: "L3")
        let lines = [line1, line2, line3]

        // No marker
        XCTAssertEqual(QuestionAssembler.unconsumedLines(from: lines).count, 3)

        // Matching ID
        let sliceAfterL1 = QuestionAssembler.unconsumedLines(from: lines, lastConsumedID: line1.id, lastConsumedAt: line1.at)
        XCTAssertEqual(sliceAfterL1.map { $0.content }, ["L2", "L3"])

        // Last line matching ID
        let sliceAfterL3 = QuestionAssembler.unconsumedLines(from: lines, lastConsumedID: line3.id, lastConsumedAt: line3.at)
        XCTAssertTrue(sliceAfterL3.isEmpty)

        // Missing ID with timestamp fallback
        let missingID = UUID()
        let sliceFallback = QuestionAssembler.unconsumedLines(from: lines, lastConsumedID: missingID, lastConsumedAt: t0.addingTimeInterval(1))
        XCTAssertEqual(sliceFallback.map { $0.content }, ["L3"])
    }
}
