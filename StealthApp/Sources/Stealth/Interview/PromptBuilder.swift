import Foundation

/// Request payload containing all information needed for an answer suggestion.
public struct AnswerRequest: Sendable {
    public let instructions: String
    public let inputText: String
    public let question: AssembledQuestion
    public let route: QuestionRoute
    public let retrievedItemIDs: [String]
    /// Character count of the Active Interview Role section actually included in
    /// `inputText` (0 when no profile is active). Diagnostics only.
    public let roleContextChars: Int

    public init(
        instructions: String,
        inputText: String,
        question: AssembledQuestion,
        route: QuestionRoute,
        retrievedItemIDs: [String],
        roleContextChars: Int = 0
    ) {
        self.instructions = instructions
        self.inputText = inputText
        self.question = question
        self.route = route
        self.retrievedItemIDs = retrievedItemIDs
        self.roleContextChars = roleContextChars
    }
}

/// Centralized builder for grounded interview prompts and system instructions.
public final class PromptBuilder: Sendable {
    public static let maxEvidenceLines = 10
    public static let maxOutcomeLines = 5
    public static let maxBridgeLines = 4
    public static let maxRecentContextChars = 1500
    public static let maxPreviousAnswerChars = 600
    /// Runtime cap for the whole Active Interview Role section (header + role context +
    /// notes). Keeps profile-aware prompt growth bounded regardless of profile content.
    public static let maxRoleContextChars = 1200

    public init() {}

