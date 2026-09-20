import Foundation

/// The kind of reference content generated.
public enum ReferenceKind: String, Codable, CaseIterable, Hashable, Sendable {
    case answer
    case star
}

/// The verification status of a reference.
public enum ReferenceStatus: String, Codable, CaseIterable, Hashable, Sendable {
    case unverified
    case promoted
}

/// The reason why a knowledge gap was identified.
public enum ReferenceGapReason: String, Codable, CaseIterable, Hashable, Sendable {
    case groupedBehaviouralFallback
    case groupedPersonalFallback
    case profileFallback
    case noPreciseBehaviouralMatch
    case noPrecisePersonalMatch
    case unsupportedScenario
    case unsupportedHypothetical
}

/// Persisted route classification for a reference.
public struct ReferenceRoute: Codable, Equatable, Sendable {
    public let primary: QuestionType
    public let secondary: [QuestionType]

    public init(primary: QuestionType, secondary: [QuestionType] = []) {
        self.primary = primary
        var seen = Set<QuestionType>()
        var uniqueSecondary: [QuestionType] = []
        for type in secondary where type != primary {
            if !seen.contains(type) {
                seen.insert(type)
                uniqueSecondary.append(type)
            }
        }
        self.secondary = uniqueSecondary.sorted { $0.rawValue < $1.rawValue }
    }

    public init(route: QuestionRoute) {
        self.primary = route.primary
        self.secondary = route.secondary
            .filter { $0 != route.primary }
            .sorted { $0.rawValue < $1.rawValue }
    }

    private enum CodingKeys: String, CodingKey {
        case primary
        case secondary
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let primary = try container.decode(QuestionType.self, forKey: .primary)
        let secondary = try container.decode([QuestionType].self, forKey: .secondary)

        var seen = Set<QuestionType>()
        for type in secondary {
            if type == primary {
                throw DecodingError.dataCorruptedError(
                    forKey: .secondary,
                    in: container,
                    debugDescription: "ReferenceRoute secondary contains primary type: \(primary)"
                )
            }
            if seen.contains(type) {
                throw DecodingError.dataCorruptedError(
                    forKey: .secondary,
                    in: container,
                    debugDescription: "ReferenceRoute secondary contains duplicate type: \(type)"
                )
            }
            seen.insert(type)
        }

        self.primary = primary
        self.secondary = secondary.sorted { $0.rawValue < $1.rawValue }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(primary, forKey: .primary)
        try container.encode(secondary, forKey: .secondary)
    }
}

/// Structured STAR components for behavioural interview preparation.
public struct ReferenceSTAR: Codable, Equatable, Sendable {
    public let situation: String
    public let task: String
    public let action: String
    public let result: String

    public init(situation: String, task: String, action: String, result: String) {
        self.situation = situation
        self.task = task
        self.action = action
        self.result = result
    }
}

