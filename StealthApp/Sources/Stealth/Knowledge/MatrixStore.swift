import Foundation
import Combine

public struct RuntimeItemDraft: Equatable, Sendable {
    public var id = ""
    public var title = ""
    public var category = ""
    public var questionTypes: Set<QuestionType> = []
    public var topicsText = ""
    public var aliasesText = ""
    public var priority = 50

    public init() {}
}

/// Observable store backing the Knowledge Manager UI. Owns the editable Matrix and the
/// current fact-editor draft; drives compilation, atomic persistence, and hot reload of
/// the live `KnowledgeStore`. Does not own audio, mic, transcript, RealtimeClient, or hotkeys.
@MainActor
public final class MatrixStore: ObservableObject {
    @Published public private(set) var matrix: EditableMatrixDocument
    @Published public var selectedFactID: UUID?
    @Published public var statusMessage: String = "Ready"
    @Published public var lastError: String?
    @Published public private(set) var isMatrixReady: Bool = false

    /// True when the in-memory Matrix has pending changes (e.g. a deletion) not yet
    /// reflected in the persisted `matrix.json`/`knowledge.json`. Lets Generate JSON
    /// persist a deletion directly, without requiring the user to add or edit a fact.
    @Published public private(set) var isDirty: Bool = false

    /// True while a Matrix write, reload, or promotion operation is actively running.
    /// Prevents concurrent mutations or race conditions.
    @Published public internal(set) var isMutating: Bool = false

    /// Fact-editor draft, bound directly by the UI. Untouched on a failed Generate so the
    /// user's in-progress text is never lost.
    @Published public var draftText: String = ""
    @Published public var draftKind: KnowledgePayloadKind = .evidence
    @Published public var draftItemIDs: Set<String> = []

    /// Runtime-item metadata draft. Existing IDs remain immutable; a blank selection
    /// represents a new item until the first successful save.
    @Published public var selectedRuntimeItemID: String?
    @Published public var runtimeDraft = RuntimeItemDraft()

    private let persistence: MatrixPersistence
    private let compiler = MatrixCompiler()
    private let knowledgeStore: KnowledgeStore
    var prepareKnowledgeReload: (KnowledgeDocument) throws -> KnowledgeStore.PreparedReload

    public init(persistence: MatrixPersistence, knowledgeStore: KnowledgeStore) {
        self.persistence = persistence
        self.knowledgeStore = knowledgeStore
        self.prepareKnowledgeReload = { try knowledgeStore.prepareReload(from: $0) }
        do {
            let loaded = try persistence.loadOrBootstrapMatrix()
            self.matrix = loaded
            self.isMatrixReady = true
            let factCount = loaded.facts.filter(\.isEnabled).count
            self.statusMessage = "Loaded \(loaded.runtimeItems.count) runtime items · \(factCount) facts"
        } catch {
            self.matrix = EditableMatrixDocument()
            self.lastError = "Failed to load Matrix: \(Self.message(for: error))"
        }
    }

    public var facts: [MatrixFact] { matrix.facts }
    public var runtimeItems: [MatrixRuntimeItem] { matrix.runtimeItems }

    public var canGenerate: Bool {
        !isMutating && isRuntimeItemDraftClean && (((!MatrixCompiler.normalizeFactText(draftText).isEmpty && !draftItemIDs.isEmpty) || isDirty))
    }

    public var canGenerateRuntimeItem: Bool {
        !isMutating && isEditorDraftClean && !isDirty && !isRuntimeItemDraftClean
    }

    public var factGenerationBlockerMessage: String? {
        let hasFactChanges = (!MatrixCompiler.normalizeFactText(draftText).isEmpty && !draftItemIDs.isEmpty) || isDirty
        guard !isMutating, hasFactChanges, !isRuntimeItemDraftClean else { return nil }
        return "Unsaved changes exist in Runtime Items. Save or discard them before generating Verified Facts."
    }

    public var runtimeItemGenerationBlockerMessage: String? {
        guard !isMutating, !isRuntimeItemDraftClean, !isEditorDraftClean || isDirty else { return nil }
        return "Unsaved changes exist in Verified Facts. Save or discard them before generating Runtime Items."
    }

    /// True if the fact-editor draft fields match their clean state (either matching the selected fact or empty).
    public var isEditorDraftClean: Bool {
        if let selectedFactID {
            guard let fact = matrix.facts.first(where: { $0.id == selectedFactID }) else {
                return false
            }
            return MatrixCompiler.normalizeFactText(draftText) == MatrixCompiler.normalizeFactText(fact.text) &&
                draftKind == fact.kind &&
                draftItemIDs == Set(fact.itemIDs)
        } else {
            return MatrixCompiler.normalizeFactText(draftText).isEmpty &&
                draftItemIDs.isEmpty &&
                draftKind == .evidence
        }
    }

