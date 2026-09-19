import XCTest
@testable import Stealth

final class PromptBuilderTests: XCTestCase {
    private var builder: PromptBuilder!

    override func setUp() {
        super.setUp()
        builder = PromptBuilder()
    }

    func testPromptContractContainsAllRequiredSections() {
        let question = AssembledQuestion(
            text: "What ERP systems have you used? What about SAP?",
            lineCount: 2,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .gapBridge, secondary: [.personalExperience])
        let retrieved = RetrievedKnowledge(
            itemIDs: ["erp.systems.core", "boundaries.systems"],
            evidence: [
                "Worked extensively with Pronto 720 and later Pronto Xi.",
                "Worked with IFS.",
                "Salesforce integration validation.",
                "Earlier career experience with UFIDA/Yonyou ERP testing."
            ],
            outcomes: [
                "Designed and executed 200+ UAT scenarios."
            ],
            boundaries: [
                "No hands-on SAP experience.",
                "No Oracle ERP experience.",
                "No Microsoft Dynamics experience."
            ],
            bridges: [
                "Deep cross-system experience across Pronto Xi, IFS and NetSuite makes onboarding to a new ERP such as SAP fast and straightforward."
            ]
        )

        let request = builder.buildRequest(
            question: question,
            route: route,
            retrieved: retrieved,
            recentContext: "Them: What ERP systems have you used?\nThem: What about SAP?"
        )

        // Verify sections
        XCTAssertTrue(request.inputText.contains("CURRENT INTERVIEWER TURN"))
        XCTAssertTrue(request.inputText.contains("QUESTION ROUTE"))
        XCTAssertTrue(request.inputText.contains("VERIFIED EVIDENCE"))
        XCTAssertTrue(request.inputText.contains("VERIFIED OUTCOMES"))
        XCTAssertTrue(request.inputText.contains("BOUNDARIES"))
        XCTAssertTrue(request.inputText.contains("TRANSFERABLE BRIDGES"))
        XCTAssertTrue(request.inputText.contains("TASK"))

        // Verify evidence and boundaries are present
        XCTAssertTrue(request.inputText.contains("Pronto"))
        XCTAssertTrue(request.inputText.contains("IFS"))
        XCTAssertTrue(request.inputText.contains("No hands-on SAP"))
        XCTAssertTrue(request.inputText.contains("No Oracle ERP"))

        // Must NOT contain the full Matrix
        XCTAssertFalse(request.inputText.contains("# Fred Cao — Interview Evidence Matrix"))
        XCTAssertFalse(request.inputText.contains("Phonix Holdings, Sydney - Warehouse Manager"))
    }

    func testSafeModeInstructions() {
        let instructions = builder.buildInstructions(tone: .professional, isSafeMode: true)

        XCTAssertTrue(instructions.contains("The personal knowledge base is unavailable. Do not invent personal experience."))
        XCTAssertTrue(instructions.contains("If the answer requires personal evidence, give a brief honest gap-safe response rather than guessing."))
    }

    // MARK: - Generic Answer Policy (compact, no per-topic rule growth)

    func testAnswerPolicyDoesNotInferNegativeClaimFromEmptyRetrieval() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(
            instructions.contains("Absence of retrieved evidence is not evidence of absence"),
            "Expected the absence-of-evidence principle to be present"
        )
        XCTAssertTrue(
            instructions.contains("never say or imply Fred hasn't done something"),
            "Expected an explicit rule against inferring a negative claim from empty retrieval"
        )
    }

    func testAnswerPolicyAllowsProfessionalReasoningWithoutExactMatch() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(
            instructions.contains("professional reasoning is fully allowed even with no exact evidence match"),
            "Expected hypothetical/scenario/general-competency questions to allow reasoning without an exact Matrix hit"
        )
    }

    func testAnswerPolicyRequiresVerifiedEvidenceForSpecificPastExamples() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(instructions.contains("use only a verified example"))
        XCTAssertTrue(instructions.contains("never invent an incident, employer, system, metric, authority, certification, or achievement"))
    }

    func testAnswerPolicyStaysCompactWithNoTopicSpecificRuleBlocks() {
        let instructions = builder.buildInstructions(tone: .professional)

        // The policy must not grow a dedicated rule per interview topic.
        let topicWords = ["WHS", "stakeholder", "90 day", "90-day", "leadership rule", "conflict rule", "rail-specific"]
        for word in topicWords {
            XCTAssertFalse(instructions.contains(word), "Answer Policy must stay generic; found topic-specific text: \(word)")
        }
        XCTAssertLessThan(instructions.count, 2200, "Answer Policy should stay compact, got \(instructions.count) characters")
    }
}
