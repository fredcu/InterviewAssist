import XCTest
@testable import Stealth

final class InterviewProfilePromptTests: XCTestCase {
    private var builder: PromptBuilder!

    override func setUp() {
        super.setUp()
        builder = PromptBuilder()
    }

    private func question(_ text: String) -> AssembledQuestion {
        AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
    }

    private func context(roleContextLines: [String] = ["Own warehouse operations end to end."], notes: String = "") -> ActiveInterviewContext {
        ActiveInterviewContext(
            profileID: UUID(),
            profileName: "Monday - Warehouse Manager",
            company: "Acme Logistics",
            roleTitle: "Warehouse Manager",
            roleContextLines: roleContextLines,
            interviewNotes: notes,
            focusItemIDs: [],
            supportingItemIDs: []
        )
    }

    func testActiveCompanyRoleHeaderIncluded() {
        let request = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ACTIVE INTERVIEW ROLE"))
        XCTAssertTrue(request.inputText.contains("Monday - Warehouse Manager"))
        XCTAssertTrue(request.inputText.contains("Acme Logistics"))
        XCTAssertTrue(request.inputText.contains("Warehouse Manager"))
    }

    func testRoleContextIncludedForOpenEnded() {
        let request = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ROLE CONTEXT"))
        XCTAssertTrue(request.inputText.contains("NOT PERSONAL EVIDENCE"))
        XCTAssertTrue(request.inputText.contains("Own warehouse operations end to end."))
    }

