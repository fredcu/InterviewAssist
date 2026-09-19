import XCTest
@testable import Stealth

final class InterviewProfilePersistenceTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    func testMissingFileLoadsSafelyAsEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)

        let doc = persistence.load()

        XCTAssertTrue(doc.profiles.isEmpty)
        XCTAssertNil(doc.activeProfileID)
        XCTAssertEqual(doc.schemaVersion, InterviewProfileDocument.currentSchemaVersion)
    }

    func testRoundTripPreservesProfiles() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)

        let profile = InterviewProfile(name: "Monday - Warehouse Manager", company: "Acme", roleTitle: "Warehouse Manager")
        let doc = InterviewProfileDocument(activeProfileID: profile.id, profiles: [profile])
        try persistence.save(doc)

        let reloaded = persistence.load()
        XCTAssertEqual(reloaded.profiles.count, 1)
        XCTAssertEqual(reloaded.profiles.first?.name, "Monday - Warehouse Manager")
        XCTAssertEqual(reloaded.activeProfileID, profile.id)
    }

    func testUnsupportedSchemaVersionRejectedSafely() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        let fileURL = dir.appendingPathComponent("interview-profiles.json")

        let badDoc: [String: Any] = ["schemaVersion": 999, "profiles": []]
        let data = try JSONSerialization.data(withJSONObject: badDoc)
        try data.write(to: fileURL)

        let loaded = persistence.load()
        XCTAssertTrue(loaded.profiles.isEmpty)
    }

    func testDuplicateProfileIDsRejectedSafely() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        let fileURL = dir.appendingPathComponent("interview-profiles.json")

        let sharedID = UUID()
        let profile1 = InterviewProfile(id: sharedID, name: "A")
        let profile2 = InterviewProfile(id: sharedID, name: "B")
        // Bypass the store (which would never produce duplicates) to simulate a
        // hand-corrupted file on disk.
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let doc = InterviewProfileDocument(profiles: [profile1, profile2])
        try encoder.encode(doc).write(to: fileURL)

        let loaded = persistence.load()
        XCTAssertTrue(loaded.profiles.isEmpty, "A file with duplicate IDs must be rejected wholesale, not partially trusted")
    }

    func testInvalidActiveIDNormalizesToNilSafely() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)

        let profile = InterviewProfile(name: "Only Profile")
        let doc = InterviewProfileDocument(activeProfileID: UUID(), profiles: [profile])
        try persistence.save(doc)

        let loaded = persistence.load()
        XCTAssertEqual(loaded.profiles.count, 1)
        XCTAssertNil(loaded.activeProfileID)
    }

    func testMalformedJSONDoesNotThrowOrCrash() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        let fileURL = dir.appendingPathComponent("interview-profiles.json")
        try Data("{ not valid json".utf8).write(to: fileURL)

        let loaded = persistence.load()
        XCTAssertTrue(loaded.profiles.isEmpty)
    }

    // MARK: - Persisted profiles are still validated on load (hand-edited/older files)

    func testOverlongNamePersistedProfileFailsSafelyToEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "Ok")
        profile.name = String(repeating: "a", count: InterviewProfile.maxNameLength + 1)
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let result = persistence.loadWithWarning()
        XCTAssertTrue(result.document.profiles.isEmpty)
        XCTAssertNotNil(result.warning)
    }

    func testOverlongJobDescriptionPersistedProfileFailsSafelyToEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "Ok")
        profile.fullJobDescription = String(repeating: "a", count: InterviewProfile.maxJobDescriptionLength + 1)
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let result = persistence.loadWithWarning()
        XCTAssertTrue(result.document.profiles.isEmpty)
        XCTAssertNotNil(result.warning)
    }

    func testOverlongInterviewNotesPersistedProfileFailsSafelyToEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "Ok")
        profile.interviewNotes = String(repeating: "a", count: InterviewProfile.maxInterviewNotesLength + 1)
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let result = persistence.loadWithWarning()
        XCTAssertTrue(result.document.profiles.isEmpty)
        XCTAssertNotNil(result.warning)
    }

    func testTooManyRoleContextLinesPersistedProfileFailsSafelyToEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "Ok")
        profile.roleContextLines = (0...InterviewProfile.maxRoleContextLines).map { "Line \($0)" }
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let result = persistence.loadWithWarning()
        XCTAssertTrue(result.document.profiles.isEmpty)
        XCTAssertNotNil(result.warning)
    }

    func testOverlongRoleContextLinePersistedProfileFailsSafelyToEmptyDocument() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "Ok")
        profile.roleContextLines = [String(repeating: "a", count: InterviewProfile.maxRoleContextLineLength + 1)]
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let result = persistence.loadWithWarning()
        XCTAssertTrue(result.document.profiles.isEmpty)
        XCTAssertNotNil(result.warning)
    }

    func testValidPersistedProfileIsWhitespaceNormalizedOnLoad() throws {
        let dir = try makeTempDirectory()
        let persistence = InterviewProfilePersistence(baseDirectory: dir)
        var profile = InterviewProfile(name: "  Role  ", company: " Acme ", roleTitle: " Manager ")
        profile.interviewNotes = "  Notes.  "
        try persistence.save(InterviewProfileDocument(profiles: [profile]))

        let loaded = persistence.load()
        XCTAssertEqual(loaded.profiles.first?.name, "Role")
        XCTAssertEqual(loaded.profiles.first?.company, "Acme")
        XCTAssertEqual(loaded.profiles.first?.roleTitle, "Manager")
        XCTAssertEqual(loaded.profiles.first?.interviewNotes, "Notes.")
    }
}
