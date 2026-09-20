import Foundation
import Combine

/// Errors specific to ReferenceStore operations.
public enum ReferenceStoreError: LocalizedError, Equatable, Sendable {
    case readOnly
    case busy
    case notFound(UUID)
    case duplicateNotFound
    case recordCapExceeded(limit: Int)

    public var errorDescription: String? {
        switch self {
        case .readOnly:
            return "Reference storage is read-only due to an invalid or malformed file."
        case .busy:
            return "Reference storage is busy with another operation."
        case .notFound(let id):
            return "Reference with ID \(id) was not found."
        case .duplicateNotFound:
            return "No matching reference was found for deduplication."
        case .recordCapExceeded(let limit):
            return "Reference storage has reached its maximum capacity of \(limit) records."
        }
    }
}

/// Actor managing serial mutations, candidate preparation, and validation off the MainActor.
public actor ReferenceWorker {
    private let persistence: any ReferencePersisting
    private var currentDocument: ReferenceDocument
    private var isWritable: Bool
    private var revision: Int = 0
    private var isMutating: Bool = false

    public init(persistence: any ReferencePersisting) {
        self.persistence = persistence
        self.currentDocument = .empty
        self.isWritable = true
    }

    public func load() async -> (document: ReferenceDocument, warning: String?, isWritable: Bool, revision: Int) {
        let result = await persistence.load()
        self.currentDocument = result.document
        self.isWritable = result.isWritable
        self.revision += 1
        return (currentDocument, result.warning, isWritable, revision)
    }

    public func findDuplicate(
        question: String,
        route: ReferenceRoute,
        kind: ReferenceKind,
        profileID: UUID?
    ) -> UnverifiedReference? {
        ReferenceDeduplicator.findDuplicate(
            in: currentDocument.references,
            kind: kind,
            route: route,
            profileID: profileID,
            questionText: question
        )
    }

    public func recordOccurrence(
        question: String,
        route: ReferenceRoute,
        kind: ReferenceKind,
        profileID: UUID?
    ) async throws -> (document: ReferenceDocument, revision: Int, affectedReference: UnverifiedReference) {
        guard isWritable else { throw ReferenceStoreError.readOnly }
        guard !isMutating else { throw ReferenceStoreError.busy }
        isMutating = true
        defer { isMutating = false }

        guard let duplicate = ReferenceDeduplicator.findDuplicate(
            in: currentDocument.references,
            kind: kind,
            route: route,
            profileID: profileID,
            questionText: question
        ), let existingIndex = currentDocument.references.firstIndex(where: { $0.id == duplicate.id }) else {
            throw ReferenceStoreError.duplicateNotFound
        }
        let normalizedQ = ReferenceDeduplicator.normalizeQuestion(question)

        var existing = currentDocument.references[existingIndex]
        existing.occurrenceCount = min(existing.occurrenceCount + 1, ReferenceValidator.maxOccurrenceCount)
        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        existing.updatedAt = max(existing.updatedAt, now)
        existing.lastSeenAt = max(existing.lastSeenAt, now)

        let origNorm = ReferenceDeduplicator.normalizeQuestion(existing.originalQuestion)
        let existingAssociatedNorms = Set(existing.associatedQuestions.map { ReferenceDeduplicator.normalizeQuestion($0) })

        if normalizedQ != origNorm && !existingAssociatedNorms.contains(normalizedQ) && existing.associatedQuestions.count < ReferenceValidator.maxAssociatedQuestions {
            let trimmed = ReferenceValidator.normalizeFieldText(question)
            if (1...ReferenceValidator.maxQuestionChars).contains(trimmed.count) {
                existing.associatedQuestions.append(trimmed)
            }
        }

        var updatedReferences = currentDocument.references
        updatedReferences[existingIndex] = existing
        let candidateDoc = ReferenceDocument(schemaVersion: currentDocument.schemaVersion, references: updatedReferences)

        try ReferenceValidator.validateDocument(candidateDoc)
        try await persistence.save(candidateDoc)

        self.currentDocument = candidateDoc
        self.revision += 1
        return (currentDocument, revision, existing)
    }

    public func saveGenerated(
        _ candidate: UnverifiedReference
    ) async throws -> (document: ReferenceDocument, revision: Int, savedReference: UnverifiedReference) {
        guard isWritable else { throw ReferenceStoreError.readOnly }
        guard !isMutating else { throw ReferenceStoreError.busy }
        isMutating = true
        defer { isMutating = false }

        try ReferenceValidator.validateReference(candidate)

        let normalizedQ = ReferenceDeduplicator.normalizeQuestion(candidate.originalQuestion)
        if let duplicate = ReferenceDeduplicator.findDuplicate(
            in: currentDocument.references,
            kind: candidate.kind,
            route: candidate.route,
            profileID: candidate.profileID,
            questionText: candidate.originalQuestion
        ), let existingIndex = currentDocument.references.firstIndex(where: { $0.id == duplicate.id }) {
            // Duplicate found: update count and timestamps rather than inserting a duplicate record
            var existing = currentDocument.references[existingIndex]
            existing.occurrenceCount = min(existing.occurrenceCount + 1, ReferenceValidator.maxOccurrenceCount)
            let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
            existing.updatedAt = max(existing.updatedAt, now)
            existing.lastSeenAt = max(existing.lastSeenAt, now)

            let origNorm = ReferenceDeduplicator.normalizeQuestion(existing.originalQuestion)
            let existingAssociatedNorms = Set(existing.associatedQuestions.map { ReferenceDeduplicator.normalizeQuestion($0) })

            if normalizedQ != origNorm && !existingAssociatedNorms.contains(normalizedQ) && existing.associatedQuestions.count < ReferenceValidator.maxAssociatedQuestions {
                let trimmed = ReferenceValidator.normalizeFieldText(candidate.originalQuestion)
                if (1...ReferenceValidator.maxQuestionChars).contains(trimmed.count) {
                    existing.associatedQuestions.append(trimmed)
                }
            }

            var updatedReferences = currentDocument.references
            updatedReferences[existingIndex] = existing
            let candidateDoc = ReferenceDocument(schemaVersion: currentDocument.schemaVersion, references: updatedReferences)

            try ReferenceValidator.validateDocument(candidateDoc)
            try await persistence.save(candidateDoc)

            self.currentDocument = candidateDoc
            self.revision += 1
            return (currentDocument, revision, existing)
        } else {
            // New record
            guard currentDocument.references.count < ReferenceValidator.maxRecords else {
                throw ReferenceStoreError.recordCapExceeded(limit: ReferenceValidator.maxRecords)
            }

            var normalizedCandidate = candidate
            let createdFloor = Date(timeIntervalSince1970: floor(candidate.createdAt.timeIntervalSince1970))
            let updatedFloor = Date(timeIntervalSince1970: floor(candidate.updatedAt.timeIntervalSince1970))
            let lastSeenFloor = Date(timeIntervalSince1970: floor(candidate.lastSeenAt.timeIntervalSince1970))
            normalizedCandidate = UnverifiedReference(
                id: candidate.id,
                status: candidate.status,
                kind: candidate.kind,
                title: ReferenceValidator.normalizeFieldText(candidate.title),
                originalQuestion: ReferenceValidator.normalizeFieldText(candidate.originalQuestion),
                associatedQuestions: candidate.associatedQuestions.map { ReferenceValidator.normalizeFieldText($0) },
                route: candidate.route,
                referenceAnswer: ReferenceValidator.normalizeFieldText(candidate.referenceAnswer),
                star: candidate.star != nil ? ReferenceSTAR(
                    situation: ReferenceValidator.normalizeFieldText(candidate.star!.situation),
                    task: ReferenceValidator.normalizeFieldText(candidate.star!.task),
                    action: ReferenceValidator.normalizeFieldText(candidate.star!.action),
                    result: ReferenceValidator.normalizeFieldText(candidate.star!.result)
                ) : nil,
                sourceKnowledgeItemIDs: candidate.sourceKnowledgeItemIDs,
                sourceBoundaryItemIDs: candidate.sourceBoundaryItemIDs,
                profileID: candidate.profileID,
                profileName: candidate.profileName.map { ReferenceValidator.normalizeFieldText($0) },
                company: candidate.company.map { ReferenceValidator.normalizeFieldText($0) },
                roleTitle: candidate.roleTitle.map { ReferenceValidator.normalizeFieldText($0) },
                gapReason: candidate.gapReason,
                occurrenceCount: candidate.occurrenceCount,
                createdAt: createdFloor,
                updatedAt: max(createdFloor, updatedFloor),
                lastSeenAt: max(createdFloor, lastSeenFloor),
                promotedKnowledgeItemID: candidate.promotedKnowledgeItemID.map { ReferenceValidator.normalizeFieldText($0) }
            )

            var updatedReferences = currentDocument.references
            updatedReferences.insert(normalizedCandidate, at: 0) // Newest first
            let candidateDoc = ReferenceDocument(schemaVersion: currentDocument.schemaVersion, references: updatedReferences)

            try ReferenceValidator.validateDocument(candidateDoc)
            try await persistence.save(candidateDoc)

            self.currentDocument = candidateDoc
            self.revision += 1
            return (currentDocument, revision, normalizedCandidate)
        }
    }

    public func delete(id: UUID) async throws -> (document: ReferenceDocument, revision: Int) {
        guard isWritable else { throw ReferenceStoreError.readOnly }
        guard !isMutating else { throw ReferenceStoreError.busy }
        isMutating = true
        defer { isMutating = false }

        guard let index = currentDocument.references.firstIndex(where: { $0.id == id }) else {
            throw ReferenceStoreError.notFound(id)
        }

        var updatedReferences = currentDocument.references
        updatedReferences.remove(at: index)
        let candidateDoc = ReferenceDocument(schemaVersion: currentDocument.schemaVersion, references: updatedReferences)

        try ReferenceValidator.validateDocument(candidateDoc)
        try await persistence.save(candidateDoc)

        self.currentDocument = candidateDoc
        self.revision += 1
        return (currentDocument, revision)
    }

    public func markPromoted(
        id: UUID,
        promotedKnowledgeItemID: String
    ) async throws -> (document: ReferenceDocument, revision: Int, promotedReference: UnverifiedReference) {
        guard isWritable else { throw ReferenceStoreError.readOnly }
        guard !isMutating else { throw ReferenceStoreError.busy }
        isMutating = true
        defer { isMutating = false }

        guard let index = currentDocument.references.firstIndex(where: { $0.id == id }) else {
            throw ReferenceStoreError.notFound(id)
        }

        var existing = currentDocument.references[index]
        existing.status = .promoted
        existing.promotedKnowledgeItemID = ReferenceValidator.normalizeFieldText(promotedKnowledgeItemID)
        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        existing.updatedAt = max(existing.updatedAt, now)

        var updatedReferences = currentDocument.references
        updatedReferences[index] = existing
        let candidateDoc = ReferenceDocument(schemaVersion: currentDocument.schemaVersion, references: updatedReferences)

        try ReferenceValidator.validateDocument(candidateDoc)
        try await persistence.save(candidateDoc)

        self.currentDocument = candidateDoc
        self.revision += 1
        return (currentDocument, revision, existing)
    }
}

