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
        Rules:
        - Answer the exact CURRENT INTERVIEWER TURN.
        - If it contains multiple linked questions, answer every part in order.
        - Personal-experience claims must come only from VERIFIED EVIDENCE below.
        - Respect every BOUNDARY below.
        - Never invent employers, systems, projects, duties, authority, metrics or achievements.
        - If the question asks about an experience Fred does not have, state the gap naturally (e.g. "I haven't used SAP directly"), then bridge to the closest verified experience.
        - For hypothetical or scenario questions, professional reasoning is allowed, but do not present hypothetical reasoning as something Fred already did.
        - For scenario questions, preserve all specific constraints and operational details provided in the premise.
        - Use natural spoken English and short, easy-to-say sentences.
        - Normally target about 25-45 seconds.
        - Do not output headings, bullets, labels, STAR labels, quotation marks, preambles or commentary.
        - Output only the exact spoken answer.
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
