import Foundation
import Combine

/// Observable store backing the Knowledge Manager UI. Owns the editable Matrix and the
/// current fact-editor draft; drives compilation, atomic persistence, and hot reload of
/// the live `KnowledgeStore`. Does not own audio, mic, transcript, RealtimeClient, or hotkeys.
@MainActor
public final class MatrixStore: ObservableObject {
    @Published public private(set) var matrix: EditableMatrixDocument
    @Published public var selectedFactID: UUID?
    @Published public var statusMessage: String = "Ready"
    @Published public var lastError: String?

    /// Fact-editor draft, bound directly by the UI. Untouched on a failed Generate so the
    /// user's in-progress text is never lost.
    @Published public var draftText: String = ""
    @Published public var draftKind: KnowledgePayloadKind = .evidence
    @Published public var draftItemIDs: Set<String> = []

    private let persistence: MatrixPersistence
    private let compiler = MatrixCompiler()
    private let knowledgeStore: KnowledgeStore

    public init(persistence: MatrixPersistence, knowledgeStore: KnowledgeStore) {
        self.persistence = persistence
        self.knowledgeStore = knowledgeStore
        do {
            let loaded = try persistence.loadOrBootstrapMatrix()
            self.matrix = loaded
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
        !MatrixCompiler.normalizeFactText(draftText).isEmpty && !draftItemIDs.isEmpty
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

    /// Removes the fact from the in-memory Matrix immediately. The removal only reaches
    /// the persisted runtime knowledge once the user clicks Generate JSON.
    public func deleteFact(_ id: UUID) {
        matrix.facts.removeAll { $0.id == id }
        if selectedFactID == id {
            addFact()
        }
    }

    /// Validates the draft, folds it into the Matrix (add or update), compiles the
    /// entire Matrix, and — only if every step succeeds — persists both files and hot
    /// reloads the live `KnowledgeStore`. On any failure, the previous Matrix, the active
    /// runtime knowledge, and the user's draft are all left untouched.
    public func generate() {
        lastError = nil
        let startTime = DispatchTime.now()

        let trimmedText = MatrixCompiler.normalizeFactText(draftText)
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

        var candidate = matrix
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

        do {
            let document = try compiler.compile(candidate)
            try persistence.saveMatrix(candidate)
            try persistence.writeRuntimeKnowledge(document)
            try knowledgeStore.reload(from: document)

            matrix = candidate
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
        do {
            matrix = try persistence.loadOrBootstrapMatrix()
            lastError = nil
        } catch {
            lastError = "Failed to reload Matrix: \(Self.message(for: error))"
        }
    }

    private static func message(for error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return "\(error)"
    }
}
