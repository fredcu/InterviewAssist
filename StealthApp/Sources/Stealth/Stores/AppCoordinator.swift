import Foundation
import Combine
import SwiftUI

public enum InterviewAudioMode: String, CaseIterable, Identifiable {
    case standard = "Standard"
    case phone = "Phone"

    public var id: Self { self }
    var usesSystemAudio: Bool { self == .standard }
    var requiresMicrophone: Bool { self == .phone }
}

/// Production startup decision evaluated for audio capture and Realtime sessions.
public struct StartupAudioPlan: Equatable, Sendable {
    public let startSystemAudio: Bool
    public let connectSystemRealtime: Bool
    public let startMicCapture: Bool
    public let connectMicRealtime: Bool

    public static func evaluate(mode: InterviewAudioMode, micEnabled: Bool) -> StartupAudioPlan {
        switch mode {
        case .standard:
            return StartupAudioPlan(
                startSystemAudio: true,
                connectSystemRealtime: true,
                startMicCapture: micEnabled,
                connectMicRealtime: micEnabled
            )
        case .phone:
            return StartupAudioPlan(
                startSystemAudio: false,
                connectSystemRealtime: true,
                startMicCapture: true,
                connectMicRealtime: true
            )
        }
    }
}

/// Wires the pipeline together and exposes high-level app state to the UI.
///
/// Two audio sources, each with its own Realtime transcription session:
///   • system audio → `systemRealtime` (speaker = Them) — also owns reply suggestions
///   • microphone   → `micRealtime`    (speaker = You)  — transcription only
@MainActor
final class AppCoordinator: ObservableObject {
    let transcript = TranscriptStore()
    let suggestion = SuggestionStore()
    let sessions: SessionStore
    let hotkeys = HotkeyStore()

    let systemAudio = AudioCaptureManager()
    let mic = MicCaptureManager()

    let systemRealtime = RealtimeClient(speaker: .them, handlesSuggestions: true)
    let micRealtime = RealtimeClient(speaker: .you, handlesSuggestions: false)

    let knowledgeStore: KnowledgeStore
    let knowledgeRetriever: KnowledgeRetriever
    let profileStore: InterviewProfileStore
    let referenceStore: ReferenceStore
    let interviewPackStore: InterviewPackStore
    private let referenceGenerator: any ReferenceGenerating
    let questionAssembler = QuestionAssembler()
    let questionRouter = QuestionRouter()
    let promptBuilder = PromptBuilder()

    enum ReferencePresentation: Equatable {
        case idle
        case preparing(attemptID: UUID)
        case saved(attemptID: UUID, referenceID: UUID)
        case failed(attemptID: UUID, message: String)
    }

    @Published var isRunning = false
    @Published var hasAPIKey: Bool = KeychainStore.load() != nil
    @Published var statusMessage: String = "Idle"
    @Published private(set) var audioMode: InterviewAudioMode = .standard
    @Published private(set) var referencePresentation: ReferencePresentation = .idle

    /// Whether the user's mic is captured. Off = "Them" only (no speaker bleed
    /// being double-transcribed as "You"; also useful on speakerphone). Persists
    /// across sessions and can be toggled live while listening.
    @Published var micEnabled: Bool = UserDefaults.standard.object(forKey: "micEnabled") as? Bool ?? false {
        didSet { UserDefaults.standard.set(micEnabled, forKey: "micEnabled") }
    }

    var menuBarMicTitle: String {
        guard audioMode != .phone else {
            return "Microphone Required (Phone)"
        }
        return micEnabled ? "Mute Mic (You)" : "Unmute Mic (You)"
    }

    var isMenuBarMicDisabled: Bool {
        audioMode == .phone
    }

    /// When the current listening session began (for the saved history record).
    private var sessionStartedAt: Date?
    /// Active Interview Pack identity snapshotted once at session start (nil if none active).
    private var sessionInterviewSnapshot: SessionInterviewSnapshot?
    /// Archived provenance for successful suggestions generated during the current session.
    private var sessionSuggestions: [SessionSuggestionRecord] = []
    private var lifecycleGeneration = UUID()
    private var isStarting = false
    private var isStopping = false

    /// Consumed interviewer turn marker (ID is primary, timestamp is rollover fallback).
    private var lastConsumedThemLineID: UUID?
    private var lastConsumedThemAt: Date?
    private var lastConsumedPhoneLineID: UUID?
    private var lastConsumedPhoneAt: Date?
    private var pendingConsumedMarker: (mode: InterviewAudioMode, id: UUID, at: Date)?

    enum PendingRetrievalDisposition: Equatable {
        case commit(PreviousRetrievalContext)
        case clearPreviousOnSuccess
    }

    /// Pending retrieval disposition for the currently streaming suggestion. Promoted or cleared
    /// only upon successful suggestion completion (`response.done`).
    private var pendingRetrievalDisposition: PendingRetrievalDisposition?

