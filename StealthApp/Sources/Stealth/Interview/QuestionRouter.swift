import Foundation

/// Structured routing result classifying the interviewer's intent.
public struct QuestionRoute: Equatable, Sendable {
    public let primary: QuestionType
    public let secondary: Set<QuestionType>

    public init(primary: QuestionType, secondary: Set<QuestionType> = []) {
        self.primary = primary
        self.secondary = secondary
    }
}

/// Deterministic, rule-based classifier for interview questions.
public final class QuestionRouter: Sendable {
    public init() {}

    // Conceptual precedence:
    // scenario -> behavioural -> gapBridge -> hypothetical -> personalExperience -> openEnded -> factualBackground
    private static let precedence: [QuestionType] = [
        .scenario,
        .behavioural,
        .gapBridge,
        .hypothetical,
        .personalExperience,
        .openEnded,
        .factualBackground
    ]

    // Precompiled static regular expressions
    private static let timeHorizonRegex: NSRegularExpression = {
        try! NSRegularExpression(
            pattern: #"\b(?:first|next|after|in|within)\s+(?:the\s+)?(?:\d+|one|two|three|four|five|six|few|several)\s+(?:days?|weeks?|months?|years?)\b|\b(?:30\s+60\s+90|(?:30|60|90)\s*days?)\b|\b(?:six[\s\-]month|90[\s\-]day|first[\s\-]year)\b"#,
            options: [.caseInsensitive]
        )
    }()

    private static let politeRequestPrefixRegex: NSRegularExpression = {
        try! NSRegularExpression(
            pattern: #"^(?:would|could|can)\s+you\s+(?:please\s+)?(?:tell|share|describe|walk|talk|give|explain)\b|^would\s+you\s+mind\s+(?:telling|sharing|describing)\b"#,
            options: [.caseInsensitive]
        )
    }()

    private static let shortWhyCompanyRegex: NSRegularExpression = {
        try! NSRegularExpression(
            pattern: #"^why\s+[a-z0-9&]+(?:\s+[a-z0-9&]+)?$"#,
            options: [.caseInsensitive]
        )
    }()

    public func classify(_ questionText: String) -> QuestionRoute {
        let norm = TextNormalizer.normalize(questionText)
        let signals = QuestionIntentSignals(
            normalizedText: norm,
            timeHorizonRegex: Self.timeHorizonRegex,
            politePrefixRegex: Self.politeRequestPrefixRegex,
            shortWhyRegex: Self.shortWhyCompanyRegex
        )

        var matchedTypes = Set<QuestionType>()

        if signals.isScenario {
            matchedTypes.insert(.scenario)
        }
        if signals.isBehavioural {
            matchedTypes.insert(.behavioural)
        }
        if signals.isGapBridge {
            matchedTypes.insert(.gapBridge)
        }
        if signals.isHypothetical {
            matchedTypes.insert(.hypothetical)
        }
        if signals.isPersonalExperience {
            matchedTypes.insert(.personalExperience)
        }
        if signals.isOpenEnded {
            matchedTypes.insert(.openEnded)
        }

        let primary: QuestionType
        if let firstMatch = Self.precedence.first(where: { matchedTypes.contains($0) }) {
            primary = firstMatch
        } else {
            primary = .factualBackground
            matchedTypes.insert(.factualBackground)
        }

        var secondary = matchedTypes
        secondary.remove(primary)

        return QuestionRoute(primary: primary, secondary: secondary)
    }
}

/// Compositional intent signals extracted from a normalized interview question.
private struct QuestionIntentSignals {
    let norm: String
    let padded: String
    let strippedBody: String
    let hasPolitePrefix: Bool

    private let timeHorizonRegex: NSRegularExpression
    private let shortWhyRegex: NSRegularExpression

    init(
        normalizedText: String,
        timeHorizonRegex: NSRegularExpression,
        politePrefixRegex: NSRegularExpression,
        shortWhyRegex: NSRegularExpression
    ) {
        self.norm = normalizedText
        self.padded = " \(normalizedText) "
        self.timeHorizonRegex = timeHorizonRegex
        self.shortWhyRegex = shortWhyRegex

        let nsString = normalizedText as NSString
        let match = politePrefixRegex.firstMatch(
            in: normalizedText,
            range: NSRange(location: 0, length: nsString.length)
        )
        if let match = match {
            self.hasPolitePrefix = true
            let prefixEnd = match.range.location + match.range.length
            self.strippedBody = nsString.substring(from: prefixEnd).trimmingCharacters(in: .whitespaces)
        } else {
            self.hasPolitePrefix = false
            self.strippedBody = normalizedText
        }
    }

