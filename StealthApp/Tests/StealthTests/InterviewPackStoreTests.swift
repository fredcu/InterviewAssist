import XCTest
@testable import Stealth

@MainActor
final class InterviewPackStoreTests: XCTestCase {
    private var root: URL!
    private var packsDir: URL!
    private var externalDir: URL!
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("InterviewPackStoreTests-\(UUID().uuidString)", isDirectory: true)
        packsDir = root.appendingPathComponent("InterviewPacks", isDirectory: true)
        externalDir = root.appendingPathComponent("external", isDirectory: true)
        try FileManager.default.createDirectory(at: externalDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func makeStore() -> InterviewPackStore {
        InterviewPackStore(persistence: InterviewPackPersistence(baseDirectory: packsDir), now: { [unowned self] in clock })
    }

    private func writeExternal(_ name: String, _ markdown: String = InterviewPackRetrievalFixture.markdown) throws -> URL {
        let url = externalDir.appendingPathComponent(name)
        try Data(markdown.utf8).write(to: url)
        return url
    }

    private func importPack(_ store: InterviewPackStore, _ name: String, _ markdown: String = InterviewPackRetrievalFixture.markdown) throws -> InterviewPack {
        try store.importMarkdown(url: writeExternal(name, markdown))
        return try XCTUnwrap(store.packs.first { $0.sourceFileName == name })
    }

    private static let minimal = "## Questions\n\n### Q01. Replacement question\n**Possible phrasings:** Replacement?\n\n#### Answer\n\nNew answer.\n\n## Broad Questions\n"

    func testPersistenceDefaultsToApplicationSupport() {
        // Guard: tests must never use this path; the store under test always gets a temp dir.
        XCTAssertTrue(InterviewPackPersistence().rootURL.path.hasSuffix("Application Support/InterviewAssist/InterviewPacks"))
        XCTAssertTrue(makeStore().recentPacks().isEmpty)
        XCTAssertTrue(packsDir.path.hasPrefix(FileManager.default.temporaryDirectory.path))
    }

    func testImportCopiesExactSourceIntoManagedDirectory() throws {
        let store = makeStore()
        let external = try writeExternal("example-FINAL.md")
        let result = try store.importMarkdown(url: external)
        let pack = try XCTUnwrap(result.pack)

        let managed = packsDir.appendingPathComponent(pack.id.uuidString).appendingPathComponent("source.md")
        XCTAssertEqual(try Data(contentsOf: managed), Data(InterviewPackRetrievalFixture.markdown.utf8))
        XCTAssertEqual(try Data(contentsOf: external), Data(InterviewPackRetrievalFixture.markdown.utf8), "original untouched")
        XCTAssertEqual(store.recentPacks().map(\.id), [pack.id], "available immediately")
        XCTAssertNil(store.activePack(), "import does not activate")

        // Source no longer needed after import.
        try FileManager.default.removeItem(at: external)
        XCTAssertEqual(makeStore().recentPacks().map(\.id), [pack.id])
    }

    func testCompiledJSONIsReadableAfterImport() throws {
        let store = makeStore()
        let pack = try importPack(store, "example-FINAL.md")

        let json = packsDir.appendingPathComponent(pack.id.uuidString).appendingPathComponent("pack.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(InterviewPack.self, from: Data(contentsOf: json))
        XCTAssertEqual(decoded, pack)
        XCTAssertEqual(decoded.questions.first { $0.id == "Q02" }?.followUps.map(\.id), ["Q02.F01", "Q02.F02"])
        XCTAssertEqual(decoded.broadQuestions.first?.broadType, .pastExample)
    }

    func testFatalParseCreatesNothing() throws {
        let store = makeStore()
        let bad = try writeExternal("bad.md", "## Questions\n### Q01. Title\n**Possible phrasings:** X\n")
        XCTAssertThrowsError(try store.importMarkdown(url: bad)) { error in
            guard case InterviewPackStoreError.parseFailed(let diagnostics) = error else { return XCTFail("\(error)") }
            XCTAssertTrue(diagnostics.contains { $0.code == .missingAnswer })
        }
        XCTAssertTrue(store.recentPacks().isEmpty)
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: packsDir.path)) ?? []
        XCTAssertEqual(entries, [])
    }

