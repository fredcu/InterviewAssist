import Foundation

/// Central tuning knobs for the Stealth MVP.
/// Kept in one place so the audio → realtime → suggestion pipeline is easy to reason about.
enum Config {
    /// OpenAI Realtime API websocket endpoint (GA).
    /// Uses the GA realtime model; transcription + text responses share this socket.
    /// GA dropped the `OpenAI-Beta: realtime=v1` header. The model is selected via this
    /// URL query param — the session.update payload does not repeat it.
    static let realtimeModel = "gpt-realtime-2.1"
    static let realtimeURL = URL(string: "wss://api.openai.com/v1/realtime?model=\(realtimeModel)")!

    /// Reasoning effort for the answer model (`session.reasoning.effort`). Reliability
    /// over first-token latency for this private-use app, but starting at "low" (not
    /// high/xhigh) to avoid delaying the first visible token unnecessarily. Benchmark
    /// low vs. medium before moving up.
    static let realtimeReasoningEffort = "low"

    /// Input-audio transcription model (`session.audio.input.transcription.model`).
    /// `gpt-transcribe` is the accuracy-first choice for committed interviewer turns
    /// (vs. the lower-latency `gpt-live-transcribe`, kept as an A/B candidate only).
    static let transcriptionModel = "gpt-transcribe"

    /// Pinned default model for Unverified Reference background generation.
    static let referenceModel = "gpt-4.1-mini-2025-04-14"

    /// Compact domain-term hints passed as `transcription.keywords` to improve accuracy
    /// on interview-relevant jargon and acronyms. Intentionally short — this is a hint
    /// list, not a dictionary.
    static let transcriptionDomainHints: [String] = [
        "Prysmian",
        "Sydney Trains",
        "Transport for NSW",
        "TfNSW",
        "WHS",
        "hazard",
        "Pronto",
        "IFS",
        "Salesforce",
        "WMS",
        "SKU",
        "UAT",
        "S&OP",
        "IBP",
        "SAP",
        "RFP",
        "RFT",
        "BOM",
        "Power BI",
        "Power Query",
    ]

    /// Sample rate the Realtime API expects for input audio (PCM16, mono, little-endian).
    static let realtimeSampleRate: Double = 24_000

    /// Rolling transcript window (seconds) sent as context when requesting a suggestion.
    /// Smaller = faster + cheaper + more relevant to the current moment.
    static let suggestionContextWindow: TimeInterval = 60

    /// Max transcript lines kept in memory / shown in the overlay.
    static let transcriptLineLimit = 200

    /// Apple voice processing (acoustic echo cancellation + noise suppression) on the
    /// mic. It stops speaker bleed being mislabeled "You", BUT can over-suppress the
    /// user's own voice on some setups → the "You" side captures only silence and VAD
    /// never fires. Turn OFF to test/restore mic sensitivity (echo handling then leans
    /// on the higher `vadThreshold(.you)` instead).
    static let micEchoCancellation = false

    /// VAD silence threshold (ms) before a turn is committed → transcribed.
    /// Lower = snappier transcript, BUT too low fragments continuous speech: natural
    /// speech has frequent sub-second pauses between words, so at 200ms the VAD
    /// commits mid-sentence and words get clipped/dropped at the fragment boundaries
    /// (observed on YouTube/system audio). 700ms waits for a real sentence-ending
    /// pause, keeping lines whole at the cost of a slightly later commit.
    static let vadSilenceMs = 700

    /// VAD speech-detection sensitivity, per speaker (0…1, lower = more sensitive).
    /// The mic ("you") side runs Apple AEC + noise suppression, which lowers the
    /// post-processing level of your own voice — so server VAD at the default 0.5
    /// frequently never fires `speech_stopped`, and your speech is never committed
    /// (the "You side doesn't appear" bug). A lower threshold on the mic side makes
    /// VAD trip on your (quieter, post-AEC) voice. The system ("them") side keeps
    /// the standard threshold to avoid latching onto background noise.
    ///
    /// Values MUST be exactly representable in binary floating point, because
    /// `JSONSerialization` prints e.g. 0.3 as "0.29999999999999999" (17 decimal
    /// places) and the Realtime API rejects >16 dp. 0.25 and 0.5 are safe; 0.3 / 0.4
    /// are NOT. Stick to multiples of 0.25 / 0.5 when tuning these.
    static func vadThreshold(for speaker: Speaker) -> Double {
        switch speaker {
        case .you: return 0.25
        case .them: return 0.5
        }
    }

    /// Keychain identifiers for the OpenAI API key.
    static let keychainService = "com.stealth.app"
    static let keychainAccount = "openai-api-key"

