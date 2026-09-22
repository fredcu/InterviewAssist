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

    private static let contextualSettingRegex: NSRegularExpression = {
        try! NSRegularExpression(
            pattern: #"\bin\s+(?:a|an|the)\s+(?:[a-z0-9]+\s+){1,4}(?:environment|setting|context)\b"#,
            options: [.caseInsensitive]
        )
    }()

    // Precompiled contraction rules for canonical routing normalization
    private static let contractionRules: [(NSRegularExpression, String)] = [
        (try! NSRegularExpression(pattern: #"\b(?:let's|lets)\b"#, options: .caseInsensitive), "let us"),
        (try! NSRegularExpression(pattern: #"\b(?:you're|youre)\b"#, options: .caseInsensitive), "you are"),
        (try! NSRegularExpression(pattern: #"\b(?:you'd|youd)\b"#, options: .caseInsensitive), "you would"),
        (try! NSRegularExpression(pattern: #"\b(?:you'll|youll)\b"#, options: .caseInsensitive), "you will"),
        (try! NSRegularExpression(pattern: #"\b(?:you've|youve)\b"#, options: .caseInsensitive), "you have"),
        (try! NSRegularExpression(pattern: #"\b(?:can't|cant)\b"#, options: .caseInsensitive), "cannot"),
        (try! NSRegularExpression(pattern: #"\b(?:couldn't|couldnt)\b"#, options: .caseInsensitive), "could not"),
        (try! NSRegularExpression(pattern: #"\b(?:wouldn't|wouldnt)\b"#, options: .caseInsensitive), "would not"),
        (try! NSRegularExpression(pattern: #"\b(?:shouldn't|shouldnt)\b"#, options: .caseInsensitive), "should not"),
        (try! NSRegularExpression(pattern: #"\b(?:won't|wont)\b"#, options: .caseInsensitive), "will not"),
        (try! NSRegularExpression(pattern: #"\b(?:what's|whats)\b"#, options: .caseInsensitive), "what is"),
        (try! NSRegularExpression(pattern: #"\bwhat'd\b"#, options: .caseInsensitive), "what would"),
        (try! NSRegularExpression(pattern: #"\bwhere'd\b"#, options: .caseInsensitive), "where would"),
        (try! NSRegularExpression(pattern: #"\bhow'd\b"#, options: .caseInsensitive), "how would"),
        (try! NSRegularExpression(pattern: #"\bi'd\b"#, options: .caseInsensitive), "i would"),
        (try! NSRegularExpression(pattern: #"\bi've\b"#, options: .caseInsensitive), "i have"),
        (try! NSRegularExpression(pattern: #"\bwe're\b"#, options: .caseInsensitive), "we are"),
        (try! NSRegularExpression(pattern: #"\bwe've\b"#, options: .caseInsensitive), "we have"),
        (try! NSRegularExpression(pattern: #"\bwe'd\b"#, options: .caseInsensitive), "we would"),
        (try! NSRegularExpression(pattern: #"\bthey're\b"#, options: .caseInsensitive), "they are"),
        (try! NSRegularExpression(pattern: #"\bthey've\b"#, options: .caseInsensitive), "they have")
    ]

    /// Canonicalizes text for routing: unifies curly/straight apostrophes, expands common interviewer
    /// contractions, and passes through TextNormalizer.normalize so interviewer questions and internal
    /// rule phrase literals reside in the exact same normalized space.
    public static func canonicalize(_ text: String) -> String {
        guard !text.isEmpty else { return "" }
        var uncurlied = text
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
            .replacingOccurrences(of: "ʼ", with: "'")
            .replacingOccurrences(of: "ʻ", with: "'")

        for (regex, replacement) in contractionRules {
            let range = NSRange(location: 0, length: (uncurlied as NSString).length)
            uncurlied = regex.stringByReplacingMatches(
                in: uncurlied,
                options: [],
                range: range,
                withTemplate: replacement
            )
        }
        return TextNormalizer.normalize(uncurlied)
    }

    public func classify(_ questionText: String) -> QuestionRoute {
        let canonical = Self.canonicalize(questionText)
        let signals = QuestionIntentSignals(
            canonicalText: canonical,
            timeHorizonRegex: Self.timeHorizonRegex,
            politePrefixRegex: Self.politeRequestPrefixRegex,
            shortWhyRegex: Self.shortWhyCompanyRegex,
            contextualSettingRegex: Self.contextualSettingRegex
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
    private let contextualSettingRegex: NSRegularExpression

    init(
        canonicalText: String,
        timeHorizonRegex: NSRegularExpression,
        politePrefixRegex: NSRegularExpression,
        shortWhyRegex: NSRegularExpression,
        contextualSettingRegex: NSRegularExpression
    ) {
        self.norm = canonicalText
        self.padded = " \(canonicalText) "
        self.timeHorizonRegex = timeHorizonRegex
        self.shortWhyRegex = shortWhyRegex
        self.contextualSettingRegex = contextualSettingRegex

        let nsString = canonicalText as NSString
        let match = politePrefixRegex.firstMatch(
            in: canonicalText,
            range: NSRange(location: 0, length: nsString.length)
        )
        if let match = match {
            self.hasPolitePrefix = true
            let prefixEnd = match.range.location + match.range.length
            self.strippedBody = nsString.substring(from: prefixEnd).trimmingCharacters(in: .whitespaces)
        } else {
            self.hasPolitePrefix = false
            self.strippedBody = canonicalText
        }
    }

    func containsWord(_ word: String) -> Bool {
        let canonicalWord = QuestionRouter.canonicalize(word)
        return padded.contains(" \(canonicalWord) ")
    }

    func containsAnyWord(_ words: [String]) -> Bool {
        words.contains { containsWord($0) }
    }

    func containsPhrase(_ phrase: String) -> Bool {
        let canonicalPhrase = QuestionRouter.canonicalize(phrase)
        guard !canonicalPhrase.isEmpty else { return false }
        return padded.contains(" \(canonicalPhrase) ")
    }

    func containsAnyPhrase(_ phrases: [String]) -> Bool {
        phrases.contains { containsPhrase($0) }
    }

    // MARK: - Role-Entry & Future Tenure Premises (Protected from Scenario Overreach)

    /// Role-entry premises such as "If you joined us tomorrow...", "When you start in this role...",
    /// "If selected..." describe career onboarding/tenure, NOT an operational incident scenario.
    var isRoleEntryPremise: Bool {
        containsAnyPhrase([
            "if you joined", "if you join", "when you join", "once you join",
            "if selected", "if successful", "if hired", "if we hired you", "if you were hired", "if you get the role",
            "when you start", "starting here", "getting started in this", "first things you would want to understand",
            "if i handed you this role"
        ])
    }

    /// Questions asking what candidate would have accomplished after tenure (e.g. "been here for six months")
    var isFutureRoleTenureProjection: Bool {
        let hasTenure = norm.contains("been here") || norm.contains("in this role for") || norm.contains("in the role for")
        let hasAccomplishment = norm.contains("accomplished") || norm.contains("achieved") || norm.contains("delivered") || norm.contains("success")
        return hasTenure && hasAccomplishment
    }

    /// Forward time-horizon indicators (e.g. 30/60/90 days, first six months)
    var hasTimeHorizon: Bool {
        timeHorizonRegex.firstMatch(
            in: norm,
            range: NSRange(location: 0, length: (norm as NSString).length)
        ) != nil
    }

    /// Neutral multi-party actor cues (alone do NOT indicate disruption or scenario)
    var hasMultiPartyActorCue: Bool {
        containsAnyPhrase([
            "two managers", "two stakeholders",
            "different managers", "different stakeholders"
        ])
    }

    /// Multi-party conflict: multi-party actors combined with conflicting or competing priorities
    var hasMultiPartyConflict: Bool {
        hasMultiPartyActorCue && containsAnyPhrase([
            "conflicting priorities", "competing priorities"
        ])
    }

    /// Concrete operational disruption / incident indicators
    var hasOperationalDisruption: Bool {
        hasMultiPartyConflict ||
        (containsAnyWord(["material", "materials", "stock", "parts"]) &&
         containsAnyPhrase(["not available", "unavailable", "out of stock"])) || containsAnyPhrase([
            "urgent request", "urgent requests", "urgent stakeholder request", "urgent stakeholder requests",
            "conflicting request", "conflicting requests",
            "competing request", "competing requests",
            "supplier misses", "delayed", "delay", "stock issue", "carrier strike", "carrier goes on strike",
            "missing stock", "discrepancy", "incomplete", "halted", "shortage", "raw material shortage",
            "last minute", "unexpected issue", "unexpected problem", "unexpected operational change", "unexpected change",
            "changes your priorities", "priorities change", "changes unexpectedly", "change unexpectedly",
            "customer demands", "before a deadline", "just before",
            "safety requirement", "safety control", "unsafe activity", "production pressure"
        ])
    }

    /// Contextual setting indicator: "in a/an/the ... environment/setting/context"
    var hasContextualSetting: Bool {
        contextualSettingRegex.firstMatch(
            in: norm,
            range: NSRange(location: 0, length: (norm as NSString).length)
        ) != nil
    }

    /// Structural modal contextual setting: "how would you ... in a/an/the ... environment/setting/context"
    var hasHowWouldContextualSetting: Bool {
        let hasHowWould = containsPhrase("how would you") ||
            (hasPolitePrefix && containsPhrase("how you would"))
        return hasHowWould && hasContextualSetting
    }

    // MARK: - Scenario Signals

    var isScenario: Bool {
        // Protect role-entry planning and future tenure questions from being classified as incidents
        if isFutureRoleTenureProjection {
            return false
        }
        if isRoleEntryPremise && !hasOperationalDisruption {
            return false
        }

        // Explicit scenario premise starters
        let hasExplicitStarter = containsAnyPhrase([
            "imagine",
            "suppose",
            "let us say",
            "let's say",
            "scenario",
            "given that",
            "assume",
            "hypothetically"
        ])

        // Concrete problem observation / incident premise
        let hasObservationPremise = containsAnyPhrase([
            "you notice",
            "you discover",
            "you find that",
            "you find out",
            "you are given",
            "you're given",
            "faced with",
            "you encounter",
            "you receive"
        ]) || hasOperationalDisruption

        // Generic decision, action, or prioritization inquiry
        let hasActionOrDecisionInquiry = containsAnyPhrase([
            "what would you do",
            "what do you do",
            "how would you handle",
            "how do you handle",
            "how would you respond",
            "how do you respond",
            "how would you approach",
            "how do you approach",
            "how would you manage",
            "how do you manage",
            "how would you coordinate",
            "how do you coordinate",
            "how would you deal with",
            "how do you deal with",
            "what steps would you take",
            "what steps do you take",
            "how would you decide",
            "how do you decide",
            "how would you choose",
            "how do you choose",
            "which would you tackle",
            "which do you tackle",
            "which to tackle",
            "how would you prioritise",
            "how would you prioritize",
            "how do you prioritise",
            "how do you prioritize",
            "what is your first step",
            "what would be your first step",
            "what is your next step",
            "what do you do first",
            "what would you do first",
            "how would you resolve",
            "how do you resolve",
            "where would you start",
            "what do you do next",
            "what action would you take"
        ])

        // Conditional premise: "if [disruption]" combined with an action request
        let hasConditionalDisruption = (containsPhrase("if") || containsPhrase("what if")) &&
            (containsAnyPhrase(["delay", "delayed", "missing", "incomplete", "discrepancy", "strike", "urgent", "supplier", "halted", "shortage", "disagree", "customer demands", "exceeds", "error", "fails", "failed", "last minute", "changes your", "unexpected", "issue"]) || hasObservationPremise)

        if hasExplicitStarter || (hasObservationPremise && hasActionOrDecisionInquiry) || (hasConditionalDisruption && hasActionOrDecisionInquiry) {
            return true
        }

        return false
    }

    // MARK: - Behavioural Signals

    var isBehavioural: Bool {
        let behaviouralFramingPhrases = [
            "tell me about a time",
            "tell us about a time",
            "give me an example",
            "give us an example",
            "give an example",
            "describe a time",
            "describe a situation",
            "describe an occasion",
            "describe an instance",
            "can you give an example",
            "can you give us an example",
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

        let hasEventNoun = containsAnyWord(["time", "period", "occasion", "situation", "instance", "example", "problem", "improvement"])
        let hasRecallVerb = containsAnyPhrase([
            "tell me about",
            "tell us about",
            "describe",
            "walk me through",
            "talk me through",
            "give me",
            "give us",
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
            "introduced",
            "overcame",
            "adapted",
            "disagreed",
            "missed",
            "failed"
        ]) || containsAnyWord(["pressure"]) ||
            containsAnyPhrase([
                "went wrong",
                "broke down",
                "at risk",
                "bad news",
                "difficult conversation",
                "busy period",
                "competing priorities",
                "conflicting priorities",
                "needed your attention",
                "needed attention"
            ])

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

        let hasRoleContext = isRoleEntryPremise || containsAnyPhrase([
            "this role", "the role", "this position", "the position", "this job", "this opportunity",
            "the team", "this team", "our team", "to the team",
            "if you joined", "when you join", "once you join", "join us", "joined us", "joining us", "joining the team", "if you join",
            "with us", "at this company",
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
            "make an impact", "early impact", "earliest contribution", "30 60 90",
            "leverage", "apply",
            "learn",
            "understand",
            "identify",
            "decide",
            "familiarize", "familiarise",
            "evaluate",
            "map out", "map",
            "get to know"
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

        if hasHowWouldContextualSetting {
            return true
        }

        if hasFutureActionCue && hasBodyModal && !isWorkingStylePersonalExperience {
            return true
        }

        if hasProspectiveActionInquiry && !isScenario && !isWorkingStylePersonalExperience {
            return true
        }

        if hasRoleContext && (containsPhrase("use") || containsPhrase("leverage") || containsPhrase("apply") || containsPhrase("bring")) && (containsPhrase("experience") || containsPhrase("background")) {
            return true
        }

        return false
    }

    // MARK: - Working-Style / Operating-Method Personal Experience Signals

    /// Compositional signal identifying self-directed questions about Fred's normal working style or
    /// operating method (e.g. "How do you manage stakeholders?", "How would you describe the way you support operations?").
    var isWorkingStylePersonalExperience: Bool {
        // High-precedence exclusions: concrete operational disruptions, role-entry onboarding,
        // future role tenure, explicit forward time horizons, or modal contextual settings are not normal working-style questions.
        if hasOperationalDisruption || isRoleEntryPremise || isFutureRoleTenureProjection || hasTimeHorizon || hasHowWouldContextualSetting {
            return false
        }

        // Generic work-method concepts describing how the candidate operates/collaborates in practice.
        // Grammatical/intent structure: self-directed question + habitual/operating-method framing + work-method verb/style.
        let workMethodWords = [
            "work", "working",
            "manage", "managing", "management",
            "organise", "organises", "organising", "organisation",
            "organize", "organizes", "organizing", "organization",
            "workload",
            "prioritise", "prioritises", "prioritising", "prioritisation",
            "prioritize", "prioritizes", "prioritizing", "prioritization",
            "coordinate", "coordinates", "coordinating", "coordination",
            "communicate", "communicates", "communicating", "communication",
            "support", "supporting",
            "collaborate", "collaborates", "collaborating", "collaboration",
            "engage", "engages", "engaging", "engagement",
            "balance", "balances", "balancing",
            "plan", "planning"
        ]
        let hasWorkMethodAction = containsAnyWord(workMethodWords)

        // 1. Habitual or method self-directed framing: "how do you [normally] <action>" or "how would you <action>"
        let hasHabitualOrMethodFraming = containsPhrase("how do you") ||
            containsPhrase("how would you") ||
            containsPhrase("how you normally") ||
            containsPhrase("how you usually") ||
            containsPhrase("how you typically") ||
            containsPhrase("how you generally") ||
            (hasPolitePrefix && (containsPhrase("how you") || containsPhrase("how you would")))

        if hasHabitualOrMethodFraming && hasWorkMethodAction {
            return true
        }

        // 2. Operating method description: "how would you describe the way you <action>" / "the way you <action>"
        let hasOperatingMethodFraming = containsPhrase("the way you") ||
            containsPhrase("how would you describe the way you") ||
            containsPhrase("describe the way you")

        if hasOperatingMethodFraming && hasWorkMethodAction {
            return true
        }

        // 3. Approach or style framing: "what is your approach to...", "how would you describe your working style"
        let hasWorkingStylePhrase = containsPhrase("working style") ||
            containsPhrase("work style") ||
            containsPhrase("style of working")

        let hasApproachPhrase = containsPhrase("your approach to") ||
            containsPhrase("your approach")

        let hasSelfDirectedApproachInquiry = containsPhrase("what is your") ||
            containsPhrase("how would you describe") ||
            containsPhrase("describe your") ||
            containsPhrase("tell me about your")

        if hasWorkingStylePhrase && (hasSelfDirectedApproachInquiry || containsPhrase("what is your") || containsPhrase("how would you describe")) {
            return true
        }

        if hasApproachPhrase && hasSelfDirectedApproachInquiry && (hasWorkMethodAction || containsPhrase("approach to")) {
            return true
        }

        return false
    }

    // MARK: - Personal Experience Signals

    var isPersonalExperience: Bool {
        if isWorkingStylePersonalExperience {
            return true
        }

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
            containsPhrase("demand planning") || containsPhrase("forecasting background") || containsPhrase("previous role") ||
            containsPhrase("previous experience") ||
            ((containsWord("wms") || containsWord("erp") || containsWord("systems") || containsWord("tools")) && (containsPhrase("understand about") || containsPhrase("know about"))) ||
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
