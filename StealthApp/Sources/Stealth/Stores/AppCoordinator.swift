import Foundation
import Combine
import SwiftUI

enum InterviewAudioMode: String, CaseIterable, Identifiable {
    case standard = "Standard"
    case phone = "Phone"

    var id: Self { self }
}

/// Wires the pipeline together and exposes high-level app state to the UI.
///
/// Two audio sources, each with its own Realtime transcription session:
///   • system audio → `systemRealtime` (speaker = Them)
///   • microphone   → `micRealtime`    (speaker = You)
/// Every finished line is then translated to Chinese by `translator`.
///
/// Phone mode: no system audio; the mic alone hears the speakerphone.
@MainActor
final class AppCoordinator: ObservableObject {
    let transcript = TranscriptStore()

    let systemAudio = AudioCaptureManager()
    let mic = MicCaptureManager()

    let systemRealtime = RealtimeClient(speaker: .them)
    let micRealtime = RealtimeClient(speaker: .you)
    let translator = Translator()
    let suggester = ReplySuggester()
    let profile = ProfileStore()
    let replies = ReplyStore()
    let history: HistoryLog
    /// The in-flight suggestion request; a newer finished line replaces it.
    private var replyTask: Task<Void, Never>?

    /// How the Keychain state is probed. Injectable so a coordinator path can be driven without
    /// touching the user's real Keychain; production uses `KeychainStore.checkAvailability()`.
    typealias KeyStateProvider = () async -> KeychainAvailability
    private let keyStateProvider: KeyStateProvider
    /// Stands in for `translator.prepare()` + `suggester.prepare()` in tests (`nil` = the real ones).
    private let servicePreparer: (() async -> Void)?
    /// Stands in for `suggester.suggest(...)` in tests, so a suggestion path can be driven without a
    /// model call (`nil` = the real one).
    typealias SuggestProvider =
        (_ lines: [TranscriptLine], _ answers: [UUID: String], _ phone: Bool, _ profile: String)
            async -> ReplySuggester.Outcome
    private let suggestProvider: SuggestProvider?
    /// The service preparation in flight, tagged with the key generation it was started for, so a
    /// Paste or Start that comes after a key change never joins work that began before it.
    private var preparation: (generation: Int, task: Task<Bool, Never>)?
    /// True once the API key is loaded and both translation paths are warm.
    private var servicesReady = false
    /// Bumped whenever the stored key may have changed, so a preparation that read the old key can
    /// never mark the services ready.
    private var keyGeneration = 0

    @Published var isRunning = false
    /// Starts as `.checking` — never `.missing` — because the real answer isn't known yet until
    /// `AppDelegate` triggers `refreshKeyStateAsync()` after launch (`KeychainStore.checkAvailability()`
    /// can take up to its timeout to return, and running it synchronously during construction was
    /// found to block the main thread long enough to break window presentation at launch).
    /// Treating "not checked yet" as "missing" would make the app steal focus into Settings, or
    /// show "No API key stored," for a key that's actually fine.
    @Published var keychainAvailability: KeychainAvailability = .checking
    @Published var statusMessage: String = "Idle"
    @Published private(set) var audioMode: InterviewAudioMode = .standard

    /// Derived from `keychainAvailability` — kept as a plain computed property (not its own
    /// `@Published`) so it stays in sync by construction; SwiftUI still re-renders on it because
    /// `keychainAvailability`'s change fires `objectWillChange`.
    var hasAPIKey: Bool { keychainAvailability == .available }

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

    private var lifecycleGeneration = UUID()
    private var isStarting = false
    private var isStopping = false

    init(
        history: HistoryLog? = nil,
        keyStateProvider: KeyStateProvider? = nil,
        servicePreparer: (() async -> Void)? = nil,
        suggestProvider: SuggestProvider? = nil
    ) {
        self.history = history ?? HistoryLog()
        self.keyStateProvider = keyStateProvider
            ?? { await Task.detached { KeychainStore.checkAvailability() }.value }
        self.servicePreparer = servicePreparer
        self.suggestProvider = suggestProvider
        wire()
        // Deliberately no Keychain check here: the real launch-time check is owned solely by
        // `AppDelegate.applicationDidFinishLaunching`, which awaits it via `refreshKeyStateAsync()`
        // before deciding whether to auto-open Settings. Callers that construct `AppCoordinator`
        // directly (tests, previews) get the safe `.checking` placeholder.
    }

