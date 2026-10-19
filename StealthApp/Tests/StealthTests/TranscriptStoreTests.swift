import XCTest
@testable import Stealth

@MainActor
final class TranscriptStoreTests: XCTestCase {
    func testNewestLineComesFirst() {
        let store = TranscriptStore()
        store.commit("first", speaker: .them)
        store.commit("second", speaker: .you)
        XCTAssertEqual(store.newestFirst.map(\.content), ["second", "first"])
    }

    func testEmptyLineIsNotCommitted() {
        let store = TranscriptStore()
        XCTAssertNil(store.commit("  \n", speaker: .them))
        XCTAssertTrue(store.lines.isEmpty)
    }

    func testDraftThenFinalReplacesTranslation() throws {
        let store = TranscriptStore()
        let line = try XCTUnwrap(store.commit("hello", speaker: .them))
        store.setTranslation("草稿", state: .draft, for: line.id)
        XCTAssertEqual(store.lines[0].translation, "草稿")
        store.setTranslation("你好", state: .final, for: line.id)
        XCTAssertEqual(store.lines[0].translation, "你好")
        XCTAssertEqual(store.lines[0].translationState, .final)
    }

    func testLateDraftNeverReplacesFinal() throws {
        let store = TranscriptStore()
        let line = try XCTUnwrap(store.commit("hello", speaker: .them))
        store.setTranslation("你好", state: .final, for: line.id)
        store.setTranslation("草稿", state: .draft, for: line.id)
        XCTAssertEqual(store.lines[0].translation, "你好")
    }

    func testCloudFailureKeepsTheDraft() throws {
        let store = TranscriptStore()
        let line = try XCTUnwrap(store.commit("hello", speaker: .them))
        store.setTranslation("草稿", state: .draft, for: line.id)
        store.setTranslation(nil, state: .failed, for: line.id)
        XCTAssertEqual(store.lines[0].translation, "草稿")
        XCTAssertEqual(store.lines[0].translationState, .draft)
    }

    func testFailureWithNoDraftShowsFailed() throws {
        let store = TranscriptStore()
        let line = try XCTUnwrap(store.commit("hello", speaker: .them))
        store.setTranslation(nil, state: .failed, for: line.id)
        XCTAssertEqual(store.lines[0].translationState, .failed)
    }

    func testTranslationForClearedLineIsIgnored() throws {
        let store = TranscriptStore()
        let line = try XCTUnwrap(store.commit("hello", speaker: .them))
        store.clear()
        store.setTranslation("你好", state: .final, for: line.id)
        XCTAssertTrue(store.lines.isEmpty)
    }
}
