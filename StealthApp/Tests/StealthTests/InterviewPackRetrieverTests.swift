import XCTest
@testable import Stealth

final class InterviewPackRetrieverTests: XCTestCase {
    private static let pack: InterviewPack = {
        let result = InterviewPackParser.parse(Data(InterviewPackRetrievalFixture.markdown.utf8), sourceFileName: "retrieval.md")
        precondition(result.diagnostics.isEmpty, "\(result.diagnostics)")
        return result.pack!
    }()
    private let retriever = InterviewPackRetriever(pack: InterviewPackRetrieverTests.pack)

    private func state(_ family: InterviewPackFamilyRef? = nil) -> InterviewPackRuntimeState {
        InterviewPackRuntimeState(activePackID: Self.pack.id, currentFamily: family)
    }

    private func ask(_ text: String, in family: InterviewPackFamilyRef? = nil) -> InterviewPackRetrievalResult {
        retriever.retrieve(text, state: state(family))
    }

    private func describe(_ r: InterviewPackRetrievalResult) -> String {
        "\(r.decision.rawValue) \(r.selected.map { "\($0.kind.rawValue):\($0.itemID)" } ?? "-") "
            + "broad=\(r.broadCandidates.map(\.itemID)) \(r.diagnostics.reason) score=\(r.diagnostics.score) margin=\(r.diagnostics.margin ?? -1)"
    }

    private func assertSelects(_ text: String, in family: InterviewPackFamilyRef? = nil, _ decision: InterviewPackDecision,
                               _ kind: InterviewPackMatchKind, _ itemID: String, file: StaticString = #filePath, line: UInt = #line) {
        let r = ask(text, in: family)
        XCTAssertEqual(r.decision, decision, "\(text) → \(describe(r))", file: file, line: line)
        XCTAssertEqual(r.selected?.kind, kind, "\(text) → \(describe(r))", file: file, line: line)
        XCTAssertEqual(r.selected?.itemID, itemID, "\(text) → \(describe(r))", file: file, line: line)
    }

    // MARK: - Fixture shape

    func testFixtureMirrorsProductionStructure() {
        let pack = Self.pack
        XCTAssertEqual(pack.primaryQuestions.count, 12)
        XCTAssertEqual(pack.starStories.map(\.id), (1...8).map { "STAR \($0)" } + ["Reserve STAR"])
        XCTAssertEqual(pack.starStories.last?.followUps.count, 4)
        XCTAssertEqual(pack.quickAnswers.count, 6)
        XCTAssertEqual(pack.globalBoundaries.count, 6)
    }

    // MARK: - Primary questions and variants

    func testQ01ToQ12MainPromptsSelectIntendedQuestion() {
        for question in Self.pack.primaryQuestions {
            assertSelects(question.title, .exact, .primaryQuestion, question.id)
            XCTAssertEqual(ask(question.title).proposedState.currentFamily, .question(question.id))
        }
    }

    func testRepresentativeVariantsAndParaphrasesSelectIntendedQuestion() {
        let cases: [(String, String)] = [
            ("Walk me through your background.", "Q01"),
            ("Tell us about putting safety first.", "Q02"),
            ("Tell me about a time you managed stakeholders who had conflicting priorities.", "Q03"),
            ("How did you deliver when you were short-staffed?", "Q04"),
            ("What continuous improvement have you led?", "Q05"),
            ("Tell me about finding the root cause of a problem.", "Q06"),
            ("Describe an ERP implementation you supported.", "Q07"),
            ("How have you used data to control costs?", "Q08"),
            ("Describe a stocktake that went wrong.", "Q09"),
            ("How would you measure warehouse performance?", "Q10"),
            ("How would you handle a material shortage?", "Q11"),
            ("Would you ever bypass a safety control to meet a deadline?", "Q12"),
        ]
        for (text, id) in cases { assertSelects(text, .exact, .primaryQuestion, id) }
    }

    func testWeakUnrelatedQuestionDoesNotForceQuestion() {
        for text in ["What is your favourite holiday destination?", "Do you like football?", "Tell me about a time you painted a fence purple."] {
            let r = ask(text)
            XCTAssertEqual(r.decision, .miss, "\(text) → \(describe(r))")
            XCTAssertNil(r.selected)
        }
    }

