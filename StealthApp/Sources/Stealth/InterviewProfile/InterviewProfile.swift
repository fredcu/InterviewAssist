import Foundation

/// Root container for the local interview-profile store. Persisted separately from
/// Matrix/Knowledge — Interview Profiles are relevance/emphasis, never personal evidence.
public struct InterviewProfileDocument: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var activeProfileID: UUID?
    public var profiles: [InterviewProfile]

    public init(
        schemaVersion: Int = InterviewProfileDocument.currentSchemaVersion,
        activeProfileID: UUID? = nil,
        profiles: [InterviewProfile] = []
    ) {
        self.schemaVersion = schemaVersion
        self.activeProfileID = activeProfileID
        self.profiles = profiles
    }
}

/// Raised by `InterviewProfile.validated()` when a draft exceeds a declared storage limit.
/// The draft is rejected wholesale rather than truncated, so the caller can show the user
/// what to fix instead of silently losing content.
public enum InterviewProfileValidationError: Error, Equatable, Sendable {
    case nameTooLong
    case companyTooLong
    case roleTitleTooLong
    case jobDescriptionTooLong
    case tooManyRoleContextLines
    case roleContextLineTooLong
    case interviewNotesTooLong

    public var message: String {
        switch self {
        case .nameTooLong:
            return "Profile name is too long (max \(InterviewProfile.maxNameLength) characters)."
        case .companyTooLong:
            return "Company is too long (max \(InterviewProfile.maxCompanyLength) characters)."
        case .roleTitleTooLong:
            return "Role title is too long (max \(InterviewProfile.maxRoleTitleLength) characters)."
        case .jobDescriptionTooLong:
            return "Job description is too long (max \(InterviewProfile.maxJobDescriptionLength) characters)."
        case .tooManyRoleContextLines:
            return "Too many role context lines (max \(InterviewProfile.maxRoleContextLines))."
        case .roleContextLineTooLong:
            return "A role context line is too long (max \(InterviewProfile.maxRoleContextLineLength) characters)."
        case .interviewNotesTooLong:
            return "Interview notes are too long (max \(InterviewProfile.maxInterviewNotesLength) characters)."
        }
    }
}

/// One interview's role context: which company/role this is, the source JD, and which
/// verified Matrix areas should receive relevance emphasis. Never a source of personal
/// evidence — `fullJobDescription`, `roleContextLines`, and `interviewNotes` describe the
/// job, not Fred.
public struct InterviewProfile: Codable, Identifiable, Equatable, Sendable {
    public static let maxNameLength = 120
    public static let maxCompanyLength = 160
    public static let maxRoleTitleLength = 160
    public static let maxJobDescriptionLength = 50_000
    public static let maxRoleContextLines = 8
    public static let maxRoleContextLineLength = 300
    public static let maxInterviewNotesLength = 1_500

    public let id: UUID
    public var name: String
    public var company: String
    public var roleTitle: String

    /// Stored source material only. Never sent wholesale in the live prompt.
    public var fullJobDescription: String

    /// Compact job-side context, extracted locally from the JD and/or user-edited.
    public var roleContextLines: [String]

    /// Optional role/panel notes supplied by the user. Job-side context, not evidence.
    public var interviewNotes: String

