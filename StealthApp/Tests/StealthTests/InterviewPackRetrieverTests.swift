import XCTest
@testable import Stealth

final class InterviewPackRetrieverTests: XCTestCase {
    private static let pack: InterviewPack = {
        let result = InterviewPackParser.parse(Data(InterviewPackRetrievalFixture.markdown.utf8), sourceFileName: "retrieval.md")
        precondition(result.diagnostics.isEmpty, "\(result.diagnostics)")
        return result.pack!
    }()
    private let retriever = InterviewPackRetriever(pack: InterviewPackRetrieverTests.pack)

    private func ask(_ text: String, in family: InterviewPackFamilyRef? = nil) -> InterviewPackRetrievalResult {
        retriever.retrieve(text, state: InterviewPackRuntimeState(activePackID: Self.pack.id, currentFamily: family))
    }

    private func describe(_ r: InterviewPackRetrievalResult) -> String {
        "\(r.decision.rawValue) \(r.selected.map { "\($0.kind.rawValue):\($0.itemID)" } ?? "-") "
            + "domain=\(r.diagnostics.domain?.rawValue ?? "-") \(r.diagnostics.reason) score=\(r.diagnostics.score) margin=\(r.diagnostics.margin ?? -1)"
    }

    private func assertSelects(_ text: String, in family: InterviewPackFamilyRef? = nil, _ decision: InterviewPackDecision,
                               _ kind: InterviewPackMatchKind, _ itemID: String, file: StaticString = #filePath, line: UInt = #line) {
        let r = ask(text, in: family)
        XCTAssertEqual(r.decision, decision, "\(text) → \(describe(r))", file: file, line: line)
        XCTAssertEqual(r.selected?.kind, kind, "\(text) → \(describe(r))", file: file, line: line)
        XCTAssertEqual(r.selected?.itemID, itemID, "\(text) → \(describe(r))", file: file, line: line)
    }

    private func assertMiss(_ text: String, in family: InterviewPackFamilyRef? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let r = ask(text, in: family)
        XCTAssertEqual(r.decision, .miss, "\(text) → \(describe(r))", file: file, line: line)
        XCTAssertNil(r.selected, file: file, line: line)
        XCTAssertNil(r.proposedState.currentFamily, file: file, line: line)
    }

    func testFixtureShape() {
        XCTAssertEqual(Self.pack.questions.map(\.id), (1...16).map { String(format: "Q%02d", $0) })
        XCTAssertEqual(Self.pack.broadQuestions.map(\.id), ["B01", "B02", "B03", "B04"])
        XCTAssertEqual(Self.pack.starStories.count, 9)
        XCTAssertEqual(Self.pack.globalBoundaries.count, 6)
    }

    // MARK: - Questions

    func testCanonicalQuestionTitlesSelectTheirBlock() {
        for q in Self.pack.questions {
            assertSelects(q.title, .exact, .question, q.id)
            XCTAssertEqual(ask(q.title).proposedState.currentFamily, .question(q.id))
        }
    }

    func testPossiblePhrasingsSelectTheirBlock() {
        for q in Self.pack.questions + Self.pack.broadQuestions {
            for phrasing in q.possiblePhrasings {
                let r = ask(phrasing)
                XCTAssertEqual(r.selected?.itemID, q.id, "\(phrasing) → \(describe(r))")
            }
        }
    }

    func testRepresentativeParaphrasesSelectIntendedQuestion() {
        let cases: [(String, String)] = [
            ("Walk me through your background.", "Q01"),
            ("Tell me about a time you had to manage competing priorities while keeping safety and service delivery.", "Q02"),
            ("How did you deliver when you had fewer pickers?", "Q04"),
            ("Tell me about finding the root cause of a stock discrepancy.", "Q06"),
            ("Describe the ERP implementation you supported.", "Q07"),
            ("Which KPIs would you use to measure warehouse performance?", "Q10"),
            ("What would you do if a critical material was unavailable?", "Q11"),
            ("Tell me about a time you protected inventory accuracy during stocktake.", "Q09"),
        ]
        for (text, id) in cases { assertSelects(text, .exact, .question, id) }
    }

