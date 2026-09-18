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

    func testHypotheticalRoute() {
        let text = "What would you do if a key supplier delayed an important shipment?"
        let route = router.classify(text)

        XCTAssertTrue(route.primary == .hypothetical || route.primary == .scenario)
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
}
