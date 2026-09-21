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
                "Designed and planned Supply Chain UAT coverage."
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

    func testPhoneModeAddsMixedContextPolicyWithoutChangingStandard() {
        let standard = builder.buildInstructions(tone: .professional)
        let phone = builder.buildInstructions(tone: .professional, audioMode: .phone)

        XCTAssertFalse(standard.contains("PHONE INTERVIEW MODE"))
        XCTAssertTrue(phone.contains("PHONE INTERVIEW MODE"))
        XCTAssertTrue(phone.contains("shared room microphone"))
        XCTAssertTrue(phone.contains("most recent interviewer question"))
        XCTAssertTrue(phone.contains("never as verified biographical evidence"))
        XCTAssertTrue(phone.contains("VERIFIED EVIDENCE and BOUNDARIES remain authoritative"))
        XCTAssertTrue(phone.contains("routing hint is only a local relevance hint"))
        XCTAssertTrue(phone.contains("Answer that interviewer prompt"))
    }

    func testPhoneModeBuildInputTextFormatsHintAndMixedSections() {
        let hint = AssembledQuestion(
            text: "Why are you interested in Komatsu?",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .openEnded)
        let retrieved = RetrievedKnowledge(
            itemIDs: ["profile.core"],
            evidence: ["Worked with logistics operations."],
            outcomes: [],
            boundaries: [],
            bridges: []
        )
        let mixedConversation = "I haven't used SAP directly, but I have worked with Pronto and IFS.\nWhy are you interested in Komatsu?"

        let request = builder.buildRequest(
            question: hint,
            route: route,
            retrieved: retrieved,
            audioMode: .phone,
            phoneMixedConversation: mixedConversation
        )

        XCTAssertTrue(request.inputText.contains("PHONE LOCAL ROUTING HINT"))
        XCTAssertTrue(request.inputText.contains("RECENT PHONE / MIXED CONVERSATION"))
        XCTAssertFalse(request.inputText.contains("CURRENT INTERVIEWER TURN"))

        guard let hintRange = request.inputText.range(of: "PHONE LOCAL ROUTING HINT\n---\nWhy are you interested in Komatsu?\n---"),
              let mixedRange = request.inputText.range(of: "RECENT PHONE / MIXED CONVERSATION\n---\n\(mixedConversation)\n---") else {
            XCTFail("Expected structured PHONE LOCAL ROUTING HINT and RECENT PHONE / MIXED CONVERSATION sections")
            return
        }
        XCTAssertTrue(hintRange.lowerBound < mixedRange.lowerBound)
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
        XCTAssertTrue(
            instructions.contains("use future/conditional language and keep every constraint from the interviewer's premise"),
            "Expected restored future/conditional language constraint"
        )
    }

    func testAnswerPolicyRestoresBroadResponsibilityAndSpokenDurationWording() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(
            instructions.contains("\"my approach\", \"I normally\", or \"I would\""),
            "Expected restored responsibility methods wording"
        )
        XCTAssertTrue(
            instructions.contains("normally targeting about 25-45 seconds (broad introduction/background answers may target about 45-60 seconds)"),
            "Expected restored spoken duration target guidance"
        )
        XCTAssertTrue(
            instructions.contains("native Australian and US English speakers"),
            "Expected restored Australian and US English speakers intro"
        )
        XCTAssertTrue(
            instructions.contains("Answer the exact CURRENT INTERVIEWER TURN; if it has multiple linked parts, answer every part in order."),
            "Expected restored multi-part question policy"
        )
        XCTAssertTrue(
            instructions.contains("Never invent employer-specific or current external facts that were not supplied."),
            "Expected restored employer-specific facts policy"
        )
    }

    func testAnswerPolicyRequiresVerifiedEvidenceForSpecificPastExamples() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(instructions.contains("use only a verified example"))
        XCTAssertTrue(instructions.contains("never invent an incident, employer, system, metric, authority, certification, or achievement"))
    }

    func testGroundingFidelityPolicyPreservesTruthConditions() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(instructions.contains("Natural paraphrasing is allowed"))
        XCTAssertTrue(instructions.contains("Preserve ownership and decision rights"))
        XCTAssertTrue(instructions.contains("never \"I escalated\" or \"I decided\""))
        XCTAssertTrue(instructions.contains("If an event is verified but its actor is not, leave the actor unspecified"))
        XCTAssertTrue(instructions.contains("must not become \"after developers/IT fixed it\""))
        XCTAssertTrue(instructions.contains("every factual clause must be directly supported"))
        XCTAssertTrue(instructions.contains("Do not add plausible routine steps, preparation, communications, actors, motives, controls, or intermediate actions"))
        XCTAssertTrue(instructions.contains("Causal words such as \"because\""))
        XCTAssertTrue(instructions.contains("must not introduce an unverified motive or relationship"))
        XCTAssertTrue(instructions.contains("may become \"before arranging delivery\", but never \"before arranging anything\""))
        XCTAssertTrue(instructions.contains("use one verified item/event and stop"))
        XCTAssertTrue(instructions.contains("professional reasoning is fully allowed even with no exact evidence match"))
    }

    func testP0SourceFactsReachPromptUnchangedWithGroundingDistinctions() {
        let facts = [
            "Recommended immediate P0 incident escalation and supported management decision to postpone the stocktake.",
            "Established a temporary manual paper tracking process for critical urgent customer dispatches during the system lock.",
            "After the technical fix, I worked with Supply Chain, Finance and C&I to validate affected transactions and inventory state."
        ]
        let boundary = "Did not resolve the backend lock code or perform the technical fix. Recommended immediate P0 escalation; managed the operational contingency and participated in post-fix validation and reconciliation."
        let request = builder.buildRequest(
            question: AssembledQuestion(
                text: "Tell me about a critical system issue that affected inventory operations.",
                lineCount: 1,
                startedAt: Date(),
                endedAt: Date(),
                containsScenarioCue: false
            ),
            route: QuestionRoute(primary: .behavioural),
            retrieved: RetrievedKnowledge(
                itemIDs: ["erp.stocktake-p0"],
                evidence: facts,
                outcomes: [],
                boundaries: [boundary],
                bridges: []
            )
        )

        for fact in facts { XCTAssertTrue(request.inputText.contains(fact)) }
        XCTAssertTrue(request.inputText.contains(boundary))
        XCTAssertTrue(request.instructions.contains("never \"I escalated\" or \"I decided\""))
        XCTAssertTrue(request.instructions.contains("leave the actor unspecified"))
        XCTAssertTrue(request.instructions.contains("must not introduce an unverified motive or relationship"))
        XCTAssertTrue(request.instructions.contains("Explicit BOUNDARIES override evidence and all other context"))
    }

    func testWASequenceFactReachesPromptUnchanged() {
        let fact = "Before arranging the transfer, I contacted the Victoria Service Manager to confirm that the unit was genuinely spare and not allocated to another job."
        let request = builder.buildRequest(
            question: AssembledQuestion(
                text: "Tell me about a time when you had to respond to an urgent customer requirement.",
                lineCount: 1,
                startedAt: Date(),
                endedAt: Date(),
                containsScenarioCue: false
            ),
            route: QuestionRoute(primary: .behavioural),
            retrieved: RetrievedKnowledge(
                itemIDs: ["behavioural.wa-customer-transfer"],
                evidence: [fact],
                outcomes: [],
                boundaries: [],
                bridges: []
            )
        )

        XCTAssertTrue(request.inputText.contains(fact))
        XCTAssertTrue(request.instructions.contains("may become \"before arranging delivery\", but never \"before arranging anything\""))
    }

    func testPreciseBehaviouralPromptExposesOnlyPrimaryExample() {
        let p0 = RetrievedExampleCandidate(
            itemID: "erp.stocktake-p0",
            title: "Stocktake P0 Incident",
            category: "erp",
            evidence: ["Recommended immediate P0 escalation.", "Established temporary manual tracking."],
            outcomes: ["Participated in post-fix validation."],
            boundaries: ["Did not resolve backend code or perform the technical fix."],
            bridges: ["Operational contingency under pressure."]
        )
        let serial = RetrievedExampleCandidate(
            itemID: "erp.serial-truncation",
            title: "Serial Truncation Defect",
            category: "erp",
            evidence: ["Restored serial traceability between Pronto and Salesforce."],
            outcomes: ["Corrected serial records."],
            boundaries: [],
            bridges: []
        )
        let retrieved = RetrievedKnowledge(
            itemIDs: [p0.itemID, serial.itemID],
            evidence: p0.evidence + serial.evidence,
            outcomes: p0.outcomes + serial.outcomes,
            boundaries: p0.boundaries,
            bridges: p0.bridges,
            selectedItems: [p0, serial],
            hardBoundaries: ["No technical-fix ownership."],
            primaryBehaviouralItemID: p0.itemID,
            provenance: RetrievalProvenance(origin: .selected, hasPreciseVerifiedMatch: true)
        )
        let request = builder.buildRequest(
            question: AssembledQuestion(text: "Tell me about a critical inventory system issue.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false),
            route: QuestionRoute(primary: .behavioural),
            retrieved: retrieved
        )

        XCTAssertTrue(request.inputText.contains("PRIMARY VERIFIED EXAMPLE"))
        XCTAssertTrue(request.inputText.contains("ID: erp.stocktake-p0"))
        XCTAssertTrue(request.inputText.contains(p0.evidence[0]))
        XCTAssertTrue(request.inputText.contains(p0.boundaries[0]))
        XCTAssertTrue(request.inputText.contains("No technical-fix ownership."))
        XCTAssertFalse(request.inputText.contains(serial.itemID))
        XCTAssertFalse(request.inputText.contains(serial.evidence[0]))
        XCTAssertTrue(request.inputText.contains("Do not mention, append, or borrow facts from another selected item"))
    }

    func testPreciseBehaviouralPromptUsesPreciseSecondSelectedItem() {
        let weak = RetrievedExampleCandidate(
            itemID: "behavioural.weak-ranked", title: "Quartz Example", category: "operations",
            evidence: ["Handled quartz under pressure."], outcomes: [], boundaries: [], bridges: []
        )
        let precise = RetrievedExampleCandidate(
            itemID: "behavioural.precise-match", title: "Beacon Response", category: "operations",
            evidence: ["Resolved the verified beacon event."], outcomes: ["Completed the verified response."],
            boundaries: ["Did not use the weak event."], bridges: []
        )
        let retrieved = RetrievedKnowledge(
            itemIDs: [weak.itemID, precise.itemID],
            evidence: weak.evidence + precise.evidence,
            outcomes: precise.outcomes,
            boundaries: precise.boundaries,
            bridges: [],
            selectedItems: [weak, precise],
            primaryBehaviouralItemID: precise.itemID,
            provenance: RetrievalProvenance(origin: .selected, hasPreciseVerifiedMatch: true)
        )
        let request = builder.buildRequest(
            question: AssembledQuestion(text: "Tell me about a quartz beacon.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false),
            route: QuestionRoute(primary: .behavioural),
            retrieved: retrieved
        )

        XCTAssertTrue(request.inputText.contains("PRIMARY VERIFIED EXAMPLE"))
        XCTAssertTrue(request.inputText.contains("ID: \(precise.itemID)"))
        XCTAssertTrue(request.inputText.contains(precise.evidence[0]))
        XCTAssertTrue(request.inputText.contains(precise.outcomes[0]))
        XCTAssertTrue(request.inputText.contains(precise.boundaries[0]))
        XCTAssertFalse(request.inputText.contains(weak.itemID))
        XCTAssertFalse(request.inputText.contains(weak.evidence[0]))
    }

    func testForecastFactsRemainSourceBoundWithoutRoutineEmbellishment() {
        let facts = [
            "Maintained the rolling finished-goods forecast.",
            "Participated in the monthly review with the Head of Sales and National Service Manager.",
            "Head of Sales confirmed revised demand and forecast quantities.",
            "Adjusted the forecast and purchasing/order plan accordingly.",
            "Tracked recurring monthly forecast accuracy."
        ]
        let boundary = "Did not lead the forecast review meeting."
        let request = builder.buildRequest(
            question: AssembledQuestion(text: "Tell me about your role in the forecast review process.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false),
            route: QuestionRoute(primary: .personalExperience),
            retrieved: RetrievedKnowledge(itemIDs: ["planning.forecast-core"], evidence: facts, outcomes: [], boundaries: [boundary], bridges: [])
        )

        for fact in facts { XCTAssertTrue(request.inputText.contains(fact)) }
        XCTAssertTrue(request.inputText.contains(boundary))
        XCTAssertTrue(request.instructions.contains("every factual clause must be directly supported"))
        XCTAssertTrue(request.instructions.contains("Do not add plausible routine steps, preparation, communications"))
    }

    func testActiveProfileKeepsRoleContextAndVerifiedEvidenceSeparate() {
        let fact = "Participated in monthly forecast reviews led by the Head of Sales."
        let retrieved = RetrievedKnowledge(
            itemIDs: ["behavioural.forecast-review"],
            evidence: [fact],
            outcomes: [],
            boundaries: ["Did not lead the forecast review."],
            bridges: []
        )
        let profile = ActiveInterviewContext(
            profileID: UUID(),
            profileName: "Sydney Trains - Warehouse Manager TFLE",
            company: "Sydney Trains",
            roleTitle: "Warehouse Manager TFLE",
            roleContextLines: ["Lead forecast governance."],
            interviewNotes: "Panel values clear ownership.",
            focusItemIDs: [],
            supportingItemIDs: []
        )
        let question = AssembledQuestion(
            text: "Tell me about your role in the forecast review process.",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .openEnded)
        let withoutProfile = builder.buildRequest(question: question, route: route, retrieved: retrieved)
        let withProfile = builder.buildRequest(question: question, route: route, retrieved: retrieved, interviewContext: profile)

        XCTAssertEqual(PromptBuilder.maxRoleContextChars, 1200)
        XCTAssertTrue(withProfile.inputText.contains("ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE"))
        XCTAssertTrue(withProfile.instructions.contains("ACTIVE ROLE CONTEXT describes the job, not Fred"))
        XCTAssertTrue(withProfile.instructions.contains("GROUNDING FIDELITY"))
        XCTAssertTrue(withProfile.inputText.contains(fact))
        XCTAssertTrue(withoutProfile.inputText.contains(fact))
    }

    func testAnswerPolicyStaysCompactWithNoTopicSpecificRuleBlocks() {
        let instructions = builder.buildInstructions(tone: .professional)

        // The policy must not grow a dedicated rule per interview topic.
        let topicWords = ["WHS", "stakeholder", "90 day", "90-day", "leadership rule", "conflict rule", "rail-specific"]
        for word in topicWords {
            XCTAssertFalse(instructions.contains(word), "Answer Policy must stay generic; found topic-specific text: \(word)")
        }
        XCTAssertLessThan(instructions.count, 6800, "Answer Policy should stay compact, got \(instructions.count) characters")
    }

    // MARK: - Unknown-System Knowledge Bridge & Named Software Policy

    func testUnknownSystemKnowledgeBridgeContractAssertions() {
        let instructions = builder.buildInstructions(tone: .professional)

        // Assertion 1: general knowledge about a named system is allowed
        XCTAssertTrue(
            instructions.contains("General knowledge about a named system is allowed"),
            "Assertion 1: General model knowledge about a named system must be allowed"
        )

        // Assertion 2: that knowledge is not personal evidence
        XCTAssertTrue(
            instructions.contains("That knowledge is not personal evidence"),
            "Assertion 2: Model knowledge must not be treated as personal evidence"
        )

        // Assertion 3: direct system use requires verified support
        XCTAssertTrue(
            instructions.contains("Direct system use requires verified support"),
            "Assertion 3: Direct system use must require verified support"
        )

        // Assertion 4: when no direct-use evidence is available for a named system/tool question, the model must conservatively avoid claiming use
        XCTAssertTrue(
            instructions.contains("When no direct-use evidence is available for a named system/tool question") &&
            instructions.contains("conservatively avoid claiming use"),
            "Assertion 4: Conservative no-direct-use when unverified for named system/tool questions"
        )

        // Assertion 5: the answer should bridge to closest verified experience
        XCTAssertTrue(
            instructions.contains("The answer should bridge to closest verified experience"),
            "Assertion 5: Must bridge to closest verified experience"
        )

        // Assertion 6: uncertain product knowledge must not be invented
        XCTAssertTrue(
            instructions.contains("Uncertain product knowledge must not be invented"),
            "Assertion 6: Uncertain product knowledge must not be invented"
        )

        // Assertion 7: version-specific/current/product-commercial details must not be invented
        XCTAssertTrue(
            instructions.contains("Version-specific/current/product-commercial details must not be invented"),
            "Assertion 7: Version-specific/current/product-commercial details must not be invented"
        )

        // Assertion 8: the rule is specific to software/system/tool questions and does not globally turn absence into a negative claim
        XCTAssertTrue(
            instructions.contains("specific to software, ERP, WMS, planning, procurement, business systems, or technical tools") &&
            instructions.contains("does not globally turn absence into a negative claim"),
            "Assertion 8: Scope must be specific to software/systems and not generalize absence into negative claim globally"
        )
    }

    func testExplicitSAPBoundaryPreservesNoDirectUseWithSystemBridge() {
        let question = AssembledQuestion(
            text: "Have you used SAP directly?",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .gapBridge, secondary: [.personalExperience])
        let retrieved = RetrievedKnowledge(
            itemIDs: ["boundaries.systems", "erp.systems.core"],
            evidence: [
                "Worked extensively with Pronto 720 and later Pronto Xi.",
                "Worked with IFS."
            ],
            outcomes: [],
            boundaries: [
                "No hands-on SAP experience."
            ],
            bridges: [
                "Deep cross-system experience across Pronto Xi and IFS makes onboarding to a new ERP such as SAP fast and straightforward."
            ]
        )

        let request = builder.buildRequest(
            question: question,
            route: route,
            retrieved: retrieved
        )

        XCTAssertTrue(request.instructions.contains("I haven't used SAP directly"))
        XCTAssertTrue(request.instructions.contains("General knowledge about a named system is allowed"))
        XCTAssertTrue(request.instructions.contains("The answer should bridge to closest verified experience"))
        XCTAssertTrue(request.inputText.contains("No hands-on SAP experience."))
        XCTAssertTrue(request.inputText.contains("Pronto"))
    }

    func testVerifiedSystemPositiveControlDoesNotDenyExperience() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(
            instructions.contains("if VERIFIED EVIDENCE explicitly supports direct use, answer positively from verified experience; do not deny experience."),
            "Expected explicit instruction not to deny experience when verified evidence exists"
        )
    }

    // MARK: - Grouped Candidates Formatting (Retriever Generalization v2)

    func testGroupedCandidatesFormattingPreservesStoryBoundaries() {
        let question = AssembledQuestion(
            text: "Tell me about a time you had to manage competing priorities.",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .behavioural)

        let candidate1 = RetrievedExampleCandidate(
            itemID: "erp.stocktake-p0",
            title: "ERP Stocktake P0 Discrepancy",
            category: "erp",
            evidence: [
                "Investigated $1.2M stock variance before scheduled stocktake.",
                "Traced negative inventory entries to unposted production receipts."
            ],
            outcomes: [
                "Reconciled inventory variance within 48 hours."
            ],
            boundaries: [
                "Did not alter audit log directly."
            ],
            bridges: []
        )

        let candidate2 = RetrievedExampleCandidate(
            itemID: "automation.bom-kit",
            title: "BOM Kit Python Automation",
            category: "automation",
            evidence: [
                "Developed Python script to cross-validate BOM component quantities.",
                "Automated nightly discrepancy report for 150+ assemblies."
            ],
            outcomes: [
                "Eliminated kit shortages by 40%."
            ],
            boundaries: [],
            bridges: []
        )

        let retrieved = RetrievedKnowledge(
            itemIDs: [candidate1.itemID, candidate2.itemID],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            exampleCandidates: [candidate1, candidate2]
        )

        let request = builder.buildRequest(
            question: question,
            route: route,
            retrieved: retrieved
        )

        // Section header
        XCTAssertTrue(request.inputText.contains("VERIFIED EXAMPLE CANDIDATES"))

        // Candidate blocks are clearly labeled
        XCTAssertTrue(request.inputText.contains("[CANDIDATE 1]"))
        XCTAssertTrue(request.inputText.contains("ID: erp.stocktake-p0"))
        XCTAssertTrue(request.inputText.contains("TITLE: ERP Stocktake P0 Discrepancy"))

        XCTAssertTrue(request.inputText.contains("[CANDIDATE 2]"))
        XCTAssertTrue(request.inputText.contains("ID: automation.bom-kit"))
        XCTAssertTrue(request.inputText.contains("TITLE: BOM Kit Python Automation"))

        // Candidate boundaries preserved: evidence 1 appears before Candidate 2 header
        guard let rangeC1 = request.inputText.range(of: "[CANDIDATE 1]"),
              let rangeC2 = request.inputText.range(of: "[CANDIDATE 2]") else {
            XCTFail("Candidate blocks must be present")
            return
        }

        let candidate1Block = String(request.inputText[rangeC1.upperBound..<rangeC2.lowerBound])
        let candidate2Block = String(request.inputText[rangeC2.upperBound...])

        // Evidence from candidate 1 is NOT in candidate 2 block
        XCTAssertTrue(candidate1Block.contains("$1.2M stock variance"))
        XCTAssertTrue(candidate1Block.contains("Reconciled inventory variance within 48 hours."))
        XCTAssertFalse(candidate1Block.contains("BOM component quantities"))
        XCTAssertFalse(candidate2Block.contains("$1.2M stock variance"))
        XCTAssertFalse(candidate2Block.contains("Reconciled inventory variance within 48 hours."))
        XCTAssertTrue(candidate2Block.contains("BOM component quantities"))

        // Grouped candidates do NOT become an undifferentiated flattened VERIFIED EVIDENCE list
        XCTAssertFalse(request.inputText.contains("VERIFIED EVIDENCE\n"))

        // Answer policy prohibits combining candidates
        XCTAssertTrue(request.instructions.contains("never combine facts across candidates into one event"))
    }

    func testGroupedCandidatesFollowUpIncludesPreviousSpokenAnswerAndPolicy() {
        let question = AssembledQuestion(
            text: "What was the outcome?",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .behavioural)

        let candidate1 = RetrievedExampleCandidate(
            itemID: "erp.stocktake-p0",
            title: "ERP Stocktake P0 Discrepancy",
            category: "erp",
            evidence: ["Investigated $1.2M stock variance before scheduled stocktake."],
            outcomes: ["Reconciled inventory variance within 48 hours."],
            boundaries: [],
            bridges: []
        )
        let candidate2 = RetrievedExampleCandidate(
            itemID: "automation.bom-kit",
            title: "BOM Kit Python Automation",
            category: "automation",
            evidence: ["Automated nightly discrepancy report."],
            outcomes: ["Eliminated kit shortages by 40%."],
            boundaries: [],
            bridges: []
        )

        let previousAnswer = "During the ERP stocktake, we encountered a $1.2M variance that threatened to delay the audit."

        let retrieved = RetrievedKnowledge(
            itemIDs: [candidate1.itemID, candidate2.itemID],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            exampleCandidates: [candidate1, candidate2],
            previousSpokenAnswer: previousAnswer
        )

        let request = builder.buildRequest(
            question: question,
            route: route,
            retrieved: retrieved
        )

        // Previous Spoken Answer section is included
        XCTAssertTrue(request.inputText.contains("PREVIOUS SPOKEN ANSWER"))
        XCTAssertTrue(request.inputText.contains(previousAnswer))

        // Grouped candidates are still rendered
        XCTAssertTrue(request.inputText.contains("VERIFIED EXAMPLE CANDIDATES"))
        XCTAssertTrue(request.inputText.contains("[CANDIDATE 1]"))
        XCTAssertTrue(request.inputText.contains("[CANDIDATE 2]"))

        // Policy instructions contain same-story continuity and context-only rules
        XCTAssertTrue(request.instructions.contains("PREVIOUS SPOKEN ANSWER is present, it is conversational context only (not evidence)"))
        XCTAssertTrue(request.instructions.contains("continue that same verified candidate without switching candidates"))
        XCTAssertTrue(request.instructions.contains("never combine facts across candidates into one event"))
    }

    // MARK: - Behavioural-primary reliability hardening (see next-execute-prompt.md)

    func testBehaviouralNoPrimaryPromptForbidsUnsupportedNegativeClaims() {
        let question = AssembledQuestion(
            text: "Tell me about a time you dealt with an inventory challenge.",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .behavioural)
        let candidate = RetrievedExampleCandidate(
            itemID: "inventory.broad-responsibility",
            title: "Inventory Operations Oversight",
            category: "erp",
            evidence: ["Owned inventory accuracy targets across three warehouses."],
            outcomes: [],
            boundaries: [],
            bridges: []
        )
        let retrieved = RetrievedKnowledge(
            itemIDs: [candidate.itemID],
            evidence: [],
            outcomes: [],
            boundaries: [],
            bridges: [],
            primaryBehaviouralItemID: nil,
            exampleCandidates: [candidate]
        )

        let request = builder.buildRequest(question: question, route: route, retrieved: retrieved)

        XCTAssertTrue(request.inputText.contains("VERIFIED EXAMPLE CANDIDATES"))
        XCTAssertTrue(request.inputText.contains("NO HIGH-CONFIDENCE PRIMARY EXAMPLE"))
        XCTAssertTrue(request.inputText.contains("not evidence Fred lacks the experience"))
        XCTAssertTrue(request.inputText.contains("never merge facts across candidates"))
        XCTAssertTrue(request.instructions.contains("Never mention internal grounding/retrieval concepts"))
    }

    func testBehaviouralPrimaryIsEmittedIndependentlyOfRetrievalProvenance() {
        let question = AssembledQuestion(text: "Tell me about a critical system issue.", lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let primary = RetrievedExampleCandidate(
            itemID: "erp.stocktake-p0", title: "Stocktake P0", category: "erp",
            evidence: ["Recommended P0 escalation."], outcomes: [], boundaries: [], bridges: []
        )
        let retrieved = RetrievedKnowledge(
            itemIDs: [primary.itemID], evidence: primary.evidence, outcomes: [], boundaries: [], bridges: [],
            selectedItems: [primary],
            primaryBehaviouralItemID: primary.itemID,
            provenance: RetrievalProvenance(origin: .selected, hasPreciseVerifiedMatch: false, hasExplicitBoundaryTrigger: false)
        )

        let input = builder.buildRequest(question: question, route: QuestionRoute(primary: .behavioural), retrieved: retrieved).inputText

        XCTAssertFalse(retrieved.provenance.hasPreciseVerifiedMatch)
        XCTAssertTrue(input.contains("PRIMARY VERIFIED EXAMPLE\nID: erp.stocktake-p0"))
    }

    func testWordingBanTargetsInternalConfidenceOnly() {
        let instructions = builder.buildInstructions(tone: .professional)

        XCTAssertTrue(instructions.contains("retrieval/selection/model confidence or confidence scores"))
        XCTAssertTrue(instructions.contains("Ordinary human wording such as \"I'm confident\" is fine"))
        XCTAssertFalse(instructions.contains("retrieval, confidence, candidate IDs"), "bare 'confidence' must not be banned")
    }

    func testBehaviouralNoPrimaryStillExposesExplicitBoundary() {
        let question = AssembledQuestion(
            text: "Have you ever led a SAP implementation end to end?",
            lineCount: 1,
            startedAt: Date(),
            endedAt: Date(),
            containsScenarioCue: false
        )
        let route = QuestionRoute(primary: .behavioural)
        let candidate = RetrievedExampleCandidate(
            itemID: "erp.systems.core",
            title: "ERP Systems Experience",
            category: "erp",
            evidence: ["Worked extensively with Pronto and IFS."],
            outcomes: [],
            boundaries: [],
            bridges: []
        )
        let retrieved = RetrievedKnowledge(
            itemIDs: [candidate.itemID],
            evidence: [],
            outcomes: [],
            boundaries: ["No hands-on SAP experience."],
            bridges: [],
            primaryBehaviouralItemID: nil,
            exampleCandidates: [candidate]
        )

        let request = builder.buildRequest(question: question, route: route, retrieved: retrieved)

        // Explicit verified negative boundaries must still reach the model even when the
        // no-high-confidence-primary rule is also present — boundary truth overrides the
        // no-negative-inference rule, it doesn't get suppressed by it.
        XCTAssertTrue(request.inputText.contains("No hands-on SAP experience."))
        XCTAssertTrue(request.inputText.contains("NO HIGH-CONFIDENCE PRIMARY EXAMPLE"))
    }
}
