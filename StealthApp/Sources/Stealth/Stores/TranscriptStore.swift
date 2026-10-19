import Foundation
import Combine

/// Who said a given line.
enum Speaker: String {
    case them = "Them"
    case you = "You"
}

/// Where a line's Chinese translation stands.
enum TranslationState: Equatable {
    /// Requested, nothing to show yet.
    case pending
    /// Quick on-device translation; the cloud result will replace it.
    case draft
    case final
    case failed
}

/// One finished transcript line, with speaker + timestamp + its Chinese translation.
struct TranscriptLine: Identifiable, Equatable {
    let id = UUID()
    let speaker: Speaker
    let at: Date
    let content: String
    var translation: String?
    var translationState: TranslationState = .pending

    var clock: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: at)
    }
}

/// Observable two-sided transcript (You / Them), updated immutably.
@MainActor
final class TranscriptStore: ObservableObject {
    /// Oldest first.
    @Published private(set) var lines: [TranscriptLine] = []

    /// In-progress (not-yet-final) text per speaker, shown dimmer while streaming.
    @Published private(set) var partialThem: String = ""
    @Published private(set) var partialYou: String = ""

    /// What the overlay shows: the newest line first.
    var newestFirst: [TranscriptLine] { lines.reversed() }

    func appendDelta(_ delta: String, speaker: Speaker) {
        switch speaker {
        case .them: partialThem += delta
        case .you: partialYou += delta
        }
    }

    /// Discard the in-progress partial for a speaker without committing it.
    func clearPartial(_ speaker: Speaker) {
        switch speaker {
        case .them: partialThem = ""
        case .you: partialYou = ""
        }
    }

    /// Commit a complete transcribed line. Returns the new line, or nil if it was empty.
    @discardableResult
    func commit(_ line: String, speaker: Speaker, now: Date = Date()) -> TranscriptLine? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let new = TranscriptLine(speaker: speaker, at: now, content: trimmed)
        var next = lines + [new]
        if next.count > Config.transcriptLineLimit {
            next = Array(next.suffix(Config.transcriptLineLimit))
        }
        lines = next
        return new
    }

    /// Attach a translation to a line. A late result for a line that was trimmed or cleared is ignored,
    /// a draft never replaces a final, and a failure never wipes an existing draft.
    func setTranslation(_ text: String?, state: TranslationState, for id: UUID) {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return }
        if lines[index].translationState == .final, state != .final { return }
        if state == .failed, lines[index].translation != nil { return }
        var next = lines
        next[index].translation = text
        next[index].translationState = state
        lines = next
    }

    func clear() {
        lines = []
        partialThem = ""
        partialYou = ""
    }
}
