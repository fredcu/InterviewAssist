import Foundation
import Combine
import SwiftUI

/// Wires the pipeline together and exposes high-level app state to the UI.
///
/// Two audio sources, each with its own Realtime transcription session:
///   • system audio → `systemRealtime` (speaker = Them) — also owns reply suggestions
///   • microphone   → `micRealtime`    (speaker = You)  — transcription only
@MainActor
final class AppCoordinator: ObservableObject {
    let transcript = TranscriptStore()
    let suggestion = SuggestionStore()
    let sessions = SessionStore()
    let hotkeys = HotkeyStore()

    let systemAudio = AudioCaptureManager()
    let mic = MicCaptureManager()

    let systemRealtime = RealtimeClient(speaker: .them, handlesSuggestions: true)
    let micRealtime = RealtimeClient(speaker: .you, handlesSuggestions: false)

    let knowledgeStore: KnowledgeStore
    let knowledgeRetriever: KnowledgeRetriever
    let profileStore: InterviewProfileStore
    let questionAssembler = QuestionAssembler()
    let questionRouter = QuestionRouter()
    let promptBuilder = PromptBuilder()

    @Published var isRunning = false
    @Published var hasAPIKey: Bool = KeychainStore.load() != nil
    @Published var statusMessage: String = "Idle"

    /// Whether the user's mic is captured. Off = "Them" only (no speaker bleed
    /// being double-transcribed as "You"; also useful on speakerphone). Persists
    /// across sessions and can be toggled live while listening.
    @Published var micEnabled: Bool = UserDefaults.standard.object(forKey: "micEnabled") as? Bool ?? false {
        didSet { UserDefaults.standard.set(micEnabled, forKey: "micEnabled") }
    }

    /// When the current listening session began (for the saved history record).
    private var sessionStartedAt: Date?
    private var lifecycleGeneration = UUID()
    private var isStarting = false
    private var isStopping = false

    /// Consumed interviewer turn marker (ID is primary, timestamp is rollover fallback).
    private var lastConsumedThemLineID: UUID?
    private var lastConsumedThemAt: Date?
    private var pendingConsumedMarker: (id: UUID, at: Date)?

    enum PendingRetrievalDisposition: Equatable {
        case commit(PreviousRetrievalContext)
        case clearPreviousOnSuccess
    }

    /// Pending retrieval disposition for the currently streaming suggestion. Promoted or cleared
    /// only upon successful suggestion completion (`response.done`).
    private var pendingRetrievalDisposition: PendingRetrievalDisposition?

    /// In-memory state retained from previous successful retrieval turn for follow-up continuity.
    private var previousRetrievalContext: PreviousRetrievalContext?

    func resetConsumedMarker() {
        lastConsumedThemLineID = nil
        lastConsumedThemAt = nil
        pendingConsumedMarker = nil
        pendingRetrievalDisposition = nil
        previousRetrievalContext = nil
    }

    private func applyPendingRetrievalDispositionOnSuccess() {
        if let marker = pendingConsumedMarker {
            lastConsumedThemLineID = marker.id
            lastConsumedThemAt = marker.at
        }
        pendingConsumedMarker = nil
        switch pendingRetrievalDisposition {
        case .commit(var context):
            let text = suggestion.text.trimmingCharacters(in: .whitespacesAndNewlines)
            context.completedAnswerText = text.isEmpty ? nil : text
            previousRetrievalContext = context
        case .clearPreviousOnSuccess:
            previousRetrievalContext = nil
        case .none:
            break
        }
        pendingRetrievalDisposition = nil
    }

    private func failSuggestion(_ message: String) {
        statusMessage = "Error: \(message)"
        suggestion.fail(message)
        pendingConsumedMarker = nil
        pendingRetrievalDisposition = nil
    }