    // MARK: - Explicit follow-ups

    func testExplicitFollowUpInCurrentFamily() {
        assertSelects("How did you decide what to prioritise?", in: .question("Q02"), .followUp, .questionFollowUp, "Q02.F01")
        assertSelects("How much did you save?", in: .question("Q08"), .followUp, .questionFollowUp, "Q08.F01")
        assertSelects("Can you give a real example?", in: .question("Q12"), .followUp, .questionFollowUp, "Q12.F01")
        assertSelects("How much money did that save?", in: .question("Q08"), .followUp, .questionFollowUp, "Q08.F01")

        let r = ask("How much did you save?", in: .question("Q08"))
        XCTAssertEqual(r.proposedState.currentFamily, .question("Q08"))
        XCTAssertEqual(r.proposedState.lastMatchedItemID, "Q08.F01")
        XCTAssertEqual(r.proposedState.lastMatchKind, .questionFollowUp)
    }

    func testExplicitFollowUpFoundGloballySetsItsFamily() {
        assertSelects("Why Example Rail?", .followUp, .questionFollowUp, "Q01.F01")
        XCTAssertEqual(ask("Why Example Rail?").proposedState.currentFamily, .question("Q01"))
        assertSelects("You haven't worked in rail before. How would you manage that gap?", .followUp, .questionFollowUp, "Q01.F02")
    }

    // MARK: - Generic continuation

    func testGenericContinuationStaysInCurrentFamily() {
        assertSelects("What did you personally do?", in: .question("Q06"), .followUp, .contextualFollowUp, "Q06")
        assertSelects("Why?", in: .question("Q03"), .followUp, .contextualFollowUp, "Q03")
        // Q05 has no explicit result follow-up; the Reserve STAR's "What was the result?" must not steal it.
        assertSelects("What was the result?", in: .question("Q05"), .followUp, .contextualFollowUp, "Q05")

        for text in ["What happened next?", "What was your role?", "What changed?", "What did you learn?", "How did you decide?",
                     "How did they respond?", "Would you do anything differently?", "Can you explain that?", "Can you give me more detail?"] {
            let r = ask(text, in: .question("Q06"))
            XCTAssertEqual(r.selected?.kind, .contextualFollowUp, "\(text) → \(describe(r))")
            XCTAssertEqual(r.proposedState.currentFamily, .question("Q06"), text)
        }
    }

    func testGenericTurnWithoutFamilyIsMiss() {
        XCTAssertEqual(ask("Why?").decision, .miss)
        XCTAssertEqual(ask("What was the result?").decision, .miss)
    }

    func testWeakLexicalNoiseDoesNotBreakContinuity() {
        let r = ask("What did you personally do about the negative stock?", in: .question("Q06"))
        XCTAssertEqual(r.selected?.kind, .contextualFollowUp, describe(r))
        XCTAssertEqual(r.proposedState.currentFamily, .question("Q06"))
    }

    // MARK: - Topic switch

    func testStrongTopicSwitchLeavesCurrentFamily() {
        assertSelects("What ERP systems have you used?", in: .question("Q06"), .exact, .quickAnswer, "QA.erp-wms-sap")
        let erp = ask("What ERP systems have you used?", in: .question("Q06"))
        XCTAssertNil(erp.proposedState.currentFamily, "Quick Answer clears the family")

        assertSelects("SAP?", in: .question("Q03"), .exact, .quickAnswer, "QA.erp-wms-sap")
        assertSelects("What KPIs would you use?", in: .question("Q02"), .exact, .primaryQuestion, "Q10")
        XCTAssertEqual(ask("What KPIs would you use?", in: .question("Q02")).proposedState.currentFamily, .question("Q10"))
    }

    func testQuickAnswerExamplesFromDesign() {
        assertSelects("What ERP systems have you used? What about SAP?", .exact, .quickAnswer, "QA.erp-wms-sap")
        assertSelects("Tell me about forecasting and reporting.", .exact, .quickAnswer, "QA.forecasting-reporting")
        assertSelects("How do you manage inventory accuracy?", .exact, .quickAnswer, "QA.inventory-accuracy")
        assertSelects("What would you focus on in your first 90 days?", .exact, .quickAnswer, "QA.first-90-days")
    }

