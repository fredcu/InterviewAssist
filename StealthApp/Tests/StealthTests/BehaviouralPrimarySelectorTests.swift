import XCTest
@testable import Stealth

final class BehaviouralPrimarySelectorTests: XCTestCase {
    private func item(_ id: String, title: String, topics: [String] = [], evidence: String) -> KnowledgeItem {
        KnowledgeItem(
            id: id, title: title, category: "test", questionTypes: [.behavioural],
            topics: topics, aliases: [], evidence: [evidence], outcomes: [], boundaries: [], bridges: [], priority: 50
        )
    }

    private func query(_ text: String) -> BehaviouralPrimarySelector.Query {
        BehaviouralPrimarySelector.Query(norm: TextNormalizer.normalize(text), tokens: Set(TextNormalizer.tokenize(text)))
    }

    func testTokenSharedByBothCandidatesInTwoItemPoolIsNotDiscriminative() {
        let a = item("a", title: "Alpha Case", evidence: "system issue affected ledger")
        let b = item("b", title: "Beta Case", evidence: "system issue affected dispatch")
        let outcome = BehaviouralPrimarySelector.select(
            candidates: [a, b], query: query("Tell me about a system issue that affected you."), subqueries: []
        )

        XCTAssertNil(outcome.itemID)
        XCTAssertEqual(outcome.confidence, .none, "3 shared overlaps with zero discriminative tokens must not pass any gate")
    }

    func testScaffoldingWordsDoNotCountAsOverlap() {
        let a = item("a", title: "Opening Case", topics: ["inventory"], evidence: "The restaurant opened on time.")
        let outcome = BehaviouralPrimarySelector.select(
            candidates: [a], query: query("Tell me about a time you dealt with an inventory challenge."), subqueries: []
        )

        XCTAssertNil(outcome.itemID, "'time' is interview scaffolding; one generic token must not select a story")
    }

    /// (discriminative, overlap) = X (3,3), Y (2,3), Z (1,8); W holds Z's shared tokens but is
    /// itself ineligible. X beats Y (rule A) but not Z, so the selector must abstain rather
    /// than accept X or fall back to a lower-ranked item.
    func testTopMustClearlyBeatEveryEligibleCandidate() {
        let x = item("x", title: "Xylo Record", evidence: "amber birch cedar")
        let y = item("y", title: "Yarrow Record", evidence: "dahlia elm shared")
        let z = item("z", title: "Zinnia Record", evidence: "fern shared gorse hazel iris juniper kelp larch")
        let w = item("w", title: "Willow Record", evidence: "shared gorse hazel iris juniper kelp larch")
        let q = query("amber birch cedar dahlia elm fern shared gorse hazel iris juniper kelp larch")

        let outcome = BehaviouralPrimarySelector.select(candidates: [x, y, z, w], query: q, subqueries: [])

        XCTAssertEqual(outcome.top?.itemID, "x")
        XCTAssertEqual(outcome.top?.discriminativeOverlap, 3)
        XCTAssertEqual(outcome.top?.totalOverlap, 3)
        XCTAssertEqual(outcome.runner?.itemID, "z")
        XCTAssertEqual(outcome.runner?.discriminativeOverlap, 1)
        XCTAssertEqual(outcome.runner?.totalOverlap, 8)
        XCTAssertTrue(BehaviouralPrimarySelector.clearlyBeats(
            outcome.top!, .init(itemID: "y", discriminativeOverlap: 2, totalOverlap: 3, strongPhrases: 0, titleOverlap: 0, eligible: true)
        ))
        XCTAssertNil(outcome.itemID)
        XCTAssertEqual(outcome.confidence, .ambiguous)
        XCTAssertEqual(
            InterviewDiagnostics.behaviouralPrimaryLine(outcome),
            "BEHAVIOURAL primary=none confidence=ambiguous top_disc=3 top_overlap=3 runner=z runner_disc=1 runner_overlap=8 strong_phrases=0"
        )
    }
}
