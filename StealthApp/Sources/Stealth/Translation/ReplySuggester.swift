import Foundation

/// Turns the recent transcript + Fred's profile into a ready-to-say spoken answer (one chat call).
/// Non-streaming: ~40-130 tokens is about a second on a small model.
// ponytail: no streaming and no connection warm-up; add them if the first reply feels slow in `REPLY … ms` logs.
@MainActor
final class ReplySuggester {
    enum Outcome: Equatable {
        case reply(String)
        /// The model decided nothing needs answering.
        case skip
        case failed
    }

    private var apiKey: String?
    private let http = URLSession(configuration: .ephemeral)

    /// Call at Start: loads the API key off the main thread (Keychain can block).
    func prepare() async {
        apiKey = await Task.detached { KeychainStore.load() }.value
    }

    func suggest(lines: [TranscriptLine], phone: Bool, profile: String) async -> Outcome {
        guard let apiKey else { return .failed }
        let started = Date()
        let raw = await OpenAIChat.complete(
            apiKey: apiKey, model: Config.replyModel,
            system: Config.replyInstructions + "\n\n# Fred's profile\n" + profile,
            user: Self.transcriptPrompt(lines: lines, phone: phone),
            temperature: 0.5, maxTokens: 300, timeout: Config.replyTimeout, session: http)
        let outcome = raw.map(Self.parse) ?? .failed
        let result: String
        switch outcome {
        case .reply(let text): result = "reply: \(text)"
        case .skip: result = "skip"
        case .failed: result = "failed"
        }
        DebugLog.log("REPLY \(Int(Date().timeIntervalSince(started) * 1000)) ms \(result) | Q: \(lines.last?.content ?? "")")
        return outcome
    }

    /// Phone mode has one microphone for both sides, so every line is labelled "Phone".
    static func transcriptPrompt(lines: [TranscriptLine], phone: Bool) -> String {
        func label(_ line: TranscriptLine) -> String { "\(phone ? "Phone" : line.speaker.rawValue): \(line.content)" }
        let note = phone ? "One microphone hears both sides, so work out who is speaking. " : ""
        let last = lines.last.map(label) ?? ""
        return "\(note)Recent transcript, oldest first:\n\(lines.map(label).joined(separator: "\n"))\n\n"
            + "Answer ONLY the last line (\(last)). Earlier lines are background. Output SKIP if the last line needs no answer."
    }

    static func parse(_ raw: String) -> Outcome {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return .failed }
        if text.trimmingCharacters(in: .punctuationCharacters).uppercased() == "SKIP" { return .skip }
        return .reply(text)
    }
}