    func testShortStrongTopicsBreakContinuity() {
        assertSelects("Inventory accuracy?", in: .question("Q02"), .exact, .quickAnswer, "QA.inventory-accuracy")
        assertSelects("First 90 days?", in: .question("Q02"), .exact, .quickAnswer, "QA.first-90-days")
        assertSelects("Forecasting?", in: .question("Q02"), .exact, .quickAnswer, "QA.forecasting-reporting")
        assertSelects("Freight?", in: .question("Q02"), .exact, .quickAnswer, "QA.freight-and-carriers")
    }

    // MARK: - Direct STAR

    func testAutomationQuestionSelectsReserveStarDirectly() {
        let r = ask("Tell me about a time you used automation to improve a repetitive manual process.")
        XCTAssertEqual(r.decision, .exact, describe(r))
        XCTAssertEqual(r.selected?.kind, .story)
        XCTAssertEqual(r.selected?.itemID, "Reserve STAR")
        XCTAssertEqual(r.proposedState.currentFamily, .story("Reserve STAR"))

        let next = retriever.retrieve("Did it change the database directly?", state: r.proposedState)
        XCTAssertEqual(next.selected?.itemID, "Reserve STAR.F01", describe(next))
        XCTAssertEqual(next.selected?.kind, .storyFollowUp)
        XCTAssertEqual(next.proposedState.currentFamily, .story("Reserve STAR"))

        let result = retriever.retrieve("What was the result?", state: next.proposedState)
        XCTAssertEqual(result.selected?.itemID, "Reserve STAR.F04", describe(result))
        XCTAssertEqual(result.proposedState.currentFamily, .story("Reserve STAR"))
    }

    func testExactStarFollowUpMatchesGloballyAndSetsStoryFamily() {
        assertSelects("How did you manage the risk of the automation making hundreds of wrong changes?",
                      .followUp, .storyFollowUp, "Reserve STAR.F02")
        XCTAssertEqual(ask("Did it change the database directly?").proposedState.currentFamily, .story("Reserve STAR"))
    }

    func testDirectStarNeverBeatsStrongQuestionMatch() {
        assertSelects("Tell us about a time you managed competing priorities while maintaining safety and service delivery.",
                      .exact, .primaryQuestion, "Q02")
        assertSelects("Tell us about a time you had limited resources but still had to deliver.", .exact, .primaryQuestion, "Q04")
    }

    // MARK: - Broad

    func testBroadChallengeQuestion() {
        let r = ask("Tell me about a challenge you faced.")
        XCTAssertEqual(r.decision, .broad, describe(r))
        XCTAssertEqual(r.broadIntent, .pastExample)
        XCTAssertTrue((1...InterviewPackRetrievalTuning.maxBroadCandidates).contains(r.broadCandidates.count), describe(r))
    }

    func testBroadDifficultSituationIsNotArbitraryStory() {
        let r = ask("Tell me about a difficult situation.")
        XCTAssertEqual(r.decision, .broad, describe(r))
        XCTAssertNil(r.selected, describe(r))
        XCTAssertGreaterThanOrEqual(r.broadCandidates.count, 2)
        XCTAssertLessThanOrEqual(r.broadCandidates.count, 3)
        XCTAssertTrue(r.broadCandidates.allSatisfy { $0.kind == .broad })
    }

    func testBroadApproachAndPastExampleIntent() {
        let priorities = ask("How do you manage priorities?")
        XCTAssertEqual(priorities.decision, .broad, describe(priorities))
        XCTAssertEqual(priorities.broadIntent, .approach)
        XCTAssertLessThanOrEqual(priorities.broadCandidates.count, 3)

        let improved = ask("Tell me about a time you improved something.")
        XCTAssertEqual(improved.decision, .broad, describe(improved))
        XCTAssertEqual(improved.broadIntent, .pastExample)
    }

    func testBroadCandidatesAreBoundedAndDeduplicated() {
        let r = ask("Tell me about a difficult situation.")
        let ids = r.broadCandidates.map(\.itemID)
        XCTAssertEqual(Set(ids).count, ids.count)
        // A STAR never appears alongside the Q that already carries it as primary evidence.
        for q in Self.pack.primaryQuestions where ids.contains(q.id) {
            if let star = q.primaryEvidence, star.hasPrefix("STAR") { XCTAssertFalse(ids.contains(star), "\(q.id) + \(star)") }
        }
    }