    private func wire() {
        systemAudio.onPCM16 = { [weak self] data in
            Task { @MainActor in self?.systemRealtime.sendAudio(data) }
        }
        mic.onPCM16 = { [weak self] data in
            Task { @MainActor in self?.micRealtime.sendAudio(data) }
        }

        for client in [systemRealtime, micRealtime] {
            client.onStateChanged = { [weak self, weak client] in
                guard let self, let client else { return }
                if client.state != .connected {
                    self.transcript.clearPartial(client.speaker)
                }
                self.updateListeningStatus()
            }
            client.onTranscriptDelta = { [weak self] delta, speaker in
                self?.transcript.appendDelta(delta, speaker: speaker)
            }
            client.onTranscriptCompleted = { [weak self] line, speaker in
                // Commit the authoritative final line and DROP the streamed partial
                // (committing the partial too would duplicate the line).
                guard let self else { return }
                self.transcript.clearPartial(speaker)
                self.commitLine(line, speaker: speaker)
            }
            client.onError = { [weak self] message in
                self?.statusMessage = "Error: \(message)"
            }
        }
        // In phone mode the mic is the only source, so losing it ends the session.
        micRealtime.onError = { [weak self] message in
            guard let self else { return }
            if self.audioMode == .phone {
                self.abort(message)
            } else {
                self.statusMessage = "Error: \(message)"
            }
        }
        systemAudio.onError = { [weak self] message in
            guard let self, self.audioMode == .standard else { return }
            self.abort(message)
        }
    }

    /// Commit a finished line, then translate it and ask for a reply. Used by speech and pasted text.
    private func commitLine(_ text: String, speaker: Speaker) {
        guard let committed = transcript.commit(text, speaker: speaker) else { return }
        let lineID = committed.id.uuidString
        // The session that owns this line: translation and reply results arrive about a second
        // later, and must be filed here — never into a session started after this one (Paste → Start).
        let session = history.session
        history.record(["type": "line", "id": lineID, "speaker": speaker.rawValue, "text": committed.content])
        // A Chinese line needs no translation (and the cloud model answered it instead of translating).
        if ReplySuggester.isChinese(committed.content) {
            transcript.setTranslation(nil, state: .final, for: committed.id)
        } else {
            translator.translate(committed.content) { [weak self] text, state in
                self?.transcript.setTranslation(text, state: state, for: committed.id)
                self?.history.record(
                    ["type": "zh", "id": lineID, "state": "\(state)", "text": text ?? ""], session: session)
            }
        }
        updateReply(after: committed, from: speaker, session: session)
    }

    /// Pasted text counts as something the other side said: translated, answered, and written to
    /// history. It works from a cold launch — no Start, no audio capture, no permission prompt —
    /// and never clears the transcript or touches the listening lifecycle.
    ///
    /// Returns `false` when nothing was accepted: blank input, or no usable API key. The caller must
    /// then keep the text on screen rather than report a success the app cannot deliver; submitting
    /// it again once a key is stored does the full flow.
    @discardableResult
    func submitText(_ text: String) async -> Bool {
        // Rejected before the Keychain probe, the warm-up and the history session, so blank input
        // costs nothing and leaves no trace. `TranscriptStore.commit()` stays the one authority on
        // what counts as blank text; this mirror only decides those cheap preconditions.
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        await refreshKeyStateAsync()
        guard hasAPIKey else {
            statusMessage = keychainAvailability.userMessage
            return false
        }
        // Cold launch or after Stop: load the key into the services and warm both translation paths.
        await prepareServices()
        beginPasteSessionIfNeeded()
        commitLine(text, speaker: .them)
        return true
    }

    /// A pasted line outside an audio session gets a `Paste` session of its own, so the text is
    /// always recoverable from `history/*.jsonl`. While audio is listening the paste joins that
    /// session instead. The file itself is only created by the first event.
    private func beginPasteSessionIfNeeded() {
        guard !history.hasSession else { return }
        history.beginSession(mode: "Paste")
    }

    // MARK: - Reply suggestions

    /// A finished line from the other side asks for a suggestion; the newest request wins.
    /// In Phone mode one mic hears both sides, so every line counts as "theirs".
    /// Fred speaking (Standard mode) means he is already answering, so a pending suggestion is dropped.
    /// `session` is the history session the line belongs to; its result is filed there or dropped.
    private func updateReply(after line: TranscriptLine, from speaker: Speaker, session: Int) {
        let phone = audioMode == .phone
        guard phone || speaker == .them else {
            cancelReply()
            return
        }
        guard ReplySuggester.isLongEnough(line.content) else { return }
        requestReply(for: line, session: session)
    }

    /// Asks for an answer to the newest line from the other side again — the reply missed the point,
    /// or Fred wants it phrased differently. Same terms as a finished line: a newer request replaces
    /// the one in flight, the same history session token is kept, and the minimum length still applies.
    /// Nothing else changes: the line is not submitted again, the transcript is untouched, and no new
    /// `line` event is written — a second card (filed as `reply` / `reply_zh`) is the only effect.
    func regenerateReply() {
        guard canRegenerateReply, let line = newestAnswerableLine else { return }
        requestReply(for: line, session: history.session)
    }

