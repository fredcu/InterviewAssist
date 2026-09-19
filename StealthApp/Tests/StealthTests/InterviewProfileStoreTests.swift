import XCTest
@testable import Stealth

/// Wraps a real `InterviewProfilePersistence` but can be told to fail `save(_:)` on
/// demand, so store-level rollback behavior can be tested without touching real disk
/// failure modes.
private final class FailableInterviewProfilePersistence: InterviewProfilePersisting {
    private let wrapped: InterviewProfilePersistence
    var shouldFailSave = false

    init(baseDirectory: URL) {
        wrapped = InterviewProfilePersistence(baseDirectory: baseDirectory)
    }

    func loadWithWarning() -> InterviewProfileLoadResult {
        wrapped.loadWithWarning()
    }

    func save(_ document: InterviewProfileDocument) throws {
        guard !shouldFailSave else {
            struct InjectedFailure: Error {}
            throw InjectedFailure()
        }
        try wrapped.save(document)
    }
}

@MainActor
final class InterviewProfileStoreTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    private func makeStore() throws -> InterviewProfileStore {
        InterviewProfileStore(persistence: InterviewProfilePersistence(baseDirectory: try makeTempDirectory()))
    }

    private func makeFailableStore() throws -> (InterviewProfileStore, FailableInterviewProfilePersistence) {
        let persistence = FailableInterviewProfilePersistence(baseDirectory: try makeTempDirectory())
        return (InterviewProfileStore(persistence: persistence), persistence)
    }

    func testSaveThenActivateChangesRuntimeSnapshotImmediately() throws {
        let store = try makeStore()
        XCTAssertNil(store.runtimeSnapshot())

        let profile = InterviewProfile(name: "Warehouse Role", company: "Acme", roleTitle: "Warehouse Manager")
        store.save(profile)
        XCTAssertNil(store.runtimeSnapshot(), "Saving must not implicitly activate")

        store.activate(profile.id)
        let snapshot = try XCTUnwrap(store.runtimeSnapshot())
        XCTAssertEqual(snapshot.profileID, profile.id)
        XCTAssertEqual(snapshot.company, "Acme")
    }

    func testRuntimeSnapshotNeverContainsFullJobDescription() throws {
        let store = try makeStore()
        var profile = InterviewProfile(name: "Role")
        profile.fullJobDescription = "SECRET_JD_MARKER_TEXT that must never leak into the runtime snapshot"
        store.save(profile)
        store.activate(profile.id)

        let mirror = Mirror(reflecting: try XCTUnwrap(store.runtimeSnapshot()))
        for child in mirror.children {
            if let stringValue = child.value as? String {
                XCTAssertFalse(stringValue.contains("SECRET_JD_MARKER_TEXT"))
            }
        }
    }

    func testActivatingUnknownIDIsANoOp() throws {
        let store = try makeStore()
        store.activate(UUID())
        XCTAssertNil(store.activeProfileID)
    }

    func testDeletingActiveProfileClearsActive() throws {
        let store = try makeStore()
        let profile = InterviewProfile(name: "Role")
        store.save(profile)
        store.activate(profile.id)
        XCTAssertEqual(store.activeProfileID, profile.id)

        store.delete(profile.id)
        XCTAssertNil(store.activeProfileID)
        XCTAssertTrue(store.profiles.isEmpty)
    }

    func testSwitchingActiveProfileUpdatesSnapshotImmediately() throws {
        let store = try makeStore()
        let profileA = InterviewProfile(name: "A", roleTitle: "Warehouse Manager")
        let profileB = InterviewProfile(name: "B", roleTitle: "Planning Analyst")
        store.save(profileA)
        store.save(profileB)

        store.activate(profileA.id)
        XCTAssertEqual(store.runtimeSnapshot()?.roleTitle, "Warehouse Manager")

        store.activate(profileB.id)
        XCTAssertEqual(store.runtimeSnapshot()?.roleTitle, "Planning Analyst")

        store.activate(nil)
        XCTAssertNil(store.runtimeSnapshot())
    }

    func testSaveNormalizesFocusSupportConflictAndExcludesBoundaryItems() throws {
        let store = try makeStore()
        var profile = InterviewProfile(name: "Role")
        profile.focusItemIDs = ["warehouse.wms", "boundaries.systems"]
        profile.supportingItemIDs = ["warehouse.wms", "erp.systems.core"]

        store.save(profile, boundaryItemIDs: ["boundaries.systems"])

        let saved = try XCTUnwrap(store.profiles.first)
        XCTAssertEqual(saved.focusItemIDs, ["warehouse.wms"])
        XCTAssertFalse(saved.focusItemIDs.contains("boundaries.systems"), "Boundary items must never be role emphasis")
        XCTAssertEqual(saved.supportingItemIDs, ["erp.systems.core"], "warehouse.wms is already Focus — Focus wins over Support")
    }

    // MARK: - Validation rejects invalid drafts without touching prior state

    func testSaveRejectsOverLimitProfileAndKeepsPreviousProfiles() throws {
        let store = try makeStore()
        store.save(InterviewProfile(name: "Good Profile"))
        XCTAssertEqual(store.profiles.count, 1)

        let tooLong = InterviewProfile(name: String(repeating: "a", count: InterviewProfile.maxNameLength + 1))
        store.save(tooLong)

        XCTAssertEqual(store.profiles.count, 1, "An invalid draft must not be persisted")
        XCTAssertEqual(store.profiles.first?.name, "Good Profile")
        XCTAssertNotNil(store.lastError)
    }

    // MARK: - Persistence-failure rollback: save/activate/delete

    func testSaveFailureLeavesPreviousProfilesUnchanged() throws {
        let (store, persistence) = try makeFailableStore()
        store.save(InterviewProfile(name: "A"))
        XCTAssertEqual(store.profiles.count, 1)

        persistence.shouldFailSave = true
        store.save(InterviewProfile(name: "B"))

        XCTAssertEqual(store.profiles.count, 1, "A failed save must not change in-memory profiles")
        XCTAssertEqual(store.profiles.first?.name, "A")
        XCTAssertNotNil(store.lastError)
    }

    func testActivateFailureKeepsPreviousActiveProfile() throws {
        let (store, persistence) = try makeFailableStore()
        let profileA = InterviewProfile(name: "A")
        let profileB = InterviewProfile(name: "B")
        store.save(profileA)
        store.save(profileB)
        store.activate(profileA.id)
        XCTAssertEqual(store.activeProfileID, profileA.id)

        persistence.shouldFailSave = true
        store.activate(profileB.id)

        XCTAssertEqual(store.activeProfileID, profileA.id, "A failed activation must keep the previous active profile")
        XCTAssertNotNil(store.lastError)
    }

    func testDeleteFailureKeepsProfileAndActiveID() throws {
        let (store, persistence) = try makeFailableStore()
        let profile = InterviewProfile(name: "A")
        store.save(profile)
        store.activate(profile.id)

        persistence.shouldFailSave = true
        store.delete(profile.id)

        XCTAssertEqual(store.profiles.count, 1, "A failed delete must not remove the profile from memory")
        XCTAssertEqual(store.activeProfileID, profile.id, "A failed delete of the active profile must not clear activeProfileID")
        XCTAssertNotNil(store.lastError)
    }
}
