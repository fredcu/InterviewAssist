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
}
