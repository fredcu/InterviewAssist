import XCTest
@testable import Stealth

/// Pure pieces of the Pack-First answer path: pack prompt, AI-reference prompt, boundary-only
/// Matrix guard, and the PACK_MISS fallback decision.
final class InterviewPackAnswerPathTests: XCTestCase {
    private static let pack: InterviewPack = {
        InterviewPackParser.parse(Data(InterviewPackRetrievalFixture.markdown.utf8), sourceFileName: "p.md").pack!
    }()

    private static let knowledge: KnowledgeStore = {
        let appDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return KnowledgeStore(jsonData: try! Data(contentsOf: appDir.appendingPathComponent("Resources/Knowledge/knowledge.json")))
    }()

    private let builder = PromptBuilder()
    private let route = QuestionRoute(primary: .behavioural)

    private func question(_ text: String) -> AssembledQuestion {
        AssembledQuestion(text: text, lineCount: 1, startedAt: nil, endedAt: nil, containsScenarioCue: false)
    }

    private func context(_ kind: InterviewPackMatchKind, _ itemID: String, _ family: InterviewPackFamilyRef, guardLines: [String] = []) throws -> InterviewPackPromptContext {
        try XCTUnwrap(InterviewPackPromptContext(
            pack: Self.pack,
            candidate: InterviewPackCandidate(kind: kind, itemID: itemID, family: family, score: 1),
            verifiedBoundaries: guardLines
        ))
    }

    // MARK: - Pack prompt

    func testExactHitPromptUsesPreparedAnswerLinkedStarAndBoundariesOnly() throws {
        let ctx = try context(.question, "Q02", .question("Q02"), guardLines: ["No hands-on SAP experience."])
        let request = builder.buildPackRequest(question: question("Tell us about putting safety first."), route: route, context: ctx)
        let input = request.inputText

        XCTAssertTrue(input.contains("CURRENT INTERVIEWER TURN\n---\nTell us about putting safety first."))
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder STAR 1 answer."))
        XCTAssertTrue(input.contains("LINKED VERIFIED STORY — SAME EVENT ONLY\nTITLE: Dock Safety Under Competing Priorities"))
        XCTAssertFalse(input.contains("Short-Staffed Peak Week"), "Backup STAR is never attached")
        XCTAssertTrue(input.contains("- Do not claim direct SAP experience."))
        XCTAssertTrue(input.contains("- No hands-on SAP experience."))
        XCTAssertTrue(input.contains("TIMING GUIDANCE — PRESENTATION ONLY"))
        for matrixSection in ["VERIFIED EVIDENCE", "PRIMARY VERIFIED EXAMPLE", "CANDIDATE", "ACTIVE INTERVIEW ROLE", "QUESTION ROUTE", "PREVIOUS SPOKEN ANSWER"] {
            XCTAssertFalse(input.contains(matrixSection), matrixSection)
        }
        XCTAssertFalse(input.contains("Q02"), "internal IDs never reach the model")
        XCTAssertTrue(request.instructions.contains("PREPARED ANSWER (or PREPARED FOLLOW-UP ANSWER) below is the primary source"))
        XCTAssertEqual(request.retrievedItemIDs, [])
    }

    func testFollowUpPromptLeadsWithPreparedFollowUp() throws {
        let ctx = try context(.followUp, "Q08.F01", .question("Q08"))
        let input = builder.buildPackRequest(question: question("How much did you save?"), route: route, context: ctx).inputText
        XCTAssertTrue(input.contains("PREPARED FOLLOW-UP ANSWER\nFollow-up: How much did you save?\n---\nPlaceholder: no validated savings figure."))
        XCTAssertTrue(input.contains("PARENT PREPARED ANSWER — CONTEXT FOR COHERENCE ONLY"))
        XCTAssertFalse(input.contains("OTHER PREPARED FOLLOW-UPS"))
    }

    func testContextualPromptCarriesParentFollowUps() throws {
        let ctx = try context(.contextualFollowUp, "Q06", .question("Q06"))
        let input = builder.buildPackRequest(question: question("Why?"), route: route, context: ctx).inputText
        XCTAssertTrue(input.contains("PREPARED ANSWER\n---\nPlaceholder STAR 5 answer about negative stock."))
        XCTAssertTrue(input.contains("OTHER PREPARED FOLLOW-UPS FOR THIS ANSWER\nQ: How did you know it was not user error?"))
        XCTAssertTrue(input.contains("TITLE: Negative Stock Root Cause"))
    }

    func testBroadApproachPromptSaysMethodFirst() throws {
        let ctx = try context(.broadQuestion, "B02", .broad("B02"))
        let input = builder.buildPackRequest(question: question("How do you manage priorities?"), route: route, context: ctx).inputText
        XCTAssertTrue(input.contains("Type: prepared broad answer (approach: method first; an example only if it helps)"))
        XCTAssertFalse(input.contains("LINKED VERIFIED STORY"), "B02 links no STAR")
    }