    private struct PendingSuggestionProvenance {
        let mode: SuggestionMode
        let source: SessionSuggestionSource
        let interviewerQuestion: String?
        let packItemID: String?
    }

    /// Provenance for the suggestion currently streaming. Appended to `sessionSuggestions` only
    /// on a successful non-empty completion; discarded on error, empty completion, or reset —
    /// mirrors `pendingRetrievalDisposition`'s transaction boundary.
    private var pendingSuggestionProvenance: PendingSuggestionProvenance?

    /// In-memory state retained from previous successful retrieval turn for follow-up continuity.
    private var previousRetrievalContext: PreviousRetrievalContext?

    /// Committed Interview Pack conversation state (current Q/B family). Advanced only when a
    /// Reply completes successfully, mirroring `previousRetrievalContext`.
    private var packState = InterviewPackRuntimeState()
    /// Proposed pack state for the Reply currently streaming; discarded on error.
    private var pendingPackState: InterviewPackRuntimeState?
    /// `id|sourceFingerprint` of the pack `packState` belongs to; any change resets the state.
    private var packStateKey: String?
    /// Retriever for the active pack, rebuilt when the pack or its source changes.
    private var packRetriever: (key: String, retriever: InterviewPackRetriever)?

    private struct PendingReferenceContext: Sendable {
        let attemptID: UUID
        let originalQuestion: String
        let route: ReferenceRoute
        let questionRoute: QuestionRoute
        let kind: ReferenceKind
        let gapReason: ReferenceGapReason
        let verifiedEvidence: [String]
        let verifiedOutcomes: [String]
        let verifiedBridges: [String]
        let groupedCandidates: [ReferenceGenerationCandidate]
        let boundaries: [String]
        let sourceKnowledgeItemIDs: [String]
        let sourceBoundaryItemIDs: [String]
        let profileID: UUID?
        let profileName: String?
        let company: String?
        let roleTitle: String?
        let roleSummaryLines: [String]
        let profileNotes: String?
        let consumedMarker: (id: UUID, at: Date)
    }

    private var pendingReferenceContext: PendingReferenceContext?
    private var referenceTask: Task<Void, Never>?
    private var activeReferenceJobID: UUID?
    private var referenceEpoch = UUID()

    private func cancelActiveReferenceJob(clearPresentation: Bool = true) {
        referenceTask?.cancel()
        referenceTask = nil
        activeReferenceJobID = nil
        referenceEpoch = UUID()
        pendingReferenceContext = nil
        if clearPresentation {
            referencePresentation = .idle
        }
    }

    func resetConsumedMarker() {
        lastConsumedThemLineID = nil
        lastConsumedThemAt = nil
        lastConsumedPhoneLineID = nil
        lastConsumedPhoneAt = nil
        pendingConsumedMarker = nil
        pendingRetrievalDisposition = nil
        previousRetrievalContext = nil
        pendingReferenceContext = nil
        packState = InterviewPackRuntimeState()
        pendingPackState = nil
        packStateKey = nil
        pendingSuggestionProvenance = nil
    }

    private func applyPendingRetrievalDispositionOnSuccess() {
        if let marker = pendingConsumedMarker {
            switch marker.mode {
            case .standard:
                lastConsumedThemLineID = marker.id
                lastConsumedThemAt = marker.at
            case .phone:
                lastConsumedPhoneLineID = marker.id
                lastConsumedPhoneAt = marker.at
            }
        }
        pendingConsumedMarker = nil
        let text = suggestion.text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch pendingRetrievalDisposition {
        case .commit(var context):
            context.completedAnswerText = text.isEmpty ? nil : text
            previousRetrievalContext = context
        case .clearPreviousOnSuccess:
            previousRetrievalContext = nil
        case .none:
            break
        }
        pendingRetrievalDisposition = nil
        if let pending = pendingPackState {
            packState = pending
        }
        pendingPackState = nil
        commitPendingSuggestionProvenance(answerText: text)
    }

    /// Archives the currently-pending provenance only for a successful non-empty completion —
    /// a partial, failed, cancelled, or empty answer never reaches History.
    private func commitPendingSuggestionProvenance(answerText: String) {
        defer { pendingSuggestionProvenance = nil }
        guard !answerText.isEmpty, let pending = pendingSuggestionProvenance else { return }
        sessionSuggestions.append(SessionSuggestionRecord(
            id: UUID(),
            at: Date(),
            mode: pending.mode,
            source: pending.source,
            interviewerQuestion: pending.interviewerQuestion,
            answer: answerText,
            packItemID: pending.packItemID
        ))
    }