    func containsWord(_ word: String) -> Bool {
        padded.contains(" \(word) ")
    }

    func containsAnyWord(_ words: [String]) -> Bool {
        words.contains { containsWord($0) }
    }

    func containsPhrase(_ phrase: String) -> Bool {
        padded.contains(" \(phrase) ") || norm.contains(phrase)
    }

    func containsAnyPhrase(_ phrases: [String]) -> Bool {
        phrases.contains { containsPhrase($0) }
    }

    // MARK: - Scenario Signals

    /// Future role tenure questions (e.g. "Imagine you've been here for six months... what would you have accomplished?")
    /// ask about career/tenure trajectory, not an operational incident scenario.
    var isFutureRoleTenureProjection: Bool {
        let hasTenure = norm.contains("been here") || norm.contains("in this role for") || norm.contains("in the role for")
        let hasAccomplishment = norm.contains("accomplished") || norm.contains("achieved") || norm.contains("delivered") || norm.contains("success")
        return hasTenure && hasAccomplishment
    }

    var isScenario: Bool {
        if isFutureRoleTenureProjection {
            return false
        }

        // Explicit premise markers
        let hasExplicitStarter = containsAnyPhrase([
            "imagine",
            "suppose",
            "let's say",
            "lets say",
            "scenario",
            "given that",
            "assume",
            "hypothetically"
        ])

        // Concrete problem observation / premise
        let hasObservationPremise = containsAnyPhrase([
            "you notice",
            "you discover",
            "you find that",
            "you find out",
            "you're given",
            "you are given",
            "two managers give you",
            "two stakeholders disagree",
            "reports an urgent stock issue",
            "carrier goes on strike"
        ])

        // Action request
        let hasActionRequest = containsAnyPhrase([
            "what would you do",
            "what do you do",
            "how would you handle",
            "how would you respond",
            "how would you approach",
            "how would you manage",
            "how would you deal with",
            "what steps would you take",
            "how would you decide",
            "how would you resolve",
            "where would you start",
            "what do you do next",
            "what action would you take"
        ])

        // Conditional premise: "if [something happens]" combined with an action request
        let hasConditionalPremise = (containsPhrase("if ") || containsPhrase("what if ")) &&
            (containsAnyPhrase(["delay", "delayed", "missing", "incomplete", "discrepancy", "strike", "urgent", "supplier", "halted", "shortage", "disagree", "customer demands", "exceeds", "error", "fails", "failed"]) || hasObservationPremise)

        if hasExplicitStarter || (hasObservationPremise && hasActionRequest) || (hasConditionalPremise && hasActionRequest) {
            return true
        }

        // Domain-word fallback to ensure backward compatibility
        if hasActionRequest && (norm.contains("supplier") || norm.contains("customer order") || norm.contains("inventory") || norm.contains("shortage") || norm.contains("delay") || norm.contains("due next week")) {
            return true
        }

        return false
    }

    // MARK: - Behavioural Signals

    var isBehavioural: Bool {
        // Explicit behavioural framing phrases
        let behaviouralFramingPhrases = [
            "tell me about a time",
            "give me an example",
            "give an example",
            "describe a time",
            "describe a situation",
            "describe an occasion",
            "describe an instance",
            "can you give an example",
            "can you think of an example",
            "think of an example",
            "think of a time",
            "think of an occasion",
            "think of a situation",
            "walk me through an occasion",
            "talk me through an occasion",
            "walk me through a time",
            "talk me through a time",
            "hear about a situation",
            "hear about an occasion",
            "hear about a time",
            "share an example",
            "share a situation",
            "share an occasion",
            "share an instance",
            "recall an occasion",
            "recall a time",
            "recall a situation",
            "system issue you identified",
            "what happened when",
            "when did you",
            "when have you had to",
            "have you ever had to",
            "have you ever faced",
            "have you ever encountered",
            "have you ever dealt with",
            "have you ever resolved",
            "have you ever been in a situation"
        ]
        if containsAnyPhrase(behaviouralFramingPhrases) {
            return true
        }

        if containsPhrase("when have you") && (containsPhrase("had to") || containsPhrase("faced") || containsPhrase("dealt with") || containsPhrase("adapted")) {
            return true
        }

        // Compositional: recall verb + event noun + past action/conflict
        let hasEventNoun = containsAnyWord(["time", "occasion", "situation", "instance", "example"])
        let hasRecallVerb = containsAnyPhrase([
            "tell me about",
            "describe",
            "walk me through",
            "talk me through",
            "give me",
            "give an",
            "share",
            "think of",
            "recall",
            "hear about",
            "heard about"
        ])
        let hasPastEvent = containsAnyWord([
            "handled",
            "dealt",
            "faced",
            "happened",
            "encountered",
            "resolved",
            "managed",
            "solved",
            "overcame",
            "adapted",
            "disagreed",
            "missed",
            "failed"
        ]) || containsAnyPhrase(["went wrong", "broke down", "at risk", "bad news", "difficult conversation"])

        if hasEventNoun && hasRecallVerb && hasPastEvent {
            return true
        }

        return false
    }