    func testTechnicalQuestionsAreOrdinaryQuestionBlocks() {
        assertSelects("SAP?", .exact, .question, "Q13")
        assertSelects("What ERP systems have you used? What about SAP?", .exact, .question, "Q13")
        assertSelects("Forecasting?", .exact, .question, "Q14")
        assertSelects("Inventory accuracy?", .exact, .question, "Q15")
        assertSelects("First 90 days?", .exact, .question, "Q16")
    }

    func testSpecificQuestionsSearchQuestionsOnly() {
        for text in ["What ERP systems have you used? What about SAP?",
                     "Tell me about a time you protected inventory accuracy during stocktake.",
                     "What would you do if a critical material was unavailable?",
                     "Which KPIs would you use to manage warehouse performance?"] {
            XCTAssertEqual(retriever.domain(for: text), .questions, text)
            XCTAssertEqual(ask(text).selected?.kind, .question, text)
        }
    }

    // MARK: - Broad Questions

    func testBroadQuestionsSelectBroadBlocks() {
        assertSelects("Tell me about a challenge you faced.", .exact, .broadQuestion, "B01")
        assertSelects("Describe a difficult situation.", .exact, .broadQuestion, "B01")
        assertSelects("How do you manage priorities?", .exact, .broadQuestion, "B02")
        assertSelects("How do you work under pressure?", .exact, .broadQuestion, "B02")
        assertSelects("How do you manage stakeholders?", .exact, .broadQuestion, "B03")
        assertSelects("How do you solve problems?", .exact, .broadQuestion, "B04")
        XCTAssertEqual(ask("How do you manage priorities?").proposedState.currentFamily, .broad("B02"))
    }

    func testBroadClassificationIsDecidedBeforeScoring() {
        for text in ["Tell me about a challenge you faced.", "Describe a difficult situation.", "How do you manage priorities?",
                     "How do you work under pressure?", "How do you manage stakeholders?", "How do you solve problems?"] {
            XCTAssertEqual(retriever.domain(for: text), .broadQuestions, text)
        }
    }

    func testBroadQueryNeverSelectsQuestionOrStar() {
        for text in ["Tell me about a challenge you faced.", "How do you manage priorities?", "Tell me about a difficult problem."] {
            let r = ask(text)
            XCTAssertNotEqual(r.selected?.kind, .question, "\(text) → \(describe(r))")
            XCTAssertFalse(r.selected?.itemID.hasPrefix("STAR") ?? false)
            XCTAssertFalse(r.selected?.itemID.hasPrefix("Q") ?? false, "\(text) → \(describe(r))")
        }
    }

    func testUnmappedBroadWordingIsMiss() {
        assertMiss("Tell me about a time you failed.")
        assertMiss("What are your weaknesses?")
        XCTAssertEqual(ask("What are your weaknesses?").diagnostics.domain, .broadQuestions)
    }

    func testUnrelatedQuestionsMiss() {
        assertMiss("What is your favourite holiday destination?")
        assertMiss("Tell me about a time you organised a charity bake sale.")
        assertMiss("Tell me about a time you used automation to improve a repetitive manual process.")
    }

    // MARK: - Follow-ups

    func testExplicitFollowUpsAreParentScoped() {
        assertSelects("How much did you save?", in: .question("Q08"), .followUp, .followUp, "Q08.F01")
        assertSelects("What did you learn?", in: .broad("B01"), .followUp, .followUp, "B01.F02")
        assertSelects("How did you decide what to prioritise?", in: .question("Q02"), .followUp, .followUp, "Q02.F01")
        assertSelects("Can you give a real example?", in: .question("Q12"), .followUp, .followUp, "Q12.F01")

        let r = ask("How much did you save?", in: .question("Q08"))
        XCTAssertEqual(r.proposedState, InterviewPackRuntimeState(activePackID: Self.pack.id, currentFamily: .question("Q08"),
                                                                   lastMatchedItemID: "Q08.F01", lastMatchKind: .followUp))
    }

