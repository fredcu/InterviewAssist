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
    /// left as the caller passed it — only `lastError` changes. Returns whether the save
    /// took effect, so the UI can decide whether it's safe to refresh its draft.
    @discardableResult
    public func save(_ profile: InterviewProfile, boundaryItemIDs: Set<String> = []) -> Bool {
        guard let updated = validatedCandidate(for: profile, boundaryItemIDs: boundaryItemIDs) else { return false }
        let candidateProfiles = mergedProfiles(replacing: updated)

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: activeProfileID, profiles: candidateProfiles),
            failureContext: "save interview profile"
        ) else { return false }

        profiles = candidateProfiles
        lastError = nil
        return true
    }

    /// `nil` clears the active profile. An ID that doesn't resolve to a stored profile is
    /// ignored (no-op, returns `false`) rather than allowed to corrupt state. Persists the
    /// candidate active ID before publishing it — on failure the previous active profile
    /// stays active.
    @discardableResult
    public func activate(_ id: UUID?) -> Bool {
        if let id, !profiles.contains(where: { $0.id == id }) { return false }

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: id, profiles: profiles),
            failureContext: "activate interview profile"
        ) else { return false }

        activeProfileID = id
        lastError = nil
        InterviewDiagnostics.logProfileActivated(id: id?.uuidString ?? "none")
        return true
    }

    /// Persists the candidate document (profile removed, active ID cleared only if it was
    /// the deleted profile) before publishing it — on failure both the profile and the
    /// active ID stay exactly as they were.
    @discardableResult
    public func delete(_ id: UUID) -> Bool {
        var candidateProfiles = profiles
        candidateProfiles.removeAll { $0.id == id }
        let candidateActiveID = activeProfileID == id ? nil : activeProfileID

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: candidateActiveID, profiles: candidateProfiles),
            failureContext: "delete interview profile"
        ) else { return false }

        profiles = candidateProfiles
        activeProfileID = candidateActiveID
        lastError = nil
        return true
    }

    /// Validates, normalizes, and persists `profile` as the active profile in a single
    /// document-level write — profile content and active selection either both take effect
    /// or neither does. A failed save is therefore never followed by an activation: on any
    /// failure `profiles`/`activeProfileID` are untouched and no second write is attempted.
    @discardableResult
    public func saveAndActivate(_ profile: InterviewProfile, boundaryItemIDs: Set<String> = []) -> Bool {
        guard let updated = validatedCandidate(for: profile, boundaryItemIDs: boundaryItemIDs) else { return false }
        let candidateProfiles = mergedProfiles(replacing: updated)

        guard persistOrRecordFailure(
            InterviewProfileDocument(activeProfileID: updated.id, profiles: candidateProfiles),
            failureContext: "save and activate interview profile"
        ) else { return false }

        profiles = candidateProfiles
        activeProfileID = updated.id
        lastError = nil
        return true
    }

    /// Validates and normalizes `profile`, recording a nonfatal `lastError` and returning
    /// `nil` on a validation failure.
    private func validatedCandidate(for profile: InterviewProfile, boundaryItemIDs: Set<String>) -> InterviewProfile? {
        do {
            var updated = try profile.validated().normalized(boundaryItemIDs: boundaryItemIDs)
            updated.updatedAt = Date()
            return updated
        } catch {
            lastError = (error as? InterviewProfileValidationError)?.message ?? error.localizedDescription
            return nil
        }
    }

    /// `profiles` with `updated` replacing the existing entry with the same ID, or appended
    /// if it's new.
    private func mergedProfiles(replacing updated: InterviewProfile) -> [InterviewProfile] {
        var candidateProfiles = profiles
        if let idx = candidateProfiles.firstIndex(where: { $0.id == updated.id }) {
            candidateProfiles[idx] = updated
        } else {
            candidateProfiles.append(updated)
        }
        return candidateProfiles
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
