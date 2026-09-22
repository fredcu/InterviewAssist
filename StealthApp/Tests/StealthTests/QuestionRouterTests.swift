import XCTest
@testable import Stealth

final class QuestionRouterTests: XCTestCase {
    private var router: QuestionRouter!

    override func setUp() {
        super.setUp()
        router = QuestionRouter()
    }

    func testERPSAPRoute() {
        let text = "What ERP systems have you used? What about SAP?"
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .gapBridge)
        XCTAssertTrue(route.secondary.contains(.personalExperience))
    }

    func testScenarioRoute() {
        let text = """
        Imagine a key supplier tells you production will be delayed by two weeks.
        You have customer orders due next week and inventory is already low.
        What would you do?
        """
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .scenario)
    }

    func testBehaviouralRoute() {
        let text = "Tell me about a system issue you identified and resolved."
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .behavioural)
    }

    func testPastProblemAndImprovementRecallVersusGeneralQuestions() {
        for text in [
            "Describe a warehouse process improvement you introduced.",
            "Tell us about a difficult operational problem you identified and solved."
        ] {
            XCTAssertEqual(router.classify(text).primary, .behavioural, text)
        }
        XCTAssertEqual(router.classify("What is warehouse process improvement?").primary, .factualBackground)
        XCTAssertNotEqual(router.classify("Describe an improvement you would introduce.").primary, .behavioural)
    }

    func testUnavailableMaterialsNeedScenarioPremiseAndAction() {
        XCTAssertEqual(router.classify("What would you do if a critical material was not available when production needed it?").primary, .scenario)
        XCTAssertEqual(router.classify("How would you handle unavailable parts?").primary, .scenario)
        XCTAssertEqual(router.classify("What does unavailable stock mean?").primary, .factualBackground)
    }

    func testBehaviouralPeriodParaphrasesAndNegatives() {
        let behaviouralCases = [
            "Tell us about a high-pressure period when several things needed your attention at the same time.",
            "Tell us about a busy period when you had competing priorities.",
            "Describe a period when you were under significant pressure."
        ]

        for prompt in behaviouralCases {
            XCTAssertEqual(
                router.classify(prompt).primary,
                .behavioural,
                "Behavioural period prompt '\(prompt)' must route to behavioural"
            )
        }

        XCTAssertEqual(
            router.classify("How do you normally manage a busy period?").primary,
            .personalExperience
        )
        XCTAssertEqual(
            router.classify("What is a high-pressure work environment?").primary,
            .factualBackground
        )
    }

    func testGiveUsExampleRoutesBehavioural() {
        let prompts = [
            "Give us an example of managing stakeholders with different priorities or expectations.",
            "Can you give us an example of managing conflicting stakeholder expectations?"
        ]

        for prompt in prompts {
            XCTAssertEqual(
                router.classify(prompt).primary,
                .behavioural,
                "Give-us example prompt '\(prompt)' must route to behavioural"
            )
        }
    }

    func testHypotheticalRoute() {
        let text = "What would you do if a key supplier delayed an important shipment?"
        let route = router.classify(text)

        XCTAssertTrue(route.primary == .hypothetical || route.primary == .scenario)
    }

    func testSafetyDeliveryConflictRoutesScenario() {
        let prompts = [
            "What would you do if production pressure conflicted with a safety requirement?",
            "How would you handle production pressure when a safety control cannot be bypassed?"
        ]

        for prompt in prompts {
            XCTAssertEqual(
                router.classify(prompt).primary,
                .scenario,
                "Safety-versus-delivery prompt '\(prompt)' should route to scenario"
            )
        }
    }

    func testOpenEndedRoute() {
        let text = "Tell me about yourself."
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .openEnded)
    }

    func testProductionSchedulingGapRoute() {
        let text = "Do you have production scheduling experience?"
        let route = router.classify(text)

        XCTAssertTrue(route.primary == .gapBridge || route.secondary.contains(.gapBridge))
    }

    func testTendersGapRoute() {
        let text = "Have you led formal tenders or RFPs?"
        let route = router.classify(text)

        XCTAssertTrue(route.primary == .gapBridge || route.secondary.contains(.gapBridge))
    }

    func testWMSMultiPartGapRoute() {
        let text = "What WMS systems have you used, and did you have any experience configuring or implementing the WMS?"
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .gapBridge)
        XCTAssertTrue(route.secondary.contains(.personalExperience))
    }

    func testWMSConfigurationAndImplementationPhrases() {
        let phrases = [
            "wms configuration",
            "configuring wms",
            "wms implementation",
            "implementing wms",
            "wms administration",
            "wms admin"
        ]
        for phrase in phrases {
            let route = router.classify("Do you have experience with \(phrase)?")
            XCTAssertEqual(route.primary, .gapBridge, "Expected '\(phrase)' to route primary to gapBridge")
            XCTAssertTrue(route.secondary.contains(.personalExperience), "Expected '\(phrase)' secondary to contain personalExperience")
        }
    }

    func testGenericConfigurationDoesNotTriggerWMSGap() {
        let route = router.classify("Tell me about your system configuration approach.")
        XCTAssertNotEqual(route.primary, .gapBridge)
    }

    func testGenericImplementationDoesNotTriggerWMSGap() {
        let route = router.classify("Tell me about a software implementation you worked on.")
        XCTAssertNotEqual(route.primary, .gapBridge)
    }

    func testWMSPersonalExperiencePreserved() {
        let text = "What WMS have you used?"
        let route = router.classify(text)

        XCTAssertEqual(route.primary, .personalExperience)
    }

    func testForecastingMetricGapRoutes() {
        let testCases = [
            "Have you worked with MAPE?",
            "Have you used WAPE?",
            "Do you have experience with forecast bias?",
            "Have you worked with MAPE, WAPE or forecast bias?"
        ]
        for query in testCases {
            let route = router.classify(query)
            XCTAssertEqual(route.primary, .gapBridge, "Expected '\(query)' to route primary to gapBridge")
            XCTAssertTrue(route.secondary.contains(.personalExperience), "Expected '\(query)' secondary to contain personalExperience")
        }
    }

    func testGenericBiasDoesNotTriggerPlanningGapRoute() {
        let queries = [
            "Do you have experience managing cognitive bias in team decision making?",
            "How do you address unconscious bias in the workplace?",
            "Tell me about a time you noticed personal bias affecting a team decision."
        ]
        for query in queries {
            let route = router.classify(query)
            XCTAssertNotEqual(route.primary, .gapBridge, "Generic 'bias' query '\(query)' must not route primary to gapBridge")
            XCTAssertFalse(route.secondary.contains(.gapBridge), "Generic 'bias' query '\(query)' must not contain gapBridge in secondary")
        }
    }

    // MARK: - Dedicated Regression Cases for Stated Failure & Contrast Triad

    func testLiveFailureQuestionRoutesHypothetical() {
        let text = "What would you focus on in your first 90 days in this role?"
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .hypothetical)
    }

    func testPoliteERPQuestionRoutesPersonalExperienceNotHypothetical() {
        let text = "Would you tell me about your ERP experience?"
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .personalExperience)
        XCTAssertFalse(route.secondary.contains(.hypothetical))
    }

    func testHypotheticalWithExperienceSecondary() {
        let text = "How would you use your ERP experience in this role?"
        let route = router.classify(text)
        XCTAssertEqual(route.primary, .hypothetical)
        XCTAssertTrue(route.secondary.contains(.personalExperience))
    }

    func testTriadContrastHandlingConflictingPriorities() {
        let behaviouralText = "Tell me about a time you handled conflicting priorities."
        let behaviouralRoute = router.classify(behaviouralText)
        XCTAssertEqual(behaviouralRoute.primary, .behavioural)

        let hypotheticalText = "How would you handle conflicting priorities?"
        let hypotheticalRoute = router.classify(hypotheticalText)
        XCTAssertEqual(hypotheticalRoute.primary, .hypothetical)

        let scenarioText = "Suppose two managers gave you conflicting priorities. How would you handle it?"
        let scenarioRoute = router.classify(scenarioText)
        XCTAssertEqual(scenarioRoute.primary, .scenario)
    }

    // MARK: - Paraphrase Regression Corpus (Table-Driven)

    private struct ParaphraseCase {
        let question: String
        let expectedPrimary: QuestionType?
        let expectedSecondary: Set<QuestionType>
        let forbiddenPrimary: Set<QuestionType>
        let category: String

        init(
            _ question: String,
            primary: QuestionType? = nil,
            secondary: Set<QuestionType> = [],
            forbidden: Set<QuestionType> = [],
            category: String
        ) {
            self.question = question
            self.expectedPrimary = primary
            self.expectedSecondary = secondary
            self.forbiddenPrimary = forbidden
            self.category = category
        }
    }

    private func assertParaphraseCases(_ cases: [ParaphraseCase]) {
        for testCase in cases {
            let route = router.classify(testCase.question)
            if let expectedPrimary = testCase.expectedPrimary {
                XCTAssertEqual(
                    route.primary,
                    expectedPrimary,
                    "[\(testCase.category)] '\(testCase.question)' expected primary \(expectedPrimary), got \(route.primary)"
                )
            }
            for sec in testCase.expectedSecondary {
                XCTAssertTrue(
                    route.secondary.contains(sec),
                    "[\(testCase.category)] '\(testCase.question)' expected secondary to contain \(sec), got \(route.secondary)"
                )
            }
            for fbd in testCase.forbiddenPrimary {
                XCTAssertNotEqual(
                    route.primary,
                    fbd,
                    "[\(testCase.category)] '\(testCase.question)' forbidden primary \(fbd)"
                )
            }
        }
    }

    func testParaphraseRegressionCorpus() {
        let corpus: [ParaphraseCase] = [
            // ── 1. Behavioural / Past-Event (12 cases) ──────────────────
            ParaphraseCase(
                "Tell me about a time you had to manage competing priorities.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Can you think of an example where two stakeholders disagreed?",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Walk me through an occasion when you had to solve an urgent operational issue.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "I'd like to hear about a situation where something went wrong.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Have you ever had to influence someone without authority?",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "What happened when you found a serious systems issue?",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Describe a situation where a project missed its deadline and how you handled it.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Give me an example of a difficult conversation you had with a warehouse team.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Can you share an instance where a customer order was at risk?",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Tell me about a time you had to deliver bad news to a senior manager.",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "When have you had to adapt quickly to an unexpected operational change?",
                primary: .behavioural,
                category: "behavioural"
            ),
            ParaphraseCase(
                "Recall an occasion where cross-functional collaboration broke down.",
                primary: .behavioural,
                category: "behavioural"
            ),

            // ── 2. Scenario (10 cases) ──────────────────────────────────
            ParaphraseCase(
                "Suppose a supplier misses a critical delivery. What would you do?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Two managers give you conflicting priorities. How would you handle that?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "You notice the freight allocation does not reconcile with Finance. What do you do next?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Imagine the warehouse reports an urgent stock issue just before dispatch. How would you respond?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "If the data in an urgent report is incomplete, how would you manage the situation?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Let's say an inventory audit shows significant missing stock. Where would you start?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Assume your primary carrier goes on strike during peak season. What steps would you take?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Given that production is halted due to a raw material shortage, how would you decide what to expedite?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "You discover that incoming shipments were entered under incorrect SKU numbers. What do you do?",
                primary: .scenario,
                category: "scenario"
            ),
            ParaphraseCase(
                "Hypothetically, if a key customer demands a shipment that exceeds available inventory, how would you approach them?",
                primary: .scenario,
                category: "scenario"
            ),

            // ── 3. Hypothetical / Future-Role (14 cases) ────────────────
            ParaphraseCase(
                "What would you focus on in your first 90 days in this role?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What would your priorities be if you joined us?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "How would you get started in this position?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What would you want to achieve in the first six months?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "If you were successful, where would you begin?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "How do you see yourself contributing to the team?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What would success look like after six months?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What can you bring to this role?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "How would you add value here?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What areas would you look at first?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "If I handed you this role tomorrow, where do you think you'd make the earliest contribution?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "How would you handle conflicting priorities?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "What would be your 30 60 90 day plan for this position?",
                primary: .hypothetical,
                category: "hypothetical"
            ),
            ParaphraseCase(
                "Imagine you've been here for six months and things are going well. What do you think you would have accomplished?",
                primary: .hypothetical,
                category: "hypothetical"
            ),

            // ── 4. Open-Ended: Motivation / Fit / Intro (11 cases) ──────
            ParaphraseCase(
                "Tell me about yourself.",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "Why are you interested in this role?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "What attracted you to this opportunity?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "What appealed to you about the position?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "Why Komatsu?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "Why do you think this role suits you?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "What makes this opportunity interesting to you?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "How does this role fit with what you're looking for?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "Why should we hire you?",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "Walk me through your background.",
                primary: .openEnded,
                category: "openEnded"
            ),
            ParaphraseCase(
                "What is your leadership style?",
                primary: .openEnded,
                category: "openEnded"
            ),

            // ── 5. Personal Experience (10 cases) ───────────────────────
            ParaphraseCase(
                "What ERP systems have you used?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "What is your forecasting experience?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "Tell me about your warehouse background.",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "How much procurement experience do you have?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "Have you worked with WMS?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "Which reporting tools have you used?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "Tell me about your demand planning experience.",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "What inventory management tools have you worked with?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "How many years of supply chain experience do you have?",
                primary: .personalExperience,
                category: "personalExperience"
            ),
            ParaphraseCase(
                "Have you had hands-on exposure to freight management?",
                primary: .personalExperience,
                category: "personalExperience"
            ),

            // ── 6. Gap-Bridge / Explicit Boundary (10 cases) ────────────
            ParaphraseCase(
                "What experience do you have with SAP?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Have you led formal tenders?",
                primary: .gapBridge,
                category: "gapBridge"
            ),
            ParaphraseCase(
                "What about S&OP?",
                primary: .gapBridge,
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Have you configured a WMS?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "How would you get up to speed with SAP?",
                primary: .gapBridge,
                secondary: [.hypothetical],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "The role uses SAP. How comfortable would you be learning it?",
                primary: .gapBridge,
                secondary: [.hypothetical],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Do you have experience with production scheduling in a manufacturing plant?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Have you owned an IBP or S&OP cycle before?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Have you worked with Oracle ERP or Microsoft Dynamics?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),
            ParaphraseCase(
                "Do you have experience managing RFP or tender submissions?",
                primary: .gapBridge,
                secondary: [.personalExperience],
                category: "gapBridge"
            ),

            // ── 7. Ambiguous / Adversarial Contrast Cases (10 cases) ────
            ParaphraseCase(
                "Would you tell me about your ERP experience?",
                primary: .personalExperience,
                forbidden: [.hypothetical],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Could you share your demand planning background?",
                primary: .personalExperience,
                forbidden: [.hypothetical],
                category: "adversarial"
            ),
            ParaphraseCase(
                "How would you use your ERP experience in this role?",
                primary: .hypothetical,
                secondary: [.personalExperience],
                category: "adversarial"
            ),
            ParaphraseCase(
                "How would you leverage your demand planning background here?",
                primary: .hypothetical,
                secondary: [.personalExperience],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Tell me about a time you handled conflicting priorities.",
                primary: .behavioural,
                forbidden: [.hypothetical],
                category: "adversarial"
            ),
            ParaphraseCase(
                "How would you handle conflicting priorities?",
                primary: .hypothetical,
                forbidden: [.behavioural],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Suppose two managers gave you conflicting priorities. How would you handle it?",
                primary: .scenario,
                forbidden: [.behavioural],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Tell me about your system configuration approach.",
                primary: .personalExperience,
                forbidden: [.gapBridge],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Tell me about a software implementation you worked on.",
                primary: .personalExperience,
                forbidden: [.gapBridge],
                category: "adversarial"
            ),
            ParaphraseCase(
                "Do you have experience managing cognitive bias in team decision making?",
                primary: .personalExperience,
                forbidden: [.gapBridge],
                category: "adversarial"
            ),

            // ── 8. Short / Follow-up Style Cases (6 cases) ──────────────
            ParaphraseCase(
                "What about SAP?",
                primary: .gapBridge,
                category: "follow-up"
            ),
            ParaphraseCase(
                "And what about S&OP?",
                primary: .gapBridge,
                category: "follow-up"
            ),
            ParaphraseCase(
                "How about Oracle?",
                primary: .gapBridge,
                category: "follow-up"
            ),
            ParaphraseCase(
                "Where would you start?",
                primary: .hypothetical,
                category: "follow-up"
            ),
            ParaphraseCase(
                "What would you do next?",
                primary: .hypothetical,
                category: "follow-up"
            ),
            ParaphraseCase(
                "Can you introduce yourself?",
                primary: .openEnded,
                category: "follow-up"
            )
        ]

        assertParaphraseCases(corpus)
    }

    // MARK: - Out-of-Corpus Generalization Follow-up (16 Extension Cases)

    func testGeneralizationFollowUpCorpus() {
        let extensionCorpus: [ParaphraseCase] = [
            // ── 1. Contraction / Normalization ───────────────────────────
            ParaphraseCase(
                "Let's say priorities change unexpectedly. How would you respond?",
                primary: .scenario,
                category: "contraction-scenario"
            ),
            ParaphraseCase(
                "You’re faced with two urgent requests. How do you choose which to tackle first?",
                primary: .scenario,
                category: "curly-apostrophe-scenario"
            ),
            ParaphraseCase(
                "If you join us, what are the first things you'd want to understand?",
                primary: .hypothetical,
                category: "contraction-hypothetical"
            ),
            ParaphraseCase(
                "If you join us, what are the first things you’d want to understand?",
                primary: .hypothetical,
                category: "curly-apostrophe-hypothetical"
            ),

            // ── 2. Future-Role Generalization ────────────────────────────
            ParaphraseCase(
                "If you joined us tomorrow, what would you learn first?",
                primary: .hypothetical,
                category: "future-role"
            ),
            ParaphraseCase(
                "When you start in this role, what would you want to understand first?",
                primary: .hypothetical,
                category: "future-role"
            ),
            ParaphraseCase(
                "What would you want to map out during your first few weeks?",
                primary: .hypothetical,
                category: "future-role"
            ),
            ParaphraseCase(
                "How would you decide where to make an early impact here?",
                primary: .hypothetical,
                category: "future-role"
            ),

            // ── 3. Scenario Generalization ───────────────────────────────
            ParaphraseCase(
                "You're faced with two urgent requests from different managers. How do you choose which to tackle first?",
                primary: .scenario,
                category: "scenario-generalization"
            ),
            ParaphraseCase(
                "Let's say your manager changes your priorities at the last minute. How do you choose what to do first?",
                primary: .scenario,
                category: "scenario-generalization"
            ),
            ParaphraseCase(
                "You receive two conflicting urgent requests. Which would you tackle first and why?",
                primary: .scenario,
                category: "scenario-generalization"
            ),
            ParaphraseCase(
                "An unexpected issue appears just before a deadline. What is your first step?",
                primary: .scenario,
                category: "scenario-generalization"
            ),

            // ── 4. Negative / Contrast Cases ─────────────────────────────
            ParaphraseCase(
                "What do you understand about inventory accuracy?",
                forbidden: [.hypothetical],
                category: "negative-not-hypothetical"
            ),
            ParaphraseCase(
                "Would you tell me what you understand about WMS?",
                primary: .personalExperience,
                forbidden: [.hypothetical],
                category: "negative-polite-modal"
            ),
            ParaphraseCase(
                "How did you decide what to expedite in your previous role?",
                primary: .personalExperience,
                forbidden: [.hypothetical],
                category: "negative-past-decision"
            ),
            ParaphraseCase(
                "If you joined us, what ERP experience would you bring?",
                primary: .hypothetical,
                secondary: [.personalExperience],
                category: "contrast-role-and-experience"
            )
        ]

        assertParaphraseCases(extensionCorpus)
    }

    // MARK: - Phrase-Boundary & Company Motivation Regression Tests

    func testMatcherPhraseBoundaryAndCompanyMotivation() {
        // 1. Substring boundary regressions: tokens containing 'if' must not satisfy conditional 'if'
        let route1 = router.classify("How would you manage different urgent priorities in this role?")
        XCTAssertEqual(route1.primary, .hypothetical)
        XCTAssertFalse(route1.secondary.contains(.scenario))

        let route2 = router.classify("How would you prioritize different urgent tasks in this position?")
        XCTAssertEqual(route2.primary, .hypothetical)
        XCTAssertFalse(route2.secondary.contains(.scenario))

        // Direct demonstration that word 'different' (containing 'if') does not satisfy 'if'
        let routeDiff = router.classify("What are the different urgent escalations you would expect in this job?")
        XCTAssertNotEqual(routeDiff.primary, .scenario)
        XCTAssertFalse(routeDiff.secondary.contains(.scenario))

        let testCases: [ParaphraseCase] = [
            // Substring boundary: 'different' contains 'if'
            ParaphraseCase(
                "How would you manage different urgent priorities in this role?",
                primary: .hypothetical,
                forbidden: [.scenario],
                category: "substring-boundary-different"
            ),
            ParaphraseCase(
                "How would you prioritize different urgent tasks in this position?",
                primary: .hypothetical,
                forbidden: [.scenario],
                category: "substring-boundary-different"
            ),
            // Generic company motivation: company-agnostic without hardcoded literals
            ParaphraseCase(
                "Why Komatsu?",
                primary: .openEnded,
                category: "generic-company-motivation"
            ),
            ParaphraseCase(
                "Why Amazon?",
                primary: .openEnded,
                category: "generic-company-motivation"
            ),
            ParaphraseCase(
                "Why Acme Corp?",
                primary: .openEnded,
                category: "generic-company-motivation"
            ),
            ParaphraseCase(
                "Why Stryker?",
                primary: .openEnded,
                category: "generic-company-motivation"
            ),
            // Preserve intended conditional scenario
            ParaphraseCase(
                "If the supplier misses the shipment, how would you respond?",
                primary: .scenario,
                category: "intended-conditional-scenario"
            ),
            // Role-entry conditional remains hypothetical
            ParaphraseCase(
                "If you joined us tomorrow, what would you focus on first?",
                primary: .hypothetical,
                forbidden: [.scenario],
                category: "role-entry-conditional-hypothetical"
            )
        ]

        assertParaphraseCases(testCases)
    }

    // MARK: - Working-Style / Operating-Method Integration Regression Tests

    func testWorkingStyleQuestionsRouteToPersonalExperience() {
        let positiveWorkingStylePrompts = [
            // Prior working-style cases
            "How do you normally work across different teams?",
            "How do you manage stakeholders?",
            "How do you organise your work when several areas need attention?",
            "How would you describe the way you support operations?",
            "How do you coordinate with different functions and teams?",
            "How do you organize your workload?",
            "How do you prioritize competing tasks?",
            "How do you prioritise competing tasks?",
            "What's your approach to working with different teams?",
            "How would you describe your working style?",

            // "How would you <work method>" cases
            "How would you manage stakeholders?",
            "How would you coordinate with different teams?",
            "How would you organise your workload?",
            "How would you organize your workload?",
            "How would you communicate with different functions?",
            "How would you prioritise competing tasks?",
            "How would you prioritize competing tasks?",

            // Multi-party working-style cases
            "How do you manage different stakeholders?",
            "How do you communicate with different stakeholders?",
            "How do you work with two managers?",
            "How would you coordinate with two stakeholders?",
            "How do you manage two stakeholders with different expectations?",
            "How do you manage stakeholders in a matrix environment?",
            "How do you coordinate teams in different regions?",

            // Domain noun working-style cases (must not be treated as scenarios)
            "How do you manage suppliers?",
            "How would you manage suppliers?",
            "How do you manage inventory?",
            "How would you manage inventory?",
            "How do you manage customer orders?",
            "How would you manage customer orders?",
            "How do you coordinate suppliers?",
            "How do you manage supplier relationships?",

            // Conflict-management working-style cases
            "How do you manage conflict between team members?",
            "What is your approach to resolving conflict between stakeholders?"
        ]

        for prompt in positiveWorkingStylePrompts {
            let route = router.classify(prompt)
            XCTAssertEqual(
                route.primary,
                .personalExperience,
                "Working-style prompt '\(prompt)' must classify as personalExperience, got \(route.primary)"
            )
            XCTAssertNotEqual(
                route.primary,
                .scenario,
                "Working-style prompt '\(prompt)' must not route to scenario"
            )
        }
    }

    func testPrecedenceMaintainsPrimaryOverWorkingStyle() {
        // Scenario outranks personalExperience
        let scenarioPrompts = [
            "Suppose a supplier misses a critical delivery. What would you do?",
            "How would you handle an inventory shortage?",
            "Imagine customer orders are due next week and stock is delayed. What would you do?",
            "Two managers give you conflicting priorities. How would you handle that?",
            "How would you handle a conflict between two urgent stakeholder requests?",
            "How would you manage a supplier delay affecting a critical customer order?",
            "How would you coordinate the response if a carrier strike delayed urgent shipments?",
            "Different stakeholders give you competing requests just before a deadline. What do you do?"
        ]
        for prompt in scenarioPrompts {
            let route = router.classify(prompt)
            XCTAssertEqual(route.primary, .scenario, "Scenario '\(prompt)' must outrank personalExperience, got \(route.primary)")
        }

        // Hypothetical outranks personalExperience
        let hypotheticalPrompts = [
            "How would you handle conflicting priorities?",
            "How would you approach your first 90 days in this role?",
            "How would you organise your priorities in your first three months?",
            "How would you manage fatigue risk in a rail environment?",
            "How would you coordinate teams in a distributed environment?",
            "How would you organise priorities in a new operational setting?"
        ]
        for prompt in hypotheticalPrompts {
            let route = router.classify(prompt)
            XCTAssertEqual(route.primary, .hypothetical, "Hypothetical '\(prompt)' must outrank personalExperience, got \(route.primary)")
        }

        // Behavioural outranks personalExperience
        let behaviouralPrompts = [
            "Tell me about a time you had to manage competing priorities.",
            "Tell me about a time you had to manage conflict between stakeholders.",
            "Tell me about a time you handled conflicting priorities.",
            "Tell me about a time you had to prioritise competing requests."
        ]
        for prompt in behaviouralPrompts {
            let route = router.classify(prompt)
            XCTAssertEqual(route.primary, .behavioural, "Behavioural '\(prompt)' must outrank personalExperience, got \(route.primary)")
        }

        // GapBridge outranks personalExperience
        let gapPrompts = [
            "Have you used SAP?",
            "How would you manage SAP if you have not used it directly?"
        ]
        for prompt in gapPrompts {
            let route = router.classify(prompt)
            XCTAssertEqual(route.primary, .gapBridge, "GapBridge '\(prompt)' must outrank personalExperience, got \(route.primary)")
        }

        // Direct verified personal experience remains personalExperience
        let directExpPrompt = "What ERP systems have you used?"
        let directExpRoute = router.classify(directExpPrompt)
        XCTAssertEqual(directExpRoute.primary, .personalExperience, "Direct experience inquiry must remain personalExperience")
    }

    func testAdversarialAndFactualQuestionsDoNotOverRouteToPersonalExperience() {
        let factualQuestions = [
            "How is inventory turnover calculated?",
            "What is forecast accuracy?",
            "What does ERP stand for?",
            "How many warehouses did you support?",
            "Why do companies use WMS?",
            "How would inventory turnover be calculated?",
            "How would forecast accuracy be measured?",
            "How would an ERP system normally process a purchase order?",
            "What does WMS stand for?"
        ]

        for query in factualQuestions {
            let route = router.classify(query)
            XCTAssertEqual(
                route.primary,
                .factualBackground,
                "Factual/calculation question '\(query)' must not be routed to personalExperience, got \(route.primary)"
            )
        }

        let apiRoute = router.classify("How would you resolve an API authentication error?")
        XCTAssertNotEqual(
            apiRoute.primary,
            .personalExperience,
            "API resolution must not route to personalExperience, got \(apiRoute.primary)"
        )
        XCTAssertEqual(
            apiRoute.primary,
            .hypothetical,
            "API resolution with 'how would you resolve' must route to hypothetical, got \(apiRoute.primary)"
        )
    }

    func testRouterStructuralContrastCorpus() {
        // 1. How do you manage different stakeholders? -> personalExperience
        XCTAssertEqual(router.classify("How do you manage different stakeholders?").primary, .personalExperience)

        // 2. How do you communicate with different stakeholders? -> personalExperience
        XCTAssertEqual(router.classify("How do you communicate with different stakeholders?").primary, .personalExperience)

        // 3. Two managers give you conflicting priorities. How would you handle that? -> scenario
        XCTAssertEqual(router.classify("Two managers give you conflicting priorities. How would you handle that?").primary, .scenario)

        // 4. How would you handle conflicting priorities? -> hypothetical
        XCTAssertEqual(router.classify("How would you handle conflicting priorities?").primary, .hypothetical)

        // 5. How would you manage fatigue risk in a rail environment? -> hypothetical
        XCTAssertEqual(router.classify("How would you manage fatigue risk in a rail environment?").primary, .hypothetical)

        // 6. How do you manage stakeholders in a matrix environment? -> personalExperience
        XCTAssertEqual(router.classify("How do you manage stakeholders in a matrix environment?").primary, .personalExperience)

        // 7. What is your approach to resolving conflict between stakeholders? -> personalExperience
        XCTAssertEqual(router.classify("What is your approach to resolving conflict between stakeholders?").primary, .personalExperience)

        // 8. How would you resolve an API authentication error? -> must not be personalExperience
        let apiRoute = router.classify("How would you resolve an API authentication error?")
        XCTAssertNotEqual(apiRoute.primary, .personalExperience)
        XCTAssertEqual(apiRoute.primary, .hypothetical)
    }
}
