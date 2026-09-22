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

    func testSpecificQuestionsResolveInQuestionsLayer() {
        for text in ["What ERP systems have you used? What about SAP?",
                     "Tell me about a time you protected inventory accuracy during stocktake.",
                     "What would you do if a critical material was unavailable?",
                     "Which KPIs would you use to manage warehouse performance?"] {
            let r = ask(text)
            XCTAssertEqual(r.selected?.kind, .question, "\(text) → \(describe(r))")
            XCTAssertEqual(r.diagnostics.domain, .questions, text)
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

    func testBroadQuestionsAreReachedOnlyAfterQuestionsMisses() {
        for text in ["Tell me about a challenge you faced.", "Describe a difficult situation.", "How do you manage priorities?",
                     "How do you work under pressure?", "How do you solve problems?"] {
            let r = ask(text)
            XCTAssertEqual(r.diagnostics.domain, .broadQuestions, "\(text) → \(describe(r))")
            XCTAssertEqual(r.diagnostics.reason, "no Questions match; Broad Questions match", text)
        }
    }

    /// Every Broad Questions wording must be reachable: the Questions layer must not clear its
    /// gates on it first.
    func testNoBroadWordingIsShadowedByQuestionsLayer() {
        let shadowed = retriever.shadowedBroadWordings()
        XCTAssertTrue(shadowed.isEmpty, "\(shadowed)")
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
        XCTAssertEqual(ask("What are your weaknesses?").diagnostics.reason, "no Questions or Broad Questions match")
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

    func testCuedProbeAboutParentStaysInParent() {
        assertSelects("What did you personally do about the negative stock?", in: .question("Q06"), .followUp, .contextualFollowUp, "Q06")
        assertSelects("Tell me more about the batch picking.", in: .question("Q05"), .followUp, .contextualFollowUp, "Q05")
    }

    /// UAT hotfix 1: a bare deictic reference ("that"/"it"/"this") with too little independent
    /// topic content of its own stays in the current Pack parent instead of missing into Matrix.
    func testDeicticProbesStayInCurrentParent() {
        assertSelects("How would you learn that quickly?", in: .question("Q13"), .followUp, .contextualFollowUp, "Q13")
        assertSelects("Which part of it would you learn first?", in: .question("Q13"), .followUp, .contextualFollowUp, "Q13")
        assertSelects("Can you explain that in more detail?", in: .question("Q13"), .followUp, .contextualFollowUp, "Q13")
        assertSelects("How would you use this in practice?", in: .question("Q13"), .followUp, .contextualFollowUp, "Q13")
    }

    /// UAT hotfix 1.1: a single leftover topic word after removing framing/generic words is
    /// not automatically "too little topic content" — a strong, specific one-word prepared
    /// topic switch ("SAP") must still win over a bare deictic reference in the same turn.
    func testShortStrongTopicSwitchIsNotSwallowedByDeicticContinuity() {
        assertSelects("What about that SAP?", in: .question("Q06"), .exact, .question, "Q13")
        assertSelects("What about this SAP?", in: .question("Q06"), .exact, .question, "Q13")
        assertSelects("SAP?", in: .question("Q06"), .exact, .question, "Q13")
        XCTAssertTrue(ask("What about that SAP?", in: .question("Q06")).diagnostics.newTopic)
    }

    /// The deictic rule must never trap a self-contained new question merely because it
    /// happens to contain "that"/"it"/"this", or because a currentFamily exists at all.
    func testDeicticWordAloneDoesNotTrapAnIndependentNewQuestion() {
        for text in ["What would you focus on first?", "How would you manage SAP inventory?"] {
            let r = ask(text, in: .question("Q13"))
            XCTAssertNotEqual(r.selected?.kind, .contextualFollowUp, "\(text) → \(describe(r))")
        }
        // Real independent topic content plus a literal "that" is not swallowed either.
        let r = ask("How would you manage a supplier that repeatedly missed delivery dates?", in: .question("Q13"))
        XCTAssertNotEqual(r.selected?.kind, .contextualFollowUp, describe(r))

        // A clearly different prepared question still switches family from Q13.
        assertSelects("How do you manage inventory accuracy?", in: .question("Q13"), .exact, .question, "Q15")
    }

    /// With no currentFamily, a deictic/generic low-information probe still misses instead of
    /// inventing a parent to attach to.
    func testDeicticProbeWithoutCurrentParentIsMiss() {
        assertMiss("How would you learn that quickly?")
        assertMiss("Which part of it would you learn first?")
    }

    /// Word overlap with the previous answer alone must not keep an unprepared new question in
    /// the old parent: it falls through Questions and Broad Questions to PACK_MISS.
    func testUnpreparedNewQuestionIsNotSwallowedByStaleParent() {
        let cases: [(String, InterviewPackFamilyRef)] = [
            ("How would you handle inaccurate inventory records across several warehouses?", .question("Q06")),
            ("Tell me about a time you dealt with a supplier safety incident.", .question("Q02")),
            ("Tell me about a time you automated a repetitive manual process.", .broad("B02")),
            ("How would you manage a supplier that repeatedly missed delivery dates?", .question("Q03")),
        ]
        for (text, parent) in cases {
            assertMiss(text, in: parent)
            XCTAssertEqual(ask(text, in: parent).diagnostics.domain, .broadQuestions, "both layers were searched: \(text)")
        }
    }

    func testGenericTurnWithoutParentIsMiss() {
        assertMiss("Why?")
        assertMiss("What was the result?")
    }

    // MARK: - Topic change

    func testPreparedQuestionsAndBroadHitsSwitchFamilyFromAParent() {
        let q = ask("Which KPIs would you use to manage warehouse performance?", in: .question("Q06"))
        XCTAssertEqual(q.selected?.itemID, "Q10", describe(q))
        XCTAssertEqual(q.proposedState.currentFamily, .question("Q10"))

        let b = ask("Tell me about a challenge you faced.", in: .question("Q06"))
        XCTAssertEqual(b.selected?.itemID, "B01", describe(b))
        XCTAssertEqual(b.diagnostics.domain, .broadQuestions)
        XCTAssertEqual(b.proposedState.currentFamily, .broad("B01"))
    }

    func testSelectedItemIsNeverAStar() {
        for text in ["Tell me about a challenge you faced.", "SAP?", "Tell me about a time you automated a repetitive manual process.",
                     "Tell me about the forklift near miss.", "Dock Safety Under Competing Priorities"] {
            XCTAssertFalse(ask(text).selected?.itemID.hasPrefix("STAR") ?? false, text)
            XCTAssertFalse(ask(text).selected?.itemID.hasPrefix("Reserve") ?? false, text)
        }
    }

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