    func testRoleContextOmittedForDirectStrongPersonalExperienceRetrieval() {
        // A direct, strongly-retrieved personalExperience question (real evidence found,
        // not the profile.core fallback) should keep the long role context out.
        let request = builder.buildRequest(
            question: question("What ERP systems have you used?"),
            route: QuestionRoute(primary: .personalExperience),
            retrieved: RetrievedKnowledge(
                itemIDs: ["erp.systems.core"],
                evidence: ["Worked extensively with Pronto 720."],
                outcomes: [],
                boundaries: [],
                bridges: []
            ),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ACTIVE INTERVIEW ROLE"), "Company/Role header may still appear")
        XCTAssertFalse(request.inputText.contains("ROLE CONTEXT"), "Long role context should be omitted for a strong direct retrieval")
    }

    func testFullJobDescriptionNeverAppearsInPrompt() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var profile = InterviewProfile(name: "Test", company: "Acme", roleTitle: "Warehouse Manager")
        profile.fullJobDescription = "SECRET_JD_MARKER_TEXT_NEVER_SEND_WHOLESALE"
        profile.roleContextLines = ["Own warehouse operations end to end."]

        let store = await MainActor.run {
            InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: dir))
        }
        await MainActor.run {
            store.save(profile)
            store.activate(profile.id)
        }
        let snapshot = try await MainActor.run { try XCTUnwrap(store.runtimeSnapshot()) }

        let request = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: snapshot
        )
        XCTAssertFalse(request.inputText.contains("SECRET_JD_MARKER_TEXT_NEVER_SEND_WHOLESALE"))
        XCTAssertFalse(request.instructions.contains("SECRET_JD_MARKER_TEXT_NEVER_SEND_WHOLESALE"))
    }

    func testAnswerPolicyIncludesActiveRoleRuleOnlyWhenProfileActive() {
        let withProfile = builder.buildInstructions(tone: .professional, hasActiveProfile: true)
        let withoutProfile = builder.buildInstructions(tone: .professional, hasActiveProfile: false)

        XCTAssertTrue(withProfile.contains("ACTIVE ROLE CONTEXT describes the job, not Fred"))
        XCTAssertTrue(withProfile.contains("Never convert a JD requirement or role description into Fred's personal experience"))
        XCTAssertTrue(withProfile.contains("INTERVIEW NOTES are also role/panel-side context"))
        XCTAssertTrue(withProfile.contains("answer-style or timing guidance"))
        XCTAssertTrue(withProfile.contains("unless the active Interview Notes explicitly request a different presentation/timing"))
        XCTAssertFalse(withoutProfile.contains("ACTIVE ROLE CONTEXT describes the job, not Fred"))
        XCTAssertFalse(withoutProfile.contains("INTERVIEW NOTES are also role/panel-side context"))
    }

    func testInterviewNotesReachStrongBehaviouralRetrievalWithoutRoleContext() {
        let request = builder.buildRequest(
            question: question("Tell me about a time you managed competing priorities while maintaining safety."),
            route: QuestionRoute(primary: .behavioural),
            retrieved: RetrievedKnowledge(
                itemIDs: ["warehouse.safety-priorities"],
                evidence: ["Fred stopped an active forklift aisle and separated conflicting work."],
                outcomes: ["The work was completed safely."],
                boundaries: [],
                bridges: []
            ),
            interviewContext: context(
                roleContextLines: ["Manage warehouse operations and material flow."],
                notes: "Behavioural answers: use one verified STAR and target 60-90 seconds."
            )
        )

        XCTAssertTrue(request.inputText.contains("INTERVIEW NOTES — ROLE/PANEL CONTEXT, NOT PERSONAL EVIDENCE"))
        XCTAssertTrue(request.inputText.contains("target 60-90 seconds"))
        XCTAssertFalse(request.inputText.contains("ROLE CONTEXT — JOB-SIDE INFORMATION"), "Strong behavioural retrieval should not carry the longer role context")
    }

    func testNoActiveProfilePreservesCurrentPromptShape() {
        let withNilContext = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: [])
        )
        XCTAssertFalse(withNilContext.inputText.contains("ACTIVE INTERVIEW ROLE"))
        XCTAssertEqual(withNilContext.roleContextChars, 0)
    }

    func testFallbackOnlyDetectionIgnoresRealItemAlongsideProfileCore() {
        // profile.core plus a real specific item is a strong/specific retrieval, not
        // fallback-only — the long role context must stay out.
        let request = builder.buildRequest(
            question: question("What ERP systems have you used?"),
            route: QuestionRoute(primary: .personalExperience),
            retrieved: RetrievedKnowledge(
                itemIDs: ["profile.core", "erp.systems.core"],
                evidence: ["Worked extensively with Pronto 720."],
                outcomes: [],
                boundaries: [],
                bridges: []
            ),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ACTIVE INTERVIEW ROLE"))
        XCTAssertFalse(request.inputText.contains("ROLE CONTEXT"))
        XCTAssertFalse(request.inputText.contains("INTERVIEW NOTES"))
    }

    func testFallbackOnlyWithJustProfileCoreAllowsCompactRoleContext() {
        let request = builder.buildRequest(
            question: question("What ERP systems have you used?"),
            route: QuestionRoute(primary: .personalExperience),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ROLE CONTEXT"), "Fallback-only may include the compact role context")
    }

    func testFactualBackgroundWithSubstantiveEvidenceOmitsLongRoleContext() {
        let request = builder.buildRequest(
            question: question("What is cycle counting?"),
            route: QuestionRoute(primary: .factualBackground),
            retrieved: RetrievedKnowledge(
                itemIDs: ["profile.core", "inventory.cycle-counting"],
                evidence: ["Ran weekly cycle counts across three DCs."],
                outcomes: [],
                boundaries: [],
                bridges: []
            ),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ACTIVE INTERVIEW ROLE"))
        XCTAssertFalse(request.inputText.contains("ROLE CONTEXT"), "Specific factual question with real evidence should not grow the prompt with long role context")
    }

    func testFactualBackgroundFallbackOnlyAllowsCompactRoleContext() {
        let request = builder.buildRequest(
            question: question("What is a bill of materials?"),
            route: QuestionRoute(primary: .factualBackground),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context()
        )
        XCTAssertTrue(request.inputText.contains("ROLE CONTEXT"), "Unknown factual question with no real match may use the compact role context")
    }

    func testRoleContextCapNeverTruncatesLabelMidWay() {
        let longLines = (0..<30).map { "Long job-side requirement line number \($0) with plenty of extra descriptive filler text. " }
        let request = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context(roleContextLines: longLines, notes: String(repeating: "Panel note text. ", count: 50))
        )
        XCTAssertLessThanOrEqual(request.roleContextChars, PromptBuilder.maxRoleContextChars)
        if request.inputText.contains("ROLE CONTEXT") {
            XCTAssertTrue(request.inputText.contains("NOT PERSONAL EVIDENCE"), "Label must never be partially truncated")
        }
        if request.inputText.contains("INTERVIEW NOTES") {
            XCTAssertTrue(request.inputText.contains("ROLE/PANEL CONTEXT, NOT PERSONAL EVIDENCE"), "Notes label must never be partially truncated")
        }
    }

    func testRoleContextCapEnforced() {
        let longLines = (0..<20).map { "This is a fairly long role context line number \($0) describing job-side requirements in detail. " }
        let request = builder.buildRequest(
            question: question("Tell me about yourself."),
            route: QuestionRoute(primary: .openEnded),
            retrieved: RetrievedKnowledge(itemIDs: ["profile.core"], evidence: [], outcomes: [], boundaries: [], bridges: []),
            interviewContext: context(roleContextLines: longLines)
        )
        XCTAssertLessThanOrEqual(request.roleContextChars, PromptBuilder.maxRoleContextChars)
    }
}
