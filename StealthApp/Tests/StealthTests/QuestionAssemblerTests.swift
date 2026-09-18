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

    func testStopsOnExcessiveTimeGap() {
        let now = Date()
        let lines: [TranscriptLine] = [
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-20), content: "Old question that was asked long ago."),
            // Gap > 8 seconds between -20 and -5 (15 seconds)
            TranscriptLine(speaker: .them, at: now.addingTimeInterval(-5), content: "Current question here."),
            TranscriptLine(speaker: .them, at: now, content: "Follow-up detail.")
        ]

        let assembled = assembler.assemble(from: lines)

        XCTAssertEqual(assembled.lineCount, 2)
        XCTAssertFalse(assembled.text.contains("Old question"))
        XCTAssertTrue(assembled.text.contains("Current question"))
        XCTAssertTrue(assembled.text.contains("Follow-up detail"))
    }

    func testEmptyTranscriptReturnsEmpty() {
        let assembled = assembler.assemble(from: [])
        XCTAssertEqual(assembled, AssembledQuestion.empty)
    }

    // MARK: - Consumed Marker Regression Tests

    func testTwoDifferentQuestionsUnder8SecondsApartAssembly() {
        let t0 = Date()
        let q1 = TranscriptLine(speaker: .them, at: t0, content: "What ERP systems have you used?")
        let q2 = TranscriptLine(speaker: .them, at: t0.addingTimeInterval(5), content: "Tell me about your inventory management experience.")
        let lines = [q1, q2]

        // Without marker, <8s gap would merge both lines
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