    func testUnresolvedBroadDoesNotAdvanceFamily() {
        let r = ask("Tell me about a difficult situation.", in: .question("Q02"))
        XCTAssertEqual(r.decision, .broad, describe(r))
        XCTAssertNil(r.selected)
        XCTAssertNil(r.proposedState.currentFamily)
        XCTAssertNil(r.proposedState.lastMatchedItemID)
        XCTAssertEqual(r.proposedState.lastMatchKind, .broad)

        // Phase 3 adopts one bounded candidate through the helper.
        let chosen = r.broadCandidates[0]
        XCTAssertEqual(r.proposedState.applying(chosen).currentFamily, chosen.family)
    }

    func testCurrentFamilyWhyIsFollowUpNotBroad() {
        let r = ask("Why?", in: .question("Q03"))
        XCTAssertEqual(r.decision, .followUp)
        XCTAssertTrue(r.broadCandidates.isEmpty)
    }

    // MARK: - Miss

    func testClearlyUnrelatedPersonalExampleIsMiss() {
        let r = ask("Tell me about a time you organised a charity bake sale.")
        XCTAssertEqual(r.decision, .miss, describe(r))
        XCTAssertNil(r.selected)
        XCTAssertTrue(r.broadCandidates.isEmpty)
    }

    func testNewTopicMissDoesNotReuseStaleFamily() {
        let r = ask("What are your salary expectations?", in: .question("Q06"))
        XCTAssertEqual(r.decision, .miss, describe(r))
        XCTAssertNil(r.proposedState.currentFamily)
        XCTAssertNil(r.proposedState.lastMatchedItemID)
    }

    /// The retriever is built from the pack alone — it has no Matrix, network or LLM
    /// dependency to call — so a miss is only a decision value for Phase 3 to act on.
    func testMissIsAPureDecision() {
        let r = InterviewPackRetriever(pack: Self.pack).retrieve("Tell me about a time you organised a charity bake sale.", state: InterviewPackRuntimeState())
        XCTAssertEqual(r.decision, .miss)
        XCTAssertEqual(r.diagnostics.signal, "none")
    }

    // MARK: - State

    func testStateTransitions() {
        let primary = ask("What KPIs would you use to manage warehouse performance?")
        XCTAssertEqual(primary.proposedState, InterviewPackRuntimeState(activePackID: Self.pack.id, currentFamily: .question("Q10"),
                                                                         lastMatchedItemID: "Q10", lastMatchKind: .primaryQuestion))
        let contextual = retriever.retrieve("Why?", state: primary.proposedState)
        XCTAssertEqual(contextual.proposedState.currentFamily, .question("Q10"))
        XCTAssertEqual(contextual.proposedState.lastMatchKind, .contextualFollowUp)

        let quick = retriever.retrieve("SAP?", state: contextual.proposedState)
        XCTAssertNil(quick.proposedState.currentFamily)
        XCTAssertEqual(quick.proposedState.lastMatchedItemID, "QA.erp-wms-sap")
    }

    func testActivePackChangeResetsFamily() {
        let stale = InterviewPackRuntimeState(activePackID: UUID(), currentFamily: .question("Q03"), lastMatchedItemID: "Q03", lastMatchKind: .primaryQuestion)
        let r = retriever.retrieve("Why?", state: stale)
        XCTAssertEqual(r.decision, .miss, "another pack's family must not carry over")
        XCTAssertEqual(r.proposedState.activePackID, Self.pack.id)
        XCTAssertNil(r.proposedState.currentFamily)
    }

    func testDiagnosticsExplainDecision() {
        let r = ask("What KPIs would you use?", in: .question("Q02"))
        XCTAssertTrue(r.diagnostics.newTopic)
        XCTAssertNotNil(r.diagnostics.margin)
        XCTAssertGreaterThanOrEqual(r.diagnostics.score, InterviewPackRetrievalTuning.exactMinimum)
        XCTAssertFalse(r.diagnostics.reason.isEmpty)
    }

    func testRetrievalIsDeterministic() {
        for text in ["Tell me about a difficult situation.", "SAP?", "How much did you save?"] {
            XCTAssertEqual(ask(text, in: .question("Q08")), ask(text, in: .question("Q08")))
        }
    }
}