/// An unverified prep / reference entry generated from verified background.
public struct UnverifiedReference: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public var status: ReferenceStatus
    public let kind: ReferenceKind
    public var title: String
    public let originalQuestion: String
    public var associatedQuestions: [String]
    public let route: ReferenceRoute
    public var referenceAnswer: String
    public var star: ReferenceSTAR?
    public var sourceKnowledgeItemIDs: [String]
    public var sourceBoundaryItemIDs: [String]
    public let profileID: UUID?
    public let profileName: String?
    public let company: String?
    public let roleTitle: String?
    public let gapReason: ReferenceGapReason
    public var occurrenceCount: Int
    public let createdAt: Date
    public var updatedAt: Date
    public var lastSeenAt: Date
    public var promotedKnowledgeItemID: String?

    public init(
        id: UUID = UUID(),
        status: ReferenceStatus = .unverified,
        kind: ReferenceKind,
        title: String,
        originalQuestion: String,
        associatedQuestions: [String] = [],
        route: ReferenceRoute,
        referenceAnswer: String,
        star: ReferenceSTAR? = nil,
        sourceKnowledgeItemIDs: [String] = [],
        sourceBoundaryItemIDs: [String] = [],
        profileID: UUID? = nil,
        profileName: String? = nil,
        company: String? = nil,
        roleTitle: String? = nil,
        gapReason: ReferenceGapReason,
        occurrenceCount: Int = 1,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastSeenAt: Date = Date(),
        promotedKnowledgeItemID: String? = nil
    ) {
        self.id = id
        self.status = status
        self.kind = kind
        self.title = title
        self.originalQuestion = originalQuestion
        self.associatedQuestions = associatedQuestions
        self.route = route
        self.referenceAnswer = referenceAnswer
        self.star = star
        self.sourceKnowledgeItemIDs = sourceKnowledgeItemIDs
        self.sourceBoundaryItemIDs = sourceBoundaryItemIDs
        self.profileID = profileID
        self.profileName = profileName
        self.company = company
        self.roleTitle = roleTitle
        self.gapReason = gapReason
        self.occurrenceCount = occurrenceCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastSeenAt = lastSeenAt
        self.promotedKnowledgeItemID = promotedKnowledgeItemID
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case status
        case kind
        case title
        case originalQuestion
        case associatedQuestions
        case route
        case referenceAnswer
        case star
        case sourceKnowledgeItemIDs
        case sourceBoundaryItemIDs
        case profileID
        case profileName
        case company
        case roleTitle
        case gapReason
        case occurrenceCount
        case createdAt
        case updatedAt
        case lastSeenAt
        case promotedKnowledgeItemID
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(status, forKey: .status)
        try container.encode(kind, forKey: .kind)
        try container.encode(title, forKey: .title)
        try container.encode(originalQuestion, forKey: .originalQuestion)
        try container.encode(associatedQuestions, forKey: .associatedQuestions)
        try container.encode(route, forKey: .route)
        try container.encode(referenceAnswer, forKey: .referenceAnswer)
        try container.encodeIfPresent(star, forKey: .star)
        try container.encode(sourceKnowledgeItemIDs, forKey: .sourceKnowledgeItemIDs)
        try container.encode(sourceBoundaryItemIDs, forKey: .sourceBoundaryItemIDs)
        try container.encodeIfPresent(profileID, forKey: .profileID)
        try container.encodeIfPresent(profileName, forKey: .profileName)
        try container.encodeIfPresent(company, forKey: .company)
        try container.encodeIfPresent(roleTitle, forKey: .roleTitle)
        try container.encode(gapReason, forKey: .gapReason)
        try container.encode(occurrenceCount, forKey: .occurrenceCount)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(lastSeenAt, forKey: .lastSeenAt)
        try container.encodeIfPresent(promotedKnowledgeItemID, forKey: .promotedKnowledgeItemID)
    }
}

/// Root document stored in references.json.
public struct ReferenceDocument: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public var references: [UnverifiedReference]

    public init(schemaVersion: Int = 1, references: [UnverifiedReference] = []) {
        self.schemaVersion = schemaVersion
        self.references = references
    }

    public static let empty = ReferenceDocument(schemaVersion: 1, references: [])
}

/// Validation errors for references and reference documents.
public enum ReferenceValidationError: LocalizedError, Equatable, Sendable {
    case invalidSchemaVersion(Int)
    case recordCapExceeded(count: Int, limit: Int)
    case duplicateID(UUID)
    case invalidTitle(length: Int, max: Int)
    case invalidOriginalQuestion(length: Int, max: Int)
    case tooManyAssociatedQuestions(count: Int, max: Int)
    case invalidAssociatedQuestion(index: Int, length: Int, max: Int)
    case duplicateAssociatedQuestion(String)
    case associatedQuestionMatchesOriginal(String)
    case invalidReferenceAnswer(length: Int, max: Int)
    case missingSTARForStarKind
    case starPresentForAnswerKind
    case invalidSTARField(field: String, length: Int, max: Int)
    case tooManySourceKnowledgeItemIDs(count: Int, max: Int)
    case duplicateSourceKnowledgeItemID(String)
    case invalidSourceKnowledgeItemID(String)
    case tooManySourceBoundaryItemIDs(count: Int, max: Int)
    case duplicateSourceBoundaryItemID(String)
    case invalidSourceBoundaryItemID(String)
    case sourceBoundaryNotSubsetOfSourceKnowledge(String)
    case profileMetadataWithoutProfileID
    case invalidProfileName(length: Int, max: Int)
    case invalidCompany(length: Int, max: Int)
    case invalidRoleTitle(length: Int, max: Int)
    case invalidOccurrenceCount(Int)
    case unverifiedHasPromotedItemID
    case promotedMissingItemID
    case invalidPromotedItemID(length: Int, max: Int)
    case invalidTimestamps(String)
    case recordPayloadTooLarge(bytes: Int, limit: Int)
    case documentPayloadTooLarge(bytes: Int, limit: Int)