    /// Relevance controls only. Reference existing `KnowledgeItem.id` values.
    public var focusItemIDs: [String]
    public var supportingItemIDs: [String]

    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        company: String = "",
        roleTitle: String = "",
        fullJobDescription: String = "",
        roleContextLines: [String] = [],
        interviewNotes: String = "",
        focusItemIDs: [String] = [],
        supportingItemIDs: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.company = company
        self.roleTitle = roleTitle
        self.fullJobDescription = fullJobDescription
        self.roleContextLines = roleContextLines
        self.interviewNotes = interviewNotes
        self.focusItemIDs = focusItemIDs
        self.supportingItemIDs = supportingItemIDs
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Trims incidental whitespace and enforces the declared storage limits, throwing
    /// rather than silently truncating so an over-limit draft is rejected — never
    /// persisted half-written and never quietly cut down (e.g. the full JD).
    public func validated() throws -> InterviewProfile {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.company = company.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.roleTitle = roleTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.fullJobDescription = fullJobDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.interviewNotes = interviewNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.roleContextLines = roleContextLines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard copy.name.count <= Self.maxNameLength else { throw InterviewProfileValidationError.nameTooLong }
        guard copy.company.count <= Self.maxCompanyLength else { throw InterviewProfileValidationError.companyTooLong }
        guard copy.roleTitle.count <= Self.maxRoleTitleLength else { throw InterviewProfileValidationError.roleTitleTooLong }
        guard copy.fullJobDescription.count <= Self.maxJobDescriptionLength else { throw InterviewProfileValidationError.jobDescriptionTooLong }
        guard copy.roleContextLines.count <= Self.maxRoleContextLines else { throw InterviewProfileValidationError.tooManyRoleContextLines }
        guard copy.roleContextLines.allSatisfy({ $0.count <= Self.maxRoleContextLineLength }) else {
            throw InterviewProfileValidationError.roleContextLineTooLong
        }
        guard copy.interviewNotes.count <= Self.maxInterviewNotesLength else { throw InterviewProfileValidationError.interviewNotesTooLong }

        return copy
    }

    /// Enforces the two data-model invariants that must hold no matter what the editor UI
    /// allowed through: an item cannot be both Focus and Support (Focus wins), and a
    /// boundary item can never be role emphasis. Stale IDs (no longer present in the
    /// Matrix) are left as-is here — retrieval ignores them safely at runtime; the editor
    /// surfaces them as a nonfatal warning.
    public func normalized(boundaryItemIDs: Set<String>) -> InterviewProfile {
        var copy = self
        var focus = [String]()
        var seenFocus = Set<String>()
        for id in focusItemIDs where !boundaryItemIDs.contains(id) {
            guard !seenFocus.contains(id) else { continue }
            seenFocus.insert(id)
            focus.append(id)
        }
        var support = [String]()
        var seenSupport = Set<String>()
        for id in supportingItemIDs where !boundaryItemIDs.contains(id) && !seenFocus.contains(id) {
            guard !seenSupport.contains(id) else { continue }
            seenSupport.insert(id)
            support.append(id)
        }
        copy.focusItemIDs = focus
        copy.supportingItemIDs = support
        return copy
    }
}

/// Compact immutable runtime snapshot taken once per answer request. Deliberately does
/// NOT contain the full JD — this makes accidental full-JD prompt injection harder.
public struct ActiveInterviewContext: Equatable, Sendable {
    public let profileID: UUID
    public let profileName: String
    public let company: String
    public let roleTitle: String
    public let roleContextLines: [String]
    public let interviewNotes: String
    public let focusItemIDs: [String]
    public let supportingItemIDs: [String]

    public init(
        profileID: UUID,
        profileName: String,
        company: String,
        roleTitle: String,
        roleContextLines: [String],
        interviewNotes: String,
        focusItemIDs: [String],
        supportingItemIDs: [String]
    ) {
        self.profileID = profileID
        self.profileName = profileName
        self.company = company
        self.roleTitle = roleTitle
        self.roleContextLines = roleContextLines
        self.interviewNotes = interviewNotes
        self.focusItemIDs = focusItemIDs
        self.supportingItemIDs = supportingItemIDs
    }

    public init(profile: InterviewProfile) {
        self.init(
            profileID: profile.id,
            profileName: profile.name,
            company: profile.company,
            roleTitle: profile.roleTitle,
            roleContextLines: profile.roleContextLines,
            interviewNotes: profile.interviewNotes,
            focusItemIDs: profile.focusItemIDs,
            supportingItemIDs: profile.supportingItemIDs
        )
    }
}
