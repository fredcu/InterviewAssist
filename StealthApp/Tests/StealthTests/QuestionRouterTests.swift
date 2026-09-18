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
}
