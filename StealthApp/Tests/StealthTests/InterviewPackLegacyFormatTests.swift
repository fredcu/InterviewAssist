import XCTest
@testable import Stealth

/// Migration compatibility: the pre-two-section FINAL format (`## Q01.` sections, `Likely
/// variants`, `### Spoken answer`, bold-line follow-ups, `## Technical Quick Answers`) still
/// parses into the two-section model, always flagged with one `legacyFormat` warning.
final class InterviewPackLegacyFormatTests: XCTestCase {
    private func parse(_ markdown: String) -> InterviewPackParseResult {
        InterviewPackParser.parse(Data(markdown.utf8), sourceFileName: "pack.md")
    }

    private func parseFixture() throws -> InterviewPack {
        let result = InterviewPackParser.parse(InterviewPackFixtures.finalData, sourceFileName: "example-FINAL.md")
        XCTAssertEqual(codes(result), [], "fixture should parse cleanly apart from the migration flag")
        return try XCTUnwrap(result.pack)
    }

    private func question(_ id: String, in pack: InterviewPack) throws -> InterviewPackQuestion {
        try XCTUnwrap(pack.questions.first { $0.id == id })
    }

    /// Diagnostic codes other than the `legacyFormat` flag every file here carries
    /// (asserted separately in `testLegacyFormatIsAlwaysFlagged`).
    private func codes(_ result: InterviewPackParseResult) -> [InterviewPackDiagnostic.Code] {
        result.diagnostics.map(\.code).filter { $0 != .legacyFormat }
    }

    // MARK: - Primary questions

    func testPrimaryHeadingsParseWithStableZeroPaddedIDs() throws {
        let pack = try parseFixture()
        XCTAssertEqual(pack.questions.prefix(2).map(\.id), ["Q01", "Q02"], "Q03+ are migrated Quick Answers")
        XCTAssertEqual(pack.questions[0].title, "Tell us about yourself and why you want this role.")

        let unpadded = parse("## Q3. Short heading\n### Spoken answer\nAnswer.")
        XCTAssertEqual(unpadded.pack?.questions.map(\.id), ["Q03"])
    }

    func testLikelyVariantsSplitOnPipe() throws {
        let q02 = try question("Q02", in: parseFixture())
        XCTAssertEqual(q02.possiblePhrasings, [
            "Describe a high-pressure operational situation.",
            "Tell us about putting safety first.",
            "How do you prioritise multiple urgent demands?",
        ])
    }

    func testPanelIsListeningForParsed() throws {
        let q02 = try question("Q02", in: parseFixture())
        XCTAssertEqual(q02.panelListeningFor, "Resilience, courage, safety judgement, prioritisation, clear communication.")
    }

    func testPrimaryEvidenceParsedExactly() throws {
        let pack = try parseFixture()
        XCTAssertEqual(try question("Q01", in: pack).primaryEvidence, "Opening - no STAR required")
        XCTAssertEqual(try question("Q02", in: pack).primaryEvidence, "STAR 1")
    }

    func testBackupParsedWhenPresent() throws {
        XCTAssertEqual(try question("Q02", in: parseFixture()).backupEvidence, "STAR 2")
    }

    func testMissingBackupIsAllowed() throws {
        // parseFixture() already asserts zero diagnostics.
        XCTAssertNil(try question("Q01", in: parseFixture()).backupEvidence)
    }

    func testMissingLikelyFollowUpsIsAllowed() throws {
        let result = parse("## Q01. Title\n### Spoken answer\nAnswer.")
        XCTAssertEqual(codes(result), [])
        XCTAssertEqual(result.pack?.questions.first?.followUps, [])
    }

    // MARK: - Spoken answer

    func testSpokenAnswerPreservesMultipleParagraphs() throws {
        let q02 = try question("Q02", in: parseFixture())
        XCTAssertEqual(q02.answer, """
        During peak dispatch a forklift near miss happened in aisle four.

        I stopped the aisle, even though three urgent orders were waiting.

        We re-routed picking and still shipped every order that day.
        """)
    }

