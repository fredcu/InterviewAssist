import XCTest
@testable import Stealth

@MainActor
final class ActiveInterviewViewModelTests: XCTestCase {
    private var root: URL!
    private var packsDirectory: URL!
    private var sourceDirectory: URL!
    private var isRunning = false

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ActiveInterviewViewModelTests-\(UUID().uuidString)")
        packsDirectory = root.appendingPathComponent("packs")
        sourceDirectory = root.appendingPathComponent("source")
        try FileManager.default.createDirectory(at: sourceDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func makeStore() -> InterviewPackStore {
        InterviewPackStore(persistence: InterviewPackPersistence(baseDirectory: packsDirectory))
    }

    private func makeModel(_ store: InterviewPackStore) -> ActiveInterviewViewModel {
        ActiveInterviewViewModel(store: store, isRunning: { [unowned self] in isRunning })
    }

    private func write(_ name: String, _ markdown: String) throws -> URL {
        let url = sourceDirectory.appendingPathComponent(name)
        try Data(markdown.utf8).write(to: url)
        return url
    }

    func testNormativeImportActivatesAndSummarisesConsistentCounts() throws {
        let store = makeStore()
        let model = makeModel(store)

        XCTAssertTrue(model.importMarkdown(try write("Example-FINAL.md", InterviewPackRetrievalFixture.markdown)))
        let summary = try XCTUnwrap(model.activeSummary)
        XCTAssertEqual(summary.company, "Example Rail")
        XCTAssertEqual(summary.roleTitle, "Warehouse Manager TFLE")
        XCTAssertEqual(summary.sourceFileName, "Example-FINAL.md")
        XCTAssertEqual(summary.status, .ready)
        XCTAssertEqual(summary.questionCount, 16)
        XCTAssertEqual(summary.broadQuestionCount, 4)
        XCTAssertEqual(summary.followUpCount, 15, "only Q/B parent follow-ups are counted")
        XCTAssertEqual(summary.warningCount, 0)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.activePackID, store.activePackID)
        XCTAssertEqual(reloaded.recentPacks().count, 1)
        XCTAssertEqual(reloaded.activePack()?.sourceFormat, .twoSection)
    }

    func testImportingLegacyFormatFailsAndPreservesActivePack() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let activeID = try XCTUnwrap(store.activePackID)

