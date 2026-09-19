import XCTest
@testable import Stealth

final class InterviewProfileValidationTests: XCTestCase {
    func testValidProfileTrimsWhitespaceAndPasses() throws {
        var profile = InterviewProfile(name: "  Monday Role  ", company: " Acme ", roleTitle: " Manager ")
        profile.interviewNotes = "  Panel notes.  "
        let validated = try profile.validated()
        XCTAssertEqual(validated.name, "Monday Role")
        XCTAssertEqual(validated.company, "Acme")
        XCTAssertEqual(validated.roleTitle, "Manager")
        XCTAssertEqual(validated.interviewNotes, "Panel notes.")
    }

    func testNameOverLimitThrows() {
        let profile = InterviewProfile(name: String(repeating: "a", count: InterviewProfile.maxNameLength + 1))
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .nameTooLong)
        }
    }

    func testCompanyOverLimitThrows() {
        let profile = InterviewProfile(name: "Role", company: String(repeating: "a", count: InterviewProfile.maxCompanyLength + 1))
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .companyTooLong)
        }
    }

    func testRoleTitleOverLimitThrows() {
        let profile = InterviewProfile(name: "Role", roleTitle: String(repeating: "a", count: InterviewProfile.maxRoleTitleLength + 1))
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .roleTitleTooLong)
        }
    }

    func testJobDescriptionOverLimitThrowsAndIsNotTruncated() {
        var profile = InterviewProfile(name: "Role")
        profile.fullJobDescription = String(repeating: "a", count: InterviewProfile.maxJobDescriptionLength + 1)
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .jobDescriptionTooLong)
        }
    }

    func testTooManyRoleContextLinesThrows() {
        var profile = InterviewProfile(name: "Role")
        profile.roleContextLines = (0...InterviewProfile.maxRoleContextLines).map { "Line \($0)" }
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .tooManyRoleContextLines)
        }
    }

    func testOverlongRoleContextLineThrows() {
        var profile = InterviewProfile(name: "Role")
        profile.roleContextLines = [String(repeating: "a", count: InterviewProfile.maxRoleContextLineLength + 1)]
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .roleContextLineTooLong)
        }
    }

    func testInterviewNotesOverLimitThrows() {
        var profile = InterviewProfile(name: "Role")
        profile.interviewNotes = String(repeating: "a", count: InterviewProfile.maxInterviewNotesLength + 1)
        XCTAssertThrowsError(try profile.validated()) { error in
            XCTAssertEqual(error as? InterviewProfileValidationError, .interviewNotesTooLong)
        }
    }
}