    func testMetadataAndSeparatorsExcludedFromSpokenAnswer() throws {
        let pack = try parseFixture()
        for q in pack.questions {
            for marker in ["**", "Likely variants", "Panel is listening", "Primary evidence", "Backup", "---", "###"] {
                XCTAssertFalse(q.answer.contains(marker), "\(q.id) spoken answer contains \(marker)")
            }
        }
    }

    // MARK: - Follow-ups

    func testExplicitFollowUpsAreSeparateFirstClassItems() throws {
        let q02 = try question("Q02", in: parseFixture())
        XCTAssertEqual(q02.followUps.map(\.id), ["Q02.F01", "Q02.F02", "Q02.F03"])
        XCTAssertEqual(q02.followUps.map(\.question), [
            "How did you decide what to prioritise?",
            "Did anyone push back on your decision?",
            "What changed after that incident?",
        ])
        XCTAssertEqual(q02.followUps[1].answer, "The dispatch lead did at first, until we agreed a re-route.")
        XCTAssertEqual(try question("Q01", in: parseFixture()).followUps.map(\.id), ["Q01.F01"])
    }

    func testFollowUpAnswerCanContainMultipleParagraphs() throws {
        let q02 = try question("Q02", in: parseFixture())
        XCTAssertEqual(q02.followUps[0].answer, """
        Safety came first, because nothing else is recoverable.

        Then I ranked the orders by customer impact.
        """)
    }

    func testFollowUpEndsAtNextSubsectionAndQuestion() throws {
        let q01 = try question("Q01", in: parseFixture())
        XCTAssertEqual(q01.followUps[0].answer, "Because the network is large and the standards are high.")
    }

    // MARK: - STAR library

    func testNumberedStarParses() throws {
        let star1 = try XCTUnwrap(parseFixture().starStories.first { $0.id == "STAR 1" })
        XCTAssertEqual(star1.title, "Forklift near miss during peak dispatch")
        XCTAssertEqual(star1.evidenceText, """
        **Situation:** Peak dispatch, forklift near miss in aisle four.
        **Action:** Stopped the aisle and re-routed picking.

        **Result:** All orders shipped; exclusion zone added.
        """)
        XCTAssertEqual(star1.followUps.map(\.id), ["STAR 1.F01"])
        XCTAssertEqual(star1.followUps.first?.question, "Was anyone hurt?")
    }

    func testReserveStarParses() throws {
        let pack = try parseFixture()
        XCTAssertEqual(pack.starStories.map(\.id), ["STAR 1", "STAR 2", "Reserve STAR"])
        let reserve = pack.starStories[2]
        XCTAssertEqual(reserve.title, "Supplier shortage recovery")
        XCTAssertTrue(reserve.evidenceText.hasPrefix("**Situation:** A key supplier missed two deliveries."))
        XCTAssertEqual(reserve.followUps, [])
    }

    func testCapabilitiesSplitDeterministically() throws {
        let stories = try parseFixture().starStories
        XCTAssertEqual(stories[0].capabilities, ["Safety leadership", "prioritisation", "stakeholder communication"])
        // `|` and `;` also separate; commas inside parentheses do not.
        XCTAssertEqual(stories[1].capabilities, ["Root-cause analysis", "Data integrity (cycle counts, audits)"])
        XCTAssertEqual(stories[2].capabilities, ["Supplier management", "problem solving"])
        XCTAssertFalse(stories[0].evidenceText.contains("Capabilities"))
    }

    // MARK: - Quick answers, boundaries, timing, metadata