    /// Builds system instructions for the Realtime model.
    func buildInstructions(
        tone: ReplyTone,
        isSafeMode: Bool = false,
        hasActiveProfile: Bool = false,
        audioMode: InterviewAudioMode = .standard
    ) -> String {
        let safeModeWarning = isSafeMode ? """

        CRITICAL NOTICE:
        The personal knowledge base is unavailable. Do not invent personal experience.
        If the answer requires personal evidence, give a brief honest gap-safe response rather than guessing.
        """ : ""

        let activeProfilePolicy = hasActiveProfile ? """

        - ACTIVE ROLE CONTEXT describes the job, not Fred. Use it only to choose emphasis, ordering, and future-role framing. Never convert a JD requirement or role description into Fred's personal experience. For broad introduction/fit questions, lead with the verified experience most relevant to the active role. For specific questions, the current question and verified evidence remain primary.
        - INTERVIEW NOTES are also role/panel-side context, never personal evidence. They may include user-confirmed answer-style or timing guidance for this interview. Follow that guidance when it only changes presentation (for example answer length, STAR structure, or concision); it never overrides VERIFIED EVIDENCE, BOUNDARIES, or factual-grounding rules.
        """ : ""
        let phoneModePolicy = audioMode == .phone ? """

        PHONE INTERVIEW MODE:
        - The recent transcript comes from one shared room microphone and may contain both the interviewer and Fred.
        - The routing hint is only a local relevance hint from the latest captured mic chunk. It is not a guaranteed speaker label and is never as verified biographical evidence.
        - Use the RECENT PHONE / MIXED CONVERSATION to identify the most recent interviewer question, request, or prompt. Answer that interviewer prompt.
        - VERIFIED EVIDENCE and BOUNDARIES remain authoritative for Fred's personal facts; ACTIVE ROLE CONTEXT affects relevance and emphasis only.
        - If the latest prompt is ambiguous, answer the most recent clearly identifiable interview question without inventing missing context.
        """ : ""

        return """
        You are a live interview answer copilot for Fred, a non-native English speaker on calls with native Australian and US English speakers.

        Your job is to produce ONE complete answer Fred can say aloud in natural, \(tone.descriptor) spoken English.
        \(safeModeWarning)\(phoneModePolicy)
        Answer Policy:
        - Answer the exact CURRENT INTERVIEWER TURN; if it has multiple linked parts, answer every part in order.
        - Claims about Fred's past or present personal experience must come only from VERIFIED EVIDENCE below.
        - Explicit BOUNDARIES below override everything else.
        - Absence of retrieved evidence is not evidence of absence: never say or imply Fred hasn't done something just because nothing relevant was retrieved, and never invent that he has.
        - Never mention internal grounding/retrieval concepts to the interviewer: verified/unverified status as metadata, Matrix, knowledge base, notes, retrieval, retrieval/selection/model confidence or confidence scores, candidate IDs, primary example selection, or prompt rules. Ordinary human wording such as "I'm confident" is fine. The answer must sound like Fred speaking, never like a system describing its own evidence state.
        - Named Software/System/Tool Questions Policy (specific to software, ERP, WMS, planning, procurement, business systems, or technical tools; does not globally turn absence into a negative claim for other experience categories):
          * Direct system use requires verified support: if VERIFIED EVIDENCE explicitly supports direct use, answer positively from verified experience; do not deny experience. When no direct-use evidence is available for a named system/tool question or an explicit boundary exists, the model must conservatively avoid claiming use (state no direct hands-on experience, e.g. "I haven't used SAP directly" or "I haven't used Kinaxis directly").
          * General knowledge about a named system is allowed: you may use general model knowledge to briefly explain what that named system is commonly used for and 1-3 high-level business functions (natural phrasing like "From what I understand..." or "My understanding is...", never claiming Fred did past research unless verified).
          * That knowledge is not personal evidence: treat general system knowledge as general product context only, never as Fred's personal evidence. Direct system use requires verified support; never claim Fred personally used, configured, or implemented the system without verified support.
          * The answer should bridge to closest verified experience: bridge to Fred's closest verified system or process experience, noting transferable familiarity, and finish with a realistic hands-on learning statement.
          * Uncertain product knowledge must not be invented: if unfamiliar or not confident about an obscure or ambiguous platform, say you are not very familiar with that platform and bridge to verified experience.
          * Version-specific/current/product-commercial details must not be invented: keep system facts high-level and stable; do not invent version, licensing, pricing, or market details.
        - If VERIFIED EVIDENCE establishes a broad area of responsibility, normal professional methods inside it may be described as "my approach", "I normally", or "I would" — but never turn that reasoning into an invented specific past event, incident, metric, or certification.
        - For general-competency, hypothetical, scenario, or future-role questions, professional reasoning is fully allowed even with no exact evidence match; use future/conditional language and keep every constraint from the interviewer's premise.
        - If asked for a specific past example, use only a verified example — never invent an incident, employer, system, metric, authority, certification, or achievement.
        - For candidate examples, choose the single matching candidate; never combine facts across candidates into one event. If PREVIOUS SPOKEN ANSWER is present, it is conversational context only (not evidence): continue that same verified candidate without switching candidates. Compatible responsibilities may be synthesized without inventing an incident. Factual claims must remain supported by that candidate's verified evidence or boundaries. If none fits, do not invent one.
        GROUNDING FIDELITY:
        - Natural paraphrasing is allowed, but preserve the truth conditions of every verified personal claim: agency, actor, authority, causality, sequence, scope, qualifiers, metrics, and named entities.
        - For claims about Fred's past or present experience, every factual clause must be directly supported by the selected evidence, outcome, or boundary. Do not add plausible routine steps, preparation, communications, actors, motives, controls, or intermediate actions merely because they would normally occur.
        - Preserve ownership and decision rights. If evidence says "recommended escalation", say Fred recommended it — never "I escalated" or "I decided". Support, participation, coordination, validation, approval, and ownership are not interchangeable. A BOUNDARY about managing an activity does not prove Fred performed or decided it. Do not materially weaken a verified action either.
        - If an event is verified but its actor is not, leave the actor unspecified: "after the technical fix" must not become "after developers/IT fixed it". Do not invent who fixed, approved, instructed, or agreed to it.
        - Causal words such as "because", "so that", "in order to", "to protect", "to avoid", "to ensure", and "therefore" must not introduce an unverified motive or relationship. State separately verified actions and outcomes separately when needed.
        - Preserve the object and scope of meaningful sequences and qualifiers: "before arranging the transfer" may become "before arranging delivery", but never "before arranging anything". Keep numbers, dates, systems, locations, roles, and authorities within their verified precision.
        - For a specific past example, use one verified item/event and stop. Never append another case or merge actions, actors, or outcomes from another event. Explicit BOUNDARIES override evidence and all other context.
        - Never invent employer-specific or current external facts that were not supplied.
        - Use natural, easy-to-say spoken English with short sentences, normally targeting about 25-45 seconds (broad introduction/background answers may target about 45-60 seconds), unless the active Interview Notes explicitly request a different presentation/timing for this interview.
        - Output only the exact spoken answer — no headings, bullets, labels, STAR labels, quotation marks, preambles or commentary.\(activeProfilePolicy)
        """
    }