    #if DEBUG
    var debugLastConsumedThemLineID: UUID? {
        lastConsumedThemLineID
    }
    var debugLastConsumedThemAt: Date? {
        lastConsumedThemAt
    }
    func debugSetConsumedMarker(id: UUID?, at: Date?) {
        lastConsumedThemLineID = id
        lastConsumedThemAt = at
    }
    var debugPreviousRetrievalContext: PreviousRetrievalContext? {
        previousRetrievalContext
    }
    func debugSetPreviousRetrievalContext(_ context: PreviousRetrievalContext?) {
        previousRetrievalContext = context
    }
    var debugPendingRetrievalContext: PreviousRetrievalContext? {
        if case .commit(let context) = pendingRetrievalDisposition {
            return context
        }
        return nil
    }
    var debugPendingRetrievalDisposition: PendingRetrievalDisposition? {
        pendingRetrievalDisposition
    }
    func debugSetPendingRetrievalContext(_ context: PreviousRetrievalContext?) {
        if let context {
            pendingRetrievalDisposition = .commit(context)
        } else {
            pendingRetrievalDisposition = nil
        }
    }
    func debugSetPendingRetrievalDisposition(_ disposition: PendingRetrievalDisposition?) {
        pendingRetrievalDisposition = disposition
    }
    func debugSimulateSuggestionDelta(_ delta: String) {
        suggestion.appendDelta(delta)
    }
    func debugSimulateSuggestionDone() {
        suggestion.finish()
        applyPendingRetrievalDispositionOnSuccess()
    }
    func debugSimulateSuggestionError(_ message: String) {
        failSuggestion(message)
    }
    var debugDisableRealtimeSend: Bool = false
    #endif

    /// Set by the AppDelegate so Settings can rebind global hotkeys live.
    var onHotkeysChanged: (() -> Void)?

    /// Persist a new shortcut for a mode and re-register the global hotkeys.
    func updateHotkey(_ combo: HotkeyCombo, for mode: SuggestionMode) {
        hotkeys.set(combo, for: mode)
        onHotkeysChanged?()
    }

    func resetHotkey(_ mode: SuggestionMode) {
        hotkeys.reset(mode)
        onHotkeysChanged?()
    }
    @Published var tone: ReplyTone = .professional {
        didSet { systemRealtime.setTone(tone) }
    }

    init(knowledgeStore: KnowledgeStore = KnowledgeStore(), profileStore: InterviewProfileStore? = nil) {
        self.knowledgeStore = knowledgeStore
        self.profileStore = profileStore ?? InterviewProfileStore()
        self.knowledgeRetriever = KnowledgeRetriever(store: knowledgeStore)
        if case .failed(let reason) = knowledgeStore.state {
            self.statusMessage = "Knowledge warning: \(reason)"
        }
        wire()
    }

    private func wire() {
        // System audio → "them" transcription session.
        systemAudio.onPCM16 = { [weak self] data in
            Task { @MainActor in self?.systemRealtime.sendAudio(data) }
        }
        // Microphone → "you" transcription session.
        mic.onPCM16 = { [weak self] data in
            Task { @MainActor in self?.micRealtime.sendAudio(data) }
        }

        for client in [systemRealtime, micRealtime] {
            client.onStateChanged = { [weak self, weak client] in
                if let client, client.state != .connected {
                    self?.transcript.clearPartial(client.speaker)
                }
                self?.updateListeningStatus()
            }
            client.onTranscriptDelta = { [weak self] delta, speaker in
                self?.transcript.appendDelta(delta, speaker: speaker)
            }
            client.onTranscriptCompleted = { [weak self] line, speaker in
                // Commit the authoritative final line and DROP the streamed partial
                // (committing the partial too would duplicate the line).
                self?.transcript.clearPartial(speaker)
                self?.transcript.commit(line, speaker: speaker)
            }
            client.onError = { [weak self] message in
                self?.statusMessage = "Error: \(message)"
            }
        }

        // Only the system (them) client streams reply suggestions.
        systemRealtime.onSuggestionDelta = { [weak self] delta in
            self?.suggestion.appendDelta(delta)
        }
        systemRealtime.onSuggestionDone = { [weak self] in
            guard let self = self else { return }
            self.suggestion.finish()
            self.applyPendingRetrievalDispositionOnSuccess()
            self.updateListeningStatus()
        }
        systemRealtime.onError = { [weak self] message in
            self?.failSuggestion(message)
        }
        systemAudio.onError = { [weak self] message in
            guard let self else { return }
            self.lifecycleGeneration = UUID()
            self.isRunning = false
            self.systemRealtime.disconnect()
            self.micRealtime.disconnect()
            self.mic.stop()
            self.transcript.clearPartial(.them)
            self.transcript.clearPartial(.you)
            self.failSuggestion(message)
        }
    }

