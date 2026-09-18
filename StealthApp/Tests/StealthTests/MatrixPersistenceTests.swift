import XCTest
@testable import Stealth

final class MatrixPersistenceTests: XCTestCase {
    // MARK: - Fixtures

    private func loadRepoKnowledgeData() throws -> Data {
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        return try Data(contentsOf: knowledgeURL)
    }

    private func loadRepoKnowledgeDocument() throws -> KnowledgeDocument {
        try JSONDecoder().decode(KnowledgeDocument.self, from: try loadRepoKnowledgeData())
    }

    /// A bundle whose root directly contains a `knowledge.json`, for injecting into
    /// `MatrixPersistence`/`KnowledgeStore` without touching the real app bundle.
    private func makeFakeBundle(knowledgeData: Data) throws -> Bundle {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        try knowledgeData.write(to: dir.appendingPathComponent("knowledge.json"))
        return try XCTUnwrap(Bundle(url: dir))
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    // MARK: - Bootstrap migration

    func testBootstrapConvertsBundledKnowledgeToEditableMatrix() throws {
        let document = try loadRepoKnowledgeDocument()
        let matrix = EditableMatrixDocument.bootstrap(from: document)

        XCTAssertEqual(matrix.runtimeItems.map(\.id), document.items.map(\.id))
        XCTAssertFalse(matrix.facts.isEmpty)
    }

    func testIdenticalTextAndKindAcrossItemsMergesToOneFactWithMultipleItemIDs() throws {
        let document = try loadRepoKnowledgeDocument()
        let matrix = EditableMatrixDocument.bootstrap(from: document)

        // "No hands-on SAP experience." appears verbatim as a boundary under both
        // erp.systems.core and boundaries.systems in the bundled source.
        let merged = try XCTUnwrap(matrix.facts.first {
            $0.kind == .boundary && MatrixCompiler.normalizeFactText($0.text) == "No hands-on SAP experience."
        })
        XCTAssertEqual(Set(merged.itemIDs), Set(["erp.systems.core", "boundaries.systems"]))
        // Stable runtime-item order: erp.systems.core precedes boundaries.systems in the source.
        XCTAssertEqual(merged.itemIDs, ["erp.systems.core", "boundaries.systems"])
    }

    func testCompileOfBootstrapReproducesSourceKnowledgeDocument() throws {
        let document = try loadRepoKnowledgeDocument()
        let matrix = EditableMatrixDocument.bootstrap(from: document)
        let recompiled = try MatrixCompiler().compile(matrix)

        XCTAssertEqual(recompiled.items.count, document.items.count)
        XCTAssertEqual(recompiled.items.map(\.id), document.items.map(\.id))

        // Payload arrays are compared as sets, not strict order: when the same exact
        // text is merged into one MatrixFact shared by items whose own source lists
        // ordered that text differently relative to their *other* shared texts, a single
        // global fact order (as specified by MatrixCompiler) cannot reproduce every
        // item's original order simultaneously. Content equivalence — not order — is
        // what bootstrap/compile guarantees and what matters for grounding safety.
        for (original, compiled) in zip(document.items, recompiled.items) {
            XCTAssertEqual(compiled.id, original.id)
            XCTAssertEqual(compiled.title, original.title)
            XCTAssertEqual(compiled.category, original.category)
            XCTAssertEqual(compiled.questionTypes, original.questionTypes)
            XCTAssertEqual(compiled.topics, original.topics)
            XCTAssertEqual(compiled.aliases, original.aliases)
            XCTAssertEqual(compiled.priority, original.priority)
            XCTAssertEqual(Set(compiled.evidence), Set(original.evidence), "Evidence mismatch for \(original.id)")
            XCTAssertEqual(Set(compiled.outcomes), Set(original.outcomes), "Outcomes mismatch for \(original.id)")
            XCTAssertEqual(Set(compiled.boundaries), Set(original.boundaries), "Boundaries mismatch for \(original.id)")
            XCTAssertEqual(Set(compiled.bridges), Set(original.bridges), "Bridges mismatch for \(original.id)")
        }
    }

    func testHighRiskBoundariesSurviveMigration() throws {
        let document = try loadRepoKnowledgeDocument()
        let matrix = EditableMatrixDocument.bootstrap(from: document)
        let recompiled = try MatrixCompiler().compile(matrix)
        let byID = Dictionary(uniqueKeysWithValues: recompiled.items.map { ($0.id, $0) })

        let erp = try XCTUnwrap(byID["erp.systems.core"])
        XCTAssertTrue(erp.boundaries.contains("No hands-on SAP experience."))
        XCTAssertTrue(erp.boundaries.contains("No Oracle ERP experience."))
        XCTAssertTrue(erp.boundaries.contains("No Microsoft Dynamics experience."))
        XCTAssertTrue(erp.boundaries.contains("No SAP IBP/APO experience."))

        let planningBoundaries = try XCTUnwrap(byID["planning.forecast-boundaries"])
        XCTAssertTrue(planningBoundaries.boundaries.contains("No formal S&OP or IBP process ownership."))
        XCTAssertTrue(planningBoundaries.boundaries.contains(
            "Do not claim MAPE, WAPE, or Bias forecasting methodology unless separately confirmed."
        ))

        let procurement = try XCTUnwrap(byID["procurement.boundaries"])
        XCTAssertTrue(procurement.boundaries.contains("No formal tender, RFT, or RFP leadership."))
        XCTAssertTrue(procurement.boundaries.contains("No contract award authority."))

        let warehouse = try XCTUnwrap(byID["boundaries.warehouse"])
        XCTAssertTrue(warehouse.boundaries.contains("No WMS administration or system configuration ownership."))

        let technical = try XCTUnwrap(byID["boundaries.technical-ownership"])
        XCTAssertTrue(technical.boundaries.contains("Do not claim database administration (DBA)."))
    }

    // MARK: - Persistence (temp directories)

    func testFirstRunBootstrapWritesMatrixAndKnowledgeFiles() throws {
        let baseDir = try makeTempDirectory()
        let bundle = try makeFakeBundle(knowledgeData: try loadRepoKnowledgeData())
        let persistence = MatrixPersistence(baseDirectory: baseDir, bundle: bundle)

        let matrix = try persistence.loadOrBootstrapMatrix()

        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.matrixURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.knowledgeURL.path))