    // MARK: - Gap Bridge Signals

    var isGapBridge: Bool {
        let hasSAP = containsWord("sap")
        let hasOracle = containsWord("oracle")
        let hasDynamics = containsWord("dynamics")
        let hasSOP = containsPhrase("s&op") || containsPhrase("s & op") ||
            (containsWord("sop") && (containsAnyWord(["experience", "process", "cycle", "planning", "owned"]) || containsPhrase("what about sop") || containsPhrase("and sop"))) ||
            containsPhrase("sales and operations planning")
        let hasIBP = containsWord("ibp") || containsPhrase("integrated business planning")
        let hasScheduling = containsAnyPhrase(["production scheduling", "factory scheduling", "plant scheduling"])
        let hasTender = containsAnyWord(["tender", "tenders", "rfp", "rfps", "rft", "rfts"]) &&
            (containsAnyWord(["formal", "led", "lead", "manage", "managing", "experience", "submissions", "submission", "process"]) || containsAnyPhrase(["have you", "do you have", "what about", "how about"]))
        let hasForecastMetric = containsWord("mape") || containsWord("wape") || containsPhrase("forecast bias") || containsPhrase("forecasting bias")

        let hasWMSIndicator = containsWord("wms") || containsPhrase("warehouse management system")
        let hasWMSGapKeyword = containsAnyWord([
            "configuration", "configuring", "configure", "configured",
            "implementation", "implementing", "implement", "implemented",
            "administration", "administering", "admin", "administered"
        ])
        let isWMSGap = hasWMSIndicator && hasWMSGapKeyword

        if hasSAP || hasOracle || hasDynamics || hasSOP || hasIBP || hasScheduling || hasTender || hasForecastMetric || isWMSGap {
            return true
        }

        let legacyGapPhrases = [
            "have you used sap", "experience with sap", "what about sap",
            "have you used oracle", "have you used dynamics",
            "have you done production scheduling", "do you have production scheduling",
            "production scheduling experience", "factory scheduling experience",
            "do you have s&op experience", "do you have sop experience",
            "s&op experience", "ibp experience",
            "have you led tenders", "led formal tenders", "tenders or rfps",
            "tender experience", "rfp experience"
        ]
        return containsAnyPhrase(legacyGapPhrases)
    }

    // MARK: - Hypothetical / Future-Role Signals

