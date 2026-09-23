import Foundation
import Combine

/// Where a Reply suggestion's content came from. Set before streaming begins; any new request,
/// reset or error replaces it, so a badge can never outlive its answer.
enum SuggestionSource: String, Equatable {
    /// Recap / Follow-up modes, or Reply with no active Interview Pack (legacy path).
    case none
    /// PACK_EXACT / PACK_FOLLOWUP: the prepared Q/B answer.
    case preparedPack
    /// PACK_MISS answered by the existing VERIFIED Matrix path (incl. professional reasoning).
    case matrixFallback
    /// Historical/decode-only since Hotfix 1.2: no coordinator Live path constructs this value
    /// anymore. Kept only so `SessionSuggestionSource.init(replySource:)`'s mapping stays
    /// exhaustive without changing enum cases; never appears as a live suggestion's `source`.
    case aiReferenceUnverified

    /// Visible badge text, or `nil` when no badge is shown.
    var badge: String? {
        self == .aiReferenceUnverified ? "AI REFERENCE — UNVERIFIED" : nil
    }
}

/// Holds the latest suggested reply plus loading / error state for the overlay card.
@MainActor
final class SuggestionStore: ObservableObject {
    @Published private(set) var text: String = ""
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var error: String?
    /// Which kind of suggestion is currently shown (for the card header).
    @Published private(set) var mode: SuggestionMode = .reply
    @Published private(set) var source: SuggestionSource = .none

    func begin(mode: SuggestionMode = .reply, source: SuggestionSource = .none) {
        self.mode = mode
        self.source = source
        isLoading = true
        error = nil
        text = ""
    }

    /// Streaming token from the model response.
    func appendDelta(_ delta: String) {
        text += delta
    }

    func finish() {
        isLoading = false
    }

    func fail(_ message: String) {
        isLoading = false
        error = message
        source = .none
    }

    func clearError() {
        error = nil
    }

    func reset() {
        text = ""
        isLoading = false
        error = nil
        source = .none
    }
}
