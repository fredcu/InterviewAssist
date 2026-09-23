import XCTest
@testable import Stealth

/// Normative two-section format (`## Questions` / `## Broad Questions`). Legacy-format
/// migration compatibility lives in `InterviewPackLegacyFormatTests`.
final class InterviewPackParserTests: XCTestCase {
    private func parse(_ markdown: String) -> InterviewPackParseResult {
        InterviewPackParser.parse(Data(markdown.utf8), sourceFileName: "pack.md")
    }

    private func codes(_ result: InterviewPackParseResult) -> [InterviewPackDiagnostic.Code] {
        result.diagnostics.map(\.code)
    }

    private func fixture() throws -> InterviewPack {
        let result = parse(InterviewPackRetrievalFixture.markdown)
        XCTAssertEqual(result.diagnostics, [])
        return try XCTUnwrap(result.pack)
    }

    /// A block with a unique default title and phrasing, so only what a test varies can clash.
    private func block(_ id: String, _ title: String? = nil, phrasings: String? = "", extra: String = "",
                       answer: String? = "Answer.", followUps: String = "") -> String {
        let phrasings = phrasings == "" ? "Phrasing for \(id)" : phrasings
        var lines = ["### \(id). \(title ?? "Question \(id)")"]
        if let phrasings { lines.append("**Possible phrasings:** \(phrasings)") }
        if !extra.isEmpty { lines.append(extra) }
        if let answer { lines += ["", "#### Answer", "", answer] }
        if !followUps.isEmpty { lines += ["", "#### Follow-ups", "", followUps] }
        return lines.joined(separator: "\n") + "\n"
    }

    // MARK: - Format

    func testTwoSectionFixtureParsesCleanly() throws {
        let pack = try fixture()
        XCTAssertEqual(pack.questions.map(\.id), (1...16).map { String(format: "Q%02d", $0) })
        XCTAssertEqual(pack.broadQuestions.map(\.id), ["B01", "B02", "B03", "B04"])
        XCTAssertEqual(pack.company, "Example Rail")
        XCTAssertEqual(pack.roleTitle, "Warehouse Manager TFLE")
        XCTAssertEqual(pack.starStories.map(\.id), (1...8).map { "STAR \($0)" } + ["Reserve STAR"])
        XCTAssertEqual(pack.globalBoundaries.count, 6)
        XCTAssertEqual(pack.timingGuidance.count, 3)
    }

    /// An H1 with an em dash and a trailing suffix (e.g. ChatGPT-authored `# Company Role —
    /// InterviewAssist Pack`) doesn't split on exactly one `" - "`, so company/role stay nil
    /// rather than guessing — the real-world Prysmian pack title hit this. This must not
    /// silently become "Company not specified" data corruption; it's the documented safe default.
    func testAmbiguousEmDashTitleLeavesCompanyAndRoleNil() throws {
        let markdown = "# Prysmian Supply Chain Analyst — InterviewAssist Pack\n\n## Questions\n\n"
            + block("Q01") + "\n## Broad Questions\n\n" + block("B01")
        let result = parse(markdown)
        XCTAssertEqual(result.diagnostics, [])
        let pack = try XCTUnwrap(result.pack)
        XCTAssertNil(pack.company)
        XCTAssertNil(pack.roleTitle)
        XCTAssertEqual(pack.questions.map(\.id), ["Q01"])
    }

    func testQuestionBlockFields() throws {
        let q02 = try XCTUnwrap(fixture().questions.first { $0.id == "Q02" })
        XCTAssertEqual(q02.title, "Tell us about a time you managed competing priorities while maintaining safety and service delivery.")
        XCTAssertEqual(q02.possiblePhrasings, [
            "Describe a high-pressure operational situation.",
            "Tell us about putting safety first.",
            "How did you manage several urgent demands at the dock?",
        ])
        XCTAssertEqual(q02.panelListeningFor, "Safety judgement and prioritisation.")
        XCTAssertEqual(q02.primaryEvidence, "STAR 1")
        XCTAssertEqual(q02.backupEvidence, "STAR 3")
        XCTAssertNil(q02.broadType)
        XCTAssertEqual(q02.answer, "Placeholder STAR 1 answer.")
        XCTAssertEqual(q02.followUps.map(\.id), ["Q02.F01", "Q02.F02"])
        XCTAssertEqual(q02.followUps[0].question, "How did you decide what to prioritise?")
        XCTAssertEqual(q02.followUps[1].answer, "Placeholder Q02 push-back answer.")
    }