    var isHypothetical: Bool {
        if isFutureRoleTenureProjection {
            return true
        }

        let hasTimeHorizon = timeHorizonRegex.firstMatch(
            in: norm,
            range: NSRange(location: 0, length: (norm as NSString).length)
        ) != nil

        let bodyToInspect = hasPolitePrefix ? strippedBody : norm
        let paddedBody = " \(bodyToInspect) "
        let hasBodyModal = paddedBody.contains(" would ") || paddedBody.contains(" will ") ||
            paddedBody.contains(" could ") || paddedBody.contains(" plan ") ||
            paddedBody.contains(" intend ") || paddedBody.contains(" expect ") ||
            bodyToInspect.contains("do you see yourself") || bodyToInspect.contains("can you bring")

        let hasRoleContext = containsAnyPhrase([
            "this role", "the role", "this position", "the position", "this job", "this opportunity",
            "if you joined", "when you join", "once you join", "join us", "joined us", "joining us", "joining the team", "if you join",
            "with us", "at this company", "our team",
            "if selected", "if successful", "if hired", "if you were hired", "if we hired you", "if you get the role", "handed you this role",
            "when you start", "starting here", "getting started", "in your new role",
            "add value here", "contribute here", "priorities here", "bring to this", "bring to the team",
            "earliest contribution", "early stages"
        ]) || (containsWord("here") && (containsAnyPhrase(["been here", "work here", "add value", "contribute", "accomplished", "achieve", "deliver"]) || hasBodyModal))

        let hasFutureActionCue = containsAnyPhrase([
            "focus", "focus on",
            "priority", "priorities", "prioritise", "prioritize",
            "where would you begin", "where do you begin", "where would you start", "where do you start",
            "get started", "get up to speed",
            "look at first", "areas would you look",
            "assess", "review",
            "improve", "improvements",
            "build", "establish", "establishing",
            "deliver", "achieve", "accomplish", "accomplished",
            "contribute", "contributing", "contribution", "add value", "bring to",
            "measure success", "success look like", "success would look like",
            "make an impact", "earliest contribution", "30 60 90",
            "leverage", "apply"
        ])

        let hasProspectiveActionInquiry = containsAnyPhrase([
            "how would you handle",
            "how would you approach",
            "what steps would you take",
            "how would you deal with",
            "what would you do to",
            "how would you resolve",
            "where would you start",
            "what would you do next",
            "how would you decide",
            "how would you respond",
            "what would be your"
        ])

        if (hasRoleContext || hasTimeHorizon) && (hasFutureActionCue || hasBodyModal) {
            return true
        }

        if hasFutureActionCue && hasBodyModal {
            return true
        }

        if hasProspectiveActionInquiry && !isScenario {
            return true
        }

        if hasRoleContext && (containsPhrase("use") || containsPhrase("leverage") || containsPhrase("apply")) && (containsPhrase("experience") || containsPhrase("background")) {
            return true
        }

        return false
    }

    // MARK: - Personal Experience Signals

    var isPersonalExperience: Bool {
        let experiencePhrases = [
            "what systems have you used",
            "what erp systems have you used",
            "what tools have you used",
            "what wms have you used",
            "what is your experience",
            "tell me about your experience",
            "have you worked with",
            "how much experience",
            "demand planning experience",
            "forecasting experience",
            "warehouse background",
            "procurement experience",
            "supply chain experience",
            "what erp",
            "what wms",
            "which reporting tools have you used",
            "systems have you used"
        ]
        if containsAnyPhrase(experiencePhrases) {
            return true
        }

        let hasExperienceKeyword = containsWord("experience") || containsPhrase("worked with") || containsPhrase("worked on") ||
            containsWord("used") || containsPhrase("hands on") || containsPhrase("exposure to") ||
            containsPhrase("background in") || containsPhrase("have you managed") || containsPhrase("have you owned") ||
            containsPhrase("have you led") || containsPhrase("have you done") || containsPhrase("have you configured") ||
            containsPhrase("demand planning") || containsPhrase("forecasting background") ||
            (containsPhrase("tell me about your") && (containsPhrase("approach") || containsPhrase("background") || containsPhrase("experience")))

        if hasExperienceKeyword {
            return true
        }

        return false
    }

    // MARK: - Open Ended Signals

    var isOpenEnded: Bool {
        let introPhrases = [
            "tell me about yourself",
            "introduce yourself",
            "can you introduce yourself",
            "walk me through your resume",
            "walk me through your background",
            "walk me through your career",
            "overview of your career",
            "overview of your background",
            "summary of your background",
            "summary of your career",
            "describe your professional background",
            "how would you describe your professional background",
            "how would you describe your background",
            "tell me about your background"
        ]
        if containsAnyPhrase(introPhrases) {
            return true
        }

        let fitPhrases = [
            "why are you interested",
            "why this role",
            "why this position",
            "why this company",
            "why this opportunity",
            "why do you want to work here",
            "why do you want this role",
            "why do you want this position",
            "what attracted you",
            "what appealed to you",
            "what makes this opportunity interesting",
            "what are you looking for",
            "looking for",
            "what are you hoping to get",
            "hoping to get",
            "why should we hire you",
            "why do you think this role suits you",
            "suits you",
            "fit with",
            "right fit",
            "good fit",
            "what are your strengths",
            "what are your key strengths",
            "what are your greatest strengths",
            "leadership style"
        ]
        if containsAnyPhrase(fitPhrases) {
            return true
        }

        // Short motivation questions such as "Why Komatsu?", "Why Acme Corp?"
        let isShortWhyCompany = shortWhyRegex.firstMatch(
            in: norm,
            range: NSRange(location: 0, length: (norm as NSString).length)
        ) != nil
        if isShortWhyCompany {
            return true
        }

        return false
    }
}
