import Foundation

/// Represents a reconstructed interviewer question/turn across one or more transcript chunks.
public struct AssembledQuestion: Equatable, Sendable {
    public let text: String
    public let lineCount: Int
    public let startedAt: Date?
    public let endedAt: Date?
    public let containsScenarioCue: Bool

    public init(
        text: String,
        lineCount: Int,
        startedAt: Date?,
        endedAt: Date?,
        containsScenarioCue: Bool
    ) {
        self.text = text
        self.lineCount = lineCount
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.containsScenarioCue = containsScenarioCue
    }

    public static let empty = AssembledQuestion(
        text: "",
        lineCount: 0,
        startedAt: nil,
        endedAt: nil,
        containsScenarioCue: false
    )
}

/// Assembles interviewer chunks belonging to the current unconsumed conversational turn or scenario.
public final class QuestionAssembler: Sendable {
    /// Legacy lookback constants preserved for API compatibility; no longer used to truncate turns.
    public static let maxAdjacentGapSeconds: TimeInterval = 8.0
    public static let normalLookbackSeconds: TimeInterval = 45.0
    public static let scenarioLookbackSeconds: TimeInterval = 60.0

    /// Maximum character safety limit for an assembled interviewer turn.
    public static let maxCharacterLimit: Int = 4000

    /// Legacy scenario cues preserved for diagnostic and metadata compatibility.
    /// Note: Scenario cues no longer govern transcript retention or lookback windows.
    public static let scenarioCues: [String] = [
        "imagine",
        "suppose",
        "let's say",
        "lets say",
        "scenario",
        "situation",
        "what would you do",
        "how would you handle",
        "how would you approach",
        "supplier delay",
        "shortage",
        "deadline",
        "customer order",
        "conflict",
        "stockout",
        "out of stock",
        "forecast drops",
        "forecast accuracy"
    ]

    public init() {}

    /// Determines the transcript slice strictly after the last consumed Them line.
    /// If `lastConsumedID` is found in `lines`, lines after that index are returned.
    /// If `lastConsumedID` is not found, but `lastConsumedAt` is provided, lines with
    /// timestamp strictly greater than `lastConsumedAt` are returned.
    /// If neither marker is present, all lines are returned.
    static func unconsumedLines(
        from lines: [TranscriptLine],
        lastConsumedID: UUID? = nil,
        lastConsumedAt: Date? = nil
    ) -> [TranscriptLine] {
        if let lastConsumedID,
           let index = lines.firstIndex(where: { $0.id == lastConsumedID }) {
            return Array(lines[(index + 1)...])
        } else if let lastConsumedAt {
            return lines.filter { $0.at > lastConsumedAt }
        } else {
            return lines
        }
    }

    /// Assembles the current interviewer question from unconsumed transcript lines.
    /// Walks backwards from the latest interviewer (.them) chunk, including all interviewer
    /// lines belonging to the current unconsumed turn, stopping defensively on any candidate (.you)
    /// line. Turn boundaries are governed by the consumed marker and candidate speech, not by
    /// arbitrary inter-chunk pause durations or lookback time windows.
    func assemble(
        from lines: [TranscriptLine],
        afterConsumedID: UUID? = nil,
        afterConsumedAt: Date? = nil
    ) -> AssembledQuestion {
        let lines = Self.unconsumedLines(
            from: lines,
            lastConsumedID: afterConsumedID,
            lastConsumedAt: afterConsumedAt
        )
        guard !lines.isEmpty else { return .empty }

        // Find the index of the latest "Them" line
        guard let latestThemIndex = lines.lastIndex(where: { $0.speaker == .them }) else {
            return .empty
        }

        let latestLine = lines[latestThemIndex]
        var candidateLines: [TranscriptLine] = [latestLine]

        // Collect contiguous .them lines walking backwards until a candidate (.you) boundary
        if latestThemIndex > 0 {
            for idx in stride(from: latestThemIndex - 1, through: 0, by: -1) {
                let candidate = lines[idx]

                // Stop immediately on a "You" line as a defensive turn boundary
                guard candidate.speaker == .them else {
                    break
                }

                candidateLines.append(candidate)
            }
        }

        // candidateLines has lines from newest to oldest. Reverse to get chronological order.
        let chronologicalLines = Array(candidateLines.reversed())
        guard !chronologicalLines.isEmpty else { return .empty }

        // Compute scenario cues for diagnostic/metadata compatibility
        let fullCandidateText = chronologicalLines.map { $0.content }.joined(separator: " ").lowercased()
        let hasScenarioCue = Self.scenarioCues.contains { cue in
            fullCandidateText.contains(cue)
        }

        // Join lines with newline
        var joinedText = chronologicalLines.map { $0.content }.joined(separator: "\n")

        // Enforce maxCharacterLimit (keep newest content if trimming needed)
        if joinedText.count > Self.maxCharacterLimit {
            let overflow = joinedText.count - Self.maxCharacterLimit
            let startIndex = joinedText.index(joinedText.startIndex, offsetBy: overflow)
            joinedText = String(joinedText[startIndex...])
        }

        return AssembledQuestion(
            text: joinedText,
            lineCount: chronologicalLines.count,
            startedAt: chronologicalLines.first?.at,
            endedAt: chronologicalLines.last?.at,
            containsScenarioCue: hasScenarioCue
        )
    }

    /// Phone Mode receives both voices through the microphone (`.you`) path. Treat all
    /// new mic lines as mixed conversation and keep the newest bounded text.
    func assemblePhoneConversation(from lines: [TranscriptLine]) -> AssembledQuestion {
        let micLines = lines.filter { $0.speaker == .you }
        guard !micLines.isEmpty else { return .empty }

        var text = micLines.map(\.content).joined(separator: "\n")
        if text.count > Self.maxCharacterLimit {
            text = String(text.suffix(Self.maxCharacterLimit))
        }
        let lowered = text.lowercased()
        return AssembledQuestion(
            text: text,
            lineCount: micLines.count,
            startedAt: micLines.first?.at,
            endedAt: micLines.last?.at,
            containsScenarioCue: Self.scenarioCues.contains { lowered.contains($0) }
        )
    }

    /// Phone Mode local routing/retrieval hint from the latest new microphone chunk.
    /// Used only as a narrow local hint for QuestionRouter and KnowledgeRetriever;
    /// does not infer speaker identity.
    func assemblePhoneRoutingHint(from lines: [TranscriptLine]) -> AssembledQuestion {
        guard let latest = lines.last(where: { $0.speaker == .you && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            return .empty
        }
        var text = latest.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count > Self.maxCharacterLimit {
            text = String(text.suffix(Self.maxCharacterLimit))
        }
        let lowered = text.lowercased()
        return AssembledQuestion(
            text: text,
            lineCount: 1,
            startedAt: latest.at,
            endedAt: latest.at,
            containsScenarioCue: Self.scenarioCues.contains { lowered.contains($0) }
        )
    }
}