    /// The line Regenerate re-asks: the last one from the other side, or — in Phone mode, where one
    /// microphone hears both sides — simply the last line.
    var newestAnswerableLine: TranscriptLine? {
        audioMode == .phone
            ? transcript.lines.last
            : transcript.lines.last { $0.speaker == .them }
    }

    /// The Regenerate button's enabled state: a key, no request in flight, and a line worth answering.
    var canRegenerateReply: Bool {
        guard hasAPIKey, !replies.isThinking, let line = newestAnswerableLine else { return false }
        return ReplySuggester.isLongEnough(line.content)
    }

    /// The one path to a suggestion: a finished line and Regenerate both come through here.
    private func requestReply(for line: TranscriptLine, session: Int) {
        let phone = audioMode == .phone
        replyTask?.cancel()
        replies.isThinking = true
        let context = Array(transcript.lines.suffix(Config.replyContextLines))
        let profileText = profile.text
        let answers = Dictionary(replies.cards.map { ($0.lineID, $0.english) }, uniquingKeysWith: { first, _ in first })
        let suggestProvider = self.suggestProvider
        replyTask = Task { [weak self] in
            guard let self else { return }
            let started = Date()
            let outcome: ReplySuggester.Outcome
            if let suggestProvider {
                outcome = await suggestProvider(context, answers, phone, profileText)
            } else {
                outcome = await self.suggester.suggest(lines: context, answers: answers, phone: phone, profile: profileText)
            }
            guard !Task.isCancelled else { return }
            self.replies.isThinking = false
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            switch outcome {
            case .skip:
                // Skip or failure keeps the previous card on screen.
                self.history.record(["type": "skip", "q": line.content, "ms": ms], session: session)
            case .failed:
                self.history.record(["type": "reply_failed", "q": line.content, "ms": ms], session: session)
            case .reply(let english):
                let id = self.replies.add(question: line.content, english: english, lineID: line.id)
                let replyID = id.uuidString
                self.history.record(
                    ["type": "reply", "id": replyID, "q": line.content, "text": english, "ms": ms], session: session)
                if ReplySuggester.isChinese(english) {
                    self.replies.setChinese(nil, state: .final, for: id)
                    return
                }
                self.translator.translate(english) { [weak self] text, state in
                    self?.replies.setChinese(text, state: state, for: id)
                    self?.history.record(
                        ["type": "reply_zh", "id": replyID, "state": "\(state)", "text": text ?? ""], session: session)
                }
            }
        }
    }

    private func cancelReply() {
        replyTask?.cancel()
        replyTask = nil
        replies.isThinking = false
    }

    /// Trash button and Start: empties the transcript and the suggestions together.
    func clearTranscript() {
        cancelReply()
        transcript.clear()
        replies.clear()
    }

    /// Stops capture and sockets after an unrecoverable audio error, keeping the transcript on screen.
    private func abort(_ message: String) {
        cancelReply()
        history.endSession()
        lifecycleGeneration = UUID()
        isRunning = false
        mic.stop()
        systemRealtime.disconnect()
        micRealtime.disconnect()
        transcript.clearPartial(.them)
        transcript.clearPartial(.you)
        statusMessage = "Error: \(message)"
    }

    // MARK: - Lifecycle

    func setAudioMode(_ mode: InterviewAudioMode) {
        guard !isRunning, !isStarting, !isStopping else {
            statusMessage = "Stop listening before changing mode."
            return
        }
        audioMode = mode
        statusMessage = mode == .phone ? "Phone mode ready — use iPhone speakerphone." : "Idle"
    }

    func start() async {
        guard !isRunning, !isStarting, !isStopping else { return }
        await refreshKeyStateAsync()
        guard hasAPIKey else {
            statusMessage = keychainAvailability.userMessage
            return
        }
        isStarting = true
        defer { isStarting = false }
        lifecycleGeneration = UUID()
        let generation = lifecycleGeneration
        isRunning = true
        statusMessage = "Connecting…"
        clearTranscript()
        // A `Paste` session (or the previous audio session) is closed first, so this session gets its
        // own file and a late result from the earlier one can never be filed here.
        history.endSession()
        history.beginSession(mode: audioMode.rawValue)

        // Start re-prepares every time, as before; a Paste moments earlier may already have done it.
        servicesReady = false
        await prepareServices()
        guard lifecycleGeneration == generation else { return }

        let useSystem = audioMode == .standard
        let useMic = audioMode == .phone || micEnabled

        if useSystem {
            await systemAudio.start()
            guard lifecycleGeneration == generation else { return }
            if let err = systemAudio.lastError {
                abort(err)
                return
            }
            systemRealtime.connect()
        }
        if useMic {
            micRealtime.connect()
            mic.start()
            if audioMode == .phone, let err = mic.lastError {
                abort(err)
                return
            }
        }
        updateListeningStatus()
    }

