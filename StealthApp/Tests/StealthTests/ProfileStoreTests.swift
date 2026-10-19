import XCTest
@testable import Stealth

@MainActor
final class ProfileStoreTests: XCTestCase {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("profile-\(UUID().uuidString)/profile.md")
    }

    func testMissingFileStartsFromTemplate() {
        let store = ProfileStore(url: tempURL())
        XCTAssertEqual(store.text, ProfileStore.template)
        XCTAssertTrue(store.text.contains("## Answer preferences"))
    }

    func testSavedTextIsReloaded() {
        let url = tempURL()
        let store = ProfileStore(url: url)
        store.text = "# Fred\n\n- **Pronto** ✓ 中文"
        store.saveNow()
        XCTAssertEqual(ProfileStore(url: url).text, "# Fred\n\n- **Pronto** ✓ 中文")
    }

    func testEditIsSavedAfterDebounce() async throws {
        let url = tempURL()
        let store = ProfileStore(url: url)
        store.text = "debounced"
        try await Task.sleep(for: .milliseconds(900))
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "debounced")
    }
}