    func testContextRejectsUnknownFollowUp() {
        XCTAssertNil(InterviewPackPromptContext(
            pack: Self.pack,
            candidate: InterviewPackCandidate(kind: .followUp, itemID: "Q08.F09", family: .question("Q08"), score: 1),
            verifiedBoundaries: []
        ))
    }

    // MARK: - AI reference prompt

    func testAIReferencePromptIsBoundaryAndRoleOnly() {
        let request = builder.buildAIReferenceRequest(
            question: question("Tell me about a time you organised a charity event."),
            route: route, company: "Example Rail", roleTitle: "Warehouse Manager TFLE",
            boundaries: ["Do not claim rail industry experience.", "Do not claim rail industry experience.", "No hands-on SAP experience."]
        )
        XCTAssertTrue(request.instructions.contains("private sample for adaptation, not Fred's verified history"))
        XCTAssertTrue(request.instructions.contains("do not mention that it is a sample"))
        XCTAssertTrue(request.inputText.contains("TARGET ROLE — JOB-SIDE CONTEXT, NOT PERSONAL EVIDENCE\nCompany: Example Rail\nRole: Warehouse Manager TFLE"))
        XCTAssertTrue(request.inputText.contains("BOUNDARIES — ALWAYS OVERRIDE\n- Do not claim rail industry experience.\n- No hands-on SAP experience."), "boundaries de-duplicated")
        for section in ["VERIFIED EVIDENCE", "PREPARED ANSWER", "CANDIDATE", "PREVIOUS SPOKEN ANSWER"] {
            XCTAssertFalse(request.inputText.contains(section), section)
        }
    }

    // MARK: - Boundary-only guard

    func testBoundaryGuardReturnsOnlyHardBoundaryLines() {
        let retriever = KnowledgeRetriever(store: Self.knowledge)
        let sap = retriever.boundaryGuard(for: "SAP?")
        XCTAssertEqual(sap.itemIDs, ["boundaries.systems"], "erp.systems.core is a trigger target but not a boundary item")
        XCTAssertTrue(sap.boundaries.contains("No hands-on SAP experience."))
        let evidence = Self.knowledge.index.byID["boundaries.systems"]!.evidence + Self.knowledge.index.byID["erp.systems.core"]!.evidence
        XCTAssertTrue(Set(sap.boundaries).isDisjoint(with: evidence))

        let ownership = retriever.boundaryGuard(for: "Did you personally code the fix?")
        XCTAssertEqual(ownership.itemIDs, ["boundaries.technical-ownership"])
        XCTAssertTrue(ownership.boundaries.contains("Do not claim database administration (DBA)."))

        XCTAssertEqual(retriever.boundaryGuard(for: "Tell me about a challenge you faced.").itemIDs, [])
    }

    // MARK: - PACK_MISS fallback decision

