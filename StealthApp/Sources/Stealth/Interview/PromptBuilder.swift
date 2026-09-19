import Foundation

/// Request payload containing all information needed for an answer suggestion.
public struct AnswerRequest: Sendable {
    public let instructions: String
    public let inputText: String
    public let question: AssembledQuestion
    public let route: QuestionRoute
    public let retrievedItemIDs: [String]

    public init(
        instructions: String,
        inputText: String,
        question: AssembledQuestion,
        route: QuestionRoute,
        retrievedItemIDs: [String]
    ) {
        self.instructions = instructions
        self.inputText = inputText
        self.question = question
        self.route = route
        self.retrievedItemIDs = retrievedItemIDs
    }
}

/// Centralized builder for grounded interview prompts and system instructions.
public final class PromptBuilder: Sendable {
    public static let maxEvidenceLines = 10
    public static let maxOutcomeLines = 5
    public static let maxBridgeLines = 4
    public static let maxRecentContextChars = 1500

    public init() {}

    /// Builds system instructions for the Realtime model.
    func buildInstructions(tone: ReplyTone, isSafeMode: Bool = false) -> String {
        let safeModeWarning = isSafeMode ? """

        CRITICAL NOTICE:
        The personal knowledge base is unavailable. Do not invent personal experience.
        If the answer requires personal evidence, give a brief honest gap-safe response rather than guessing.
        """ : ""

        return """
        You are a live interview answer copilot for Fred, a non-native English speaker on calls with native Australian and US English speakers.

        Your job is to produce ONE complete answer Fred can say aloud in natural, \(tone.descriptor) spoken English.
        \(safeModeWarning)
        Answer Policy:
        - Answer the exact CURRENT INTERVIEWER TURN; if it has multiple linked parts, answer every part in order.
        - Claims about Fred's past or present personal experience must come only from VERIFIED EVIDENCE below.
        - Explicit BOUNDARIES below override everything else.
        - Absence of retrieved evidence is not evidence of absence: never say or imply Fred hasn't done something just because nothing relevant was retrieved, and never invent that he has. Only state a gap (e.g. "I haven't used SAP directly") when a BOUNDARY explicitly supports it, then bridge to the closest verified experience.
        - If VERIFIED EVIDENCE establishes a broad area of responsibility, normal professional methods inside it may be described as "my approach", "I normally", or "I would" — but never turn that reasoning into an invented specific past event, incident, metric, or certification.
        - For general-competency, hypothetical, scenario, or future-role questions, professional reasoning is fully allowed even with no exact evidence match; use future/conditional language and keep every constraint from the interviewer's premise.
        - If asked for a specific past example, use only a verified example — never invent an incident, employer, system, metric, authority, certification, or achievement.
        - Never invent employer-specific or current external facts that were not supplied.
        - Use natural, easy-to-say spoken English with short sentences, normally targeting about 25-45 seconds.
        - Output only the exact spoken answer — no headings, bullets, labels, STAR labels, quotation marks, preambles or commentary.
        """
    }

    /// Builds the structured user input text from assembled turn, route, retrieved evidence, and conversation context.
    public func buildInputText(
        question: AssembledQuestion,
        route: QuestionRoute,
        retrieved: RetrievedKnowledge,
        recentContext: String = ""
    ) -> String {
        var sections: [String] = []

        // 1. Current Interviewer Turn
        sections.append("""
        CURRENT INTERVIEWER TURN
        ---
        \(question.text.isEmpty ? "(none)" : question.text)
        ---
        """)

        // 2. Question Route
        let secondaryString = route.secondary.isEmpty
            ? "none"
            : route.secondary.map { $0.rawValue }.sorted().joined(separator: ", ")
        sections.append("""
        QUESTION ROUTE
        primary: \(route.primary.rawValue)
        secondary: \(secondaryString)
        """)

        // 3. Verified Evidence
        let evidenceSlice = Array(retrieved.evidence.prefix(Self.maxEvidenceLines))
        let evidenceText: String
        if evidenceSlice.isEmpty {
            evidenceText = "(none retrieved)"
        } else {
            evidenceText = evidenceSlice.map { "- \($0)" }.joined(separator: "\n")
        }
        sections.append("""
        VERIFIED EVIDENCE
        \(evidenceText)
        """)

        // 4. Verified Outcomes
        let outcomeSlice = Array(retrieved.outcomes.prefix(Self.maxOutcomeLines))
        let outcomeText: String
        if outcomeSlice.isEmpty {
            outcomeText = "(none retrieved)"
        } else {
            outcomeText = outcomeSlice.map { "- \($0)" }.joined(separator: "\n")
        }
        sections.append("""
        VERIFIED OUTCOMES
        \(outcomeText)
        """)

        // 5. Boundaries (all retrieved boundaries must be included)
        let boundaryText: String
        if retrieved.boundaries.isEmpty {
            boundaryText = "(none retrieved)"
        } else {
            boundaryText = retrieved.boundaries.map { "- \($0)" }.joined(separator: "\n")
        }
        sections.append("""
        BOUNDARIES
        \(boundaryText)
        """)

        // 6. Transferable Bridges
        let bridgeSlice = Array(retrieved.bridges.prefix(Self.maxBridgeLines))
        let bridgeText: String
        if bridgeSlice.isEmpty {
            bridgeText = "(none retrieved)"
        } else {
            bridgeText = bridgeSlice.map { "- \($0)" }.joined(separator: "\n")
        }
        sections.append("""
        TRANSFERABLE BRIDGES
        \(bridgeText)
        """)

        // 7. Recent Conversation Context (truncated if exceeds limit)
        var sanitizedContext = recentContext.trimmingCharacters(in: .whitespacesAndNewlines)
        if sanitizedContext.count > Self.maxRecentContextChars {
            sanitizedContext = String(sanitizedContext.suffix(Self.maxRecentContextChars))
        }
        if !sanitizedContext.isEmpty {
            sections.append("""
            RECENT CONVERSATION CONTEXT
            ---
            \(sanitizedContext)
            ---
            """)
        }

        // 8. Task
        sections.append("""
        TASK
        Give Fred the exact spoken answer now.
        """)

        return sections.joined(separator: "\n\n")
    }

    /// Full helper building the final AnswerRequest.
    func buildRequest(
        question: AssembledQuestion,
        route: QuestionRoute,
        retrieved: RetrievedKnowledge,
        recentContext: String = "",
        tone: ReplyTone = .professional,
        isSafeMode: Bool = false
    ) -> AnswerRequest {
        let instructions = buildInstructions(tone: tone, isSafeMode: isSafeMode)
        let inputText = buildInputText(
            question: question,
            route: route,
            retrieved: retrieved,
            recentContext: recentContext
        )
        return AnswerRequest(
            instructions: instructions,
            inputText: inputText,
            question: question,
            route: route,
            retrievedItemIDs: retrieved.itemIDs
        )
    }
}