    func updateListeningStatus() {
        guard isRunning else { return }
        let systemReady = audioMode == .phone || (systemRealtime.state == .connected && systemAudio.isCapturing)
        let micWanted = audioMode == .phone || micEnabled
        let micReady = !micWanted || (micRealtime.state == .connected && mic.isCapturing)

        if audioMode == .standard, case .failed(let reason) = systemRealtime.state {
            statusMessage = "Disconnected: \(reason) — press Start to reconnect."
        } else if audioMode == .standard, systemRealtime.state == .disconnected {
            statusMessage = "Disconnected — press Start to reconnect."
        } else if !systemReady || !micReady {
            statusMessage = "Connecting…"
        } else if audioMode == .phone {
            statusMessage = "Listening (phone / mic only)"
        } else {
            statusMessage = micEnabled ? "Listening (you + them)" : "Listening (them only)"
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

    /// Stops listening. The transcript stays on screen until the trash button or the next Start.
    func stop() async {
        guard !isStopping else { return }
        isStopping = true
        defer { isStopping = false }
        cancelReply()
        history.endSession()
        lifecycleGeneration = UUID()
        isRunning = false
        mic.stop()
        systemRealtime.disconnect()
        micRealtime.disconnect()
        await systemAudio.stop()
        transcript.clearPartial(.them)
        transcript.clearPartial(.you)
        statusMessage = "Stopped"
    }

    func toggle() async {
        if isRunning { await stop() } else { await start() }
    }

    // MARK: - Keychain

    /// Never blocks the caller — `KeychainStore.checkAvailability()` can take up to its timeout
    /// to return, so this dispatches off the main actor and updates `keychainAvailability`
    /// reactively when it completes.
    func refreshKeyState() {
        Task { @MainActor in await refreshKeyStateAsync() }
    }

    /// Awaitable form of `refreshKeyState()`. `AppDelegate` awaits this once at launch so it never
    /// acts on the `.checking` placeholder — e.g. never auto-opens Settings just because the
    /// async preflight hasn't resolved yet. Paste awaits it too, so sending text before Start
    /// reports the real Keychain state instead of a guess.
    func refreshKeyStateAsync() async {
        keychainAvailability = await keyStateProvider()
    }

    /// Loads the API key into `translator`/`suggester` and warms both translation paths, without
    /// starting audio capture, clearing the transcript, or touching the listening lifecycle.
    /// Start and Paste share it, and a second caller awaits the one run in flight, so pasting
    /// twice never races the preparation or repeats the warm-up.
    @discardableResult
    private func prepareServices() async -> Bool {
        if servicesReady { return true }
        // Join only a preparation started for the current key. After Settings wrote or cleared the
        // key, waiting on the older task would hand the caller services loaded with the previous key,
        // so a new one is started instead.
        if let preparation, preparation.generation == keyGeneration {
            return await preparation.task.value
        }
        let generation = keyGeneration
        let task = Task { [weak self] () -> Bool in
            guard let self else { return false }
            if let servicePreparer = self.servicePreparer {
                await servicePreparer()
            } else {
                await self.translator.prepare()
                await self.suggester.prepare()
            }
            return true
        }
        preparation = (generation, task)
        let ready = await task.value
        // Only the owner of the slot settles it: a preparation that finishes after a newer one took
        // over must neither clear that newer work nor mark the cache ready.
        if preparation?.generation == generation {
            preparation = nil
            if generation == keyGeneration { servicesReady = ready }
        }
        return ready
    }

    /// Call after the stored API key changed (Settings > **Save Key** on success, or **Clear**).
    /// `Translator`/`ReplySuggester` cache the key they loaded in `prepareServices()`, so without
    /// this a replacement key would only take effect at the next Start. The next Paste re-prepares
    /// both services — still without starting audio or touching the listening lifecycle.
    func invalidatePreparedServices() {
        keyGeneration += 1
        servicesReady = false
    }

    /// One-time interactive re-authorization for an existing stored key whose ACL the current
    /// signed app identity can't yet decrypt without UI (e.g. after a signing-identity change).
    /// Never inspects/returns the key itself. Call only from an explicit user action.
    func authorizeExistingKey() {
        Task { await authorizeExistingKeyAsync() }
    }

    /// Awaitable form of `authorizeExistingKey()`, so a caller (e.g. a Settings button) can show
    /// an in-progress state until it actually completes.
    func authorizeExistingKeyAsync() async {
        keychainAvailability = await Task.detached { KeychainStore.authorizeExisting() }.value
    }
}