    func testSameFollowUpTextUnderTwoParentsFollowsTheCurrentParent() {
        assertSelects("Did anyone push back?", in: .question("Q02"), .followUp, .followUp, "Q02.F02")
        assertSelects("Did anyone push back?", in: .question("Q06"), .followUp, .followUp, "Q06.F02")
    }

    func testFollowUpsAreNeverSearchedGlobally() {
        assertMiss("How much did you save?")
        // Another parent's follow-up is not reachable from the current parent.
        let r = ask("How much did you save?", in: .question("Q03"))
        XCTAssertNotEqual(r.selected?.itemID, "Q08.F01", describe(r))
        XCTAssertNotEqual(r.selected?.kind, .followUp, describe(r))
    }

    func testGenericProbesStayInCurrentParent() {
        assertSelects("Why?", in: .question("Q06"), .followUp, .contextualFollowUp, "Q06")
        assertSelects("Can you explain that?", in: .broad("B02"), .followUp, .contextualFollowUp, "B02")
        for text in ["What happened next?", "What did you personally do?", "What was your role?", "What was the result?",
                     "Would you do anything differently?", "Can you give me more detail?"] {
            let r = ask(text, in: .question("Q06"))
            XCTAssertEqual(r.selected?.kind, .contextualFollowUp, "\(text) → \(describe(r))")
            XCTAssertEqual(r.proposedState.currentFamily, .question("Q06"), text)
        }
    }

    func testDetailedTurnAboutParentStaysInParent() {
        assertSelects("What did you personally do about the negative stock?", in: .question("Q06"), .followUp, .contextualFollowUp, "Q06")
    }

    func testGenericTurnWithoutParentIsMiss() {
        assertMiss("Why?")
        assertMiss("What was the result?")
    }

    // MARK: - Topic change

    func testNewFullQuestionBreaksContinuity() {
        assertSelects("SAP?", in: .question("Q06"), .exact, .question, "Q13")
        XCTAssertEqual(ask("SAP?", in: .question("Q06")).proposedState.currentFamily, .question("Q13"))
        XCTAssertTrue(ask("SAP?", in: .question("Q06")).diagnostics.newTopic)

        assertSelects("How do you manage inventory accuracy?", in: .broad("B02"), .exact, .question, "Q15")
        assertSelects("How do you manage priorities?", in: .question("Q03"), .exact, .broadQuestion, "B02")
        XCTAssertEqual(ask("How do you manage priorities?", in: .question("Q03")).proposedState.currentFamily, .broad("B02"))
    }

    func testMissClearsStaleFamily() {
        assertMiss("What are your salary expectations?", in: .question("Q06"))
    }

    // MARK: - State

    func testStateStoresQuestionOrBroadFamilyOnly() {
        XCTAssertEqual(ask("What KPIs would you use?").proposedState.currentFamily, .question("Q10"))
        XCTAssertEqual(ask("How do you solve problems?").proposedState.currentFamily, .broad("B04"))
        XCTAssertEqual(ask("Why?", in: .broad("B04")).proposedState.lastMatchKind, .contextualFollowUp)
    }

    func testActivePackChangeResetsFamily() {
        let stale = InterviewPackRuntimeState(activePackID: UUID(), currentFamily: .question("Q03"), lastMatchedItemID: "Q03", lastMatchKind: .question)
        let r = retriever.retrieve("Why?", state: stale)
        XCTAssertEqual(r.decision, .miss)
        XCTAssertEqual(r.proposedState, InterviewPackRuntimeState(activePackID: Self.pack.id))
    }

    func testRetrievalIsDeterministic() {
        for text in ["Describe a difficult situation.", "SAP?", "How much did you save?"] {
            XCTAssertEqual(ask(text, in: .question("Q08")), ask(text, in: .question("Q08")))
        }
    }
}