        let repoDocument = try loadRepoKnowledgeDocument()
        XCTAssertEqual(matrix.runtimeItems.count, repoDocument.items.count)

        let writtenKnowledge = try JSONDecoder().decode(KnowledgeDocument.self, from: Data(contentsOf: persistence.knowledgeURL))
        XCTAssertEqual(writtenKnowledge.items.count, repoDocument.items.count)
    }

    func testMatrixPersistsAcrossRestart() throws {
        let baseDir = try makeTempDirectory()
        let bundle = try makeFakeBundle(knowledgeData: try loadRepoKnowledgeData())

        let first = MatrixPersistence(baseDirectory: baseDir, bundle: bundle)
        let bootstrapped = try first.loadOrBootstrapMatrix()

        // Simulate app restart with a fresh MatrixPersistence instance over the same directory.
        let second = MatrixPersistence(baseDirectory: baseDir, bundle: bundle)
        let reloaded = try second.loadOrBootstrapMatrix()

        XCTAssertEqual(reloaded, bootstrapped)
    }

    func testSaveMatrixWritesAtomicallyAndRoundTrips() throws {
        let baseDir = try makeTempDirectory()
        let persistence = MatrixPersistence(baseDirectory: baseDir)

        let item = MatrixRuntimeItem(id: "a", title: "A", category: "cat", questionTypes: [.personalExperience], topics: [], aliases: [], priority: 50)
        let fact = MatrixFact(text: "Some fact", kind: .evidence, itemIDs: ["a"])
        let matrix = EditableMatrixDocument(runtimeItems: [item], facts: [fact])

        try persistence.saveMatrix(matrix)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let roundTripped = try decoder.decode(EditableMatrixDocument.self, from: Data(contentsOf: persistence.matrixURL))
        // ISO8601 round-trip truncates sub-second precision, so compare against a value
        // that went through the same round-trip rather than the in-memory original.
        let expected = try decoder.decode(EditableMatrixDocument.self, from: encoder.encode(matrix))
        XCTAssertEqual(roundTripped, expected)
        XCTAssertEqual(roundTripped.facts.first?.text, "Some fact")
    }

    func testWriteRuntimeKnowledgeWritesValidFile() throws {
        let baseDir = try makeTempDirectory()
        let persistence = MatrixPersistence(baseDirectory: baseDir)

        let item = KnowledgeItem(
            id: "a", title: "A", category: "cat", questionTypes: [.personalExperience],
            topics: [], aliases: [], evidence: ["e"], outcomes: [], boundaries: [], bridges: [], priority: 50
        )
        let document = KnowledgeDocument(schemaVersion: KnowledgeStore.currentSchemaVersion, generatedFrom: "test", items: [item])

        try persistence.writeRuntimeKnowledge(document)

        let store = KnowledgeStore(fileURL: persistence.knowledgeURL)
        guard case .ready(let count) = store.state else {
            return XCTFail("Expected ready state, got \(store.state)")
        }
        XCTAssertEqual(count, 1)
    }

    func testMalformedLocalKnowledgeFallsBackToBundle() throws {
        let bundle = try makeFakeBundle(knowledgeData: try loadRepoKnowledgeData())
        let localDir = try makeTempDirectory()
        let localURL = localDir.appendingPathComponent("knowledge.json")
        try Data("{ not valid json".utf8).write(to: localURL)

        let store = KnowledgeStore(bundle: bundle, localKnowledgeURL: localURL)

        guard case .ready(let count) = store.state else {
            return XCTFail("Expected fallback to bundle to succeed, got \(store.state)")
        }
        let repoDocument = try loadRepoKnowledgeDocument()
        XCTAssertEqual(count, repoDocument.items.count)
    }
}