/// MainActor observable store managing references UI state and background serial persistence.
@MainActor
public final class ReferenceStore: ObservableObject {
    @Published public private(set) var references: [UnverifiedReference] = []
    @Published public private(set) var lastError: String?
    @Published public private(set) var isWritable: Bool = true
    @Published public private(set) var isBusy: Bool = false
    @Published public var selectedReferenceID: UUID?

    private let worker: ReferenceWorker
    private var latestPublishedRevision: Int = 0

    public init(persistence: any ReferencePersisting = ReferencePersistence(), preload: Bool = true) {
        self.worker = ReferenceWorker(persistence: persistence)
        if preload {
            Task { [weak self] in
                await self?.load()
            }
        }
    }

    public var unverifiedCount: Int {
        references.filter { $0.status == .unverified }.count
    }

    public var promotedCount: Int {
        references.filter { $0.status == .promoted }.count
    }

    public func reference(for id: UUID) -> UnverifiedReference? {
        references.first { $0.id == id }
    }

    public func findDuplicate(
        question: String,
        route: ReferenceRoute,
        kind: ReferenceKind,
        profileID: UUID?
    ) -> UnverifiedReference? {
        ReferenceDeduplicator.findDuplicate(
            in: references,
            kind: kind,
            route: route,
            profileID: profileID,
            questionText: question
        )
    }

