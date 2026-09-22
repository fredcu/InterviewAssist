import XCTest
@testable import Stealth

final class UATTruthRegressionTests: XCTestCase {
    private var store: KnowledgeStore!
    private var retriever: KnowledgeRetriever!
    private var router: QuestionRouter!
    private var builder: PromptBuilder!

    override func setUpWithError() throws {
        let thisFile = URL(fileURLWithPath: #filePath)
        let stealthAppDir = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let knowledgeURL = stealthAppDir.appendingPathComponent("Resources/Knowledge/knowledge.json")
        let data = try Data(contentsOf: knowledgeURL)
        store = KnowledgeStore(jsonData: data)
        retriever = KnowledgeRetriever(store: store)
        router = QuestionRouter()
        builder = PromptBuilder()
    }

    /// 9.1 UAT runtime truth test
    func testUATRuntimeTruthItem() {
        guard let uatItem = store.items.first(where: { $0.id == "erp.uat-migration" }) else {
            XCTFail("erp.uat-migration item must exist in KnowledgeStore")
            return
        }

        // Title semantics
        XCTAssertEqual(uatItem.title, "ERP Transformation and Supply Chain UAT")

        // Retrievable for UAT questions
        let uatQuestions = [
            "Tell me about your UAT experience.",
            "What was your role in user acceptance testing?",
            "Tell me about your experience with systems validation."
        ]
        for qText in uatQuestions {
            let question = AssembledQuestion(text: qText, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
            let route = router.classify(qText)
            let retrieved = retriever.retrieve(question: question, route: route)
            XCTAssertTrue(retrieved.itemIDs.contains("erp.uat-migration"), "Expected erp.uat-migration for question: \(qText)")
        }

        let joinedEvidence = uatItem.evidence.joined(separator: "\n")
        let joinedBoundaries = uatItem.boundaries.joined(separator: "\n")

        // Sole Supply Chain representative / business-side ownership
        XCTAssertTrue(joinedEvidence.localizedCaseInsensitiveContains("sole supply chain representative"), "Evidence must note sole Supply Chain representative")

        // Six-person UAT team context for 2022-2024
        XCTAssertTrue(joinedEvidence.contains("six-person UAT team"), "Evidence must state six-person UAT team")
        XCTAssertTrue(joinedEvidence.contains("2022 to September 2024"), "Evidence must state 2022 to September 2024")

        // 50+ issues tracked and validated (verified wording since a7668e6: "more than 50")
        XCTAssertTrue(joinedEvidence.contains("more than 50 implementation and hypercare issues"), "Evidence must state 50+ issues")

        // Chronology & September 2024 go-live
        XCTAssertTrue(joinedEvidence.contains("TSM-to-IFS"), "Evidence must mention TSM-to-IFS")
        XCTAssertTrue(joinedEvidence.contains("September 2024 go-live"), "Evidence must state September 2024 go-live")
        XCTAssertTrue(joinedEvidence.contains("2025 Pronto 720 to Pronto Xi"), "Evidence must state 2025 Pronto 720 to Pronto Xi upgrade")

        // 2-3 weeks hypercare (verified wording since a7668e6: "two to three weeks")
        XCTAssertTrue(joinedEvidence.contains("two to three weeks of post-go-live hypercare"), "Evidence must state 2–3 weeks hypercare")

        // Overall-project-lead boundary
        XCTAssertTrue(joinedBoundaries.contains("Not the overall ERP project lead"), "Boundaries must state Fred was not overall project lead")

        // Technical-ownership boundary
        XCTAssertTrue(joinedBoundaries.contains("Developers and technical teams owned"), "Boundaries must state developer/technical ownership")
        XCTAssertTrue(joinedBoundaries.contains("software fix coding"), "Boundaries must state developers owned fix coding")
    }

    /// 9.2 Revoked-claim absence
    func testRevokedClaimAbsence() {
        guard let uatItem = store.items.first(where: { $0.id == "erp.uat-migration" }) else {
            XCTFail("erp.uat-migration item must exist")
            return
        }

        let allUATText = (uatItem.evidence + uatItem.outcomes + uatItem.boundaries + uatItem.bridges).joined(separator: " ")

        let forbiddenPhrases = [
            "200+",
            "200 UAT",
            "more than 200",
            "10 operational SOP",
            "8 key users",
            "~8 users",
            "30 per week",
            "30+ per week",
            "2 per week",
            "smooth operational sign-off",
            "across all supply chain departments",
            "50+ defects"
        ]

        for phrase in forbiddenPhrases {
            XCTAssertFalse(
                allUATText.localizedCaseInsensitiveContains(phrase),
                "UAT knowledge must not contain revoked phrase '\(phrase)'"
            )
        }
    }

    /// 9.3 Live prompt truth test
    func testLivePromptTruth() {
        let text = "Can you describe your role in user acceptance testing during the ERP rollout?"
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("erp.uat-migration"), "Retriever must select erp.uat-migration")

        let request = builder.buildRequest(
            question: question,
            route: route,
            retrieved: retrieved,
            recentContext: "Them: \(text)"
        )

        let fullPrompt = request.inputText + "\n" + request.instructions

        // Approved truth present
        XCTAssertTrue(fullPrompt.contains("Supply Chain"), "Prompt must contain Supply Chain")
        XCTAssertTrue(fullPrompt.contains("more than 50 implementation and hypercare issues"), "Prompt must contain 50+ issues")
        XCTAssertTrue(fullPrompt.contains("two to three weeks of post-go-live hypercare"), "Prompt must contain 2-3 weeks hypercare")
        XCTAssertTrue(fullPrompt.contains("Not the overall ERP project lead"), "Prompt must include project lead boundary")

        // Revoked claims absent
        let forbiddenInPrompt = [
            "200+",
            "200 UAT",
            "10 operational SOP",
            "8 key users",
            "30+ per week",
            "30 per week",
            "smooth operational sign-off",
            "50+ defects"
        ]

        for phrase in forbiddenInPrompt {
            XCTAssertFalse(
                fullPrompt.localizedCaseInsensitiveContains(phrase),
                "Prompt must NOT contain revoked phrase '\(phrase)'"
            )
        }
    }

    /// 9.4 Leadership-premise safety
    func testLeadershipPremiseSafety() {
        let text = "Tell me about a time you led a systems validation or UAT project."
        let question = AssembledQuestion(text: text, lineCount: 1, startedAt: Date(), endedAt: Date(), containsScenarioCue: false)
        let route = router.classify(text)
        let retrieved = retriever.retrieve(question: question, route: route)

        XCTAssertTrue(retrieved.itemIDs.contains("erp.uat-migration"), "Retrieval must include erp.uat-migration")

        let joinedBoundaries = retrieved.boundaries.joined(separator: "\n")
        XCTAssertTrue(
            joinedBoundaries.contains("Not the overall ERP project lead") &&
            joinedBoundaries.contains("Supply Chain"),
            "Retrieved boundaries must scope leadership premise: Fred was not overall project lead: \(joinedBoundaries)"
        )
    }

    /// 8. Isolated integration test: exercises legacy fixture seeding, UAT truth correction,
    /// MatrixCompiler compilation, atomic two-file generation persistence, and reload in a
    /// dedicated temporary directory without touching production Application Support.
    func testUATCorrectionPersistsAtomicallyInIsolatedStore() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("InterviewAssist-UATTruth-\(UUID().uuidString)", isDirectory: true)
        let persistence = MatrixPersistence(baseDirectory: tempRoot)
        defer {
            try? FileManager.default.removeItem(at: tempRoot)
        }

        // 1. Seed deterministic synthetic legacy fixture
        let legacyUATItem = MatrixRuntimeItem(
            id: "erp.uat-migration",
            title: "ERP UAT and Migration Lead",
            category: "ERP",
            questionTypes: [.personalExperience, .behavioural],
            topics: ["UAT", "ERP", "migration"],
            aliases: ["UAT", "migration"],
            priority: 80
        )
        let unrelatedItem = MatrixRuntimeItem(
            id: "architecture.event-driven",
            title: "Event-Driven System Architecture",
            category: "Architecture",
            questionTypes: [.factualBackground],
            topics: ["Architecture", "Event-Driven"],
            aliases: ["events", "messaging"],
            priority: 70
        )

        let initialDate = Date(timeIntervalSince1970: 1_700_000_000)
        let legacyUATFacts = [
            MatrixFact(text: "Led 200+ UAT scenarios across supply chain departments.", kind: .evidence, itemIDs: ["erp.uat-migration"], createdAt: initialDate, updatedAt: initialDate),
            MatrixFact(text: "Identified and managed 50+ defects across enterprise modules.", kind: .evidence, itemIDs: ["erp.uat-migration"], createdAt: initialDate, updatedAt: initialDate),
            MatrixFact(text: "Reduced defect escape rate from 30+ per week to 2 per week.", kind: .evidence, itemIDs: ["erp.uat-migration"], createdAt: initialDate, updatedAt: initialDate),
            MatrixFact(text: "Smooth operational sign-off across all business units.", kind: .outcome, itemIDs: ["erp.uat-migration"], createdAt: initialDate, updatedAt: initialDate)
        ]
        let unrelatedFacts = [
            MatrixFact(text: "Designed event stream pipeline processing 50k events/sec.", kind: .evidence, itemIDs: ["architecture.event-driven"], createdAt: initialDate, updatedAt: initialDate),
            MatrixFact(text: "Boundary: UI layer never bypasses backend business validation.", kind: .boundary, itemIDs: ["architecture.event-driven"], createdAt: initialDate, updatedAt: initialDate)
        ]

        let initialMatrix = EditableMatrixDocument(
            schemaVersion: 1,
            runtimeItems: [legacyUATItem, unrelatedItem],
            facts: legacyUATFacts + unrelatedFacts
        )

        let initialCompiled = try MatrixCompiler().compile(initialMatrix)
        try persistence.persistGeneration(matrix: initialMatrix, document: initialCompiled)

        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.matrixURL.path), "Seeded matrix.json must exist in temp directory")
        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.knowledgeURL.path), "Seeded knowledge.json must exist in temp directory")

        // 2. Load seeded matrix from isolated persistence
        var matrix = try persistence.loadOrBootstrapMatrix()
        XCTAssertEqual(matrix.runtimeItems.count, 2)
        XCTAssertEqual(matrix.facts.count, 6)

        // 3. Apply UAT correction logic inside isolated store
        guard let itemIdx = matrix.runtimeItems.firstIndex(where: { $0.id == "erp.uat-migration" }) else {
            XCTFail("erp.uat-migration missing from isolated fixture")
            return
        }
        matrix.runtimeItems[itemIdx].title = "ERP Transformation and Supply Chain UAT"
        var aliases = matrix.runtimeItems[itemIdx].aliases
        if !aliases.contains("system validation") { aliases.append("system validation") }
        if !aliases.contains("systems validation") { aliases.append("systems validation") }
        matrix.runtimeItems[itemIdx].aliases = aliases

        // Remove old UAT-specific facts
        matrix.facts.removeAll { $0.itemIDs == ["erp.uat-migration"] }

        // Add approved facts
        let now = Date()
        let approvedEvidence = [
            "Sole Supply Chain UAT representative for the 2019 TSM-to-IFS migration, with subsequent warehouse user training.",
            "Sole Supply Chain representative in a six-person UAT team for the 2022 to September 2024 IFS-to-Pronto 720 plus Salesforce transformation leading to September 2024 go-live.",
            "Supported operational and UAT validation for the 2025 Pronto 720 to Pronto Xi upgrade.",
            "Designed and planned Supply Chain-side UAT coverage across purchasing, inventory, warehouse, and relevant BOM/manufacturing workflows.",
            "Validated end-to-end Supply Chain business processes and integrations from the business side.",
            "Tracked, clarified, retested, and validated 50+ implementation and hypercare issues, assessing operational impact.",
            "Prepared and performed business-side validation of migrated Supply Chain master data across item master, suppliers, BOMs, kits, inventory balances, open POs, pricing, and locations.",
            "Supported SOP preparation and user training.",
            "Supported approximately 2–3 weeks of post-go-live hypercare."
        ]
        for text in approvedEvidence {
            matrix.facts.append(MatrixFact(text: text, kind: .evidence, itemIDs: ["erp.uat-migration"], createdAt: now, updatedAt: now))
        }

        let approvedBoundaries = [
            "Not the overall ERP project lead: Fred was the business-side Supply Chain UAT owner and sole Supply Chain representative for his workstream, not the overall ERP project lead or overall UAT program lead.",
            "Never describe the program as IFS to Pronto Xi; it was IFS to Pronto 720, followed by a later upgrade to Pronto Xi.",
            "Developers and technical teams owned technical data extraction, migration loads, and software fix coding; Fred owned business scenario design, operational process validation, business data validation, issue clarification, operational impact assessment, and retesting within Supply Chain scope."
        ]
        for text in approvedBoundaries {
            matrix.facts.append(MatrixFact(text: text, kind: .boundary, itemIDs: ["erp.uat-migration"], createdAt: now, updatedAt: now))
        }

        let approvedBridges = [
            "Rigorous UAT methodology and business process validation directly transfer to any enterprise systems rollout or enhancement."
        ]
        for text in approvedBridges {
            matrix.facts.append(MatrixFact(text: text, kind: .bridge, itemIDs: ["erp.uat-migration"], createdAt: now, updatedAt: now))
        }

        // 4. Compile with MatrixCompiler and persist with persistGeneration
        let compiler = MatrixCompiler()
        let document = try compiler.compile(matrix)
        try persistence.persistGeneration(matrix: matrix, document: document)

        // 5. Verification: temp files exist and are valid
        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.matrixURL.path), "matrix.json must exist in temp store")
        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.knowledgeURL.path), "knowledge.json must exist in temp store")

        // 6. Verification: Reload matrix and knowledge
        let reloadedMatrix = try persistence.loadOrBootstrapMatrix()
        XCTAssertEqual(reloadedMatrix.runtimeItems.count, 2, "Runtime item count must remain 2")

        let reloadedKnowledgeData = try Data(contentsOf: persistence.knowledgeURL)
        let reloadedKnowledge = try JSONDecoder().decode(KnowledgeDocument.self, from: reloadedKnowledgeData)
        XCTAssertEqual(reloadedKnowledge.items.count, 2, "Compiled knowledge items count must remain 2")

        // 7. Verify UAT item in reloaded knowledge
        guard let uat = reloadedKnowledge.items.first(where: { $0.id == "erp.uat-migration" }) else {
            XCTFail("erp.uat-migration missing from reloaded knowledge")
            return
        }
        XCTAssertEqual(uat.title, "ERP Transformation and Supply Chain UAT")
        XCTAssertEqual(uat.evidence.count, 9, "Approved evidence count must be 9")
        XCTAssertEqual(uat.outcomes.count, 0, "Outcomes must be empty")
        XCTAssertEqual(uat.boundaries.count, 3, "Approved boundaries count must be 3")
        XCTAssertEqual(uat.bridges.count, 1, "Approved bridges count must be 1")

        // Verify approved evidence content
        let joinedEvidence = uat.evidence.joined(separator: "\n")
        XCTAssertTrue(joinedEvidence.contains("Sole Supply Chain UAT representative"))
        XCTAssertTrue(joinedEvidence.contains("six-person UAT team"))
        XCTAssertTrue(joinedEvidence.contains("50+ implementation and hypercare issues"))
        XCTAssertTrue(joinedEvidence.contains("2–3 weeks of post-go-live hypercare"))

        // Verify approved boundaries content
        let joinedBoundaries = uat.boundaries.joined(separator: "\n")
        XCTAssertTrue(joinedBoundaries.contains("Not the overall ERP project lead"))
        XCTAssertTrue(joinedBoundaries.contains("Developers and technical teams owned"))

        // Verify revoked claims are absent
        let allUATText = (uat.evidence + uat.outcomes + uat.boundaries + uat.bridges).joined(separator: " ")
        let revokedPhrases = [
            "200+",
            "50+ defects",
            "30+ per week",
            "2 per week",
            "smooth operational sign-off"
        ]
        for phrase in revokedPhrases {
            XCTAssertFalse(
                allUATText.localizedCaseInsensitiveContains(phrase),
                "Revoked phrase '\(phrase)' must not be present in reloaded UAT item"
            )
        }

        // 8. Verify unrelated runtime item and facts survive unchanged
        guard let unrelatedReloaded = reloadedKnowledge.items.first(where: { $0.id == "architecture.event-driven" }) else {
            XCTFail("Unrelated item must survive unchanged in reloaded knowledge")
            return
        }
        XCTAssertEqual(unrelatedReloaded.title, "Event-Driven System Architecture")
        XCTAssertEqual(unrelatedReloaded.category, "Architecture")
        XCTAssertEqual(unrelatedReloaded.evidence, ["Designed event stream pipeline processing 50k events/sec."])
        XCTAssertEqual(unrelatedReloaded.boundaries, ["Boundary: UI layer never bypasses backend business validation."])
        XCTAssertEqual(unrelatedReloaded.outcomes, [])
        XCTAssertEqual(unrelatedReloaded.bridges, [])

        // Also check unrelated facts in reloadedMatrix
        let unrelatedMatrixFacts = reloadedMatrix.facts.filter { $0.itemIDs.contains("architecture.event-driven") }
        XCTAssertEqual(unrelatedMatrixFacts.count, 2)

        // 9. Verify reloaded Matrix and reloaded Knowledge agree
        let recompiledFromReloaded = try compiler.compile(reloadedMatrix)
        XCTAssertEqual(recompiledFromReloaded.items, reloadedKnowledge.items)
    }
}
