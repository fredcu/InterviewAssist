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

    private func block(_ id: String, _ title: String = "Question", phrasings: String? = nil, extra: String = "",
                       answer: String? = "Answer.", followUps: String = "") -> String {
        var lines = ["### \(id). \(title)"]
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
                                                                answer: "First paragraph.\n\nSecond paragraph.\n\n---")).pack)
        XCTAssertEqual(pack.questions[0].answer, "First paragraph.\n\nSecond paragraph.")
    }

    func testFollowUpIDsAreNormalisedAndKeepAuthorNumbers() throws {
        let result = parse("## Questions\n" + block("Q2", followUps: "##### Q2.F1. First?\nOne.\n\n##### Q02.F03. Third?\nThree."))
        let q02 = try XCTUnwrap(result.pack?.questions.first)
        XCTAssertEqual(q02.id, "Q02")
        XCTAssertEqual(q02.followUps.map(\.id), ["Q02.F01", "Q02.F03"])
        XCTAssertEqual(result.diagnostics, [])
    }

    func testMissingOptionalFieldsAreAllowed() {
        let result = parse("## Broad Questions\n" + block("B01"))
        XCTAssertEqual(result.diagnostics, [])
        XCTAssertNil(result.pack?.broadQuestions.first?.broadType)
        XCTAssertEqual(result.pack?.broadQuestions.first?.possiblePhrasings, [])
    }

    func testTwoSectionFormatIsNotFlaggedLegacy() {
        XCTAssertFalse(codes(parse(InterviewPackRetrievalFixture.markdown)).contains(.legacyFormat))
    }

    func testSameBytesProduceSameIDs() throws {
        let data = Data(InterviewPackRetrievalFixture.markdown.utf8)
        let a = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)
        let b = try XCTUnwrap(InterviewPackParser.parse(data, sourceFileName: "x.md").pack)
        XCTAssertEqual(a.sourceFingerprint, b.sourceFingerprint)
        XCTAssertEqual(a.questions, b.questions)
        XCTAssertEqual(a.broadQuestions, b.broadQuestions)
    }

    // MARK: - Diagnostics

    func testDuplicateIDIsFatal() {
        let q = parse("## Questions\n" + block("Q01") + block("Q1"))
        XCTAssertNil(q.pack)
        XCTAssertEqual(codes(q), [.duplicateQuestionID])

        let b = parse("## Broad Questions\n" + block("B01") + "## Broad Questions\n" + block("B01"))
        XCTAssertNil(b.pack)
        XCTAssertEqual(codes(b), [.duplicateQuestionID])
    }

    func testIDInWrongSectionIsFatal() {
        let bInQuestions = parse("## Questions\n" + block("Q01") + block("B01"))
        XCTAssertNil(bInQuestions.pack)
        XCTAssertEqual(codes(bInQuestions), [.wrongSectionID])

        let qInBroad = parse("## Questions\n" + block("Q01") + "## Broad Questions\n" + block("Q02"))
        XCTAssertNil(qInBroad.pack)
        XCTAssertEqual(codes(qInBroad), [.wrongSectionID])
    }

    func testMalformedBlockHeadingIsFatal() {
        let result = parse("## Questions\n### Tell me about yourself\n#### Answer\nA.\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.malformedQuestionHeading])
    }

    func testMissingAnswerIsFatal() {
        let missing = parse("## Questions\n" + block("Q01", answer: nil, followUps: "##### Q01.F01. Why?\nBecause."))
        XCTAssertNil(missing.pack)
        XCTAssertEqual(codes(missing), [.missingAnswer])

        let empty = parse("## Broad Questions\n" + block("B01", answer: "---"))
        XCTAssertNil(empty.pack)
        XCTAssertEqual(codes(empty), [.missingAnswer])
    }

    func testFollowUpBelongingToAnotherParentIsFatal() {
        let result = parse("## Questions\n" + block("Q02", followUps: "##### Q03.F01. Why?\nBecause."))
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.malformedFollowUpID])
    }

    func testMalformedOrDuplicateFollowUpIDIsFatal() {
        let malformed = parse("## Questions\n" + block("Q01", followUps: "##### Why did you do that?\nBecause."))
        XCTAssertEqual(codes(malformed), [.malformedFollowUpID])

        let duplicate = parse("## Questions\n" + block("Q01", followUps: "##### Q01.F01. Why?\nA.\n\n##### Q01.F1. How?\nB."))
        XCTAssertNil(duplicate.pack)
        XCTAssertEqual(codes(duplicate), [.malformedFollowUpID])
    }

    func testEmptyFollowUpAnswerWarns() throws {
        let result = parse("## Questions\n" + block("Q01", followUps: "##### Q01.F01. Why?\n\n##### Q01.F02. How?\nLike this."))
        XCTAssertEqual(codes(result), [.emptyFollowUpAnswer])
        XCTAssertEqual(try XCTUnwrap(result.pack).questions[0].followUps.map(\.id), ["Q01.F02"])
    }

    func testDuplicatePossiblePhrasingInOneSectionWarns() {
        let sameSection = parse("## Questions\n" + block("Q01", "First", phrasings: "SAP?") + block("Q02", "Second", phrasings: "sap"))
        XCTAssertNotNil(sameSection.pack)
        XCTAssertEqual(codes(sameSection), [.duplicatePossiblePhrasing])

        let acrossSections = parse("## Questions\n" + block("Q01", "First", phrasings: "Pressure?")
                                   + "## Broad Questions\n" + block("B01", "Second", phrasings: "Pressure?"))
        XCTAssertEqual(codes(acrossSections), [], "each section is searched on its own")
    }

    func testBroadTypeRules() {
        let onQuestion = parse("## Questions\n" + block("Q01", extra: "**Broad type:** Approach"))
        XCTAssertEqual(codes(onQuestion), [.malformedMetadata])
        XCTAssertNil(onQuestion.pack?.questions.first?.broadType)

        let invalid = parse("## Broad Questions\n" + block("B01", extra: "**Broad type:** Sometimes"))
        XCTAssertEqual(codes(invalid), [.malformedMetadata])
    }

    func testUnknownSectionsWarn() {
        let unknownSection = parse("## Questions\n" + block("Q01") + "## Technical Notes\n- x\n")
        XCTAssertEqual(codes(unknownSection), [.unrecognisedSection])

        let unknownSubsection = parse("## Questions\n" + block("Q01", extra: "") + "\n#### Notes\nIgnored.\n")
        XCTAssertEqual(codes(unknownSubsection), [.unrecognisedSection])
    }

    func testNoQuestionsIsFatal() {
        let result = parse("# Title\n## Core STAR Library\n### STAR 1 - One\nEvidence.\n")
        XCTAssertNil(result.pack)
        XCTAssertEqual(codes(result), [.noQuestions])
    }

    func testUnresolvedEvidenceLinkWarns() {
        let result = parse("## Broad Questions\n" + block("B01", extra: "**Primary evidence:** STAR 9"))
        XCTAssertEqual(codes(result), [.unresolvedEvidenceLink])
    }
}