    func testRetiredLegacyFormatImportCreatesNothing() throws {
        let store = makeStore()
        let bad = try writeExternal("bad-legacy.md", InterviewPackFixtures.final)
        XCTAssertThrowsError(try store.importMarkdown(url: bad)) { error in
            guard case InterviewPackStoreError.parseFailed(let diagnostics) = error else { return XCTFail("\(error)") }
            XCTAssertTrue(diagnostics.contains { $0.code == .unsupportedLegacyFormat })
        }
        XCTAssertTrue(store.recentPacks().isEmpty)
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: packsDir.path)) ?? []
        XCTAssertEqual(entries, [])
    }

    func testMissingRequiredSectionImportCreatesNothing() throws {
        let store = makeStore()
        let bad = try writeExternal("q-only.md", "## Questions\n### Q01. Title\n**Possible phrasings:** X\n#### Answer\nA.\n")
        XCTAssertThrowsError(try store.importMarkdown(url: bad)) { error in
            guard case InterviewPackStoreError.parseFailed(let diagnostics) = error else { return XCTFail("\(error)") }
            XCTAssertTrue(diagnostics.contains { $0.code == .missingRequiredSection })
        }
        XCTAssertTrue(store.recentPacks().isEmpty)
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: packsDir.path)) ?? []
        XCTAssertEqual(entries, [])
    }

    func testFailedMissingRequiredSectionReplaceKeepsExistingPack() throws {
        let store = makeStore()
        let original = try importPack(store, "a.md")
        let bad = try writeExternal("q-only.md", "## Questions\n### Q01. Title\n**Possible phrasings:** X\n#### Answer\nA.\n")
        XCTAssertThrowsError(try store.replace(packID: original.id, with: bad)) { error in
            guard case InterviewPackStoreError.parseFailed(let diagnostics) = error else { return XCTFail("\(error)") }
            XCTAssertTrue(diagnostics.contains { $0.code == .missingRequiredSection })
        }
        XCTAssertEqual(store.recentPacks(), [original])
        XCTAssertEqual(makeStore().recentPacks(), [original])
    }

    func testFailedLegacyFormatReplaceKeepsExistingPack() throws {
        let store = makeStore()
        let original = try importPack(store, "a.md")
        XCTAssertThrowsError(try store.replace(packID: original.id, with: writeExternal("bad-legacy.md", InterviewPackFixtures.final))) { error in
            guard case InterviewPackStoreError.parseFailed(let diagnostics) = error else { return XCTFail("\(error)") }
            XCTAssertTrue(diagnostics.contains { $0.code == .unsupportedLegacyFormat })
        }
        XCTAssertEqual(store.recentPacks(), [original])
        XCTAssertEqual(makeStore().recentPacks(), [original])
    }

    // MARK: - Persisted legacy Pack upgrade (Phase 6B)

    private func writePersistedLegacyPack(active: Bool) throws -> InterviewPack {
        let id = UUID()
        let source = Data(InterviewPackFixtures.final.utf8)
        let pack = InterviewPack(
            id: id, title: "Old Pack", company: "Example Transport", roleTitle: "Warehouse Manager",
            questions: [], broadQuestions: [], starStories: [],
            globalBoundaries: [], timingGuidance: [],
            sourceFileName: "old.md", sourceFingerprint: InterviewPackParser.fingerprint(of: source),
            importedAt: clock, sourceFormat: .legacy, importWarnings: []
        )
        let dir = packsDir.appendingPathComponent(id.uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try source.write(to: dir.appendingPathComponent("source.md"))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(pack).write(to: dir.appendingPathComponent("pack.json"))
        if active {
            try encoder.encode(InterviewPackIndex(activePackID: id)).write(to: packsDir.appendingPathComponent("index.json"))
        }
        return pack
    }

    func testPersistedLegacyPackIsSkippedOnReloadWithWarning() throws {
        let pack = try writePersistedLegacyPack(active: false)
        let reloaded = makeStore()
        XCTAssertTrue(reloaded.recentPacks().isEmpty)
        XCTAssertTrue(reloaded.loadWarnings.contains { $0.contains("retired") || $0.contains("Re-generate") })
        XCTAssertTrue(FileManager.default.fileExists(atPath: packsDir.appendingPathComponent(pack.id.uuidString).appendingPathComponent("source.md").path), "skipping must not delete the pack's files")
        XCTAssertTrue(FileManager.default.fileExists(atPath: packsDir.appendingPathComponent(pack.id.uuidString).appendingPathComponent("pack.json").path))
    }

    func testActivePersistedLegacyPackIsNotRestoredActive() throws {
        _ = try writePersistedLegacyPack(active: true)
        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePackID)
        XCTAssertNil(reloaded.activePack())
        XCTAssertGreaterThanOrEqual(reloaded.loadWarnings.count, 1)
    }

    func testActiveSelectionPersistsAcrossReconstruction() throws {
        let store = makeStore()
        let pack = try importPack(store, "a.md")
        try store.activate(packID: pack.id)
        XCTAssertEqual(store.activePack()?.id, pack.id)

        XCTAssertEqual(makeStore().activePack(), pack)
    }

    func testDeactivatePersists() throws {
        let store = makeStore()
        let pack = try importPack(store, "a.md")
        try store.activate(packID: pack.id)
        try store.deactivate()
        XCTAssertNil(store.activePack())

        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePack())
        XCTAssertEqual(reloaded.recentPacks().map(\.id), [pack.id])
    }

    func testActivateUnknownPackThrows() {
        XCTAssertThrowsError(try makeStore().activate(packID: UUID()))
    }

    func testReplaceUpdatesSourceFingerprintAndContent() throws {
        let store = makeStore()
        let original = try importPack(store, "a.md")
        clock += 60

        let result = try store.replace(packID: original.id, with: writeExternal("b.md", Self.minimal))
        let replaced = try XCTUnwrap(result.pack)

        XCTAssertEqual(replaced.id, original.id, "identity preserved")
        XCTAssertNotEqual(replaced.sourceFingerprint, original.sourceFingerprint)
        XCTAssertEqual(replaced.sourceFileName, "b.md")
        XCTAssertEqual(replaced.questions.map(\.title), ["Replacement question"])
        XCTAssertGreaterThan(replaced.importedAt, original.importedAt)

        let dir = packsDir.appendingPathComponent(original.id.uuidString)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("source.md"), encoding: .utf8), Self.minimal)
        XCTAssertEqual(makeStore().recentPacks(), [replaced])
        XCTAssertEqual(store.recentPacks(), [replaced])
    }

    func testFailedReplaceKeepsExistingPack() throws {
        let store = makeStore()
        let original = try importPack(store, "a.md")
        XCTAssertThrowsError(try store.replace(packID: original.id, with: writeExternal("bad.md", "no questions")))
        XCTAssertEqual(store.recentPacks(), [original])
        XCTAssertEqual(makeStore().recentPacks(), [original])
    }

    func testReplaceActivePackRefreshesActiveValue() throws {
        let store = makeStore()
        let original = try importPack(store, "a.md")
        try store.activate(packID: original.id)

        try store.replace(packID: original.id, with: writeExternal("b.md", Self.minimal))

        XCTAssertEqual(store.activePack()?.id, original.id)
        XCTAssertEqual(store.activePack()?.questions.map(\.title), ["Replacement question"])
        XCTAssertEqual(makeStore().activePack()?.questions.map(\.title), ["Replacement question"])
    }

    func testDeleteActivePackDeactivatesSafely() throws {
        let store = makeStore()
        let pack = try importPack(store, "a.md")
        try store.activate(packID: pack.id)

        try store.delete(packID: pack.id)

        XCTAssertNil(store.activePack())
        XCTAssertTrue(store.recentPacks().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: packsDir.appendingPathComponent(pack.id.uuidString).path))
        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePack())
        XCTAssertEqual(reloaded.loadWarnings, [])
    }

    func testDeleteInactivePackKeepsActivePack() throws {
        let store = makeStore()
        let active = try importPack(store, "a.md")
        clock += 1
        let other = try importPack(store, "b.md")
        try store.activate(packID: active.id)

        try store.delete(packID: other.id)

        XCTAssertEqual(store.activePack()?.id, active.id)
        XCTAssertEqual(store.recentPacks().map(\.id), [active.id])
        XCTAssertEqual(makeStore().activePack()?.id, active.id)
    }

    func testMalformedPersistedFilesDoNotBreakStartup() throws {
        let store = makeStore()
        let good = try importPack(store, "good.md")
        clock += 1
        let broken = try importPack(store, "broken.md")
        try store.activate(packID: broken.id)

        let fm = FileManager.default
        try Data("{ not json".utf8).write(to: packsDir.appendingPathComponent(broken.id.uuidString).appendingPathComponent("pack.json"))
        try fm.createDirectory(at: packsDir.appendingPathComponent(UUID().uuidString), withIntermediateDirectories: true) // no pack.json
        try fm.createDirectory(at: packsDir.appendingPathComponent("not-a-uuid"), withIntermediateDirectories: true)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.recentPacks().map(\.id), [good.id])
        XCTAssertNil(reloaded.activePack(), "active pointed at the broken pack")
        XCTAssertEqual(reloaded.loadWarnings.count, 3)

        try Data("garbage".utf8).write(to: packsDir.appendingPathComponent("index.json"))
        let garbageIndex = makeStore()
        XCTAssertNil(garbageIndex.activePack())
        XCTAssertEqual(garbageIndex.recentPacks().map(\.id), [good.id])

        let missingRoot = InterviewPackStore(persistence: InterviewPackPersistence(baseDirectory: root.appendingPathComponent("absent")))
        XCTAssertTrue(missingRoot.recentPacks().isEmpty)
        XCTAssertEqual(missingRoot.loadWarnings, [])
    }

    // MARK: - Source integrity on load

    private func sourceURL(_ pack: InterviewPack) -> URL {
        packsDir.appendingPathComponent(pack.id.uuidString).appendingPathComponent("source.md")
    }

    func testUnchangedSourceAndPackLoadNormally() throws {
        let pack = try importPack(makeStore(), "a.md")
        let reloaded = makeStore()
        XCTAssertEqual(reloaded.recentPacks(), [pack])
        XCTAssertEqual(reloaded.loadWarnings, [])
    }

    func testMissingSourceSkipsPackWithWarning() throws {
        let pack = try importPack(makeStore(), "a.md")
        try FileManager.default.removeItem(at: sourceURL(pack))

        let reloaded = makeStore()
        XCTAssertTrue(reloaded.recentPacks().isEmpty)
        XCTAssertEqual(reloaded.loadWarnings.count, 1)
    }

    func testModifiedSourceSkipsPackWithWarning() throws {
        let pack = try importPack(makeStore(), "a.md")
        try Data((InterviewPackRetrievalFixture.markdown + "\nEdited by hand.\n").utf8).write(to: sourceURL(pack))

        let reloaded = makeStore()
        XCTAssertTrue(reloaded.recentPacks().isEmpty, "stale pack.json must not be trusted")
        XCTAssertEqual(reloaded.loadWarnings.count, 1)
    }

    func testActivePackFailingIntegrityIsCleared() throws {
        let store = makeStore()
        let pack = try importPack(store, "a.md")
        try store.activate(packID: pack.id)
        try Data("changed".utf8).write(to: sourceURL(pack))

        let reloaded = makeStore()
        XCTAssertNil(reloaded.activePack())
        XCTAssertNil(reloaded.activePackID)
        XCTAssertEqual(reloaded.loadWarnings.count, 2, "integrity skip + active cleared")
    }

    func testRecentOrderingIsDeterministic() throws {
        let store = makeStore()
        let old = try importPack(store, "old.md")
        clock += 10
        let tieA = try importPack(store, "tie-a.md")
        let tieB = try importPack(store, "tie-b.md")

        let tied = [tieA, tieB].sorted { $0.id.uuidString < $1.id.uuidString }.map(\.id)
        XCTAssertEqual(store.recentPacks().map(\.id), tied + [old.id])
        XCTAssertEqual(makeStore().recentPacks().map(\.id), tied + [old.id])

        clock += 10
        try store.replace(packID: old.id, with: writeExternal("old-v2.md"))
        XCTAssertEqual(store.recentPacks().map(\.id), [old.id] + tied)
    }
}