    private func failSuggestion(_ message: String) {
        statusMessage = "Error: \(message)"
        suggestion.fail(message)
        pendingConsumedMarker = nil
        pendingRetrievalDisposition = nil
        pendingReferenceContext = nil
        pendingPackState = nil
        pendingSuggestionProvenance = nil
    }

    #if DEBUG
    var debugPackState: InterviewPackRuntimeState { packState }
    var debugPendingPackState: InterviewPackRuntimeState? { pendingPackState }
    var debugLastStartupPlan: StartupAudioPlan?
    var debugOverrideMicCapturing: Bool?
    var debugOverrideSystemAudioCapturing: Bool?
    var debugLastConsumedThemLineID: UUID? {
        lastConsumedThemLineID
    }
    var debugLastConsumedThemAt: Date? {
        lastConsumedThemAt
    }
    var debugLastConsumedPhoneLineID: UUID? {
        lastConsumedPhoneLineID
    }
    var debugLastConsumedPhoneAt: Date? {
        lastConsumedPhoneAt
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
        handleLiveSuggestionSuccess()
    }
    func debugSimulateSuggestionError(_ message: String) {
        failSuggestion(message)
    }
    var debugDisableRealtimeSend: Bool = false
    var debugLastAnswerRequest: AnswerRequest?
    var debugHasPendingReferenceContext: Bool {
        pendingReferenceContext != nil
    }
    var debugPendingReferenceAttemptID: UUID? {
        pendingReferenceContext?.attemptID
    }
    var debugPendingReferenceOriginalQuestion: String? {
        pendingReferenceContext?.originalQuestion
    }
    var debugReferenceTask: Task<Void, Never>? {
        referenceTask
    }
    var debugActiveReferenceJobID: UUID? {
        activeReferenceJobID
    }
    var debugReferenceEpoch: UUID {
        referenceEpoch
    }
    func debugCancelActiveReferenceJob(clearPresentation: Bool = true) {
        cancelActiveReferenceJob(clearPresentation: clearPresentation)
    }
    var debugSessionSuggestions: [SessionSuggestionRecord] { sessionSuggestions }
    var debugSessionInterviewSnapshot: SessionInterviewSnapshot? { sessionInterviewSnapshot }
    var debugHasPendingSuggestionProvenance: Bool { pendingSuggestionProvenance != nil }
    /// Test-only stand-in for the session-start bookkeeping `start()` does, without touching
    /// audio capture/Realtime connection. No-op if a session is already open.
    func debugBeginSession(at date: Date = Date()) {
        guard sessionStartedAt == nil else { return }
        beginNewSession(at: date)
    }
    /// Test-only stand-in for `start()`'s initial-startup-failure branch (Phase 5.1 §2), without
    /// touching real audio capture. No-op if a session is already open (a reconnect failure on an
    /// already-running interview must not abandon that session's accumulated state).
    func debugSimulateFreshStartupFailure(message: String = "startup failed") {
        // Simulates a *fresh* Start attempt end to end: takes its own snapshot of whatever
        // Pack is active right now (discarding any earlier open session, as a real fresh Start
        // would), then fails before listening is established.
        beginNewSession(at: Date())
        isRunning = false
        failSuggestion(message)
        abandonFreshSession()
    }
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
    @Published var tone: ReplyTone = ReplyTone.persisted() {
        didSet {
            UserDefaults.standard.set(tone.rawValue, forKey: ReplyTone.defaultsKey)
            systemRealtime.setTone(tone)
        }
    }

