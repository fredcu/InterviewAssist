import XCTest
@testable import Stealth

final class MatrixCompilerTests: XCTestCase {
    private func item(_ id: String, priority: Int = 50) -> MatrixRuntimeItem {
        MatrixRuntimeItem(
            id: id,
            title: "Title \(id)",
            category: "cat",
            questionTypes: [.personalExperience],
            topics: ["topic"],
            aliases: ["alias"],
            priority: priority
        )
    }

    private func fact(
        _ text: String,
        kind: KnowledgePayloadKind,
        items: [String],
        enabled: Bool = true
    ) -> MatrixFact {
        MatrixFact(text: text, kind: kind, itemIDs: items, isEnabled: enabled)
    }

    // MARK: - Payload mapping

    func testEvidenceMapsToOneItem() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Evidence text", kind: .evidence, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.evidence, ["Evidence text"])
    }

    func testEvidenceMapsToMultipleItems() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a"), item("b")], facts: [
            fact("Shared evidence", kind: .evidence, items: ["a", "b"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items[0].evidence, ["Shared evidence"])
        XCTAssertEqual(doc.items[1].evidence, ["Shared evidence"])
    }

    func testBoundaryMapsToOneItem() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("No SAP", kind: .boundary, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.boundaries, ["No SAP"])
    }

    func testBoundaryMapsToMultipleItems() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a"), item("b")], facts: [
            fact("No SAP", kind: .boundary, items: ["a", "b"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items[0].boundaries, ["No SAP"])
        XCTAssertEqual(doc.items[1].boundaries, ["No SAP"])
    }

    func testOutcomeMapping() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Reduced cost", kind: .outcome, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.outcomes, ["Reduced cost"])
    }

    func testBridgeMapping() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Bridges to X", kind: .bridge, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.bridges, ["Bridges to X"])
    }

    // MARK: - Ordering

    func testStableRuntimeItemOrdering() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("z"), item("a"), item("m")], facts: [])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.map(\.id), ["z", "a", "m"])
    }

    func testStableFactOrdering() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("First", kind: .evidence, items: ["a"]),
            fact("Second", kind: .evidence, items: ["a"]),
            fact("Third", kind: .evidence, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.evidence, ["First", "Second", "Third"])
    }

    // MARK: - Filtering / rejection

    func testDisabledFactOmitted() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Disabled", kind: .evidence, items: ["a"], enabled: false),
            fact("Enabled", kind: .evidence, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.evidence, ["Enabled"])
    }

    func testEmptyFactRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("   ", kind: .evidence, items: ["a"])
        ])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.emptyFactText = error else {
                return XCTFail("Expected emptyFactText, got \(error)")
            }
        }
    }

    func testNoItemSelectedRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Orphan fact", kind: .evidence, items: [])
        ])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.factHasNoRuntimeItems = error else {
                return XCTFail("Expected factHasNoRuntimeItems, got \(error)")
            }
        }
    }

    func testUnknownItemRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("References ghost", kind: .evidence, items: ["ghost"])
        ])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.unknownRuntimeItemID = error else {
                return XCTFail("Expected unknownRuntimeItemID, got \(error)")
            }
        }
    }

    func testDuplicateRuntimeItemIDRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a"), item("a")], facts: [])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.duplicateRuntimeItemID = error else {
                return XCTFail("Expected duplicateRuntimeItemID, got \(error)")
            }
        }
    }

    func testDuplicateSameItemTypeTextRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Same text", kind: .evidence, items: ["a"]),
            fact("Same text", kind: .evidence, items: ["a"])
        ])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.duplicateFact = error else {
                return XCTFail("Expected duplicateFact, got \(error)")
            }
        }
    }

    func testDuplicateAllowedAcrossDifferentPayloadKinds() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("Same text", kind: .evidence, items: ["a"]),
            fact("Same text", kind: .boundary, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.evidence, ["Same text"])
        XCTAssertEqual(doc.items.first?.boundaries, ["Same text"])
    }

    func testTextIsTrimmedNotRewritten() throws {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a")], facts: [
            fact("  Exact wording preserved.  \n", kind: .evidence, items: ["a"])
        ])
        let doc = try MatrixCompiler().compile(matrix)
        XCTAssertEqual(doc.items.first?.evidence, ["Exact wording preserved."])
    }

    func testUnsupportedSchemaVersionRejected() {
        let matrix = EditableMatrixDocument(schemaVersion: 999, runtimeItems: [item("a")], facts: [])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.unsupportedSchemaVersion(let version) = error else {
                return XCTFail("Expected unsupportedSchemaVersion, got \(error)")
            }
            XCTAssertEqual(version, 999)
        }
    }

    func testInvalidPriorityRejected() {
        let matrix = EditableMatrixDocument(runtimeItems: [item("a", priority: 999)], facts: [])
        XCTAssertThrowsError(try MatrixCompiler().compile(matrix)) { error in
            guard case MatrixCompiler.CompilerError.invalidPriority = error else {
                return XCTFail("Expected invalidPriority, got \(error)")
            }
        }
    }

    func testMetadataPreserved() throws {
        let source = MatrixRuntimeItem(
            id: "a",
            title: "Some Title",
            category: "some-cat",
            questionTypes: [.behavioural, .scenario],
            topics: ["t1", "t2"],
            aliases: ["al1"],
            priority: 77
        )
        let matrix = EditableMatrixDocument(runtimeItems: [source], facts: [])
        let doc = try MatrixCompiler().compile(matrix)
        let compiled = try XCTUnwrap(doc.items.first)
        XCTAssertEqual(compiled.id, "a")
        XCTAssertEqual(compiled.title, "Some Title")
        XCTAssertEqual(compiled.category, "some-cat")
        XCTAssertEqual(compiled.questionTypes, [.behavioural, .scenario])
        XCTAssertEqual(compiled.topics, ["t1", "t2"])
        XCTAssertEqual(compiled.aliases, ["al1"])
        XCTAssertEqual(compiled.priority, 77)
    }
}
