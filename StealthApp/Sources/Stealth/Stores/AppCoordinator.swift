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
    let history = HistoryLog()
    /// The in-flight suggestion request; a newer finished line replaces it.
    private var replyTask: Task<Void, Never>?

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

    init() {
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
                guard let committed = self.transcript.commit(line, speaker: speaker) else { return }
                let lineID = committed.id.uuidString
                self.history.record(["type": "line", "id": lineID, "speaker": speaker.rawValue, "text": committed.content])
                // A Chinese line needs no translation (and the cloud model answered it instead of translating).
                if ReplySuggester.isChinese(committed.content) {
                    self.transcript.setTranslation(nil, state: .final, for: committed.id)
                } else {
                    self.translator.translate(committed.content) { [weak self] text, state in
                        self?.transcript.setTranslation(text, state: state, for: committed.id)
                        self?.history.record(["type": "zh", "id": lineID, "state": "\(state)", "text": text ?? ""])
                    }
                }
                self.updateReply(after: committed, from: speaker)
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

    // MARK: - Reply suggestions

    /// A finished line from the other side asks for a suggestion; the newest request wins.
    /// In Phone mode one mic hears both sides, so every line counts as "theirs".
    /// Fred speaking (Standard mode) means he is already answering, so a pending suggestion is dropped.
    private func updateReply(after line: TranscriptLine, from speaker: Speaker) {
        let phone = audioMode == .phone
        guard phone || speaker == .them else {
            cancelReply()
            return
        }
        guard ReplySuggester.isLongEnough(line.content) else { return }

        replyTask?.cancel()
        replies.isThinking = true
        let context = Array(transcript.lines.suffix(Config.replyContextLines))
        let profileText = profile.text
        let answers = Dictionary(replies.cards.map { ($0.lineID, $0.english) }, uniquingKeysWith: { first, _ in first })
        replyTask = Task { [weak self] in
            guard let self else { return }
            let started = Date()
            let outcome = await self.suggester.suggest(lines: context, answers: answers, phone: phone, profile: profileText)
            guard !Task.isCancelled else { return }
            self.replies.isThinking = false
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            switch outcome {
            case .skip:
                // Skip or failure keeps the previous card on screen.
                self.history.record(["type": "skip", "q": line.content, "ms": ms])
            case .failed:
                self.history.record(["type": "reply_failed", "q": line.content, "ms": ms])
            case .reply(let english):
                let id = self.replies.add(question: line.content, english: english, lineID: line.id)
                let replyID = id.uuidString
                self.history.record(["type": "reply", "id": replyID, "q": line.content, "text": english, "ms": ms])
                if ReplySuggester.isChinese(english) {
                    self.replies.setChinese(nil, state: .final, for: id)
                    return
                }
                self.translator.translate(english) { [weak self] text, state in
                    self?.replies.setChinese(text, state: state, for: id)
                    self?.history.record(["type": "reply_zh", "id": replyID, "state": "\(state)", "text": text ?? ""])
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
        history.beginSession(mode: audioMode.rawValue)

        await translator.prepare()
        await suggester.prepare()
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
    /// async preflight hasn't resolved yet.
    func refreshKeyStateAsync() async {
        keychainAvailability = await Task.detached { KeychainStore.checkAvailability() }.value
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