    func testBroadBlockFields() throws {
        let pack = try fixture()
        XCTAssertEqual(pack.broadQuestions.map(\.broadType), [.pastExample, .approach, .approach, .approach])
        let b01 = pack.broadQuestions[0]
        XCTAssertEqual(b01.title, "Tell me about a challenge you faced.")
        XCTAssertEqual(b01.primaryEvidence, "STAR 5")
        XCTAssertEqual(b01.followUps.map(\.id), ["B01.F01", "B01.F02"])
        XCTAssertEqual(b01.followUps[1].question, "What did you learn?")
    }

    func testAnswerKeepsParagraphsAndExcludesMetadata() throws {
        let pack = try XCTUnwrap(parse("## Questions\n" + block("Q01", phrasings: "A | B", extra: "**Primary evidence:** Knowledge",
                                                                answer: "First paragraph.\n\nSecond paragraph.\n\n---") + "## Broad Questions\n").pack)
        XCTAssertEqual(pack.questions[0].answer, "First paragraph.\n\nSecond paragraph.")
    }

    func testFollowUpIDsAreNormalisedAndKeepAuthorNumbers() throws {
        let result = parse("## Questions\n" + block("Q2", followUps: "##### Q2.F1. First?\nOne.\n\n##### Q02.F03. Third?\nThree.") + "## Broad Questions\n")
        let q02 = try XCTUnwrap(result.pack?.questions.first)
        XCTAssertEqual(q02.id, "Q02")
        XCTAssertEqual(q02.followUps.map(\.id), ["Q02.F01", "Q02.F03"])
        XCTAssertEqual(result.diagnostics, [])
    }

    func testMissingOptionalFieldsAreAllowed() {
        let result = parse("## Questions\n## Broad Questions\n" + block("B01", phrasings: "One phrasing"))
        XCTAssertEqual(result.diagnostics, [], "one phrasing is enough; evidence, panel and broad type are optional")
        XCTAssertNil(result.pack?.broadQuestions.first?.broadType)
        XCTAssertEqual(result.pack?.broadQuestions.first?.possiblePhrasings, ["One phrasing"])
    }

    // MARK: - Possible phrasings are required

    func testMissingPossiblePhrasingsIsFatal() {
        let q = parse("## Questions\n" + block("Q01", phrasings: nil) + "## Broad Questions\n")
        XCTAssertNil(q.pack)
        XCTAssertEqual(codes(q), [.missingPossiblePhrasings])

        let b = parse("## Questions\n## Broad Questions\n" + block("B01", phrasings: nil))
        XCTAssertNil(b.pack)
        XCTAssertEqual(codes(b), [.missingPossiblePhrasings])
    }

    func testBlankPossiblePhrasingsIsFatal() {
        let blankValue = parse("## Questions\n" + block("Q01", phrasings: nil, extra: "**Possible phrasings:**"))
        XCTAssertNil(blankValue.pack)
        XCTAssertTrue(codes(blankValue).contains(.missingPossiblePhrasings))

        let onlySeparators = parse("## Questions\n" + block("Q01", phrasings: " |  | ") + "## Broad Questions\n")
        XCTAssertNil(onlySeparators.pack)
        XCTAssertEqual(codes(onlySeparators), [.missingPossiblePhrasings])
    }

    func testTwoSectionFormatSourceFormatIsTwoSection() throws {
        XCTAssertEqual(try fixture().sourceFormat, .twoSection)
    }

    // MARK: - Retired legacy Markdown format (Phase 6B)

