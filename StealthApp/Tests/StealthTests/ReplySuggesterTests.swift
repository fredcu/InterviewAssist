import XCTest
@testable import Stealth

@MainActor
final class ReplySuggesterTests: XCTestCase {
    func testSkipVariantsAreSkipped() {
        for raw in ["SKIP", "skip", " Skip. ", "SKIP\n"] {
            XCTAssertEqual(ReplySuggester.parse(raw), .skip, raw)
        }
    }

    func testRealAnswerIsKept() {
        XCTAssertEqual(ReplySuggester.parse(" Sure, I was the UAT rep. "), .reply("Sure, I was the UAT rep."))
        // An answer that merely mentions the word is not a skip.
        XCTAssertEqual(ReplySuggester.parse("I'd skip the workaround."), .reply("I'd skip the workaround."))
    }

    func testChineseDetectionAndLength() {
        XCTAssertTrue(ReplySuggester.isChinese("请你介绍一下你负责的项目。"))
        XCTAssertTrue(ReplySuggester.isChinese("你在SAP项目里做过UAT吗？"))
        XCTAssertFalse(ReplySuggester.isChinese("Tell me about UAT."))
        XCTAssertTrue(ReplySuggester.isLongEnough("你做过哪些项目？"))
        XCTAssertFalse(ReplySuggester.isLongEnough("好的，谢谢。"))
        XCTAssertTrue(ReplySuggester.isLongEnough("Tell me more."))
        XCTAssertFalse(ReplySuggester.isLongEnough("Yeah right."))
    }

    func testEmptyIsFailure() {
        XCTAssertEqual(ReplySuggester.parse("  \n"), .failed)
    }

    func testPromptLabelsSpeakers() {
        let lines = [
            TranscriptLine(speaker: .them, at: Date(), content: "Tell me about UAT."),
            TranscriptLine(speaker: .you, at: Date(), content: "Sure."),
        ]
        let prompt = ReplySuggester.transcriptPrompt(lines: lines, phone: false)
        XCTAssertTrue(prompt.contains("Them: Tell me about UAT.\nYou: Sure."))
    }

    func testEarlierSuggestedAnswerFollowsItsQuestion() {
        let q1 = TranscriptLine(speaker: .them, at: Date(), content: "Tell me about a time something went wrong.")
        let q2 = TranscriptLine(speaker: .them, at: Date(), content: "What was the result?")
        let prompt = ReplySuggester.transcriptPrompt(lines: [q1, q2], answers: [q1.id: "I traced the negative stock."], phone: false)
        XCTAssertTrue(prompt.contains(
            "Them: Tell me about a time something went wrong.\nFred (suggested answer, probably said): I traced the negative stock.\nThem: What was the result?"))
        XCTAssertTrue(prompt.contains("Answer ONLY the last transcript line (Them: What was the result?)"))
    }

    func testPhoneModeLabelsEveryLinePhone() {
        let lines = [TranscriptLine(speaker: .you, at: Date(), content: "Why this role?")]
        let prompt = ReplySuggester.transcriptPrompt(lines: lines, phone: true)
        XCTAssertTrue(prompt.contains("Phone: Why this role?"))
        XCTAssertFalse(prompt.contains("You:"))
    }

    /// "Tell me about your UAT experience" was answered as a behaviour question (about 80 words, 30+
    /// seconds spoken). An open experience question now has its own short tier — without touching the
    /// STAR rule for "tell me about a time" or the hypothetical rule beside it.
    func testOpenExperienceQuestionsGetTheirOwnShortTier() {
        let instructions = Config.replyInstructions

        XCTAssertTrue(instructions.contains("An open-ended experience question"))
        XCTAssertTrue(instructions.contains("\"tell me about your experience with X\""))
        XCTAssertTrue(instructions.contains("\"what's your background in X\""))
        XCTAssertTrue(instructions.contains("gets 2-3 sentences (under 50 words)"),
                      "the open tier must state a length the model can follow")

        // The tiers the new one sits between are unchanged.
        XCTAssertTrue(instructions.contains("a simple or factual question gets 1-2 sentences (under 30 words)"))
        XCTAssertTrue(instructions.contains("A behavioural question"))
        XCTAssertTrue(instructions.contains("\"tell me about a time\""))
        XCTAssertTrue(instructions.contains("gets 4-6 short spoken sentences"))
        XCTAssertTrue(instructions.contains("(under 100 words) organised as situation, task, action, result"))
        XCTAssertTrue(instructions.contains("For a hypothetical with no matching story, say how Fred would handle it"))
    }
}

@MainActor
final class ReplyStoreTests: XCTestCase {
    func testNewestFirstAndCapped() {
        let store = ReplyStore()
        for i in 0..<(Config.replyKeepCount + 2) { store.add(question: "q\(i)", english: "a\(i)") }
        XCTAssertEqual(store.cards.count, Config.replyKeepCount)
        XCTAssertEqual(store.cards.first?.english, "a\(Config.replyKeepCount + 1)")
    }

    func testLateDraftNeverReplacesFinalChinese() {
        let store = ReplyStore()
        let id = store.add(question: "q", english: "a")
        store.setChinese("最终", state: .final, for: id)
        store.setChinese("草稿", state: .draft, for: id)
        XCTAssertEqual(store.cards[0].chinese, "最终")
    }

    func testFailureKeepsDraft() {
        let store = ReplyStore()
        let id = store.add(question: "q", english: "a")
        store.setChinese("草稿", state: .draft, for: id)
        store.setChinese(nil, state: .failed, for: id)
        XCTAssertEqual(store.cards[0].chinese, "草稿")
        XCTAssertEqual(store.cards[0].chineseState, .draft)
    }

    func testClearEmptiesAndStopsThinking() {
        let store = ReplyStore()
        store.add(question: "q", english: "a")
        store.isThinking = true
        store.clear()
        XCTAssertTrue(store.cards.isEmpty)
        XCTAssertFalse(store.isThinking)
    }
}