        XCTAssertFalse(model.importMarkdown(try write("Legacy-FINAL.md", InterviewPackFixtures.final)))
        XCTAssertEqual(store.activePackID, activeID, "Pack A remains active and unchanged")
        XCTAssertEqual(store.recentPacks().map(\.id), [activeID])
        XCTAssertFalse(model.importErrors.isEmpty)
        XCTAssertTrue(model.importErrors.contains { $0.contains("Questions") && $0.contains("Broad Questions") },
                       "error must tell the user to regenerate with the current template: \(model.importErrors)")
    }

    func testNoLegacyReadyStatusExists() {
        XCTAssertNil(ActiveInterviewSummary.Status(rawValue: "Ready — Legacy Format"))
    }

    func testNoPackHelperTextReflectsGlobalMatrixFallbackNotLegacyRuntime() {
        XCTAssertTrue(ActiveInterviewSummary.noPackHelperText.contains("global verified Matrix"))
        XCTAssertFalse(ActiveInterviewSummary.noPackHelperText.lowercased().contains("legacy runtime"))
    }

    func testInvalidImportPreservesCurrentActivePack() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("valid.md", InterviewPackRetrievalFixture.markdown)))
        let activeID = try XCTUnwrap(store.activePackID)

        XCTAssertFalse(model.importMarkdown(try write("invalid.md", "# Invalid\n\nNo questions.")))
        XCTAssertEqual(store.activePackID, activeID)
        XCTAssertEqual(store.recentPacks().count, 1)
        XCTAssertFalse(model.importErrors.isEmpty)
    }

    func testImportingDifferentPackKeepsPreviousPackRecent() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("first.md", InterviewPackRetrievalFixture.markdown)))
        let firstID = try XCTUnwrap(store.activePackID)

        let second = InterviewPackRetrievalFixture.markdown.replacingOccurrences(of: "# Example Rail - Warehouse Manager TFLE", with: "# Example Port - Supply Manager")
        XCTAssertTrue(model.importMarkdown(try write("second.md", second)))
        XCTAssertNotEqual(store.activePackID, firstID)
        XCTAssertEqual(Set(store.recentPacks().map(\.id)).count, 2)
        XCTAssertTrue(store.recentPacks().contains { $0.id == firstID })
    }

    func testActivateDeactivateAndDelete() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let first = try XCTUnwrap(store.activePack())
        let secondSource = InterviewPackRetrievalFixture.markdown.replacingOccurrences(of: "# Example Rail - Warehouse Manager TFLE", with: "# Example Port - Supply Manager")
        XCTAssertTrue(model.importMarkdown(try write("b.md", secondSource)))
        let second = try XCTUnwrap(store.activePack())

        XCTAssertTrue(model.activate(first.id))
        XCTAssertEqual(store.activePackID, first.id)
        XCTAssertTrue(model.delete(second.id), "non-active pack can be deleted")
        XCTAssertEqual(store.recentPacks().map(\.id), [first.id])
        XCTAssertTrue(model.deactivate())
        XCTAssertNil(store.activePackID)
        XCTAssertTrue(model.activate(first.id))
        XCTAssertTrue(model.delete(first.id), "active delete deactivates first")
        XCTAssertNil(store.activePackID)
        XCTAssertTrue(store.recentPacks().isEmpty)
    }

    func testRunningLocksPackChangingActionsAndActiveDelete() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let active = try XCTUnwrap(store.activePack())
        let other = try XCTUnwrap(try store.importMarkdown(url: write("other.md", InterviewPackRetrievalFixture.markdown)).pack)
        isRunning = true

        XCTAssertFalse(model.activate(other.id))
        XCTAssertFalse(model.deactivate())
        XCTAssertFalse(model.delete(active.id))
        XCTAssertFalse(model.importMarkdown(try write("b.md", InterviewPackRetrievalFixture.markdown)))
        XCTAssertEqual(store.activePackID, active.id)
        XCTAssertEqual(store.recentPacks().count, 2)
        XCTAssertEqual(model.actionError, ActiveInterviewViewModel.lockedMessage)
    }

    func testMenuTitleUsesPackAndNoneState() throws {
        XCTAssertEqual(ActiveInterviewSummary.menuTitle(for: nil), "Active Interview: None")
        let result = InterviewPackParser.parse(Data(InterviewPackRetrievalFixture.markdown.utf8), sourceFileName: "pack.md")
        let pack = try XCTUnwrap(result.pack)
        XCTAssertEqual(ActiveInterviewSummary.menuTitle(for: pack), "Active Interview: Example Rail — Warehouse Manager TFLE")
    }

    func testPhaseThreeCompiledPackWithoutPhaseFourMetadataStillDecodes() throws {
        let pack = try XCTUnwrap(InterviewPackParser.parse(
            Data(InterviewPackRetrievalFixture.markdown.utf8), sourceFileName: "pack.md"
        ).pack)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(pack)) as? [String: Any])
        json.removeValue(forKey: "sourceFormat")
        json.removeValue(forKey: "importWarnings")

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(InterviewPack.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.sourceFormat, "missing metadata must not guess the source format")
        XCTAssertEqual(decoded.importWarnings, [])
        XCTAssertEqual(decoded.questions, pack.questions)
    }

    func testOlderTwoSectionPackMissingSourceFormatRecoversAndLoads() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("pack.md", InterviewPackRetrievalFixture.markdown)))
        let pack = try XCTUnwrap(store.activePack())
        let saved = packsDirectory.appendingPathComponent(pack.id.uuidString).appendingPathComponent("pack.json")
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: saved)) as? [String: Any])
        json.removeValue(forKey: "sourceFormat")
        json.removeValue(forKey: "importWarnings")
        let oldData = try JSONSerialization.data(withJSONObject: json)
        try oldData.write(to: saved)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.activePackID, pack.id)
        XCTAssertEqual(reloaded.activePack()?.sourceFormat, .twoSection)
        XCTAssertEqual(reloaded.activePack()?.importWarnings, pack.importWarnings)
        XCTAssertEqual(reloaded.activePack()?.questions, pack.questions)
        XCTAssertEqual(try Data(contentsOf: saved), oldData, "recovery must not rewrite the persisted file")
    }

    /// A pack persisted before Phase-4 `sourceFormat` metadata existed, whose Markdown is
    /// actually the retired legacy format, cannot arise from `importMarkdown` any more (import
    /// now fails outright). It can still exist on disk from a pre-Phase-6B install; simulate
    /// that directly and confirm the strict-reparse-fails path skips it exactly like an
    /// explicit `.legacy` value (Part B §5/§6).
    func testOlderLegacyPackMissingSourceFormatIsSkippedOnReload() throws {
        let id = UUID()
        let source = Data(InterviewPackFixtures.final.utf8)
        let pack = InterviewPack(
            id: id, title: "Old Pack", company: nil, roleTitle: nil,
            questions: [], broadQuestions: [], starStories: [],
            globalBoundaries: [], timingGuidance: [],
            sourceFileName: "old.md", sourceFingerprint: InterviewPackParser.fingerprint(of: source),
            importedAt: Date(), sourceFormat: nil, importWarnings: []
        )
        let dir = packsDirectory.appendingPathComponent(id.uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try source.write(to: dir.appendingPathComponent("source.md"))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(pack)) as? [String: Any])
        json.removeValue(forKey: "sourceFormat")
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("pack.json"))

        let reloaded = makeStore()
        XCTAssertTrue(reloaded.recentPacks().isEmpty)
        XCTAssertTrue(reloaded.loadWarnings.contains { $0.contains("retired") })
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("source.md").path))
    }

    func testUnreadablePackWarningDoesNotExposeInternalIDOrFormat() throws {
        let store = makeStore()
        XCTAssertTrue(makeModel(store).importMarkdown(try write("pack.md", InterviewPackRetrievalFixture.markdown)))
        let id = try XCTUnwrap(store.activePackID)
        let saved = packsDirectory.appendingPathComponent(id.uuidString).appendingPathComponent("pack.json")
        try Data("invalid".utf8).write(to: saved)
        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePack())
        XCTAssertTrue(reloaded.loadWarnings.contains("An interview pack could not be loaded. Re-import its Markdown."))
        XCTAssertFalse(reloaded.loadWarnings.joined().contains(id.uuidString))
        XCTAssertFalse(reloaded.loadWarnings.joined().contains("compiled"))
    }

    func testActivatingValidRecentPackClearsStaleImportError() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let first = try XCTUnwrap(store.activePack())
        let secondSource = InterviewPackRetrievalFixture.markdown.replacingOccurrences(of: "# Example Rail - Warehouse Manager TFLE", with: "# Example Port - Supply Manager")
        XCTAssertTrue(model.importMarkdown(try write("b.md", secondSource)))

        XCTAssertFalse(model.importMarkdown(try write("invalid.md", "# Invalid\n\nNo questions.")))
        XCTAssertFalse(model.importErrors.isEmpty, "a later unrelated failed import must not vanish on its own")

        XCTAssertTrue(model.activate(first.id), "activating an unrelated valid recent pack succeeds")
        XCTAssertTrue(model.importErrors.isEmpty, "the stale import error from before must not stay attached")
    }

    func testSuccessfulImportClearsStaleImportError() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertFalse(model.importMarkdown(try write("invalid.md", "# Invalid\n\nNo questions.")))
        XCTAssertFalse(model.importErrors.isEmpty)

        XCTAssertTrue(model.importMarkdown(try write("valid.md", InterviewPackRetrievalFixture.markdown)))
        XCTAssertTrue(model.importErrors.isEmpty)
    }

    func testDeactivateClearsStaleImportError() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        XCTAssertFalse(model.importMarkdown(try write("invalid.md", "# Invalid\n\nNo questions.")))
        XCTAssertFalse(model.importErrors.isEmpty)

        XCTAssertTrue(model.deactivate())
        XCTAssertTrue(model.importErrors.isEmpty)
    }

    func testStoreLoadWarningsStaySeparateFromImportErrorClearing() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let active = try XCTUnwrap(store.activePack())
        let source = packsDirectory.appendingPathComponent(active.id.uuidString).appendingPathComponent("source.md")
        try Data("changed".utf8).write(to: source)
        let reloaded = makeStore()
        XCTAssertFalse(reloaded.loadWarnings.isEmpty)

        let reloadedModel = makeModel(reloaded)
        XCTAssertTrue(reloadedModel.importMarkdown(try write("valid.md", InterviewPackRetrievalFixture.markdown)))
        XCTAssertFalse(reloaded.loadWarnings.isEmpty, "a successful import must not erase persistent store load warnings")
    }

    func testLoadWarningRemainsAvailableToViewState() throws {
        let store = makeStore()
        let model = makeModel(store)
        XCTAssertTrue(model.importMarkdown(try write("a.md", InterviewPackRetrievalFixture.markdown)))
        let active = try XCTUnwrap(store.activePack())
        let source = packsDirectory.appendingPathComponent(active.id.uuidString).appendingPathComponent("source.md")
        try Data("changed".utf8).write(to: source)

        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePack())
        XCTAssertEqual(reloaded.loadWarnings.count, 2)
        XCTAssertNil(makeModel(reloaded).activeSummary)
    }
}