    func testMissFallbackNeedsARealVerifiedExampleForPersonalHistory() {
        let candidate = RetrievedExampleCandidate(itemID: "x", title: "X", category: "c", evidence: ["e"], outcomes: [], boundaries: [], bridges: [])
        func retrieved(_ origin: RetrievalOrigin, primary: String? = nil, precise: Bool = false, candidates: [RetrievedExampleCandidate] = []) -> RetrievedKnowledge {
            RetrievedKnowledge(itemIDs: [], evidence: [], outcomes: [], boundaries: [], bridges: [], primaryBehaviouralItemID: primary,
                               exampleCandidates: candidates,
                               provenance: RetrievalProvenance(origin: origin, hasPreciseVerifiedMatch: precise))
        }
        let behavioural = QuestionRoute(primary: .behavioural)
        let personal = QuestionRoute(primary: .personalExperience)

        XCTAssertEqual(InterviewPackMissFallback.decide(route: behavioural, retrieved: retrieved(.selected, primary: "erp.stocktake-p0")), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: behavioural, retrieved: retrieved(.selected, candidates: [candidate])), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: personal, retrieved: retrieved(.selected, precise: true)), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: personal, retrieved: retrieved(.reusedPrevious)), .verified)

        XCTAssertEqual(InterviewPackMissFallback.decide(route: behavioural, retrieved: retrieved(.groupedBehaviouralFallback, candidates: [candidate])), .aiReferenceUnverified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: personal, retrieved: retrieved(.groupedPersonalFallback, candidates: [candidate])), .aiReferenceUnverified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: personal, retrieved: retrieved(.profileFallback)), .aiReferenceUnverified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: behavioural, retrieved: retrieved(.selected)), .aiReferenceUnverified)

        for route in [QuestionRoute(primary: .scenario), QuestionRoute(primary: .hypothetical), QuestionRoute(primary: .factualBackground),
                      QuestionRoute(primary: .gapBridge), QuestionRoute(primary: .openEnded)] {
            XCTAssertEqual(InterviewPackMissFallback.decide(route: route, retrieved: retrieved(.profileFallback)), .verified, "\(route.primary)")
        }
    }

    // MARK: - Phase 3.1

    func testExplicitBoundaryOrGapBridgeNeverGetsFictionalStory() {
        func retrieved(boundaryTrigger: Bool) -> RetrievedKnowledge {
            RetrievedKnowledge(itemIDs: [], evidence: [], outcomes: [], boundaries: [], bridges: [],
                               provenance: RetrievalProvenance(origin: .selected, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: boundaryTrigger))
        }
        XCTAssertEqual(InterviewPackMissFallback.decide(route: QuestionRoute(primary: .behavioural), retrieved: retrieved(boundaryTrigger: true)), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: QuestionRoute(primary: .personalExperience), retrieved: retrieved(boundaryTrigger: true)), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: QuestionRoute(primary: .behavioural, secondary: [.gapBridge]), retrieved: retrieved(boundaryTrigger: false)), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: QuestionRoute(primary: .gapBridge), retrieved: retrieved(boundaryTrigger: false)), .verified)
        XCTAssertEqual(InterviewPackMissFallback.decide(route: QuestionRoute(primary: .behavioural), retrieved: retrieved(boundaryTrigger: false)), .aiReferenceUnverified,
                       "an ordinary uncovered behavioural question still gets the sample story")
    }

    func testPrimaryEvidenceResolvesByExactStoryIDOnly() throws {
        let markdown = """
        ## Core STAR Library
        ### STAR 1 - One
        Evidence one.
        ### STAR 10 - Ten
        Evidence ten.
        ### Reserve STAR - Reserve
        Evidence reserve.
        ## Questions
        ### Q01. First
        **Possible phrasings:** p1
        **Primary evidence:** STAR 10
        #### Answer
        A.
        ### Q02. Second
        **Possible phrasings:** p2
        **Primary evidence:** STAR 1
        #### Answer
        A.
        ### Q03. Third
        **Possible phrasings:** p3
        **Primary evidence:**  reserve   star
        #### Answer
        A.
        ### Q04. Fourth
        **Possible phrasings:** p4
        **Primary evidence:** Knowledge
        #### Answer
        A.
        ### Q05. Fifth
        **Possible phrasings:** p5
        **Primary evidence:** STAR 7
        #### Answer
        A.
        ### Q06. Sixth
        **Possible phrasings:** p6
        **Primary evidence:** STAR 1 and STAR 10
        #### Answer
        A.
        ## Broad Questions
        """
        let pack = try XCTUnwrap(InterviewPackParser.parse(Data(markdown.utf8), sourceFileName: "s.md").pack)
        let linked = pack.questions.map { pack.primaryEvidenceStory(for: $0)?.id }
        XCTAssertEqual(linked, ["STAR 10", "STAR 1", "Reserve STAR", nil, nil, nil])

        let candidate = InterviewPackCandidate(kind: .question, itemID: "Q01", family: .question("Q01"), score: 1)
        let ctx = try XCTUnwrap(InterviewPackPromptContext(pack: pack, candidate: candidate, verifiedBoundaries: []))
        XCTAssertEqual(ctx.linkedStory?.title, "Ten")
        let input = builder.buildPackRequest(question: question("p1"), route: route, context: ctx).inputText
        XCTAssertTrue(input.contains("TITLE: Ten"))
        XCTAssertFalse(input.contains("Evidence one."))
    }

    func testPhoneModeKeepsMixedConversationAsRoutingContextOnly() throws {
        let ctx = try context(.question, "Q13", .question("Q13"))
        let pack = builder.buildPackRequest(question: question("SAP?"), route: route, context: ctx,
                                            audioMode: .phone, phoneMixedConversation: "You: Earlier chatter.\nYou: SAP?")
        XCTAssertTrue(pack.inputText.contains("RECENT PHONE / MIXED CONVERSATION\n---\nYou: Earlier chatter.\nYou: SAP?"))
        XCTAssertTrue(pack.instructions.contains("conversational routing context, never personal evidence"))

        let reference = builder.buildAIReferenceRequest(question: question("Tell me about a time you painted a fence."), route: route,
                                                        company: nil, roleTitle: nil, boundaries: [],
                                                        audioMode: .phone, phoneMixedConversation: "You: mixed")
        XCTAssertTrue(reference.inputText.contains("RECENT PHONE / MIXED CONVERSATION\n---\nYou: mixed"))
        XCTAssertTrue(reference.instructions.contains("conversational routing context, never personal evidence"))

        let standard = builder.buildPackRequest(question: question("SAP?"), route: route, context: ctx)
        XCTAssertFalse(standard.inputText.contains("RECENT PHONE"))
        XCTAssertFalse(standard.inputText.contains("RECENT CONVERSATION CONTEXT"))
    }
}
