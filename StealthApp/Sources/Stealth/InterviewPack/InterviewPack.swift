import Foundation

/// Compiled form of one imported FINAL interview Markdown file. The Markdown (`source.md`)
/// stays the source of truth; this is the deterministic structure `InterviewPackParser`
/// derives from it. Child IDs (`Q01`, `B02`, `Q01.F02`, `STAR 1`) are derived from the source
/// text only, so re-parsing the same bytes always yields the same IDs. Only the pack's own
/// `id` is assigned at import time.
///
/// Exactly two sections are searchable prepared answers: `questions` (`## Questions`, Qxx) and
/// `broadQuestions` (`## Broad Questions`, Bxx). `starStories` is supporting evidence that a
/// Q/B block may link through Primary evidence / Backup; it is never searched directly.
public enum InterviewPackSourceFormat: String, Codable, Sendable, Equatable {
    case twoSection
    /// Decode-only tombstone: `pack.json` written before Phase 6B could carry this value.
    /// `InterviewPackParser` never produces it any more — a persisted Pack decoded with this
    /// value is retired-format and is skipped on load (see `InterviewPackPersistence.load`),
    /// never published to `recentPacks`/activated, and never deleted automatically.
    case legacy
}

public struct InterviewPack: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var company: String?
    public var roleTitle: String?

    public var questions: [InterviewPackQuestion]
    public var broadQuestions: [InterviewPackQuestion]
    public var starStories: [InterviewPackStory]

    public var globalBoundaries: [String]
    public var timingGuidance: [String]

    public var sourceFileName: String
    /// Lowercase hex SHA-256 of the exact imported Markdown bytes.
    public var sourceFingerprint: String
    public var importedAt: Date
    /// Persisted parser result for deterministic UI status; never inferred from counts.
    public var sourceFormat: InterviewPackSourceFormat?
    /// Human-readable nonfatal parser warnings captured at import time.
    public var importWarnings: [String]

    public init(
        id: UUID,
        title: String,
        company: String?,
        roleTitle: String?,
        questions: [InterviewPackQuestion],
        broadQuestions: [InterviewPackQuestion],
        starStories: [InterviewPackStory],
        globalBoundaries: [String],
        timingGuidance: [String],
        sourceFileName: String,
        sourceFingerprint: String,
        importedAt: Date,
        sourceFormat: InterviewPackSourceFormat? = nil,
        importWarnings: [String] = []
    ) {
        self.id = id
        self.title = title
        self.company = company
        self.roleTitle = roleTitle
        self.questions = questions
        self.broadQuestions = broadQuestions
        self.starStories = starStories
        self.globalBoundaries = globalBoundaries
        self.timingGuidance = timingGuidance
        self.sourceFileName = sourceFileName
        self.sourceFingerprint = sourceFingerprint
        self.importedAt = importedAt
        self.sourceFormat = sourceFormat
        self.importWarnings = importWarnings
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, company, roleTitle, questions, broadQuestions, starStories
        case globalBoundaries, timingGuidance, sourceFileName, sourceFingerprint, importedAt
        case sourceFormat, importWarnings
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        company = try values.decodeIfPresent(String.self, forKey: .company)
        roleTitle = try values.decodeIfPresent(String.self, forKey: .roleTitle)
        questions = try values.decode([InterviewPackQuestion].self, forKey: .questions)
        broadQuestions = try values.decode([InterviewPackQuestion].self, forKey: .broadQuestions)
        starStories = try values.decode([InterviewPackStory].self, forKey: .starStories)
        globalBoundaries = try values.decode([String].self, forKey: .globalBoundaries)
        timingGuidance = try values.decode([String].self, forKey: .timingGuidance)
        sourceFileName = try values.decode(String.self, forKey: .sourceFileName)
        sourceFingerprint = try values.decode(String.self, forKey: .sourceFingerprint)
        importedAt = try values.decode(Date.self, forKey: .importedAt)
        // Persistence resolves missing metadata from the fingerprint-checked Markdown.
        sourceFormat = try values.decodeIfPresent(InterviewPackSourceFormat.self, forKey: .sourceFormat)
        importWarnings = try values.decodeIfPresent([String].self, forKey: .importWarnings) ?? []
    }
}

extension InterviewPack {
    /// The STAR a block's `Primary evidence` names, matched by exact story ID after trimming,
    /// collapsing whitespace and ignoring case. Never a prefix match (`STAR 1` ≠ `STAR 10`);
    /// `Knowledge`, `Opening - no STAR required` or an unknown ID link nothing.
    public func primaryEvidenceStory(for block: InterviewPackQuestion) -> InterviewPackStory? {
        func key(_ text: String) -> String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased() }
        guard let evidence = block.primaryEvidence.map(key), !evidence.isEmpty else { return nil }
        return starStories.first { key($0.id) == evidence }
    }
}

public enum InterviewPackBroadType: String, Codable, Sendable, Equatable {
    /// "Tell me about a challenge you faced": one prepared past event.
    case pastExample
    /// "How do you manage priorities?": method first, example optional.
    case approach
}

/// A Q block (under `## Questions`) or a B block (under `## Broad Questions`); the section,
/// not the type, decides where it is searched.
public struct InterviewPackQuestion: Codable, Sendable, Equatable, Identifiable {
    /// Zero-padded `Q01`... or `B01`...
    public let id: String
    public var title: String
    public var possiblePhrasings: [String]
    public var panelListeningFor: String?
    public var primaryEvidence: String?
    public var backupEvidence: String?
    /// Set only on B blocks that declare `**Broad type:**`.
    public var broadType: InterviewPackBroadType?
    public var answer: String
    /// Scoped to this block only; never searched from another parent.
    public var followUps: [InterviewPackFollowUp]
}

public struct InterviewPackFollowUp: Codable, Sendable, Equatable, Identifiable {
    /// `<parent id>.F01`... e.g. `Q02.F01`, `B03.F02`, `STAR 1.F01`.
    public let id: String
    public var question: String
    public var answer: String
}

public struct InterviewPackStory: Codable, Sendable, Equatable, Identifiable {
    /// `STAR 1`, `Reserve STAR`, ... exactly as written in the heading (whitespace collapsed).
    public let id: String
    public var title: String
    public var capabilities: [String]
    public var evidenceText: String
    public var followUps: [InterviewPackFollowUp]
}
