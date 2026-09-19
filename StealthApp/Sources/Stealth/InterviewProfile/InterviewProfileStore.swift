import Foundation
import Combine

/// Observable store for Interview Profiles. Independent of Matrix/Knowledge persistence:
/// saving, activating, or deleting a profile never regenerates matrix.json/knowledge.json
/// and performs no network I/O. Loaded once at startup; switching the active profile
/// updates in-memory state immediately, and the next answer request picks it up — no
/// restart, no Realtime reconnect.
@MainActor
public final class InterviewProfileStore: ObservableObject {
    @Published public private(set) var profiles: [InterviewProfile]
    @Published public private(set) var activeProfileID: UUID?
    @Published public var lastError: String?

    private let persistence: any InterviewProfilePersisting

    public init(persistence: any InterviewProfilePersisting = InterviewProfilePersistence()) {
        self.persistence = persistence
        let result = persistence.loadWithWarning()
        self.profiles = result.document.profiles
        self.activeProfileID = result.document.activeProfileID
        self.lastError = result.warning
        InterviewDiagnostics.logProfilesLoaded(count: result.document.profiles.count, activeID: result.document.activeProfileID?.uuidString ?? "none")
    }

    public var activeProfile: InterviewProfile? {
        guard let activeProfileID else { return nil }
        return profiles.first { $0.id == activeProfileID }
    }

    /// Compact in-memory snapshot for the live answer path. `nil` when no profile is
    /// active — callers must treat that as byte-equivalent to the profile-free path.
    public func runtimeSnapshot() -> ActiveInterviewContext? {
        guard let activeProfile else { return nil }
        return ActiveInterviewContext(profile: activeProfile)
    }

    /// Creates or updates a profile. `boundaryItemIDs` lets the caller pass the current
    /// Matrix's boundary item IDs so a boundary item can never be saved as role emphasis,
    /// even if something upstream of the UI allowed it through.
    ///
    /// Validates and persists the candidate document *before* publishing it: if either
    /// step fails, `profiles`/`activeProfileID` are untouched and the caller's draft is
    /// left as the caller passed it — only `lastError` changes.
    public func save(_ profile: InterviewProfile, boundaryItemIDs: Set<String> = []) {
        let validated: InterviewProfile
        do {
            validated = try profile.validated()
        } catch {
            lastError = (error as? InterviewProfileValidationError)?.message ?? error.localizedDescription
            return
        }

        var updated = validated.normalized(boundaryItemIDs: boundaryItemIDs)
        updated.updatedAt = Date()

        var candidateProfiles = profiles
        if let idx = candidateProfiles.firstIndex(where: { $0.id == updated.id }) {
            candidateProfiles[idx] = updated
        } else {
            candidateProfiles.append(updated)
        }

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: activeProfileID, profiles: candidateProfiles),
            failureContext: "save interview profile"
        ) else { return }

        profiles = candidateProfiles
        lastError = nil
    }

    /// `nil` clears the active profile. An ID that doesn't resolve to a stored profile is
    /// ignored (no-op) rather than allowed to corrupt state. Persists the candidate active
    /// ID before publishing it — on failure the previous active profile stays active.
    public func activate(_ id: UUID?) {
        if let id, !profiles.contains(where: { $0.id == id }) { return }

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: id, profiles: profiles),
            failureContext: "activate interview profile"
        ) else { return }

        activeProfileID = id
        lastError = nil
        InterviewDiagnostics.logProfileActivated(id: id?.uuidString ?? "none")
    }

    /// Persists the candidate document (profile removed, active ID cleared only if it was
    /// the deleted profile) before publishing it — on failure both the profile and the
    /// active ID stay exactly as they were.
    public func delete(_ id: UUID) {
        var candidateProfiles = profiles
        candidateProfiles.removeAll { $0.id == id }
        let candidateActiveID = activeProfileID == id ? nil : activeProfileID

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: candidateActiveID, profiles: candidateProfiles),
            failureContext: "delete interview profile"
        ) else { return }

        profiles = candidateProfiles
        activeProfileID = candidateActiveID
        lastError = nil
    }

    /// Persists `doc`, recording a nonfatal `lastError` and returning `false` on failure so
    /// the caller can leave in-memory state untouched.
    private func persistOrRecordFailure(_ doc: InterviewProfileDocument, failureContext: String) -> Bool {
        do {
            try persistence.save(doc)
            return true
        } catch {
            lastError = "Failed to \(failureContext): \(error.localizedDescription)"
            return false
        }
    }
}