    public var errorDescription: String? {
        switch self {
        case .invalidSchemaVersion(let version):
            return "Unsupported reference schema version: \(version)."
        case .recordCapExceeded(let count, let limit):
            return "Reference records cap exceeded: \(count) > \(limit)."
        case .duplicateID(let id):
            return "Duplicate reference ID in document: \(id)."
        case .invalidTitle(let length, let max):
            return "Reference title length \(length) is outside 1...\(max)."
        case .invalidOriginalQuestion(let length, let max):
            return "Original question length \(length) is outside 1...\(max)."
        case .tooManyAssociatedQuestions(let count, let max):
            return "Too many associated questions: \(count) > \(max)."
        case .invalidAssociatedQuestion(let index, let length, let max):
            return "Associated question at index \(index) length \(length) is outside 1...\(max)."
        case .duplicateAssociatedQuestion(let q):
            return "Duplicate associated question: '\(q)'."
        case .associatedQuestionMatchesOriginal(let q):
            return "Associated question matches original question: '\(q)'."
        case .invalidReferenceAnswer(let length, let max):
            return "Reference answer length \(length) is outside 1...\(max)."
        case .missingSTARForStarKind:
            return "STAR reference is missing required STAR components."
        case .starPresentForAnswerKind:
            return "Answer reference must not include STAR components."
        case .invalidSTARField(let field, let length, let max):
            return "STAR field '\(field)' length \(length) is outside 1...\(max)."
        case .tooManySourceKnowledgeItemIDs(let count, let max):
            return "Too many source knowledge item IDs: \(count) > \(max)."
        case .duplicateSourceKnowledgeItemID(let id):
            return "Duplicate source knowledge item ID: \(id)."
        case .invalidSourceKnowledgeItemID(let id):
            return "Invalid source knowledge item ID length: \(id)."
        case .tooManySourceBoundaryItemIDs(let count, let max):
            return "Too many source boundary item IDs: \(count) > \(max)."
        case .duplicateSourceBoundaryItemID(let id):
            return "Duplicate source boundary item ID: \(id)."
        case .invalidSourceBoundaryItemID(let id):
            return "Invalid source boundary item ID length: \(id)."
        case .sourceBoundaryNotSubsetOfSourceKnowledge(let id):
            return "Source boundary item ID '\(id)' is not a subset of source knowledge item IDs."
        case .profileMetadataWithoutProfileID:
            return "Profile metadata (name/company/role) present without profileID."
        case .invalidProfileName(let length, let max):
            return "Profile name length \(length) is outside 1...\(max)."
        case .invalidCompany(let length, let max):
            return "Company length \(length) is outside 1...\(max)."
        case .invalidRoleTitle(let length, let max):
            return "Role title length \(length) is outside 1...\(max)."
        case .invalidOccurrenceCount(let count):
            return "Occurrence count \(count) is outside 1...1,000,000."
        case .unverifiedHasPromotedItemID:
            return "Unverified reference must have nil promotedKnowledgeItemID."
        case .promotedMissingItemID:
            return "Promoted reference must have a non-empty promotedKnowledgeItemID."
        case .invalidPromotedItemID(let length, let max):
            return "Promoted knowledge item ID length \(length) is outside 1...\(max)."
        case .invalidTimestamps(let detail):
            return "Invalid timestamps: \(detail)."
        case .recordPayloadTooLarge(let bytes, let limit):
            return "Reference encoded record size (\(bytes) bytes) exceeds \(limit) bytes."
        case .documentPayloadTooLarge(let bytes, let limit):
            return "Reference document encoded size (\(bytes) bytes) exceeds \(limit) bytes."
        }
    }
}