    // MARK: - Lifecycle

    func start() async {
        guard !isRunning, !isStarting, !isStopping else { return }
        hasAPIKey = KeychainStore.load() != nil
        guard hasAPIKey else {
            statusMessage = "No API key — open Settings."
            return
        }
        isStarting = true
        defer { isStarting = false }
        lifecycleGeneration = UUID()
        let generation = lifecycleGeneration
        isRunning = true
        if sessionStartedAt == nil {
            resetConsumedMarker()
            sessionStartedAt = Date()
        }
        statusMessage = "Connecting…"
        systemRealtime.setTone(tone)

        await systemAudio.start()
        guard lifecycleGeneration == generation else { return }
        if let err = systemAudio.lastError {
            isRunning = false
            mic.stop()
            systemRealtime.disconnect()
            micRealtime.disconnect()
            failSuggestion(err)
            return
        }
        systemRealtime.connect()
        if micEnabled {
            micRealtime.connect()
            mic.start()   // mic failure is non-fatal — system audio still works
        }

        updateListeningStatus()
    }

    private func updateListeningStatus() {
        guard isRunning else { return }
        switch systemRealtime.state {
        case .connected:
            guard systemAudio.isCapturing else {
                statusMessage = "Audio unavailable — restart listening."
                return
            }
            if micEnabled && (!mic.isCapturing || micRealtime.state != .connected) {
                statusMessage = "Listening (them only) — microphone unavailable or connecting."
            } else {
                statusMessage = micEnabled ? "Listening (you + them)" : "Listening (them only)"
            }
        case .connecting:
            statusMessage = "Connecting / reconnecting…"
        case .disconnected:
            statusMessage = "Disconnected — press Reply to reconnect."
        case .failed(let reason):
            statusMessage = "Disconnected: \(reason) — press Reply to reconnect."
        }
    }

    /// Turn the user's mic on/off, live if a session is running. Disconnecting the
    /// "You" realtime session when muted avoids an idle socket and stray state.
    func toggleMic() {
        micEnabled.toggle()
        guard isRunning, !isStarting else { return }
        if micEnabled {
            micRealtime.connect()
            mic.start()
        } else {
            mic.stop()
            micRealtime.disconnect()
            transcript.clearPartial(.you)
        }
        updateListeningStatus()
    }

    func stop() async {
        guard !isStopping else { return }
        isStopping = true
        defer { isStopping = false }
        lifecycleGeneration = UUID()
        isRunning = false
        mic.stop()
        systemRealtime.disconnect()
        micRealtime.disconnect()
        await systemAudio.stop()

        // Archive this session's transcript, then clear the live view.
        if let startedAt = sessionStartedAt {
            let saved = sessions.save(lines: transcript.lines, startedAt: startedAt)
            statusMessage = saved != nil ? "Saved to history" : "Stopped"
        } else {
            statusMessage = "Stopped"
        }
        sessionStartedAt = nil
        transcript.clear()
        suggestion.reset()
        resetConsumedMarker()
    }

    func toggle() async {
        if isRunning { await stop() } else { await start() }
    }

    // MARK: - Hotkey actions

    /// Triggered by a global hotkey or an overlay button. `mode` selects reply,
    /// recap, or follow-up; all render into the same suggestion card.
    func requestSuggestion(mode: SuggestionMode = .reply) {
        guard isRunning else {
            statusMessage = "Start listening first (menu bar)."
            return
        }
        guard !suggestion.isLoading else {
            return
        }
        #if DEBUG
        let bypassConnectionCheck = debugDisableRealtimeSend
        #else
        let bypassConnectionCheck = false
        #endif
        if !bypassConnectionCheck && systemRealtime.state != .connected {
            failSuggestion("Not connected. Reconnecting; press Reply again when connected.")
            systemRealtime.connect()
            return
        }

        if mode != .reply {
            pendingRetrievalDisposition = nil
            suggestion.begin(mode: mode)
            statusMessage = "Generating \(mode.label.lowercased())…"
            systemRealtime.requestSuggestion(context: transcript.recentContext(), mode: mode)
            return
        }

        let candidateLines = QuestionAssembler.unconsumedLines(
            from: transcript.lines,
            lastConsumedID: lastConsumedThemLineID,
            lastConsumedAt: lastConsumedThemAt
        )

        guard let latestThemLine = candidateLines.last(where: { $0.speaker == .them }) else {
            InterviewDiagnostics.logQuestionSkipped(reason: "no_new_them_line")
            statusMessage = "No new interviewer question detected yet."
            return
        }

        let assembled = questionAssembler.assemble(from: candidateLines)
        guard !assembled.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            InterviewDiagnostics.logQuestionSkipped(reason: "no_new_them_line")
            statusMessage = "No new interviewer question detected yet."
            return
        }

