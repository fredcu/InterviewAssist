import Foundation
import Combine

public enum InterviewPackStoreError: Error, Equatable, LocalizedError {
    /// The Markdown had fatal diagnostics; nothing was stored. Carries all diagnostics.
    case parseFailed([InterviewPackDiagnostic])
    case packNotFound(UUID)

    public var errorDescription: String? {
        switch self {
        case .parseFailed(let diagnostics):
            let errors = diagnostics.filter { $0.severity == .error }.map(\.message)
            return "Interview pack could not be imported: " + errors.joined(separator: " ")
        case .packNotFound:
            return "Interview pack not found."
        }
    }
}

/// Observable store for imported Interview Packs used by the Active Interview UI and live
/// Pack-First answer path. Every mutation persists first and publishes only on success,
/// so a failed write leaves in-memory state unchanged. Never reads or writes
/// Matrix/Knowledge/Profile files, and never modifies the user's original Markdown.
@MainActor
public final class InterviewPackStore: ObservableObject {
    /// Always in `recentOrder`.
    @Published public private(set) var packs: [InterviewPack]
    @Published public private(set) var activePackID: UUID?
    /// Nonfatal problems found while loading from disk.
    @Published public private(set) var loadWarnings: [String]

    private let persistence: InterviewPackPersistence
    private let now: () -> Date

    public init(persistence: InterviewPackPersistence = InterviewPackPersistence(), now: @escaping () -> Date = Date.init) {
        self.persistence = persistence
        self.now = now
        let result = persistence.load()
        self.packs = result.packs
        self.activePackID = result.activePackID
        self.loadWarnings = result.warnings
    }

    /// Newest `importedAt` first; ties broken by pack ID so the order is total.
    public nonisolated static func recentOrder(_ a: InterviewPack, _ b: InterviewPack) -> Bool {
        a.importedAt != b.importedAt ? a.importedAt > b.importedAt : a.id.uuidString < b.id.uuidString
    }

    public func activePack() -> InterviewPack? {
        guard let activePackID else { return nil }
        return packs.first { $0.id == activePackID }
    }

    public func recentPacks() -> [InterviewPack] {
        packs
    }

    /// Parses `url`, copies its bytes into managed storage, and makes the pack available.
    /// Does not activate it. Returns the parse result so callers can show warnings.
    @discardableResult
    public func importMarkdown(url: URL) throws -> InterviewPackParseResult {
        let (result, pack, source) = try compile(url: url, packID: UUID())
        try persistence.write(pack, source: source)
        publish(pack)
        DebugLog.log("PACK imported id=\(pack.id.uuidString) questions=\(pack.questions.count) broad=\(pack.broadQuestions.count) warnings=\(result.warnings.count)")
        return result
    }

    /// Recompiles `packID` from new Markdown, keeping its identity (and active state).
    @discardableResult
    public func replace(packID: UUID, with url: URL) throws -> InterviewPackParseResult {
        guard packs.contains(where: { $0.id == packID }) else { throw InterviewPackStoreError.packNotFound(packID) }
        let (result, pack, source) = try compile(url: url, packID: packID)
        try persistence.write(pack, source: source)
        publish(pack)
        DebugLog.log("PACK replaced id=\(pack.id.uuidString) questions=\(pack.questions.count) broad=\(pack.broadQuestions.count) warnings=\(result.warnings.count)")
        return result
    }

    public func activate(packID: UUID) throws {
        guard packs.contains(where: { $0.id == packID }) else { throw InterviewPackStoreError.packNotFound(packID) }
        try persistence.saveIndex(InterviewPackIndex(activePackID: packID))
        activePackID = packID
        DebugLog.log("PACK activated id=\(packID.uuidString)")
    }

    public func deactivate() throws {
        try persistence.saveIndex(InterviewPackIndex(activePackID: nil))
        activePackID = nil
        DebugLog.log("PACK activated id=none")
    }

    /// Deactivates first if `packID` is active, so a failed delete never leaves the active
    /// selection pointing at a half-removed pack.
    public func delete(packID: UUID) throws {
        guard packs.contains(where: { $0.id == packID }) else { throw InterviewPackStoreError.packNotFound(packID) }
        if activePackID == packID { try deactivate() }
        try persistence.remove(packID)
        packs.removeAll { $0.id == packID }
    }

    private func compile(url: URL, packID: UUID) throws -> (InterviewPackParseResult, InterviewPack, Data) {
        let source = try Data(contentsOf: url)
        // Whole seconds so the ISO-8601 round trip is exact and recentOrder survives reloads.
        let importedAt = Date(timeIntervalSince1970: now().timeIntervalSince1970.rounded(.down))
        let result = InterviewPackParser.parse(source, sourceFileName: url.lastPathComponent, packID: packID, importedAt: importedAt)
        guard let pack = result.pack else { throw InterviewPackStoreError.parseFailed(result.diagnostics) }
        return (result, pack, source)
    }

    private func publish(_ pack: InterviewPack) {
        var updated = packs.filter { $0.id != pack.id }
        updated.append(pack)
        packs = updated.sorted(by: Self.recentOrder)
    }
}