/// Centralized validator for references and documents.
public enum ReferenceValidator {
    public static let maxRecords = 200
    public static let maxTitleChars = 160
    public static let maxQuestionChars = 4000
    public static let maxAssociatedQuestions = 5
    public static let maxAnswerChars = 6000
    public static let maxSTARFieldChars = 3000
    public static let maxSourceItemIDs = 32
    public static let maxSourceItemIDChars = 200
    public static let maxProfileNameChars = 120
    public static let maxCompanyChars = 160
    public static let maxRoleTitleChars = 160
    public static let maxOccurrenceCount = 1_000_000
    public static let maxPromotedItemIDChars = 200
    public static let maxRecordBytes = 256 * 1024 // 256 KiB
    public static let maxDocumentBytes = 32 * 1024 * 1024 // 32 MiB

    private static let recordEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    public static func normalizeFieldText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func validateDocument(_ document: ReferenceDocument) throws {
        guard document.schemaVersion == 1 else {
            throw ReferenceValidationError.invalidSchemaVersion(document.schemaVersion)
        }
        guard document.references.count <= maxRecords else {
            throw ReferenceValidationError.recordCapExceeded(count: document.references.count, limit: maxRecords)
        }

        var seenIDs = Set<UUID>()
        for ref in document.references {
            guard !seenIDs.contains(ref.id) else {
                throw ReferenceValidationError.duplicateID(ref.id)
            }
            seenIDs.insert(ref.id)
            try validateReference(ref)
        }

        let docData = try recordEncoder.encode(document)
        guard docData.count <= maxDocumentBytes else {
            throw ReferenceValidationError.documentPayloadTooLarge(bytes: docData.count, limit: maxDocumentBytes)
        }
    }