    init(
        knowledgeStore: KnowledgeStore = KnowledgeStore(),
        profileStore: InterviewProfileStore? = nil,
        referenceStore: ReferenceStore? = nil,
        referenceGenerator: (any ReferenceGenerating)? = nil,
        interviewPackStore: InterviewPackStore? = nil,
        sessionStore: SessionStore? = nil
    ) {
        self.knowledgeStore = knowledgeStore
        self.profileStore = profileStore ?? InterviewProfileStore()
        self.referenceStore = referenceStore ?? ReferenceStore()
        self.interviewPackStore = interviewPackStore ?? InterviewPackStore()
        self.referenceGenerator = referenceGenerator ?? ReferenceGenerator()
        self.sessions = sessionStore ?? SessionStore()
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
                guard let self, let client else { return }
                if client.state != .connected {
                    self.transcript.clearPartial(client.speaker)
                } else if client === self.systemRealtime {
                    // A recovered transport must not leave an old red socket error
                    // visible in the overlay once the Realtime session is healthy again.
                    self.suggestion.clearError()
                }
                self.updateListeningStatus()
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
        micRealtime.onError = { [weak self] message in
            guard let self else { return }
            if self.audioMode == .phone {
                self.lifecycleGeneration = UUID()
                self.isRunning = false
                self.mic.stop()
                self.systemRealtime.disconnect()
                self.micRealtime.disconnect()
                self.transcript.clearPartial(.you)
                self.failSuggestion(message)
            } else {
                self.statusMessage = "Error: \(message)"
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
            self.handleLiveSuggestionSuccess()
        }
        systemRealtime.onError = { [weak self] message in
            self?.failSuggestion(message)
        }
        systemAudio.onError = { [weak self] message in
            guard let self else { return }
            guard self.audioMode == .standard else { return }
            self.cancelActiveReferenceJob(clearPresentation: true)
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

    /// Fresh-session bookkeeping shared by `start()` and the DEBUG test hook: resets turn state
    /// and takes the one Active Interview Pack identity snapshot for this session's History record.
    private func beginNewSession(at date: Date) {
        resetConsumedMarker()
        cancelActiveReferenceJob(clearPresentation: true)
        sessionStartedAt = date
        sessionInterviewSnapshot = interviewPackStore.activePack().map(SessionInterviewSnapshot.init(pack:))
        sessionSuggestions = []
    }

    /// Undoes `beginNewSession` when the Start attempt that opened it fails before listening is
    /// established — otherwise `sessionStartedAt` stays non-nil and a later successful Start
    /// would reuse this attempt's (possibly now-stale) Pack snapshot instead of taking a fresh
    /// one. Never called for a failure while an already-open session is merely reconnecting.
    private func abandonFreshSession() {
        sessionStartedAt = nil
        sessionInterviewSnapshot = nil
        sessionSuggestions = []
        resetConsumedMarker()
        cancelActiveReferenceJob(clearPresentation: true)
    }

    func setAudioMode(_ mode: InterviewAudioMode) {
        guard !isRunning, !isStarting, !isStopping else {
            statusMessage = "Stop listening before changing interview mode."
            return
        }
        audioMode = mode
        statusMessage = mode == .phone ? "Phone mode ready — use iPhone speakerphone." : "Idle"
    }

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
        let isFreshSessionAttempt = sessionStartedAt == nil
        if isFreshSessionAttempt {
            beginNewSession(at: Date())
        }
        statusMessage = "Connecting…"
        // Starting a fresh listening attempt supersedes any stale transport error
        // from the previous socket/session.
        suggestion.clearError()
        systemRealtime.setTone(tone)

        let plan = StartupAudioPlan.evaluate(mode: audioMode, micEnabled: micEnabled)
        #if DEBUG
        debugLastStartupPlan = plan
        #endif

        if plan.startSystemAudio {
            await systemAudio.start()
            guard lifecycleGeneration == generation else { return }
            if let err = systemAudio.lastError {
                isRunning = false
                mic.stop()
                systemRealtime.disconnect()
                micRealtime.disconnect()
                failSuggestion(err)
                if isFreshSessionAttempt { abandonFreshSession() }
                return
            }
        }
        if plan.connectSystemRealtime {
            systemRealtime.connect()
        }
        if plan.connectMicRealtime {
            micRealtime.connect()
        }
        if plan.startMicCapture {
            mic.start()
            if audioMode == .phone, let err = mic.lastError {
                isRunning = false
                mic.stop()
                systemRealtime.disconnect()
                micRealtime.disconnect()
                failSuggestion(err)
                if isFreshSessionAttempt { abandonFreshSession() }
                return
            }
        }

        updateListeningStatus()
    }

    func updateListeningStatus() {
        guard isRunning else { return }
        switch systemRealtime.state {
        case .connected:
            if audioMode == .phone {
                let micCapturing: Bool
                #if DEBUG
                micCapturing = debugOverrideMicCapturing ?? mic.isCapturing
                #else
                micCapturing = mic.isCapturing
                #endif
                statusMessage = micCapturing && micRealtime.state == .connected
                    ? "Listening (phone / mic only)"
                    : "Connecting phone microphone…"
            } else {
                let sysCapturing: Bool
                let micCapturing: Bool
                #if DEBUG
                sysCapturing = debugOverrideSystemAudioCapturing ?? systemAudio.isCapturing
                micCapturing = debugOverrideMicCapturing ?? mic.isCapturing
                #else
                sysCapturing = systemAudio.isCapturing
                micCapturing = mic.isCapturing
                #endif
                guard sysCapturing else {
                    statusMessage = "Audio unavailable — restart listening."
                    return
                }
                if micEnabled && (!micCapturing || micRealtime.state != .connected) {
                    statusMessage = "Listening (them only) — microphone unavailable or connecting."
                } else {
                    statusMessage = micEnabled ? "Listening (you + them)" : "Listening (them only)"
                }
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
        guard audioMode == .standard else {
            statusMessage = "Phone mode requires the microphone."
            return
        }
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
        cancelActiveReferenceJob(clearPresentation: true)
        lifecycleGeneration = UUID()
        isRunning = false
        mic.stop()
        systemRealtime.disconnect()
        micRealtime.disconnect()
        await systemAudio.stop()

        // Archive this session's transcript plus provenance, then clear the live view.
        if let startedAt = sessionStartedAt {
            let saved = sessions.save(
                lines: transcript.lines,
                startedAt: startedAt,
                interviewSnapshot: sessionInterviewSnapshot,
                suggestions: sessionSuggestions
            )
            statusMessage = saved != nil ? "Saved to history" : "Stopped"
        } else {
            statusMessage = "Stopped"
        }
        sessionStartedAt = nil
        sessionInterviewSnapshot = nil
        sessionSuggestions = []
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
            cancelActiveReferenceJob(clearPresentation: true)
            pendingRetrievalDisposition = nil
            pendingPackState = nil
            pendingSuggestionProvenance = PendingSuggestionProvenance(
                mode: mode,
                source: mode == .recap ? .recap : .followUp,
                interviewerQuestion: nil,
                packItemID: nil
            )
            suggestion.begin(mode: mode)
            statusMessage = "Generating \(mode.label.lowercased())…"
            #if DEBUG
            if debugDisableRealtimeSend {
                return
            }
            #endif
            systemRealtime.requestSuggestion(
                context: transcript.recentContext(phoneMode: audioMode == .phone),
                mode: mode
            )
            return
        }

        let candidateLines: [TranscriptLine]
        let markerLine: TranscriptLine
        let assembledForRouting: AssembledQuestion
        let phoneMixedConversation: AssembledQuestion?
        if audioMode == .phone {
            candidateLines = QuestionAssembler.unconsumedLines(
                from: transcript.lines,
                lastConsumedID: lastConsumedPhoneLineID,
                lastConsumedAt: lastConsumedPhoneAt
            )
            guard let latestPhoneLine = candidateLines.last(where: { $0.speaker == .you }) else {
                InterviewDiagnostics.logQuestionSkipped(reason: "no_new_phone_line")
                statusMessage = "No new phone conversation detected yet."
                return
            }
            markerLine = latestPhoneLine
            let mixed = questionAssembler.assemblePhoneConversation(from: candidateLines)
            let hint = questionAssembler.assemblePhoneRoutingHint(from: candidateLines)
            guard !hint.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !mixed.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                InterviewDiagnostics.logQuestionSkipped(reason: "no_new_phone_line")
                statusMessage = "No new phone conversation detected yet."
                return
            }
            phoneMixedConversation = mixed
            assembledForRouting = hint
        } else {
            candidateLines = QuestionAssembler.unconsumedLines(
                from: transcript.lines,
                lastConsumedID: lastConsumedThemLineID,
                lastConsumedAt: lastConsumedThemAt
            )
            guard let latestThemLine = candidateLines.last(where: { $0.speaker == .them }) else {
                InterviewDiagnostics.logQuestionSkipped(reason: "no_new_them_line")
                statusMessage = "No new interviewer question detected yet."
                return
            }
            markerLine = latestThemLine
            let assembledThem = questionAssembler.assemble(from: candidateLines)
            guard !assembledThem.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                InterviewDiagnostics.logQuestionSkipped(reason: "no_new_them_line")
                statusMessage = "No new interviewer question detected yet."
                return
            }
            phoneMixedConversation = nil
            assembledForRouting = assembledThem
        }

        // Cancel active reference job once Reply is accepted
        cancelActiveReferenceJob(clearPresentation: true)

        let route = questionRouter.classify(assembledForRouting.text)
        let marker = (id: markerLine.id, at: markerLine.at)
        let recentContext = audioMode == .phone ? "" : transcript.recentContext()

        // Interview Pack first: one active-pack snapshot per request. A prepared hit answers
        // from the pack alone; a miss continues into the VERIFIED Matrix path below.
        var packMiss: (pack: InterviewPack, guardBoundaries: [String])?
        if let pack = interviewPackStore.activePack() {
            let key = "\(pack.id.uuidString)|\(pack.sourceFingerprint)"
            if packStateKey != key {
                packState = InterviewPackRuntimeState(activePackID: pack.id)
                pendingPackState = nil
                packStateKey = key
            }
            if packRetriever?.key != key {
                packRetriever = (key, InterviewPackRetriever(pack: pack))
            }
            let result = packRetriever!.retriever.retrieve(assembledForRouting.text, state: packState)
            pendingPackState = result.proposedState
            let guardBoundaries = knowledgeRetriever.boundaryGuard(for: assembledForRouting.text).boundaries

            if let selected = result.selected,
               let context = InterviewPackPromptContext(pack: pack, candidate: selected, verifiedBoundaries: guardBoundaries) {
                let request = promptBuilder.buildPackRequest(
                    question: assembledForRouting,
                    route: route,
                    context: context,
                    tone: tone,
                    audioMode: audioMode,
                    phoneMixedConversation: phoneMixedConversation?.text
                )
                // A prepared answer never feeds Matrix follow-up continuity or reference generation.
                pendingReferenceContext = nil
                pendingRetrievalDisposition = .clearPreviousOnSuccess
                InterviewDiagnostics.logPackAnswer(packID: pack.id.uuidString, decision: result.decision.rawValue,
                                                   itemID: selected.itemID, source: SuggestionSource.preparedPack.rawValue, matrixFallback: false)
                sendReply(request, marker: marker, source: .preparedPack,
                          interviewerQuestion: assembledForRouting.text, packItemID: selected.itemID)
                return
            }
            packMiss = (pack, guardBoundaries)
        }

        // A Pack-driven interview must not inherit hidden Focus/Support bias from a legacy
        // Profile after PACK_MISS. With no active Pack, legacy behavior stays unchanged.
        let interviewContext = packMiss == nil ? profileStore.runtimeSnapshot() : nil
        let retrieved = knowledgeRetriever.retrieve(
            question: assembledForRouting,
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

        // PACK_MISS on a personal-history question with no usable verified example: a
        // clearly-badged sample story instead of a gap-safe non-answer. Never saved anywhere.
        if let miss = packMiss, InterviewPackMissFallback.decide(route: route, retrieved: retrieved) == .aiReferenceUnverified {
            let request = promptBuilder.buildAIReferenceRequest(
                question: assembledForRouting,
                route: route,
                company: miss.pack.company,
                roleTitle: miss.pack.roleTitle,
                boundaries: miss.pack.globalBoundaries + miss.guardBoundaries + retrieved.hardBoundaries,
                tone: tone,
                audioMode: audioMode,
                phoneMixedConversation: phoneMixedConversation?.text
            )
            pendingReferenceContext = nil
            pendingRetrievalDisposition = .clearPreviousOnSuccess
            InterviewDiagnostics.logQuestionRouted(route: route)
            InterviewDiagnostics.logPackAnswer(packID: miss.pack.id.uuidString, decision: InterviewPackDecision.miss.rawValue,
                                               itemID: nil, source: SuggestionSource.aiReferenceUnverified.rawValue, matrixFallback: true)
            sendReply(request, marker: marker, source: .aiReferenceUnverified, interviewerQuestion: assembledForRouting.text)
            return
        }

        let request = promptBuilder.buildRequest(
            question: assembledForRouting,
            route: route,
            retrieved: retrieved,
            recentContext: recentContext,
            tone: tone,
            isSafeMode: isSafeMode,
            interviewContext: interviewContext,
            audioMode: audioMode,
            phoneMixedConversation: phoneMixedConversation?.text
        )

        let knowledgeAvailable: Bool
        if case .ready = knowledgeStore.state {
            knowledgeAvailable = true
        } else {
            knowledgeAvailable = false
        }

        if audioMode == .standard, let eligibility = ReferenceEligibilityEvaluator.evaluate(
            question: assembledForRouting,
            route: route,
            retrieved: retrieved,
            knowledgeAvailable: knowledgeAvailable
        ) {
            let sourceKnowledgeIDs = retrieved.itemIDs.filter { $0 != knowledgeRetriever.profileFallbackItemID }
            let sourceBoundaryIDs = sourceKnowledgeIDs.filter { id in
                guard let item = knowledgeStore.index.byID[id] else { return false }
                return item.isBoundary || !item.boundaries.isEmpty
            }
            let groupedCandidates = retrieved.exampleCandidates.map { cand in
                ReferenceGenerationCandidate(
                    itemID: cand.itemID,
                    title: cand.title,
                    evidence: cand.evidence,
                    outcomes: cand.outcomes,
                    bridges: cand.bridges,
                    boundaries: cand.boundaries
                )
            }
            self.pendingReferenceContext = PendingReferenceContext(
                attemptID: UUID(),
                originalQuestion: assembledForRouting.text,
                route: ReferenceRoute(route: route),
                questionRoute: route,
                kind: eligibility.kind,
                gapReason: eligibility.gapReason,
                verifiedEvidence: retrieved.evidence,
                verifiedOutcomes: retrieved.outcomes,
                verifiedBridges: retrieved.bridges,
                groupedCandidates: groupedCandidates,
                boundaries: retrieved.boundaries,
                sourceKnowledgeItemIDs: sourceKnowledgeIDs,
                sourceBoundaryItemIDs: sourceBoundaryIDs,
                profileID: interviewContext?.profileID,
                profileName: interviewContext?.profileName,
                company: interviewContext?.company,
                roleTitle: interviewContext?.roleTitle,
                roleSummaryLines: interviewContext?.roleContextLines ?? [],
                profileNotes: interviewContext?.interviewNotes,
                consumedMarker: marker
            )
        } else {
            self.pendingReferenceContext = nil
        }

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
                    questionText: assembledForRouting.text,
                    exampleCandidateIDs: exampleIDs,
                    isGroupedCandidates: isGrouped,
                    boundaryItemIDs: boundaryIDs,
                    primaryBehaviouralItemID: retrieved.primaryBehaviouralItemID,
                    completedAnswerText: nil
                )
            )
        } else {
            pendingRetrievalDisposition = .clearPreviousOnSuccess
        }