    func testTopLevelLegacyQuestionSectionIsRejected() {
        let result = parse(InterviewPackFixtures.final)
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.unsupportedLegacyFormat])
    }

    func testTechnicalQuickAnswersSectionIsRejected() {
        let result = parse("## Questions\n" + block("Q01") + "## Technical Quick Answers\n### ERP\nSome answer.\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.unsupportedLegacyFormat])
    }

    func testLikelyVariantsIsNotAcceptedAsPossiblePhrasings() {
        let result = parse("## Questions\n" + block("Q01", phrasings: nil, extra: "**Likely variants:** A | B"))
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.unsupportedLegacyFormat])
    }

    func testSpokenAnswerSubsectionIsRejected() {
        let result = parse("## Questions\n### Q01. Title\n**Possible phrasings:** A\n### Spoken answer\nAnswer.\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.unsupportedLegacyFormat])
    }

    func testRetiredFormatDiagnosticIsFatalAndSingular() {
        // Several retired-format markers in one file still produce exactly one diagnostic.
        let result = parse(InterviewPackFixtures.productionShape)
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.unsupportedLegacyFormat])
        XCTAssertTrue(result.errors[0].message.contains("Questions") && result.errors[0].message.contains("Broad Questions"))
    }

    func testSameBytesProduceSameIDs() throws {
        let data = Data(InterviewPackRetrievalFixture.markdown.utf8)
        let a = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)
        let b = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)
        XCTAssertEqual(a.sourceFingerprint, b.sourceFingerprint)
        XCTAssertEqual(a.questions, b.questions)
        XCTAssertEqual(a.broadQuestions, b.broadQuestions)
    }

    // MARK: - Both required section headings (Phase 6B.1)

    func testQuestionsOnlyPackWithNoBroadQuestionsHeadingFails() {
        let result = parse("## Questions\n" + block("Q01"))
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.missingRequiredSection])
        XCTAssertTrue(result.errors[0].message.contains("Broad Questions"))
    }

    func testBroadQuestionsOnlyPackWithNoQuestionsHeadingFails() {
        let result = parse("## Broad Questions\n" + block("B01"))
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.missingRequiredSection])
        XCTAssertTrue(result.errors[0].message.contains("## Questions"))
    }

    func testBothHeadingsMissingReportsBothMissingSections() {
        let result = parse("# Title\n## Core STAR Library\n### STAR 1 - One\nEvidence.\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.missingRequiredSection, .missingRequiredSection])
    }

    func testBothHeadingsPresentWithNoBlocksStillFailsUnderNoContentRule() {
        let result = parse("## Questions\n\n## Broad Questions\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.noQuestions], "both required headings exist, so only the no-content rule fires")
    }

    func testEitherHeadingNeedNotContainABlock() throws {
        let questionsOnly = parse("## Questions\n" + block("Q01") + "## Broad Questions\n")
        XCTAssertEqual(questionsOnly.diagnostics, [])
        XCTAssertEqual(try XCTUnwrap(questionsOnly.pack).broadQuestions, [])

        let broadOnly = parse("## Questions\n## Broad Questions\n" + block("B01"))
        XCTAssertEqual(broadOnly.diagnostics, [])
        XCTAssertEqual(try XCTUnwrap(broadOnly.pack).questions, [])
    }

    // MARK: - Diagnostics

    func testDuplicateIDIsFatal() {
        let q = parse("## Questions\n" + block("Q01") + block("Q1") + "## Broad Questions\n")
        XCTAssertNil(q.pack)
        XCTAssertEqual(codes(q), [.duplicateQuestionID])

        let b = parse("## Questions\n## Broad Questions\n" + block("B01") + "## Broad Questions\n" + block("B01"))
        XCTAssertNil(b.pack)
        XCTAssertEqual(codes(b), [.duplicateQuestionID])
    }

    func testIDInWrongSectionIsFatal() {
        let bInQuestions = parse("## Questions\n" + block("Q01") + block("B01") + "## Broad Questions\n")
        XCTAssertNil(bInQuestions.pack)
        XCTAssertEqual(codes(bInQuestions), [.wrongSectionID])

        let qInBroad = parse("## Questions\n" + block("Q01") + "## Broad Questions\n" + block("Q02"))
        XCTAssertNil(qInBroad.pack)
        XCTAssertEqual(codes(qInBroad), [.wrongSectionID])
    }

    func testMalformedBlockHeadingIsFatal() {
        let result = parse("## Questions\n### Tell me about yourself\n#### Answer\nA.\n## Broad Questions\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.malformedQuestionHeading])
    }

    func testMissingAnswerIsFatal() {
        let missing = parse("## Questions\n" + block("Q01", answer: nil, followUps: "##### Q01.F01. Why?\nBecause.") + "## Broad Questions\n")
        XCTAssertNil(missing.pack)
        XCTAssertEqual(codes(missing), [.missingAnswer])

        let empty = parse("## Questions\n## Broad Questions\n" + block("B01", answer: "---"))
        XCTAssertNil(empty.pack)
        XCTAssertEqual(codes(empty), [.missingAnswer])
    }

    func testFollowUpBelongingToAnotherParentIsFatal() {
        let result = parse("## Questions\n" + block("Q02", followUps: "##### Q03.F01. Why?\nBecause.") + "## Broad Questions\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.malformedFollowUpID])
    }

    func testMalformedOrDuplicateFollowUpIDIsFatal() {
        let malformed = parse("## Questions\n" + block("Q01", followUps: "##### Why did you do that?\nBecause.") + "## Broad Questions\n")
        XCTAssertEqual(codes(malformed), [.malformedFollowUpID])

        let duplicate = parse("## Questions\n" + block("Q01", followUps: "##### Q01.F01. Why?\nA.\n\n##### Q01.F1. How?\nB.") + "## Broad Questions\n")
        XCTAssertNil(duplicate.pack)
        XCTAssertEqual(codes(duplicate), [.malformedFollowUpID])
    }

    func testEmptyFollowUpAnswerWarns() throws {
        let result = parse("## Questions\n" + block("Q01", followUps: "##### Q01.F01. Why?\n\n##### Q01.F02. How?\nLike this.") + "## Broad Questions\n")
        XCTAssertEqual(codes(result), [.emptyFollowUpAnswer])
        XCTAssertEqual(try XCTUnwrap(result.pack).questions[0].followUps.map(\.id), ["Q01.F02"])
    }

    // MARK: - One owner per searchable wording

    func testSameWordingInTwoBlocksIsFatalAcrossAndWithinSections() {
        let cases: [(String, String)] = [
            ("Q01/Q02", "## Questions\n" + block("Q01", phrasings: "SAP?") + block("Q02", phrasings: "SAP?") + "## Broad Questions\n"),
            ("B01/B02", "## Questions\n## Broad Questions\n" + block("B01", phrasings: "Pressure?") + block("B02", phrasings: "Pressure?")),
            ("Q01/B01", "## Questions\n" + block("Q01", phrasings: "Pressure?") + "## Broad Questions\n" + block("B01", phrasings: "Pressure?")),
            ("title vs phrasing", "## Questions\n" + block("Q01", "How do you manage priorities?")
                + "## Broad Questions\n" + block("B01", phrasings: "How do you manage priorities?")),
            ("normalisation", "## Questions\n" + block("Q01", phrasings: "What about SAP?")
                + block("Q02", phrasings: "what ABOUT sap") + "## Broad Questions\n"),
        ]
        for (name, markdown) in cases {
            let result = parse(markdown)
            XCTAssertNil(result.pack, name)
            XCTAssertEqual(codes(result), [.ambiguousSearchWording], name)
        }
    }

    func testRepeatedWordingInsideOneBlockIsDeduplicated() throws {
        let result = parse("## Questions\n" + block("Q01", "SAP experience?", phrasings: "SAP? | sap | SAP experience? | Have you used SAP?") + "## Broad Questions\n")
        XCTAssertEqual(result.diagnostics, [])
        XCTAssertEqual(try XCTUnwrap(result.pack).questions[0].possiblePhrasings, ["SAP?", "SAP experience?", "Have you used SAP?"])
    }

    func testBroadTypeRules() {
        let onQuestion = parse("## Questions\n" + block("Q01", extra: "**Broad type:** Approach") + "## Broad Questions\n")
        XCTAssertEqual(codes(onQuestion), [.malformedMetadata])
        XCTAssertNil(onQuestion.pack?.questions.first?.broadType)

        let invalid = parse("## Questions\n## Broad Questions\n" + block("B01", extra: "**Broad type:** Sometimes"))
        XCTAssertEqual(codes(invalid), [.malformedMetadata])
    }

    func testUnknownSectionsWarn() {
        let unknownSection = parse("## Questions\n" + block("Q01") + "## Technical Notes\n- x\n" + "## Broad Questions\n")
        XCTAssertEqual(codes(unknownSection), [.unrecognisedSection])

        let unknownSubsection = parse("## Questions\n" + block("Q01", extra: "") + "\n#### Notes\nIgnored.\n" + "## Broad Questions\n")
        XCTAssertEqual(codes(unknownSubsection), [.unrecognisedSection])
    }

    func testNoQuestionsIsFatal() {
        let result = parse("## Questions\n\n## Broad Questions\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.noQuestions])
    }

    func testUnresolvedEvidenceLinkWarns() {
        let result = parse("## Questions\n## Broad Questions\n" + block("B01", extra: "**Primary evidence:** STAR 9"))
        XCTAssertEqual(codes(result), [.unresolvedEvidenceLink])
    }
}