    /// True if the Matrix editor is completely clean: not dirty and editor draft matches its clean source.
    public var isEditorClean: Bool {
        !isDirty && isEditorDraftClean && isRuntimeItemDraftClean
    }

    public var isRuntimeItemDraftClean: Bool {
        if let selectedRuntimeItemID {
            guard let item = matrix.runtimeItems.first(where: { $0.id == selectedRuntimeItemID }) else { return false }
            return runtimeDraft == Self.draft(from: item)
        }
        return runtimeDraft == RuntimeItemDraft()
    }

    public func addFact() {
        selectedFactID = nil
        draftText = ""
        draftKind = .evidence
        draftItemIDs = []
        lastError = nil
    }

    public func selectFact(_ id: UUID) {
        guard let fact = matrix.facts.first(where: { $0.id == id }) else { return }
        selectedFactID = id
        draftText = fact.text
        draftKind = fact.kind
        draftItemIDs = Set(fact.itemIDs)
        lastError = nil
    }

    public func addRuntimeItem() {
        selectedRuntimeItemID = nil
        runtimeDraft = RuntimeItemDraft()
        lastError = nil
    }

    public func selectRuntimeItem(_ id: String) {
        guard let item = matrix.runtimeItems.first(where: { $0.id == id }) else { return }
        selectedRuntimeItemID = id
        runtimeDraft = Self.draft(from: item)
        lastError = nil
    }

    /// Validates and atomically saves only the runtime-item metadata draft. Facts are
    /// copied unchanged into the candidate Matrix and remain untouched on every path.
    public func saveRuntimeItemAndGenerate() {
        guard !isMutating else { return }
        guard isEditorDraftClean && !isDirty else {
            lastError = "Save or discard the current Verified Facts edit before generating runtime items."
            return
        }
        isMutating = true
        defer { isMutating = false }
        lastError = nil

        let item: MatrixRuntimeItem
        do {
            item = try validatedRuntimeItem()
        } catch {
            lastError = Self.message(for: error)
            return
        }

        var candidate = matrix
        if let selectedRuntimeItemID {
            guard let index = candidate.runtimeItems.firstIndex(where: { $0.id == selectedRuntimeItemID }) else {
                lastError = "Selected runtime item no longer exists."
                return
            }
            candidate.runtimeItems[index] = item
        } else {
            candidate.runtimeItems.append(item)
        }

        do {
            let document = try compiler.compile(candidate)
            let prepared = try prepareKnowledgeReload(document)
            try persistence.persistGeneration(matrix: candidate, document: document)
            knowledgeStore.applyPreparedReload(prepared, source: "matrixHotReload")
            matrix = candidate
            selectedRuntimeItemID = item.id
            runtimeDraft = Self.draft(from: item)
            let factCount = candidate.facts.filter(\.isEnabled).count
            statusMessage = "Generated successfully · \(document.items.count) runtime items · \(factCount) facts · knowledge reloaded"
        } catch {
            lastError = Self.message(for: error)
        }
    }

    /// Removes the fact from the in-memory Matrix immediately. The removal only reaches
    /// the persisted runtime knowledge once the user clicks Generate JSON.
    public func deleteFact(_ id: UUID) {
        matrix.facts.removeAll { $0.id == id }
        isDirty = true
        if selectedFactID == id {
            addFact()
        }
    }