    func testTechnicalQuickAnswersMigrateToQuestionBlocksAfterLastQ() throws {
        let result = InterviewPackParser.parse(InterviewPackFixtures.finalData, sourceFileName: "example-FINAL.md")
        let pack = try XCTUnwrap(result.pack)
        XCTAssertEqual(pack.questions.map(\.id), ["Q01", "Q02", "Q03", "Q04"])
        XCTAssertEqual(pack.questions[2].title, "ERP / WMS / SAP")
        XCTAssertEqual(pack.questions[3].title, "Forecasting / Reporting")
        XCTAssertEqual(pack.questions[2].possiblePhrasings, [])
        XCTAssertEqual(pack.questions[2].answer, """
        I have used a tier-two ERP and a standalone WMS daily.

        I have not used SAP directly, but the processes are the same.
        """)
        XCTAssertEqual(pack.broadQuestions, [], "broad entries are never inferred from legacy content")
        let flag = try XCTUnwrap(result.diagnostics.first { $0.code == .legacyFormat })
        XCTAssertTrue(flag.message.contains("ERP / WMS / SAP → Q03"), flag.message)
    }

    func testLegacyFormatIsAlwaysFlagged() {
        for markdown in [InterviewPackFixtures.final, InterviewPackFixtures.productionShape, "## Q01. Title\n### Spoken answer\nA."] {
            let result = parse(markdown)
            XCTAssertEqual(result.diagnostics.filter { $0.code == .legacyFormat }.count, 1)
            XCTAssertEqual(result.diagnostics.first { $0.code == .legacyFormat }?.severity, .warning)
        }
    }

    func testDoNotOverclaimBulletsPreservedExactly() throws {
        XCTAssertEqual(try parseFixture().globalBoundaries, [
            "Do not claim direct SAP experience.",
            "Do not claim rail industry experience.",
            "Do not quote savings figures that are not in the STAR library.",
        ])
    }

    func testTimingBulletsPreserved() throws {
        XCTAssertEqual(try parseFixture().timingGuidance, [
            "0-3 min: introductions and Q01.",
            "3-25 min: behavioural questions, about 2 minutes each.",
            "25-30 min: questions for the panel.",
        ])
    }

    func testTopLevelMetadataOnlyFromSource() throws {
        let pack = try parseFixture()
        XCTAssertEqual(pack.title, "Example Transport - Warehouse Manager - FINAL Interview Pack")
        XCTAssertEqual(pack.company, "Example Transport")
        XCTAssertEqual(pack.roleTitle, "Warehouse Manager")
        XCTAssertEqual(pack.sourceFileName, "example-FINAL.md")

        let bare = try XCTUnwrap(parse("## Q01. Title\n### Spoken answer\nAnswer.").pack)
        XCTAssertEqual(bare.title, "pack")
        XCTAssertNil(bare.company)
        XCTAssertNil(bare.roleTitle)
    }

    // MARK: - Diagnostics

