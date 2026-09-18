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

/// Assembles consecutive interviewer chunks into a coherent conversational turn or scenario.
public final class QuestionAssembler: Sendable {
    public static let maxAdjacentGapSeconds: TimeInterval = 8.0
    public static let normalLookbackSeconds: TimeInterval = 45.0
    public static let scenarioLookbackSeconds: TimeInterval = 60.0
    public static let maxCharacterLimit: Int = 4000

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

    /// Assembles the current interviewer question from transcript lines, optionally
    /// constraining to lines strictly after a consumed marker.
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
        var lastIncludedTime = latestLine.at

        // Step 1: Collect contiguous .them lines walking backwards within max scenario lookback
        if latestThemIndex > 0 {
            for idx in stride(from: latestThemIndex - 1, through: 0, by: -1) {
                let candidate = lines[idx]

                // Stop immediately on a "You" line
                guard candidate.speaker == .them else {
                    break
                }

                // Stop when time gap between adjacent lines exceeds 8 seconds
                let gap = abs(lastIncludedTime.timeIntervalSince(candidate.at))
                if gap > Self.maxAdjacentGapSeconds {
                    break
                }

                // Stop if outside maximum scenario lookback (60s from latest line)
                let totalSpan = abs(latestLine.at.timeIntervalSince(candidate.at))
                if totalSpan > Self.scenarioLookbackSeconds {
                    break
                }

                candidateLines.append(candidate)
                lastIncludedTime = candidate.at
            }
        }

        // candidateLines has lines from newest to oldest. Reverse to get chronological order.
        var chronologicalLines = Array(candidateLines.reversed())

        // Check if candidate lines contain scenario cues
        let fullCandidateText = chronologicalLines.map { $0.content }.joined(separator: " ").lowercased()
        let hasScenarioCue = Self.scenarioCues.contains { cue in
            fullCandidateText.contains(cue)
        }

        // If no scenario cue exists, enforce the normal 45-second lookback
        if !hasScenarioCue {
            chronologicalLines = chronologicalLines.filter { line in
                abs(latestLine.at.timeIntervalSince(line.at)) <= Self.normalLookbackSeconds
            }
        }

        guard !chronologicalLines.isEmpty else { return .empty }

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
}
