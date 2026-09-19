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

    private let persistence: InterviewProfilePersistence

    public init(persistence: InterviewProfilePersistence = InterviewProfilePersistence()) {
        self.persistence = persistence
        let doc = persistence.load()
        self.profiles = doc.profiles
        self.activeProfileID = doc.activeProfileID
        InterviewDiagnostics.logProfilesLoaded(count: doc.profiles.count, activeID: doc.activeProfileID?.uuidString ?? "none")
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
    public func save(_ profile: InterviewProfile, boundaryItemIDs: Set<String> = []) {
        var updated = profile.normalized(boundaryItemIDs: boundaryItemIDs)
        updated.updatedAt = Date()
        if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[idx] = updated
        } else {
            profiles.append(updated)
        }
        persist()
    }

    /// `nil` clears the active profile. An ID that doesn't resolve to a stored profile is
    /// ignored (no-op) rather than allowed to corrupt state.
    public func activate(_ id: UUID?) {
        if let id, !profiles.contains(where: { $0.id == id }) { return }
        activeProfileID = id
        persist()
        InterviewDiagnostics.logProfileActivated(id: id?.uuidString ?? "none")
    }

    public func delete(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        if activeProfileID == id {
            activeProfileID = nil
        }
        persist()
    }

    private func persist() {
        let doc = InterviewProfileDocument(activeProfileID: activeProfileID, profiles: profiles)
        do {
            try persistence.save(doc)
            lastError = nil
        } catch {
            lastError = "Failed to save interview profiles: \(error.localizedDescription)"
        }
    }
}