        InterviewDiagnostics.logQuestionAssembled(question: assembledForRouting)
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
        if let miss = packMiss {
            InterviewDiagnostics.logPackAnswer(packID: miss.pack.id.uuidString, decision: InterviewPackDecision.miss.rawValue,
                                               itemID: nil, source: SuggestionSource.matrixFallback.rawValue, matrixFallback: true)
        }

        sendReply(request, marker: marker, source: packMiss == nil ? .none : .matrixFallback,
                  interviewerQuestion: assembledForRouting.text)
    }

    /// Marks the turn as pending-consumed and streams `request`; `source` is set before any token.
    private func sendReply(
        _ request: AnswerRequest,
        marker: (id: UUID, at: Date),
        source: SuggestionSource,
        interviewerQuestion: String,
        packItemID: String? = nil
    ) {
        pendingConsumedMarker = (audioMode, marker.id, marker.at)
        pendingSuggestionProvenance = PendingSuggestionProvenance(
            mode: .reply,
            source: SessionSuggestionSource(replySource: source),
            interviewerQuestion: interviewerQuestion,
            packItemID: packItemID
        )
        suggestion.begin(mode: .reply, source: source)
        statusMessage = "Generating reply…"
        #if DEBUG
        debugLastAnswerRequest = request
        if debugDisableRealtimeSend {
            return
        }
        #endif
        systemRealtime.requestSuggestion(
            instructions: request.instructions,
            inputText: request.inputText
        )
    }

    // MARK: - Post-Success Live Reference Generation

    private func handleLiveSuggestionSuccess() {
        let answerText = suggestion.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answerText.isEmpty else {
            pendingReferenceContext = nil
            return
        }

        guard let pending = pendingReferenceContext else {
            return
        }
        pendingReferenceContext = nil

        let unconsumed = QuestionAssembler.unconsumedLines(
            from: transcript.lines,
            lastConsumedID: pending.consumedMarker.id,
            lastConsumedAt: pending.consumedMarker.at
        )
        if unconsumed.contains(where: { $0.speaker == .them }) {
            return
        }

        startReferencePostProcessing(pending: pending, answerText: answerText)
    }

    private func clearTerminalReferenceBookkeeping(jobID: UUID, epoch: UUID) {
        if self.referenceEpoch == epoch && self.activeReferenceJobID == jobID {
            self.referenceTask = nil
            self.activeReferenceJobID = nil
        }
    }

    private func startReferencePostProcessing(pending: PendingReferenceContext, answerText: String) {
        let jobID = UUID()
        self.activeReferenceJobID = jobID
        let currentEpoch = self.referenceEpoch
        self.referencePresentation = .preparing(attemptID: pending.attemptID)

        referenceTask = Task { @MainActor [weak self, referenceGenerator] in
            guard let self else { return }

            // 1. Initial stale token check
            guard self.referenceEpoch == currentEpoch && self.activeReferenceJobID == jobID else {
                return
            }

            // 2. Pre-network exact duplicate check
            if let duplicate = self.referenceStore.findDuplicate(
                question: pending.originalQuestion,
                route: pending.route,
                kind: pending.kind,
                profileID: pending.profileID
            ) {
                let duplicateID = duplicate.id

                if !self.referenceStore.isWritable {
                    let msg = self.referenceStore.lastError ?? "Reference store is read-only"
                    self.referencePresentation = .failed(attemptID: pending.attemptID, message: msg)
                    self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                    return
                }

                if self.referenceStore.isBusy {
                    self.referencePresentation = .failed(attemptID: pending.attemptID, message: "Reference store is busy")
                    self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                    return
                }

                // Exact duplicate found: record occurrence without calling generator
                let recorded = await self.referenceStore.recordOccurrence(
                    question: pending.originalQuestion,
                    route: pending.route,
                    kind: pending.kind,
                    profileID: pending.profileID
                )

                // Stale token check after async persistence
                guard self.referenceEpoch == currentEpoch && self.activeReferenceJobID == jobID else {
                    return
                }

                if recorded {
                    self.referencePresentation = .saved(attemptID: pending.attemptID, referenceID: duplicateID)
                } else {
                    let msg = self.referenceStore.lastError ?? "Failed to update reference"
                    self.referencePresentation = .failed(attemptID: pending.attemptID, message: msg)
                }
                self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                return
            }

            // 3. Store admission preflight before calling generator
            if !self.referenceStore.isWritable {
                let msg = self.referenceStore.lastError ?? "Reference store is read-only"
                self.referencePresentation = .failed(attemptID: pending.attemptID, message: msg)
                self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                return
            }

            if self.referenceStore.isBusy {
                self.referencePresentation = .failed(attemptID: pending.attemptID, message: "Reference store is busy")
                self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                return
            }

            if self.referenceStore.references.count >= ReferenceValidator.maxRecords {
                self.referencePresentation = .failed(attemptID: pending.attemptID, message: "Reference storage is full (max 200 records).")
                self.clearTerminalReferenceBookkeeping(jobID: jobID, epoch: currentEpoch)
                return
            }

            // 4. Dispatch to generator
            let request = ReferenceGenerationRequest(
                attemptID: pending.attemptID,
                jobID: jobID,
                originalQuestion: pending.originalQuestion,
                route: pending.route,
                kind: pending.kind,
                gapReason: pending.gapReason,
                verifiedEvidence: pending.verifiedEvidence,
                verifiedOutcomes: pending.verifiedOutcomes,
                verifiedBridges: pending.verifiedBridges,
                groupedCandidates: pending.groupedCandidates,
                boundaries: pending.boundaries,
                sourceKnowledgeItemIDs: pending.sourceKnowledgeItemIDs,
                sourceBoundaryItemIDs: pending.sourceBoundaryItemIDs,
                completedLiveAnswer: answerText,
                profileID: pending.profileID,
                profileName: pending.profileName,
                company: pending.company,
                roleTitle: pending.roleTitle,
                roleSummaryLines: pending.roleSummaryLines,
                profileNotes: pending.profileNotes
            )

            do {
                let generated = try await referenceGenerator.generate(request)
                await self.handleReferenceGenerated(
                    generated: generated,
                    pending: pending,
                    jobID: jobID,
                    epoch: currentEpoch
                )
            } catch {
                if Task.isCancelled { return }
                self.handleReferenceFailed(
                    error: error,
                    attemptID: pending.attemptID,
                    jobID: jobID,
                    epoch: currentEpoch
                )
            }
        }
    }

    private func handleReferenceGenerated(
        generated: ReferenceGeneratedContent,
        pending: PendingReferenceContext,
        jobID: UUID,
        epoch: UUID
    ) async {
        // Stale completion check before admitting store mutation
        guard self.referenceEpoch == epoch && self.activeReferenceJobID == jobID else {
            return
        }

        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let candidateID = UUID()
        let unverified = UnverifiedReference(
            id: candidateID,
            status: .unverified,
            kind: pending.kind,
            title: generated.title,
            originalQuestion: pending.originalQuestion,
            associatedQuestions: [],
            route: pending.route,
            referenceAnswer: generated.referenceAnswer,
            star: generated.star,
            sourceKnowledgeItemIDs: pending.sourceKnowledgeItemIDs,
            sourceBoundaryItemIDs: pending.sourceBoundaryItemIDs,
            profileID: pending.profileID,
            profileName: pending.profileName,
            company: pending.company,
            roleTitle: pending.roleTitle,
            gapReason: pending.gapReason,
            occurrenceCount: 1,
            createdAt: now,
            updatedAt: now,
            lastSeenAt: now,
            promotedKnowledgeItemID: nil
        )

        let saved = await referenceStore.saveGenerated(unverified)

        // Stale completion check after store save before updating presentation
        guard self.referenceEpoch == epoch && self.activeReferenceJobID == jobID else {
            return
        }

        if !saved {
            let msg = referenceStore.lastError ?? "Failed to save reference"
            self.referencePresentation = .failed(attemptID: pending.attemptID, message: msg)
            clearTerminalReferenceBookkeeping(jobID: jobID, epoch: epoch)
            return
        }

        let resolvedID: UUID
        if let winner = referenceStore.findDuplicate(
            question: pending.originalQuestion,
            route: pending.route,
            kind: pending.kind,
            profileID: pending.profileID
        ) {
            resolvedID = winner.id
        } else {
            resolvedID = candidateID
        }

        self.referencePresentation = .saved(attemptID: pending.attemptID, referenceID: resolvedID)
        clearTerminalReferenceBookkeeping(jobID: jobID, epoch: epoch)
    }

    private func handleReferenceFailed(
        error: Error,
        attemptID: UUID,
        jobID: UUID,
        epoch: UUID
    ) {
        guard self.referenceEpoch == epoch && self.activeReferenceJobID == jobID else {
            return
        }
        let message: String
        if let refError = error as? ReferenceGenerationError {
            message = refError.localizedDescription
        } else {
            message = "Reference generation unavailable."
        }
        self.referencePresentation = .failed(attemptID: attemptID, message: message)
        clearTerminalReferenceBookkeeping(jobID: jobID, epoch: epoch)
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
