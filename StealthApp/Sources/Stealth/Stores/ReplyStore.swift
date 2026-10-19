import Foundation
import Combine

/// One suggested spoken answer, with the line it answers and its Chinese meaning.
struct ReplyCard: Identifiable, Equatable {
    let id = UUID()
    /// The transcript line this answers.
    let lineID: UUID
    /// The finished line from the other side that triggered this suggestion.
    let question: String
    let english: String
    var chinese: String?
    var chineseState: TranslationState = .pending
}

/// Observable list of suggestions, newest first.
@MainActor
final class ReplyStore: ObservableObject {
    @Published private(set) var cards: [ReplyCard] = []
    /// A request is in flight; the previous card stays visible meanwhile.
    @Published var isThinking = false

    @discardableResult
    func add(question: String, english: String, lineID: UUID = UUID()) -> UUID {
        let card = ReplyCard(lineID: lineID, question: question, english: english)
        cards = Array(([card] + cards).prefix(Config.replyKeepCount))
        return card.id
    }

    /// Same rules as `TranscriptStore.setTranslation`: a late draft never replaces a final,
    /// a failure never wipes an existing draft, a trimmed card is ignored.
    func setChinese(_ text: String?, state: TranslationState, for id: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        if cards[index].chineseState == .final, state != .final { return }
        if state == .failed, cards[index].chinese != nil { return }
        var next = cards
        next[index].chinese = text
        next[index].chineseState = state
        cards = next
    }

    func clear() {
        cards = []
        isThinking = false
    }
}
