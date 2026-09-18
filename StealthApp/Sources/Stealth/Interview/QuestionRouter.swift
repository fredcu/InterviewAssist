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

    private static let scenarioSignals: [String] = [
        "imagine",
        "suppose",
        "let's say",
        "lets say",
        "scenario",
        "given that"
    ]

    private static let behaviouralSignals: [String] = [
        "tell me about a time",
        "give me an example",
        "describe a time",
        "describe a situation",
        "can you give an example",
        "when have you",
        "when did you",
        "what happened when",
        "system issue you identified"
    ]

    private static let gapBridgeSignals: [String] = [
        "have you used sap",
        "experience with sap",
        "what about sap",
        "have you used oracle",
        "have you used dynamics",
        "have you done production scheduling",
        "do you have production scheduling",
        "production scheduling experience",
        "factory scheduling experience",
        "do you have s&op experience",
        "do you have sop experience",
        "s&op experience",
        "ibp experience",
        "have you led tenders",
        "led formal tenders",
        "tenders or rfps",
        "tender experience",
        "rfp experience"
    ]

    private static let wmsGapPhrases: [String] = [
        "wms configuration",
        "configuring wms",
        "configure wms",
        "configuration of wms",
        "configuring the wms",
        "wms implementation",
        "implementing wms",
        "implement wms",
        "implementation of wms",
        "implementing the wms",
        "wms administration",
        "wms admin",
        "administering wms",
        "administering the wms",
        "administration of wms"
    ]

    private static let personalExperienceSignals: [String] = [
        "what systems have you used",
        "what erp systems have you used",
        "what is your experience",
        "tell me about your experience",
        "have you worked with",
        "what tools have you used",
        "how much experience",
        "what wms have you used",
        "what wms",
        "what erp",
        "systems have you used",
        "tell me about your demand planning experience",
        "demand planning experience",
        "forecasting experience"
    ]

    private static let hypotheticalSignals: [String] = [
        "what would you do",
        "how would you approach",
        "how would you handle",
        "what steps would you take",
        "how would you deal with"
    ]

    private static let openEndedSignals: [String] = [
        "tell me about yourself",
        "why are you interested",
        "why this role",
        "what are you looking for",
        "why should we hire you",
        "what are your strengths",
        "walk me through your resume",
        "tell me about your background"
    ]

    /// Boundary target keywords that indicate a gap-bridge when paired with experience inquiries
    private static let boundaryTargets: [String] = [
        "sap",
        "oracle",
        "dynamics",
        "s&op",
        "sop",
        "ibp",
        "production scheduling",
        "factory scheduling",
        "tender",
        "tenders",
        "rfp",
        "rfps",
        "rft",
        "mape",
        "wape",
        "forecast bias"
    ]

    public func classify(_ questionText: String) -> QuestionRoute {
        let norm = TextNormalizer.normalize(questionText)
        var matchedTypes = Set<QuestionType>()

        // 1. Check Scenario
        let hasExplicitScenarioSignal = Self.scenarioSignals.contains { signal in
            TextNormalizer.phraseMatches(phrase: signal, in: norm) || norm.contains(signal)
        }
        let hasHypotheticalAction = Self.hypotheticalSignals.contains { signal in
            norm.contains(signal)
        }
        // If question has scenario premise or setup (e.g. "imagine ... what would you do")
        if hasExplicitScenarioSignal || (hasHypotheticalAction && (norm.contains("supplier") || norm.contains("customer order") || norm.contains("inventory") || norm.contains("shortage") || norm.contains("delay") || norm.contains("due next week"))) {
            matchedTypes.insert(.scenario)
        }

        // 2. Check Behavioural
        let isBehavioural = Self.behaviouralSignals.contains { signal in
            norm.contains(signal)
        }
        if isBehavioural {
            matchedTypes.insert(.behavioural)
        }

        // 3. Check Gap Bridge
        var isGapBridge = Self.gapBridgeSignals.contains { signal in
            norm.contains(signal)
        }
        // Dynamic gap bridge: if question contains boundary targets combined with "have you", "what about", "experience"
        if !isGapBridge {
            for target in Self.boundaryTargets {
                if norm.contains(target) {
                    if norm.contains("what about") || norm.contains("have you") || norm.contains("do you have") || norm.contains("any experience") || norm.contains("experience with") {
                        isGapBridge = true
                        break
                    }
                }
            }
        }

        // WMS configuration / implementation / administration check:
        // Support specific phrases and WMS + config/implementation/admin keywords.
        // Do not trigger on generic "configuration" or "implementation" alone.
        let hasSpecificWMSGapPhrase = Self.wmsGapPhrases.contains { phrase in
            TextNormalizer.phraseMatches(phrase: phrase, in: norm) || norm.contains(phrase)
        }
        let wmsIndicators = ["wms", "warehouse management system"]
        let wmsGapKeywords = [
            "configuration", "configuring", "configure",
            "implementation", "implementing", "implement",
            "administration", "administering", "admin"
        ]
        let hasWMS = wmsIndicators.contains { norm.contains($0) }
        let hasWMSGapKeyword = wmsGapKeywords.contains { norm.contains($0) }

        let isWMSGapQuestion = hasSpecificWMSGapPhrase || (hasWMS && hasWMSGapKeyword)
        if isWMSGapQuestion {
            isGapBridge = true
            matchedTypes.insert(.gapBridge)
            matchedTypes.insert(.personalExperience)
        } else if isGapBridge {
            matchedTypes.insert(.gapBridge)
        }

        // 4. Check Personal Experience
        let isPersonal = Self.personalExperienceSignals.contains { signal in
            norm.contains(signal)
        } || norm.contains("experience") || norm.contains("worked with") || norm.contains("used")
        if isPersonal {
            matchedTypes.insert(.personalExperience)
        }

        // 5. Check Hypothetical
        if hasHypotheticalAction && !matchedTypes.contains(.scenario) {
            matchedTypes.insert(.hypothetical)
        }

        // 6. Check Open Ended
        let isOpenEnded = Self.openEndedSignals.contains { signal in
            norm.contains(signal)
        }
        if isOpenEnded {
            matchedTypes.insert(.openEnded)
        }

        // Precedence: scenario -> behavioural -> gapBridge -> personalExperience -> hypothetical -> openEnded -> factualBackground
        let precedence: [QuestionType] = [
            .scenario,
            .behavioural,
            .gapBridge,
            .personalExperience,
            .hypothetical,
            .openEnded,
            .factualBackground
        ]

        let primary: QuestionType
        if let firstMatch = precedence.first(where: { matchedTypes.contains($0) }) {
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