    func testDuplicateQuestionIDIsFatal() {
        let result = parse("""
        ## Q1. First
        ### Spoken answer
        One.
        ## Q01. Second
        ### Spoken answer
        Two.
        """)
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.duplicateQuestionID])
        XCTAssertEqual(result.errors.first?.line, 4)
    }

    func testMissingSpokenAnswerIsFatal() {
        let missing = parse("## Q01. Title\n**Primary evidence:** STAR 1\n")
        XCTAssertNil(missing.pack)
        XCTAssertEqual(codes(missing), [.missingAnswer])

        let empty = parse("## Q01. Title\n### Spoken answer\n\n### Likely follow-ups\n**Why?**\nBecause.")
        XCTAssertNil(empty.pack)
        XCTAssertEqual(codes(empty), [.missingAnswer])
    }

    func testEmptyFollowUpAnswerIsWarningAndKeepsSiblingIDs() throws {
        let result = parse("""
        ## Q01. Title
        ### Spoken answer
        Answer.
        ### Likely follow-ups
        **Empty one?**

        **Second?**
        Second answer.
        """)
        let q01 = try XCTUnwrap(result.pack?.questions.first)
        XCTAssertEqual(q01.followUps.map(\.id), ["Q01.F02"])
        XCTAssertEqual(codes(result), [.emptyFollowUpAnswer])
        XCTAssertEqual(result.diagnostics.first?.severity, .warning)
    }

    func testMalformedMetadataWarns() throws {
        let result = parse("""
        ## Q01. Title
        **Backup** STAR 8
        **Panel is listening for:**
        **Primary evidence:** Opening
        **Primary evidence:** Second
        Stray note.
        ### Spoken answer
        Answer.
        """)
        let q01 = try XCTUnwrap(result.pack?.questions.first)
        XCTAssertNil(q01.backupEvidence)
        XCTAssertNil(q01.panelListeningFor)
        XCTAssertEqual(q01.primaryEvidence, "Opening")
        XCTAssertEqual(codes(result), [.malformedMetadata, .malformedMetadata, .malformedMetadata, .unrecognisedContent])
    }

    func testMalformedQuestionHeadingIsFatal() {
        let result = parse("## Q01. Good\n### Spoken answer\nA.\n## Q2 Missing dot\n### Spoken answer\nB.")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.malformedQuestionHeading])
    }

    func testNoQuestionsIsFatal() {
        let result = parse("# Title\n## Do Not Overclaim\n- Nothing.")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.noQuestions])
    }

    func testDuplicateStoryIDIsFatal() {
        let result = parse("""
        ## Q01. Title
        ### Spoken answer
        A.
        ## Core STAR Library
        ### STAR 1 - One
        Evidence.
        ### STAR 1 - Again
        Evidence.
        """)
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.duplicateStoryID])
    }

    func testUnresolvedEvidenceLinkAndUnknownSectionWarn() {
        let result = parse("""
        ## Q01. Title
        **Primary evidence:** STAR 9
        ### Spoken answer
        A.
        ## Salary Notes
        - Anything.
        """)
        XCTAssertNotNil(result.pack)
        XCTAssertEqual(codes(result), [.unrecognisedSection, .unresolvedEvidenceLink])
    }

    // MARK: - Production-shape hardening (Phase 1.1)

    func testProductionShapeFixtureParsesCleanly() throws {
        let result = InterviewPackParser.parse(Data(InterviewPackFixtures.productionShape.utf8), sourceFileName: "Example Rail FINAL.md")
        XCTAssertEqual(codes(result), [], "no errors, and no warnings for auxiliary sections")
        let pack = try XCTUnwrap(result.pack)

        XCTAssertEqual(pack.title, "Example Rail - Warehouse Manager TFLE")
        XCTAssertEqual(pack.company, "Example Rail")
        XCTAssertEqual(pack.roleTitle, "Warehouse Manager TFLE")

        XCTAssertEqual(pack.questions.map(\.id), ["Q01", "Q02", "Q03", "Q04"], "Q01–Q02 plus 2 migrated Quick Answers")
        XCTAssertEqual(pack.questions[0].followUps.map(\.question), [
            "Why Example Rail?",
            "You haven't worked in rail before. How would you manage that gap?",
        ])
        XCTAssertEqual(pack.questions[1].followUps.map(\.id), ["Q02.F01", "Q02.F02"])
        XCTAssertEqual(pack.questions[1].backupEvidence, "Reserve STAR")

        XCTAssertEqual(pack.starStories.map(\.id), ["STAR 1", "Reserve STAR"])
        XCTAssertEqual(pack.questions[2...].map(\.title), ["ERP / WMS / SAP", "Warehouse KPIs"])
        XCTAssertEqual(pack.globalBoundaries, ["Do not claim direct SAP experience.", "Do not claim rail industry experience."])
        XCTAssertEqual(pack.timingGuidance.count, 3)

        // Auxiliary content never leaks into evidence, answers or boundaries.
        let everything = pack.starStories.map(\.evidenceText) + pack.questions.map(\.answer)
            + pack.globalBoundaries + pack.timingGuidance
        for text in everything {
            XCTAssertFalse(text.contains("first 90 days"))
            XCTAssertFalse(text.contains("The panel wants"))
            XCTAssertFalse(text.contains("| Capability |"))
            XCTAssertFalse(text.contains("Answer rule:"))
            XCTAssertFalse(text.contains("Core strategy:"))
        }
    }

    func testReserveStarSiblingFollowUpsAttachToPrecedingStar() throws {
        let pack = try XCTUnwrap(InterviewPackParser.parse(Data(InterviewPackFixtures.productionShape.utf8), sourceFileName: "x.md").pack)
        let reserve = try XCTUnwrap(pack.starStories.first { $0.id == "Reserve STAR" })

        XCTAssertEqual(reserve.followUps.count, 4)
        XCTAssertEqual(reserve.followUps.map(\.id), ["Reserve STAR.F01", "Reserve STAR.F02", "Reserve STAR.F03", "Reserve STAR.F04"])
        XCTAssertEqual(reserve.followUps.first?.question, "Did it change the database directly?")
        XCTAssertEqual(reserve.followUps.last?.question, "What was the result?")
        XCTAssertEqual(reserve.followUps[1].answer, "I ran a small test batch first and reconciled every change afterwards.")
        XCTAssertFalse(reserve.evidenceText.contains("Did it change the database"))
        XCTAssertEqual(pack.starStories.first?.followUps, [], "STAR 1 keeps none")
    }

    func testNestedAndSiblingStarFollowUpsShareOneSequence() throws {
        let result = parse("""
        ## Q01. Title
        ### Spoken answer
        A.
        ## Core STAR Library
        ### STAR 1 - One
        Evidence.
        #### Likely follow-ups
        **First?**
        One.
        ### Follow-ups for STAR 1
        **Second?**
        Two.
        """)
        let star = try XCTUnwrap(result.pack?.starStories.first)
        XCTAssertEqual(codes(result), [])
        XCTAssertEqual(star.followUps.map(\.id), ["STAR 1.F01", "STAR 1.F02"])
        XCTAssertEqual(star.followUps.map(\.question), ["First?", "Second?"])
    }

    func testSiblingFollowUpsWithoutPrecedingStarWarn() throws {
        let result = parse("""
        ## Q01. Title
        ### Spoken answer
        A.
        ## Core STAR Library
        ### Likely follow-ups for nothing
        **Orphan?**
        Answer.
        ### STAR 1 - One
        Evidence.
        """)
        let pack = try XCTUnwrap(result.pack)
        XCTAssertEqual(codes(result), [.unrecognisedContent])
        XCTAssertEqual(pack.starStories.map(\.id), ["STAR 1"], "no STAR is created")
        XCTAssertEqual(pack.starStories[0].followUps, [])
    }

    func testKnownAuxiliarySectionsDoNotWarnButUnknownStillDoes() {
        let known = parse("""
        ## Focus Capability Coverage
        Anything.
        ## Q01. Title
        ### Spoken answer
        A.
        ## Panel Lens
        - Note.
        ## Questions to Ask the Panel
        - Question?
        """)
        XCTAssertNotNil(known.pack)
        XCTAssertEqual(codes(known), [])

        let unknown = parse("## Q01. Title\n### Spoken answer\nA.\n## Salary Notes\n- Private.")
        XCTAssertEqual(codes(unknown), [.unrecognisedSection])
    }

    func testFinalPackWrapperSectionsDoNotWarn() throws {
        let result = parse("""
        ## InterviewAssist FINAL Training Pack - 23 Sep 2026
        - Interview: panel.
        - Answer rule: one STAR.
        ## High-Probability Panel Questions
        ## Q01. Title
        ### Spoken answer
        A.
        ## Q02. Second
        ### Spoken answer
        B.
        """)
        XCTAssertEqual(codes(result), [])
        XCTAssertEqual(result.pack?.questions.map(\.id), ["Q01", "Q02"])

        // Not over-broad: other "Interview..." headings still warn.
        for heading in ["InterviewAssist Notes", "Interview Pack Notes", "High-Probability Questions"] {
            let unknown = parse("## \(heading)\n- x\n## Q01. Title\n### Spoken answer\nA.")
            XCTAssertEqual(codes(unknown), [.unrecognisedSection], heading)
        }
    }

    /// Policy: explicit metadata is never overwritten, and with any explicit field present
    /// nothing is inferred from the H1 — the missing field stays nil.
    func testPartialExplicitMetadataDoesNotInferFromH1() throws {
        let pack = try XCTUnwrap(parse("""
        # Example Rail - Warehouse Manager TFLE
        **Company:** Example Rail NSW
        ## Q01. Title
        ### Spoken answer
        A.
        """).pack)
        XCTAssertEqual(pack.company, "Example Rail NSW")
        XCTAssertNil(pack.roleTitle)
        XCTAssertEqual(pack.title, "Example Rail - Warehouse Manager TFLE")
    }

    func testCompanyAndRoleFromH1() throws {
        let explicit = try XCTUnwrap(parse("""
        # Example Rail - Warehouse Manager TFLE
        **Company:** Example Rail NSW
        **Role:** Warehouse Manager
        ## Q01. Title
        ### Spoken answer
        A.
        """).pack)
        XCTAssertEqual(explicit.company, "Example Rail NSW", "explicit metadata wins")
        XCTAssertEqual(explicit.roleTitle, "Warehouse Manager")
        XCTAssertEqual(explicit.title, "Example Rail - Warehouse Manager TFLE")

        for h1 in ["Example Rail - Warehouse Manager - FINAL Interview Pack", "Warehouse Manager Interview", "Example Rail -  ", "Pick-Pack - Lead"] {
            let pack = try XCTUnwrap(parse("# \(h1)\n## Q01. Title\n### Spoken answer\nA.").pack)
            XCTAssertEqual(pack.title, h1.trimmingCharacters(in: .whitespaces))
            if h1 == "Pick-Pack - Lead" {
                XCTAssertEqual(pack.company, "Pick-Pack", "only the spaced separator splits")
                XCTAssertEqual(pack.roleTitle, "Lead")
            } else {
                XCTAssertNil(pack.company, h1)
                XCTAssertNil(pack.roleTitle, h1)
            }
        }
    }

    // MARK: - Determinism

    func testSameBytesProduceSameFingerprintAndChildIDs() throws {
        let data = InterviewPackFixtures.finalData
        let a = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)
        let b = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)

        XCTAssertNotEqual(a.id, b.id, "pack identity is assigned at import")
        XCTAssertEqual(a.sourceFingerprint, b.sourceFingerprint)
        XCTAssertEqual(a.sourceFingerprint.count, 64)
        XCTAssertEqual(a.questions, b.questions)
        XCTAssertEqual(a.starStories, b.starStories)

        var changed = data
        changed.append(contentsOf: Array(" ".utf8))
        XCTAssertNotEqual(InterviewPackParser.fingerprint(of: changed), a.sourceFingerprint)
    }

    func testCRLFSourceParsesIdentically() throws {
        let crlf = Data(InterviewPackFixtures.final.replacingOccurrences(of: "\n", with: "\r\n").utf8)
        let a = try XCTUnwrap(InterviewPackParser.parse(InterviewPackFixtures.finalData, sourceFileName: "x.md").pack)
        let b = try XCTUnwrap(InterviewPackParser.parse(crlf, sourceFileName: "x.md").pack)
        XCTAssertEqual(a.questions, b.questions)
        XCTAssertEqual(a.starStories, b.starStories)
    }
}