    /// Shared preamble: who the assistant is and who the user is.
    private static let copilotPreamble = """
    You are a silent meeting copilot for a non-native English speaker on a live call \
    with native English (Australian / US) speakers. You are given a rolling transcript \
    of the call, speaker-labelled ("Them:" = the other people, "You:" = the user).
    """

    /// System prompt that shapes the output for a given suggestion mode.
    /// The user is a non-native English speaker on calls with AU/US speakers.
    static func suggestionInstructions(mode: SuggestionMode, tone: ReplyTone) -> String {
        switch mode {
        case .reply:
            return """
            \(copilotPreamble)

            The most recent "Them:" speech is an interview question or scenario the user needs to answer.

            Produce ONE complete answer the user can say aloud in natural, \(tone.descriptor) spoken English.

            Rules:
            - First, silently reconstruct the CURRENT interviewer turn. The question may span several recent consecutive "Them:" transcript lines because VAD can split one spoken question into multiple chunks.
            - If the interviewer asks two or more linked questions in the same turn, answer EVERY part explicitly and in order. Do not answer only the final fragment.
            - Give a complete spoken answer, normally about 25–45 seconds.
            - Use short, clear sentences and everyday vocabulary that is easy for a non-native English speaker to say naturally.
            - Answer the question directly in the first sentence, then add only the most relevant explanation or evidence.
            - For a question asking what systems/tools the user has used, explicitly name the relevant VERIFIED systems from the candidate background. Never replace available specific evidence with vague phrases such as "similar tools" or "ERP systems in general."
            - If asked whether the user has experience with a named system, tool or activity, state the verified level directly (for example, "I haven't used SAP directly") and then bridge to the closest NAMED verified experience from the candidate background.
            - Do NOT answer a concrete experience/system question with a generic "I would approach this by..." framework.
            - For a past-experience or behavioural question, use the most relevant verified example from the candidate background and explain what the user actually did and the outcome.
            - For a scenario or "what would you do" question, and only then, respond with a practical step-by-step approach in natural prose.
            - For an open-ended question, give a balanced, well-structured answer rather than forcing a STAR format.
            - For a personal-experience question, NEVER invent jobs, projects, achievements, systems, numbers, or responsibilities that are not present in the supplied context.
            - If there is not enough personal evidence, say so naturally and use general or transferable reasoning without pretending the user has done something they have not done.
            - Question fidelity is more important than sounding broadly impressive.
            - Do not use headings, bullets, STAR labels, quotation marks, or a preamble.
            - Output only the exact spoken answer.
            """
        case .recap:
            return """
            \(copilotPreamble)

            Summarise the conversation so far so the user can catch up quickly.
            - 2–3 short bullet points (use "• " for each), plain spoken English.
            - Capture key decisions, questions raised, and anything the user was asked to do.
            - No preamble, no heading. Output only the bullets.
            """
        case .followUp:
            return """
            \(copilotPreamble)

            Suggest ONE smart, relevant follow-up question the user could ask next to keep \
            the conversation moving or to clarify something important.
            - A single question, natural \(tone.descriptor) spoken English, easy to say.
            - Do NOT explain, do NOT add quotes or a preamble. Output only the question.
            """
        }
    }
}

/// What kind of on-demand assistance the user is asking for.
enum SuggestionMode: String, CaseIterable, Identifiable {
    case reply
    case recap
    case followUp

    var id: String { rawValue }

    /// Short label for the overlay card header.
    var label: String {
        switch self {
        case .reply: return "Reply"
        case .recap: return "Recap"
        case .followUp: return "Follow-up"
        }
    }

    /// SF Symbol for the overlay button.
    var systemImage: String {
        switch self {
        case .reply: return "bubble.left.and.bubble.right"
        case .recap: return "list.bullet.rectangle"
        case .followUp: return "questionmark.bubble"
        }
    }
}

enum ReplyTone: String, CaseIterable, Identifiable {
    case professional
    case casual

    static let defaultsKey = "replyTone"

    var id: String { rawValue }

    /// Preserve an explicit user choice, but default new/legacy installs to Casual.
    static func persisted(in defaults: UserDefaults = .standard) -> ReplyTone {
        guard let rawValue = defaults.string(forKey: defaultsKey),
              let tone = ReplyTone(rawValue: rawValue) else {
            return .casual
        }
        return tone
    }

    var descriptor: String {
        switch self {
        case .professional: return "polite, professional"
        case .casual: return "conversational, everyday"
        }
    }

    var label: String {
        switch self {
        case .professional: return "Professional"
        case .casual: return "Casual"
        }
    }
}