    /// Validates the draft, folds it into the Matrix (add or update), compiles the
    /// entire Matrix, and — only if every step succeeds — persists both files and hot
    /// reloads the live `KnowledgeStore`. On any failure, the previous Matrix, the active
    /// runtime knowledge, and the user's draft are all left untouched.
    public func generate() {
        guard !isMutating else { return }
        guard isRuntimeItemDraftClean else {
            lastError = "Save or discard the current Runtime Items edit before generating facts."
            return
        }
        isMutating = true
        defer { isMutating = false }
        lastError = nil
        let startTime = DispatchTime.now()

        let trimmedText = MatrixCompiler.normalizeFactText(draftText)
        let hasDraftEdit = !trimmedText.isEmpty || !draftItemIDs.isEmpty

        var candidate = matrix

        if hasDraftEdit {
            guard !trimmedText.isEmpty else {
                lastError = "Fact text is required."
                return
            }
            guard !draftItemIDs.isEmpty else {
                lastError = "Select at least one runtime item."
                return
            }

            // Ordered by runtime-item order, never Set iteration order.
            let orderedItemIDs = matrix.runtimeItems.map(\.id).filter { draftItemIDs.contains($0) }

            let now = Date()
            if let selectedFactID, let idx = candidate.facts.firstIndex(where: { $0.id == selectedFactID }) {
                candidate.facts[idx].text = trimmedText
                candidate.facts[idx].kind = draftKind
                candidate.facts[idx].itemIDs = orderedItemIDs
                candidate.facts[idx].updatedAt = now
            } else {
                let fact = MatrixFact(text: trimmedText, kind: draftKind, itemIDs: orderedItemIDs, createdAt: now, updatedAt: now)
                candidate.facts.append(fact)
                selectedFactID = fact.id
            }
        } else {
            // No draft to fold in — only a pending Matrix-level change (e.g. a deletion)
            // is being persisted. Nothing to compile in unless something is actually dirty.
            guard isDirty else {
                lastError = "Fact text is required."
                return
            }
        }

        do {
            let document = try compiler.compile(candidate)
            let prepared = try prepareKnowledgeReload(document)
            try persistence.persistGeneration(matrix: candidate, document: document)
            knowledgeStore.applyPreparedReload(prepared, source: "matrixHotReload")

            matrix = candidate
            isDirty = false
            let factCount = candidate.facts.filter(\.isEnabled).count
            statusMessage = "Generated successfully · \(document.items.count) runtime items · \(factCount) facts · knowledge reloaded"

            let durationMs = Double(DispatchTime.now().uptimeNanoseconds - startTime.uptimeNanoseconds) / 1_000_000.0
            InterviewDiagnostics.logMatrixGenerated(items: document.items.count, facts: factCount, durationMs: durationMs)
        } catch {
            let reason = Self.message(for: error)
            lastError = reason
            InterviewDiagnostics.logMatrixGenerationFailed(reason: reason)
        }
    }

    public func reloadFromDisk() {
        guard !isMutating else { return }
        isMutating = true
        defer { isMutating = false }
        do {
            matrix = try persistence.loadOrBootstrapMatrix()
            isMatrixReady = true
            lastError = nil
        } catch {
            isMatrixReady = false
            lastError = "Failed to reload Matrix: \(Self.message(for: error))"
        }
    }

    /// Appends a new verified runtime item and associated facts to the Matrix, compiles it,
    /// prevalidates with KnowledgeStore, persists to disk, and applies the prepared reload to KnowledgeStore.
    /// Leaves the ordinary fact-editor draft, selection, and dirty state untouched.
    @discardableResult
    public func promoteReference(candidateItem: MatrixRuntimeItem, candidateFacts: [MatrixFact]) throws -> String {
        guard isMatrixReady else {
            throw MatrixPromotionError.matrixUnavailable
        }
        guard !isMutating else {
            throw MatrixPromotionError.busy
        }
        guard isEditorClean else {
            throw MatrixPromotionError.dirtyEditor
        }
        if matrix.runtimeItems.contains(where: { $0.id == candidateItem.id }) {
            throw MatrixPromotionError.itemAlreadyExists(candidateItem.id)
        }
        if knowledgeStore.items.contains(where: { $0.id == candidateItem.id }) {
            throw MatrixPromotionError.itemAlreadyExists(candidateItem.id)
        }

        isMutating = true
        defer { isMutating = false }

        var candidate = matrix
        candidate.runtimeItems.append(candidateItem)
        candidate.facts.append(contentsOf: candidateFacts)

        let document: KnowledgeDocument
        do {
            document = try compiler.compile(candidate)
        } catch {
            throw MatrixPromotionError.compilationFailed(Self.message(for: error))
        }

        let prepared: KnowledgeStore.PreparedReload
        do {
            prepared = try prepareKnowledgeReload(document)
        } catch {
            throw MatrixPromotionError.knowledgeStoreFailed(Self.message(for: error))
        }

        do {
            try persistence.persistGeneration(matrix: candidate, document: document)
        } catch {
            throw MatrixPromotionError.persistenceFailed(Self.message(for: error))
        }

        knowledgeStore.applyPreparedReload(prepared, source: "matrixHotReload")
        matrix = candidate

        let factCount = candidate.facts.filter(\.isEnabled).count
        statusMessage = "Promoted reference · \(document.items.count) runtime items · \(factCount) facts · knowledge reloaded"
        return candidateItem.id
    }