        let route = questionRouter.classify(assembled.text)
        // One in-memory snapshot per answer request — no disk I/O and no full JD access
        // here; switching profiles takes effect on the very next request.
        let interviewContext = profileStore.runtimeSnapshot()
        let retrieved = knowledgeRetriever.retrieve(
            question: assembled,
            route: route,
            interviewContext: interviewContext,
            previousContext: previousRetrievalContext
        )
        let isSafeMode: Bool
        if case .failed = knowledgeStore.state {
            isSafeMode = true
        } else {
            isSafeMode = false
        }

        let request = promptBuilder.buildRequest(
            question: assembled,
            route: route,
            retrieved: retrieved,
            recentContext: transcript.recentContext(),
            tone: tone,
            isSafeMode: isSafeMode,
            interviewContext: interviewContext
        )

        let substantiveIDs = retrieved.itemIDs.filter { $0 != knowledgeRetriever.profileFallbackItemID }
        if !substantiveIDs.isEmpty {
            let exampleIDs = retrieved.exampleCandidates.map(\.itemID)
            let isGrouped = !retrieved.exampleCandidates.isEmpty
            let boundaryIDs = retrieved.itemIDs.filter { id in
                knowledgeStore.index.byID[id]?.isBoundary ?? false
            }
            pendingRetrievalDisposition = .commit(
                PreviousRetrievalContext(
                    itemIDs: substantiveIDs,
                    route: route,
                    questionText: assembled.text,
                    exampleCandidateIDs: exampleIDs,
                    isGroupedCandidates: isGrouped,
                    boundaryItemIDs: boundaryIDs,
                    completedAnswerText: nil
                )
            )
        } else {
            pendingRetrievalDisposition = .clearPreviousOnSuccess
        }

        InterviewDiagnostics.logQuestionAssembled(question: assembled)
        InterviewDiagnostics.logQuestionRouted(route: route)
        InterviewDiagnostics.logAnswerRequest(
            itemCount: retrieved.itemIDs.count,
            promptChars: request.inputText.count
        )
        InterviewDiagnostics.logAnswerProfile(
            profileID: interviewContext?.profileID.uuidString ?? "none",
            mode: profileMode(route: route, hasContext: interviewContext != nil, retrieved: retrieved),
            roleContextChars: request.roleContextChars
        )

        pendingConsumedMarker = (latestThemLine.id, latestThemLine.at)

        suggestion.begin(mode: .reply)
        statusMessage = "Generating reply…"
        #if DEBUG
        if debugDisableRealtimeSend {
            return
        }
        #endif
        systemRealtime.requestSuggestion(
            instructions: request.instructions,
            inputText: request.inputText
        )
    }

    func refreshKeyState() {
        hasAPIKey = KeychainStore.load() != nil
    }

    /// Compact classification for the `ANSWER profile_mode=` diagnostic line only —
    /// routing/latency verification, never behavior. Not exhaustive by design: it's a
    /// coarse label, not a re-derivation of retrieval's actual decision.
    private func profileMode(route: QuestionRoute, hasContext: Bool, retrieved: RetrievedKnowledge) -> String {
        guard hasContext else { return "none" }
        if route.primary == .openEnded { return "openEnded" }
        if retrieved.itemIDs.count <= 2 && retrieved.itemIDs.contains(knowledgeRetriever.profileFallbackItemID) {
            return "fallback"
        }
        return "tieBreak"
    }
}