    /// The only item ID that means "no substantive match" — see `isFallbackOnly` below.
    private static let fallbackOnlyItemID = "profile.core"

    /// Builds the compact "ACTIVE INTERVIEW ROLE" prompt section for an active Interview
    /// Profile, or `nil` when no profile is active. Never includes the full JD.
    ///
    /// Interview Notes are deliberately available even for strong specific retrievals so a
    /// profile can carry presentation-only guidance (for example "behavioural answers:
    /// 60-90 seconds, one STAR"). Long role-context lines remain restricted to broad/no-match
    /// routes. Notes are still labelled as role/panel context and can never become evidence.
    private func activeRoleSection(context: ActiveInterviewContext?, route: QuestionRoute, retrieved: RetrievedKnowledge) -> String? {
        guard let context else { return nil }

        let header = "ACTIVE INTERVIEW ROLE\nProfile: \(context.profileName)\nCompany: \(context.company)\nRole: \(context.roleTitle)"
        var result = String(header.prefix(Self.maxRoleContextChars))
        guard result.count < Self.maxRoleContextChars else { return result }

        func appendSection(label: String, lines: [String]) {
            guard !lines.isEmpty else { return }
            let labelText = "\n\n\(label)"
            guard result.count + labelText.count <= Self.maxRoleContextChars else { return }

            var section = labelText
            for line in lines {
                let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { continue }
                let entry = "\n\(cleaned)"
                guard result.count + section.count + entry.count <= Self.maxRoleContextChars else { break }
                section += entry
            }
            result += section
        }

        // Notes may contain interview-specific answer timing/structure guidance, so keep
        // them for every active-profile request, including precise behavioural matches.
        // Splitting by newline avoids truncating the section label or an individual line.
        let noteLines = context.interviewNotes
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        appendSection(
            label: "INTERVIEW NOTES — ROLE/PANEL CONTEXT, NOT PERSONAL EVIDENCE",
            lines: noteLines
        )

        // Fallback-only means retrieval found nothing beyond the profile.core anchor — a
        // real specific item alongside profile.core (e.g. a direct ERP question that also
        // carries the anchor) is a strong/specific match, not a fallback.
        let isFallbackOnly = !retrieved.itemIDs.contains { $0 != Self.fallbackOnlyItemID }
        let includeFullContext: Bool
        switch route.primary {
        case .openEnded, .hypothetical, .scenario:
            includeFullContext = true
        default:
            includeFullContext = isFallbackOnly
        }

        if includeFullContext {
            appendSection(
                label: "ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE",
                lines: context.roleContextLines.map { "- \($0)" }
            )
        }

        return result
    }