    private static func message(for error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return "\(error)"
    }

    private static func draft(from item: MatrixRuntimeItem) -> RuntimeItemDraft {
        var draft = RuntimeItemDraft()
        draft.id = item.id
        draft.title = item.title
        draft.category = item.category
        draft.questionTypes = Set(item.questionTypes)
        draft.topicsText = item.topics.joined(separator: "\n")
        draft.aliasesText = item.aliases.joined(separator: "\n")
        draft.priority = item.priority
        return draft
    }

    private func validatedRuntimeItem() throws -> MatrixRuntimeItem {
        let id = runtimeDraft.id
        let title = runtimeDraft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = runtimeDraft.category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { throw RuntimeItemValidationError.idRequired }
        guard id.count <= 200, id.range(of: "^[a-z0-9][a-z0-9._-]{0,199}$", options: .regularExpression) != nil else {
            throw RuntimeItemValidationError.invalidID
        }
        if selectedRuntimeItemID == nil,
           matrix.runtimeItems.contains(where: { $0.id == id }) || knowledgeStore.items.contains(where: { $0.id == id }) {
            throw RuntimeItemValidationError.duplicateID(id)
        }
        guard !title.isEmpty else { throw RuntimeItemValidationError.titleRequired }
        guard !category.isEmpty else { throw RuntimeItemValidationError.categoryRequired }
        guard !runtimeDraft.questionTypes.isEmpty else { throw RuntimeItemValidationError.questionTypeRequired }
        guard (0...100).contains(runtimeDraft.priority) else { throw RuntimeItemValidationError.invalidPriority }

        let topics = try Self.parseLines(runtimeDraft.topicsText, field: "Topics")
        let aliases = try Self.parseLines(runtimeDraft.aliasesText, field: "Aliases")
        let original = selectedRuntimeItemID.flatMap { id in matrix.runtimeItems.first(where: { $0.id == id }) }
        let questionTypes = original.map { Set($0.questionTypes) == runtimeDraft.questionTypes ? $0.questionTypes : QuestionType.allCases.filter(runtimeDraft.questionTypes.contains) }
            ?? QuestionType.allCases.filter(runtimeDraft.questionTypes.contains)
        return MatrixRuntimeItem(id: original?.id ?? id, title: title, category: category, questionTypes: questionTypes, topics: topics, aliases: aliases, priority: runtimeDraft.priority)
    }

    private static func parseLines(_ text: String, field: String) throws -> [String] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var seen = Set<String>()
        for line in lines {
            let normalized = TextNormalizer.normalize(line)
            if !seen.insert(normalized).inserted { throw RuntimeItemValidationError.duplicateLine(field) }
        }
        return lines
    }
}

public enum RuntimeItemValidationError: LocalizedError, Equatable {
    case idRequired, invalidID, duplicateID(String), titleRequired, categoryRequired, questionTypeRequired, invalidPriority, duplicateLine(String)

    public var errorDescription: String? {
        switch self {
        case .idRequired: return "Runtime item ID is required."
        case .invalidID: return "ID must be lowercase, start with a letter or number, contain only a-z, 0-9, dot, underscore, or hyphen, and be at most 200 characters."
        case .duplicateID(let id): return "Runtime item '\(id)' already exists."
        case .titleRequired: return "Title is required."
        case .categoryRequired: return "Category is required."
        case .questionTypeRequired: return "Select at least one question type."
        case .invalidPriority: return "Priority must be between 0 and 100."
        case .duplicateLine(let field): return "\(field) contains duplicate entries."
        }
    }
}

public enum MatrixPromotionError: LocalizedError, Equatable {
    case matrixUnavailable
    case busy
    case dirtyEditor
    case itemAlreadyExists(String)
    case compilationFailed(String)
    case persistenceFailed(String)
    case knowledgeStoreFailed(String)

    public var errorDescription: String? {
        switch self {
        case .matrixUnavailable:
            return "Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference."
        case .busy:
            return "Matrix is currently busy with another operation."
        case .dirtyEditor:
            return "Save or discard the current Verified Facts edit before verifying a Reference."
        case .itemAlreadyExists(let id):
            return "Runtime item '\(id)' already exists."
        case .compilationFailed(let message):
            return "Failed to compile Matrix: \(message)"
        case .persistenceFailed(let message):
            return "Failed to persist Matrix: \(message)"
        case .knowledgeStoreFailed(let message):
            return "Failed to prepare knowledge store: \(message)"
        }
    }
}
