import Foundation

/// Store-level metadata: only the active selection. Packs themselves are discovered from
/// their `<UUID>/pack.json` directories, so the index can never disagree with what exists.
public struct InterviewPackIndex: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var activePackID: UUID?

    public init(activePackID: UUID?) {
        self.schemaVersion = Self.currentSchemaVersion
        self.activePackID = activePackID
    }
}

public struct InterviewPackLoadResult: Sendable {
    /// In `InterviewPackStore.recentOrder`.
    public let packs: [InterviewPack]
    public let activePackID: UUID?
    /// Nonfatal problems (skipped packs, cleared active selection) for the UI to surface.
    public let warnings: [String]
}

/// Reads/writes Interview Packs under
/// `~/Library/Application Support/InterviewAssist/InterviewPacks/`:
///
///     index.json          active selection
///     <UUID>/source.md    exact imported Markdown bytes
///     <UUID>/pack.json    compiled InterviewPack
///
/// Independent of Matrix/Knowledge/Profile persistence. Each pack directory is staged
/// complete and then moved/swapped into place, so `source.md` and `pack.json` always
/// match. Never throws on load: an unreadable pack, or one whose `source.md` is missing or
/// no longer matches `sourceFingerprint`, is skipped and a malformed index
/// clears the active selection, so bad files can never stop the app launching.
public final class InterviewPackPersistence: Sendable {
    public let rootURL: URL

    public init(baseDirectory: URL? = nil) {
        if let baseDirectory {
            self.rootURL = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.rootURL = appSupport.appendingPathComponent("InterviewAssist/InterviewPacks", isDirectory: true)
        }
    }

    public func packDirectory(for id: UUID) -> URL {
        rootURL.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    public func sourceURL(for id: UUID) -> URL {
        packDirectory(for: id).appendingPathComponent("source.md")
    }

    private var indexURL: URL { rootURL.appendingPathComponent("index.json") }

    public func load() -> InterviewPackLoadResult {
        let fm = FileManager.default
        var warnings: [String] = []
        var packs: [InterviewPack] = []

        let entries = (try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil)) ?? []
        for entry in entries {
            guard let dirID = UUID(uuidString: entry.lastPathComponent) else { continue }
            let packURL = entry.appendingPathComponent("pack.json")
            guard let data = try? Data(contentsOf: packURL),
                  var pack = try? Self.decoder.decode(InterviewPack.self, from: data),
                  pack.id == dirID else {
                DebugLog.log("PACK load_failed id=\(dirID.uuidString)")
                warnings.append("An interview pack could not be loaded. Re-import its Markdown.")
                continue
            }
            // pack.json is only trusted while it was compiled from the managed source.md as it is now.
            guard let source = try? Data(contentsOf: entry.appendingPathComponent("source.md")),
                  InterviewPackParser.fingerprint(of: source) == pack.sourceFingerprint else {
                DebugLog.log("PACK integrity_failed id=\(dirID.uuidString)")
                warnings.append("Interview pack \"\(pack.title)\" could not be loaded because its saved Markdown is missing or changed. Re-import it.")
                continue
            }
            // A persisted `.legacy` pack, or one whose format was never recorded and can no
            // longer be reparsed by the current strict parser, uses the retired pre-two-section
            // format: skip it (never Ready, never active) without touching its files on disk.
            if pack.sourceFormat == .legacy {
                DebugLog.log("PACK legacy_retired id=\(dirID.uuidString)")
                warnings.append("Interview pack \"\(pack.title)\" uses the retired legacy Markdown format. Re-generate it with the current template (`## Questions` / `## Broad Questions`) and re-import it.")
                continue
            }
            if pack.sourceFormat == nil {
                guard let parsed = InterviewPackParser.parse(
                    source, sourceFileName: pack.sourceFileName,
                    packID: pack.id, importedAt: pack.importedAt
                ).pack else {
                    DebugLog.log("PACK legacy_retired id=\(dirID.uuidString)")
                    warnings.append("Interview pack \"\(pack.title)\" uses the retired legacy Markdown format. Re-generate it with the current template (`## Questions` / `## Broad Questions`) and re-import it.")
                    continue
                }
                pack.sourceFormat = parsed.sourceFormat
                pack.importWarnings = parsed.importWarnings
            }
            packs.append(pack)
        }
        packs.sort(by: InterviewPackStore.recentOrder)

        var activePackID: UUID?
        if fm.fileExists(atPath: indexURL.path) {
            if let data = try? Data(contentsOf: indexURL),
               let index = try? Self.decoder.decode(InterviewPackIndex.self, from: data),
               index.schemaVersion == InterviewPackIndex.currentSchemaVersion {
                activePackID = index.activePackID
            } else {
                DebugLog.log("PACK index_load_failed")
                warnings.append("The saved Active Interview selection could not be restored. Select an interview pack again.")
            }
        }
        if let id = activePackID, !packs.contains(where: { $0.id == id }) {
            activePackID = nil
            warnings.append("Active interview pack could not be found and was cleared.")
        }

        DebugLog.log("PACK loaded count=\(packs.count) active=\(activePackID?.uuidString ?? "none")")
        return InterviewPackLoadResult(packs: packs, activePackID: activePackID, warnings: warnings)
    }

    /// Writes `source` + compiled `pack` as a new or replacement pack directory.
    public func write(_ pack: InterviewPack, source: Data) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let staging = rootURL.appendingPathComponent(".staging-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: staging) }

        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        try source.write(to: staging.appendingPathComponent("source.md"), options: .atomic)
        try Self.encoder.encode(pack).write(to: staging.appendingPathComponent("pack.json"), options: .atomic)

        let destination = packDirectory(for: pack.id)
        if fm.fileExists(atPath: destination.path) {
            _ = try fm.replaceItemAt(destination, withItemAt: staging)
        } else {
            try fm.moveItem(at: staging, to: destination)
        }
    }

    public func remove(_ id: UUID) throws {
        let directory = packDirectory(for: id)
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    public func saveIndex(_ index: InterviewPackIndex) throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Self.encoder.encode(index).write(to: indexURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
