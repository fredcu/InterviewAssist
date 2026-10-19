import Foundation

/// Central tuning knobs.
/// Kept in one place so the audio → realtime transcription → translation pipeline is easy to reason about.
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

    /// Cloud translation (English → Simplified Chinese). A short on-device draft shows first;
    /// this result replaces it. `gpt-4.1-mini` was the more natural of the two small models
    /// tried on meeting/interview speech (idioms, jargon, who-asks-whom).
    static let translationModel = "gpt-4.1-mini"
    static let translationURL = URL(string: "https://api.openai.com/v1/chat/completions")!
    /// Past this, keep the draft (or show "translation failed") instead of waiting.
    static let translationTimeout: TimeInterval = 5

    static let translationInstructions = """
    Translate live business-meeting / job-interview speech from English to natural spoken Simplified Chinese. \
    Keep who-is-speaking-to-whom exactly (you stays 你, I stays 我). Translate idioms and meeting jargon by meaning \
    (deck=幻灯片, breaking up=信号断续, ticket=工单). Keep common acronyms such as SLA, SOW, BOM as they are. \
    The text may be a cut-off speech-recognition fragment; translate it as is. \
    Do not answer, add, or explain. Output only the translation.
    """
}
