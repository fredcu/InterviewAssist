import Foundation

/// Deterministic native Swift compiler: `EditableMatrixDocument` -> `KnowledgeDocument`.
/// No heuristic rewriting, no LLM, no network call.
public struct MatrixCompiler {
    public enum CompilerError: Error, Equatable, LocalizedError {
        case unsupportedSchemaVersion(Int)
        case duplicateRuntimeItemID(String)
        case invalidPriority(itemID: String, priority: Int)
        case emptyFactText(factID: UUID)
        case factHasNoRuntimeItems(factID: UUID)
        case unknownRuntimeItemID(factID: UUID, itemID: String)
        case duplicateFact(itemID: String, kind: KnowledgePayloadKind, text: String)

        public var errorDescription: String? {
            switch self {
            case .unsupportedSchemaVersion(let version):
                return "Unsupported Matrix schemaVersion \(version) (expected \(EditableMatrixDocument.currentSchemaVersion))"
            case .duplicateRuntimeItemID(let id):
                return "Duplicate runtime item ID: \(id)"
            case .invalidPriority(let id, let priority):
                return "Invalid priority \(priority) for runtime item \(id)"
            case .emptyFactText:
                return "A fact's text is empty."
            case .factHasNoRuntimeItems:
                return "A fact has no runtime item selected."
            case .unknownRuntimeItemID(_, let itemID):
                return "Fact references unknown runtime item: \(itemID)"
            case .duplicateFact(let itemID, let kind, let text):
                return "Duplicate \(kind.rawValue) fact for \(itemID): \"\(text)\""
            }
        }
    }

    private static let validPriorityRange = 0...100

    public init() {}

    /// Trims whitespace/newlines and normalizes line endings. Never rewrites wording.
    public static func normalizeFactText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func compile(_ matrix: EditableMatrixDocument) throws -> KnowledgeDocument {
        guard matrix.schemaVersion == EditableMatrixDocument.currentSchemaVersion else {
            throw CompilerError.unsupportedSchemaVersion(matrix.schemaVersion)
        }

        var seenItemIDs = Set<String>()
        for item in matrix.runtimeItems {
            guard !seenItemIDs.contains(item.id) else {
                throw CompilerError.duplicateRuntimeItemID(item.id)
            }
            seenItemIDs.insert(item.id)
            guard Self.validPriorityRange.contains(item.priority) else {
                throw CompilerError.invalidPriority(itemID: item.id, priority: item.priority)
            }
        }

        struct Payload {
            var evidence: [String] = []
            var outcomes: [String] = []
            var boundaries: [String] = []
            var bridges: [String] = []
        }
        var payloads: [String: Payload] = [:]
        for item in matrix.runtimeItems {
            payloads[item.id] = Payload()
        }

        var seenDuplicateKeys = Set<String>()

        for fact in matrix.facts {
            guard fact.isEnabled else { continue }

            let text = Self.normalizeFactText(fact.text)
            guard !text.isEmpty else {
                throw CompilerError.emptyFactText(factID: fact.id)
            }
            guard !fact.itemIDs.isEmpty else {
                throw CompilerError.factHasNoRuntimeItems(factID: fact.id)
            }
            for itemID in fact.itemIDs {
                guard payloads[itemID] != nil else {
                    throw CompilerError.unknownRuntimeItemID(factID: fact.id, itemID: itemID)
                }
            }

            for itemID in fact.itemIDs {
                let key = "\(itemID)|\(fact.kind.rawValue)|\(text)"
                guard !seenDuplicateKeys.contains(key) else {
                    throw CompilerError.duplicateFact(itemID: itemID, kind: fact.kind, text: text)
                }
                seenDuplicateKeys.insert(key)

                switch fact.kind {
                case .evidence: payloads[itemID]!.evidence.append(text)
                case .outcome: payloads[itemID]!.outcomes.append(text)
                case .boundary: payloads[itemID]!.boundaries.append(text)
                case .bridge: payloads[itemID]!.bridges.append(text)
                }
            }
        }

        let items: [KnowledgeItem] = matrix.runtimeItems.map { item in
            let payload = payloads[item.id] ?? Payload()
            return KnowledgeItem(
                id: item.id,
                title: item.title,
                category: item.category,
                questionTypes: item.questionTypes,
                topics: item.topics,
                aliases: item.aliases,
                evidence: payload.evidence,
                outcomes: payload.outcomes,
                boundaries: payload.boundaries,
                bridges: payload.bridges,
                priority: item.priority
            )
        }

        return KnowledgeDocument(
            schemaVersion: KnowledgeStore.currentSchemaVersion,
            generatedFrom: "InterviewAssist Knowledge Manager",
            items: items
        )
    }
}
