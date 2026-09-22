import Foundation

/// Compiled form of one imported FINAL interview Markdown file. The Markdown (`source.md`)
/// stays the source of truth; this is the deterministic structure `InterviewPackParser`
/// derives from it. Child IDs (`Q01`, `Q01.F02`, `STAR 1`, `QA.erp-wms-sap`) are derived
/// from the source text only, so re-parsing the same bytes always yields the same IDs.
/// Only the pack's own `id` is assigned at import time.
public struct InterviewPack: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var company: String?
    public var roleTitle: String?

    public var primaryQuestions: [InterviewPackQuestion]
    public var quickAnswers: [InterviewPackQuickAnswer]
    public var starStories: [InterviewPackStory]

    public var globalBoundaries: [String]
    public var timingGuidance: [String]

    public var sourceFileName: String
    /// Lowercase hex SHA-256 of the exact imported Markdown bytes.
    public var sourceFingerprint: String
    public var importedAt: Date
}

public struct InterviewPackQuestion: Codable, Sendable, Equatable, Identifiable {
    /// Zero-padded `Q01`...
    public let id: String
    public var title: String
    public var likelyVariants: [String]
    public var panelListeningFor: String?
    public var primaryEvidence: String?
    public var backupEvidence: String?
    public var spokenAnswer: String
    public var followUps: [InterviewPackFollowUp]
}

public struct InterviewPackFollowUp: Codable, Sendable, Equatable, Identifiable {
    /// `<parent id>.F01`... in document order, e.g. `Q02.F01` or `STAR 1.F01`.
    public let id: String
    public var question: String
    public var spokenAnswer: String
}

public struct InterviewPackQuickAnswer: Codable, Sendable, Equatable, Identifiable {
    /// `QA.<slug of heading>`, suffixed `-2`, `-3`... on collision.
    public let id: String
    public var title: String
    public var spokenAnswer: String
}

public struct InterviewPackStory: Codable, Sendable, Equatable, Identifiable {
    /// `STAR 1`, `Reserve STAR`, ... exactly as written in the heading (whitespace collapsed).
    public let id: String
    public var title: String
    public var capabilities: [String]
    public var evidenceText: String
    public var followUps: [InterviewPackFollowUp]
}