    public static func validateReference(_ ref: UnverifiedReference) throws {
        // Title
        let trimmedTitle = normalizeFieldText(ref.title)
        guard (1...maxTitleChars).contains(trimmedTitle.count) else {
            throw ReferenceValidationError.invalidTitle(length: trimmedTitle.count, max: maxTitleChars)
        }

        // Original question
        let trimmedOriginalQ = normalizeFieldText(ref.originalQuestion)
        guard (1...maxQuestionChars).contains(trimmedOriginalQ.count) else {
            throw ReferenceValidationError.invalidOriginalQuestion(length: trimmedOriginalQ.count, max: maxQuestionChars)
        }
        let originalNorm = ReferenceDeduplicator.normalizeQuestion(trimmedOriginalQ)

        // Associated questions
        guard ref.associatedQuestions.count <= maxAssociatedQuestions else {
            throw ReferenceValidationError.tooManyAssociatedQuestions(count: ref.associatedQuestions.count, max: maxAssociatedQuestions)
        }
        var seenAssociatedNorms = Set<String>()
        for (idx, q) in ref.associatedQuestions.enumerated() {
            let trimmedQ = normalizeFieldText(q)
            guard (1...maxQuestionChars).contains(trimmedQ.count) else {
                throw ReferenceValidationError.invalidAssociatedQuestion(index: idx, length: trimmedQ.count, max: maxQuestionChars)
            }
            let normQ = ReferenceDeduplicator.normalizeQuestion(trimmedQ)
            guard normQ != originalNorm else {
                throw ReferenceValidationError.associatedQuestionMatchesOriginal(q)
            }
            guard !seenAssociatedNorms.contains(normQ) else {
                throw ReferenceValidationError.duplicateAssociatedQuestion(q)
            }
            seenAssociatedNorms.insert(normQ)
        }

        // Reference answer
        let trimmedAnswer = normalizeFieldText(ref.referenceAnswer)
        guard (1...maxAnswerChars).contains(trimmedAnswer.count) else {
            throw ReferenceValidationError.invalidReferenceAnswer(length: trimmedAnswer.count, max: maxAnswerChars)
        }

        // Kind vs STAR
        switch ref.kind {
        case .star:
            guard let star = ref.star else {
                throw ReferenceValidationError.missingSTARForStarKind
            }
            let sit = normalizeFieldText(star.situation)
            let tsk = normalizeFieldText(star.task)
            let act = normalizeFieldText(star.action)
            let res = normalizeFieldText(star.result)
            guard (1...maxSTARFieldChars).contains(sit.count) else {
                throw ReferenceValidationError.invalidSTARField(field: "situation", length: sit.count, max: maxSTARFieldChars)
            }
            guard (1...maxSTARFieldChars).contains(tsk.count) else {
                throw ReferenceValidationError.invalidSTARField(field: "task", length: tsk.count, max: maxSTARFieldChars)
            }
            guard (1...maxSTARFieldChars).contains(act.count) else {
                throw ReferenceValidationError.invalidSTARField(field: "action", length: act.count, max: maxSTARFieldChars)
            }
            guard (1...maxSTARFieldChars).contains(res.count) else {
                throw ReferenceValidationError.invalidSTARField(field: "result", length: res.count, max: maxSTARFieldChars)
            }
        case .answer:
            guard ref.star == nil else {
                throw ReferenceValidationError.starPresentForAnswerKind
            }
        }

        // Source item IDs
        guard ref.sourceKnowledgeItemIDs.count <= maxSourceItemIDs else {
            throw ReferenceValidationError.tooManySourceKnowledgeItemIDs(count: ref.sourceKnowledgeItemIDs.count, max: maxSourceItemIDs)
        }
        var seenSourceIDs = Set<String>()
        for id in ref.sourceKnowledgeItemIDs {
            guard (1...maxSourceItemIDChars).contains(id.count) else {
                throw ReferenceValidationError.invalidSourceKnowledgeItemID(id)
            }
            guard !seenSourceIDs.contains(id) else {
                throw ReferenceValidationError.duplicateSourceKnowledgeItemID(id)
            }
            seenSourceIDs.insert(id)
        }

        // Boundary item IDs
        guard ref.sourceBoundaryItemIDs.count <= maxSourceItemIDs else {
            throw ReferenceValidationError.tooManySourceBoundaryItemIDs(count: ref.sourceBoundaryItemIDs.count, max: maxSourceItemIDs)
        }
        var seenBoundaryIDs = Set<String>()
        for id in ref.sourceBoundaryItemIDs {
            guard (1...maxSourceItemIDChars).contains(id.count) else {
                throw ReferenceValidationError.invalidSourceBoundaryItemID(id)
            }
            guard !seenBoundaryIDs.contains(id) else {
                throw ReferenceValidationError.duplicateSourceBoundaryItemID(id)
            }
            seenBoundaryIDs.insert(id)
            guard seenSourceIDs.contains(id) else {
                throw ReferenceValidationError.sourceBoundaryNotSubsetOfSourceKnowledge(id)
            }
        }

        // Profile metadata
        if ref.profileID == nil {
            guard ref.profileName == nil, ref.company == nil, ref.roleTitle == nil else {
                throw ReferenceValidationError.profileMetadataWithoutProfileID
            }
        } else {
            if let name = ref.profileName {
                let trimmed = normalizeFieldText(name)
                guard (1...maxProfileNameChars).contains(trimmed.count) else {
                    throw ReferenceValidationError.invalidProfileName(length: trimmed.count, max: maxProfileNameChars)
                }
            }
            if let company = ref.company {
                let trimmed = normalizeFieldText(company)
                guard (1...maxCompanyChars).contains(trimmed.count) else {
                    throw ReferenceValidationError.invalidCompany(length: trimmed.count, max: maxCompanyChars)
                }
            }
            if let role = ref.roleTitle {
                let trimmed = normalizeFieldText(role)
                guard (1...maxRoleTitleChars).contains(trimmed.count) else {
                    throw ReferenceValidationError.invalidRoleTitle(length: trimmed.count, max: maxRoleTitleChars)
                }
            }
        }

        // Occurrence count
        guard (1...maxOccurrenceCount).contains(ref.occurrenceCount) else {
            throw ReferenceValidationError.invalidOccurrenceCount(ref.occurrenceCount)
        }

        // Status vs promotedKnowledgeItemID
        switch ref.status {
        case .unverified:
            guard ref.promotedKnowledgeItemID == nil else {
                throw ReferenceValidationError.unverifiedHasPromotedItemID
            }
        case .promoted:
            guard let itemID = ref.promotedKnowledgeItemID else {
                throw ReferenceValidationError.promotedMissingItemID
            }
            let trimmedID = normalizeFieldText(itemID)
            guard (1...maxPromotedItemIDChars).contains(trimmedID.count) else {
                throw ReferenceValidationError.invalidPromotedItemID(length: trimmedID.count, max: maxPromotedItemIDChars)
            }
        }

        // Timestamps (finite and monotonic)
        guard ref.createdAt.timeIntervalSince1970.isFinite,
              ref.updatedAt.timeIntervalSince1970.isFinite,
              ref.lastSeenAt.timeIntervalSince1970.isFinite else {
            throw ReferenceValidationError.invalidTimestamps("Timestamps must be finite.")
        }
        guard ref.createdAt <= ref.updatedAt else {
            throw ReferenceValidationError.invalidTimestamps("createdAt (\(ref.createdAt)) must be <= updatedAt (\(ref.updatedAt)).")
        }
        guard ref.createdAt <= ref.lastSeenAt else {
            throw ReferenceValidationError.invalidTimestamps("createdAt (\(ref.createdAt)) must be <= lastSeenAt (\(ref.lastSeenAt)).")
        }

        // Encoded record size
        let recordData = try recordEncoder.encode(ref)
        guard recordData.count <= maxRecordBytes else {
            throw ReferenceValidationError.recordPayloadTooLarge(bytes: recordData.count, limit: maxRecordBytes)
        }
    }
}