    public func load() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let result = await worker.load()
        if result.revision >= latestPublishedRevision {
            latestPublishedRevision = result.revision
            self.references = result.document.references
            self.isWritable = result.isWritable
            self.lastError = result.warning
        }
    }

    @discardableResult
    public func recordOccurrence(
        question: String,
        route: ReferenceRoute,
        kind: ReferenceKind,
        profileID: UUID?
    ) async -> Bool {
        guard !isBusy else {
            lastError = ReferenceStoreError.busy.localizedDescription
            return false
        }
        guard isWritable else {
            lastError = ReferenceStoreError.readOnly.localizedDescription
            return false
        }
        isBusy = true
        defer { isBusy = false }

        do {
            let result = try await worker.recordOccurrence(
                question: question,
                route: route,
                kind: kind,
                profileID: profileID
            )
            if result.revision >= latestPublishedRevision {
                latestPublishedRevision = result.revision
                self.references = result.document.references
                self.lastError = nil
            }
            return true
        } catch {
            self.lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    public func saveGenerated(_ reference: UnverifiedReference) async -> Bool {
        guard !isBusy else {
            lastError = ReferenceStoreError.busy.localizedDescription
            return false
        }
        guard isWritable else {
            lastError = ReferenceStoreError.readOnly.localizedDescription
            return false
        }
        isBusy = true
        defer { isBusy = false }

        do {
            let result = try await worker.saveGenerated(reference)
            if result.revision >= latestPublishedRevision {
                latestPublishedRevision = result.revision
                self.references = result.document.references
                self.lastError = nil
            }
            return true
        } catch {
            self.lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    public func delete(id: UUID) async -> Bool {
        guard !isBusy else {
            lastError = ReferenceStoreError.busy.localizedDescription
            return false
        }
        guard isWritable else {
            lastError = ReferenceStoreError.readOnly.localizedDescription
            return false
        }
        isBusy = true
        defer { isBusy = false }

        do {
            let result = try await worker.delete(id: id)
            if result.revision >= latestPublishedRevision {
                latestPublishedRevision = result.revision
                self.references = result.document.references
                self.lastError = nil
                if selectedReferenceID == id {
                    selectedReferenceID = nil
                }
            }
            return true
        } catch {
            self.lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    public func markPromoted(id: UUID, promotedKnowledgeItemID: String) async -> Bool {
        guard !isBusy else {
            lastError = ReferenceStoreError.busy.localizedDescription
            return false
        }
        guard isWritable else {
            lastError = ReferenceStoreError.readOnly.localizedDescription
            return false
        }
        isBusy = true
        defer { isBusy = false }

        do {
            let result = try await worker.markPromoted(id: id, promotedKnowledgeItemID: promotedKnowledgeItemID)
            if result.revision >= latestPublishedRevision {
                latestPublishedRevision = result.revision
                self.references = result.document.references
                self.lastError = nil
            }
            return true
        } catch {
            self.lastError = error.localizedDescription
            return false
        }
    }
}