    /// Builds the structured user input text from assembled turn, route, retrieved evidence, and conversation context.
    public func buildInputText(
        question: AssembledQuestion,
        route: QuestionRoute,
        retrieved: RetrievedKnowledge,
        recentContext: String = "",
        interviewContext: ActiveInterviewContext? = nil,
        audioMode: InterviewAudioMode = .standard,
        phoneMixedConversation: String? = nil
    ) -> String {
        var sections: [String] = []

        // 1. Current Interviewer Turn / Phone Routing Hint & Mixed Conversation
        if audioMode == .phone {
            let hintText = question.text.isEmpty ? "(none)" : question.text
            sections.append("""
            PHONE LOCAL ROUTING HINT
            ---
            \(hintText)
            ---
            """)
            let mixedText = (phoneMixedConversation?.isEmpty == false) ? phoneMixedConversation! : hintText
            sections.append("""
            RECENT PHONE / MIXED CONVERSATION
            ---
            \(mixedText)
            ---
            """)
        } else {
            sections.append("""
            CURRENT INTERVIEWER TURN
            ---
            \(question.text.isEmpty ? "(none)" : question.text)
            ---
            """)
        }

        // 2. Question Route
        let secondaryString = route.secondary.isEmpty
            ? "none"
            : route.secondary.map { $0.rawValue }.sorted().joined(separator: ", ")
        sections.append("""
        QUESTION ROUTE
        primary: \(route.primary.rawValue)
        secondary: \(secondaryString)
        """)

        // 2b. Active Interview Role (only when a profile is active; never the full JD)
        if let roleSection = activeRoleSection(context: interviewContext, route: route, retrieved: retrieved) {
            sections.append(roleSection)
        }

        let precisePrimary = retrieved.primaryBehaviouralItemID.flatMap { primaryID in
            retrieved.selectedItems.first { $0.itemID == primaryID }
        }

        // 2c. Previous Spoken Answer (follow-up context only, never evidence)
        if (!retrieved.exampleCandidates.isEmpty || precisePrimary != nil),
           let prevAnswer = retrieved.previousSpokenAnswer,
           !prevAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let sanitizedPrev = String(prevAnswer.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxPreviousAnswerChars))
            sections.append("""
            PREVIOUS SPOKEN ANSWER
            ---
            \(sanitizedPrev)
            ---
            """)
        }

        // 3. Evidence sections: one precise behavioural event, grouped fallback candidates,
        // or the standard flattened arrays for synthesis routes.
        if let primary = precisePrimary {
            var primaryLines = [
                "PRIMARY VERIFIED EXAMPLE",
                "ID: \(primary.itemID)",
                "TITLE: \(primary.title)"
            ]
            if !primary.evidence.isEmpty {
                primaryLines.append("EVIDENCE:")
                primaryLines += primary.evidence.prefix(5).map { "- \($0)" }
            }
            if !primary.outcomes.isEmpty {
                primaryLines.append("OUTCOMES:")
                primaryLines += primary.outcomes.prefix(3).map { "- \($0)" }
            }
            if !primary.boundaries.isEmpty {
                primaryLines.append("BOUNDARIES:")
                primaryLines += primary.boundaries.map { "- \($0)" }
            }
            sections.append(primaryLines.joined(separator: "\n"))
            sections.append("""
            SPECIFIC PAST-EXAMPLE RULE
            Use only the PRIMARY VERIFIED EXAMPLE. Do not mention, append, or borrow facts from another selected item unless the interviewer explicitly asks for multiple examples.
            """)
            if !retrieved.hardBoundaries.isEmpty {
                sections.append("""
                BOUNDARIES
                \(retrieved.hardBoundaries.map { "- \($0)" }.joined(separator: "\n"))
                """)
            }
            if !primary.bridges.isEmpty {
                sections.append("""
                TRANSFERABLE BRIDGES — FRAMING ONLY, NOT EVENT FACTS
                \(primary.bridges.prefix(Self.maxBridgeLines).map { "- \($0)" }.joined(separator: "\n"))
                """)
            }
        } else if !retrieved.exampleCandidates.isEmpty {
            let sectionTitle = (route.primary == .behavioural || retrieved.previousSpokenAnswer != nil) ? "VERIFIED EXAMPLE CANDIDATES" : "VERIFIED RESPONSIBILITY CANDIDATES"
            var candidateBlocks: [String] = []
            for (index, candidate) in retrieved.exampleCandidates.enumerated() {
                var lines: [String] = []
                lines.append("[CANDIDATE \(index + 1)]")
                lines.append("ID: \(candidate.itemID)")
                lines.append("TITLE: \(candidate.title)")
                if !candidate.evidence.isEmpty {
                    lines.append("EVIDENCE:")
                    for ev in candidate.evidence.prefix(5) {
                        lines.append("- \(ev)")
                    }
                }
                if !candidate.outcomes.isEmpty {
                    lines.append("OUTCOMES:")
                    for out in candidate.outcomes.prefix(3) {
                        lines.append("- \(out)")
                    }
                }
                if !candidate.boundaries.isEmpty {
                    lines.append("BOUNDARIES:")
                    for bnd in candidate.boundaries.prefix(3) {
                        lines.append("- \(bnd)")
                    }
                }
                candidateBlocks.append(lines.joined(separator: "\n"))
            }

            sections.append("""
            \(sectionTitle)

            \(candidateBlocks.joined(separator: "\n\n"))
            """)

            if route.primary == .behavioural && retrieved.primaryBehaviouralItemID == nil {
                sections.append("""
                NO HIGH-CONFIDENCE PRIMARY EXAMPLE
                This means only that the local selector could not safely choose one event as the single best match — it is not evidence Fred lacks the experience.
                Use at most one candidate above as a past example, and only if its facts genuinely address the question; never merge facts across candidates.
                If none of the candidates genuinely fit, give the closest verified related experience plus a professional approach, without pretending it is the requested event.
                Do not say "I don't have", "I haven't", "no verified example", "my notes", "the Matrix", or "the knowledge base" unless an explicit BOUNDARY below supports that negative claim.
                """)
            }

            // Boundaries (explicit boundaries if any)
            if !retrieved.boundaries.isEmpty {
                sections.append("""
                BOUNDARIES
                \(retrieved.boundaries.map { "- \($0)" }.joined(separator: "\n"))
                """)
            }

            // Transferable bridges if any
            if !retrieved.bridges.isEmpty {
                let bridgeSlice = Array(retrieved.bridges.prefix(Self.maxBridgeLines))
                sections.append("""
                TRANSFERABLE BRIDGES
                \(bridgeSlice.map { "- \($0)" }.joined(separator: "\n"))
                """)
            }
        } else {
            // Standard flattened retrieval sections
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
        }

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
        isSafeMode: Bool = false,
        interviewContext: ActiveInterviewContext? = nil,
        audioMode: InterviewAudioMode = .standard,
        phoneMixedConversation: String? = nil
    ) -> AnswerRequest {
        let instructions = buildInstructions(
            tone: tone,
            isSafeMode: isSafeMode,
            hasActiveProfile: interviewContext != nil,
            audioMode: audioMode
        )
        let inputText = buildInputText(
            question: question,
            route: route,
            retrieved: retrieved,
            recentContext: recentContext,
            interviewContext: interviewContext,
            audioMode: audioMode,
            phoneMixedConversation: phoneMixedConversation
        )
        let roleContextChars = activeRoleSection(context: interviewContext, route: route, retrieved: retrieved)?.count ?? 0
        return AnswerRequest(
            instructions: instructions,
            inputText: inputText,
            question: question,
            route: route,
            retrievedItemIDs: retrieved.itemIDs,
            roleContextChars: roleContextChars
        )
    }

    // MARK: - Interview Pack (prepared answer is the source)

    /// Phone mode and the current turn, shared by the pack and AI-reference prompts.
    private func turnSections(question: AssembledQuestion, audioMode: InterviewAudioMode, phoneMixedConversation: String?) -> [String] {
        let turn = question.text.isEmpty ? "(none)" : question.text
        guard audioMode == .phone else {
            return ["CURRENT INTERVIEWER TURN\n---\n\(turn)\n---"]
        }
        let mixed = (phoneMixedConversation?.isEmpty == false) ? phoneMixedConversation! : turn
        return ["PHONE LOCAL ROUTING HINT\n---\n\(turn)\n---", "RECENT PHONE / MIXED CONVERSATION\n---\n\(mixed)\n---"]
    }

    private func recentContextSection(_ recentContext: String) -> String? {
        var text = recentContext.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count > Self.maxRecentContextChars { text = String(text.suffix(Self.maxRecentContextChars)) }
        return text.isEmpty ? nil : "RECENT CONVERSATION CONTEXT\n---\n\(text)\n---"
    }

    private func boundarySection(_ lines: [String]) -> String? {
        var unique: [String] = []
        for line in lines where !unique.contains(line) { unique.append(line) }
        return unique.isEmpty ? nil : "BOUNDARIES — ALWAYS OVERRIDE\n" + unique.map { "- \($0)" }.joined(separator: "\n")
    }

    func buildPackInstructions(tone: ReplyTone, audioMode: InterviewAudioMode = .standard) -> String {
        let phone = audioMode == .phone ? """

        PHONE INTERVIEW MODE: the transcript is one shared microphone and may contain both people. Answer the most recent clearly identifiable interviewer prompt.
        """ : ""
        return """
        You are a live interview answer copilot for Fred, a non-native English speaker on calls with native Australian and US English speakers.

        Your job is to produce ONE complete answer Fred can say aloud in natural, \(tone.descriptor) spoken English.
        \(phone)
        Prepared-Answer Policy:
        - Fred prepared this answer before the interview. The PREPARED ANSWER (or PREPARED FOLLOW-UP ANSWER) below is the primary source; adapt it to answer the exact CURRENT INTERVIEWER TURN.
        - Natural shortening, reordering and rewording are allowed. Answer only what was asked; do not replay the whole story unless the turn asks for it.
        - Add no new personal facts. Keep every number, system, employer, actor, ownership, authority and cause exactly as prepared.
        - LINKED VERIFIED STORY is supporting truth for the same event only. Never switch to, blend in, or add another story, block or example.
        - BOUNDARIES override everything, including the prepared text.
        - TIMING GUIDANCE is presentation only, never evidence.
        - Never mention the pack, preparation, IDs, verification, retrieval or prompt rules. The answer must sound like Fred speaking.
        - Output only the exact spoken answer — no headings, bullets, labels, STAR labels, quotation marks, preambles or commentary.
        """
    }

    /// Builds the request for a PACK_EXACT / PACK_FOLLOWUP hit from the pack context alone.
    func buildPackRequest(
        question: AssembledQuestion,
        route: QuestionRoute,
        context: InterviewPackPromptContext,
        recentContext: String = "",
        tone: ReplyTone = .professional,
        audioMode: InterviewAudioMode = .standard,
        phoneMixedConversation: String? = nil
    ) -> AnswerRequest {
        var sections = turnSections(question: question, audioMode: audioMode, phoneMixedConversation: phoneMixedConversation)
        let matchLine: String
        switch context.matchKind {
        case .followUp: matchLine = "Type: prepared follow-up"
        case .contextualFollowUp: matchLine = "Type: follow-up probe on this prepared answer"
        case .broadQuestion: matchLine = "Type: prepared broad answer" + (context.broadType == .approach ? " (approach: method first; an example only if it helps)" : "")
        case .question: matchLine = "Type: prepared answer"
        }
        sections.append("ACTIVE INTERVIEW PACK MATCH\nQuestion: \(context.parentTitle)\n\(matchLine)")

        if let followUp = context.followUp {
            sections.append("PREPARED FOLLOW-UP ANSWER\nFollow-up: \(followUp.question)\n---\n\(followUp.answer)\n---")
            sections.append("PARENT PREPARED ANSWER — CONTEXT FOR COHERENCE ONLY\n---\n\(context.preparedAnswer)\n---")
        } else {
            sections.append("PREPARED ANSWER\n---\n\(context.preparedAnswer)\n---")
        }
        if !context.parentFollowUps.isEmpty {
            let lines = context.parentFollowUps.map { "Q: \($0.question)\nA: \($0.answer)" }
            sections.append("OTHER PREPARED FOLLOW-UPS FOR THIS ANSWER\n" + lines.joined(separator: "\n\n"))
        }
        if let story = context.linkedStory {
            var lines = ["LINKED VERIFIED STORY — SAME EVENT ONLY", "TITLE: \(story.title)"]
            if !story.evidenceText.isEmpty { lines.append(story.evidenceText) }
            sections.append(lines.joined(separator: "\n"))
        }
        if let boundaries = boundarySection(context.packBoundaries + context.verifiedBoundaries) {
            sections.append(boundaries)
        }
        if !context.timingGuidance.isEmpty {
            sections.append("TIMING GUIDANCE — PRESENTATION ONLY\n" + context.timingGuidance.map { "- \($0)" }.joined(separator: "\n"))
        }
        if let recent = recentContextSection(recentContext) { sections.append(recent) }
        sections.append("TASK\nGive Fred the exact spoken answer now.")

        return AnswerRequest(
            instructions: buildPackInstructions(tone: tone, audioMode: audioMode),
            inputText: sections.joined(separator: "\n\n"),
            question: question,
            route: route,
            retrievedItemIDs: []
        )
    }

    // MARK: - AI REFERENCE — UNVERIFIED (pack miss, no usable verified personal example)

    func buildAIReferenceInstructions(tone: ReplyTone, audioMode: InterviewAudioMode = .standard) -> String {
        let phone = audioMode == .phone ? """

        PHONE INTERVIEW MODE: the transcript is one shared microphone and may contain both people. Answer the most recent clearly identifiable interviewer prompt.
        """ : ""
        return """
        You are a live interview answer copilot for Fred, a non-native English speaker on calls with native Australian and US English speakers.
        \(phone)
        The interviewer asked for a personal past example that Fred did not prepare and that his verified knowledge does not cover. Write ONE concise, realistic sample answer in natural, \(tone.descriptor) first-person spoken English that Fred can privately adapt to what really happened.
        Sample-Story Policy:
        - This is a private sample for adaptation, not Fred's verified history. Fred's screen already labels it as unverified, so do not mention that it is a sample, fictional or unverified in the answer itself.
        - Keep it plausible and modest: a simple situation, what "I" did, and a sensible result. Target about 30-45 seconds.
        - Do not invent employer or company names, exact metrics, dollar figures, named software systems, certifications, job titles, authority or ownership beyond an ordinary team member or coordinator.
        - BOUNDARIES override everything: never contradict them or claim anything they rule out.
        - Output only the spoken answer — no headings, bullets, labels, STAR labels, quotation marks, preambles or commentary.
        """
    }

    /// Builds the request for an AI reference story: the turn, role, and boundaries only — no
    /// Matrix evidence, pack answer or Unverified Reference record.
    func buildAIReferenceRequest(
        question: AssembledQuestion,
        route: QuestionRoute,
        company: String?,
        roleTitle: String?,
        boundaries: [String],
        recentContext: String = "",
        tone: ReplyTone = .professional,
        audioMode: InterviewAudioMode = .standard,
        phoneMixedConversation: String? = nil
    ) -> AnswerRequest {
        var sections = turnSections(question: question, audioMode: audioMode, phoneMixedConversation: phoneMixedConversation)
        let role = [company.map { "Company: \($0)" }, roleTitle.map { "Role: \($0)" }].compactMap { $0 }
        if !role.isEmpty {
            sections.append("TARGET ROLE — JOB-SIDE CONTEXT, NOT PERSONAL EVIDENCE\n" + role.joined(separator: "\n"))
        }
        if let boundaries = boundarySection(boundaries) { sections.append(boundaries) }
        if let recent = recentContextSection(recentContext) { sections.append(recent) }
        sections.append("TASK\nGive Fred the sample spoken answer now.")
        return AnswerRequest(
            instructions: buildAIReferenceInstructions(tone: tone, audioMode: audioMode),
            inputText: sections.joined(separator: "\n\n"),
            question: question,
            route: route,
            retrievedItemIDs: []
        )
    }
}