/// Deterministic exact deduplication helper for references.
public enum ReferenceDeduplicator {
    public static func normalizeQuestion(_ text: String) -> String {
        let canonical = text.precomposedStringWithCanonicalMapping
        return TextNormalizer.normalize(canonical)
    }

    public static func matches(
        reference: UnverifiedReference,
        kind: ReferenceKind,
        route: ReferenceRoute,
        profileID: UUID?,
        normalizedQuestion: String
    ) -> Bool {
        guard reference.kind == kind else { return false }
        guard reference.route.primary == route.primary else { return false }
        guard reference.route.secondary == route.secondary else { return false }
        guard reference.profileID == profileID else { return false }

        let originalNorm = normalizeQuestion(reference.originalQuestion)
        if originalNorm == normalizedQuestion {
            return true
        }
        for associated in reference.associatedQuestions {
            if normalizeQuestion(associated) == normalizedQuestion {
                return true
            }
        }
        return false
    }

    public static func findDuplicate(
        in references: [UnverifiedReference],
        kind: ReferenceKind,
        route: ReferenceRoute,
        profileID: UUID?,
        questionText: String
    ) -> UnverifiedReference? {
        let normalized = normalizeQuestion(questionText)
        guard !normalized.isEmpty else { return nil }

        let matching = references.filter { ref in
            matches(
                reference: ref,
                kind: kind,
                route: route,
                profileID: profileID,
                normalizedQuestion: normalized
            )
        }

        // If multiple legacy records match, choose earliest createdAt then lexicographically smallest lowercase UUID.
        return matching.min { a, b in
            if a.createdAt != b.createdAt {
                return a.createdAt < b.createdAt
            }
            return a.id.uuidString.lowercased() < b.id.uuidString.lowercased()
        }
    }
}
