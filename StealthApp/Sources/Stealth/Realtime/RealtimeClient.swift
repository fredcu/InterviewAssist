import Foundation
import OSLog

/// Drives the OpenAI Realtime API over a WebSocket.
///
/// Responsibilities:
///  - connect with the Keychain API key
///  - configure the session for input-audio transcription (live transcript)
///  - stream system audio up as base64 PCM16
///  - surface transcription deltas (the other people's speech → text)
///  - on demand, request a single text suggestion using recent transcript context
///
/// All published callbacks are invoked on the main actor.
@MainActor
final class RealtimeClient: NSObject, ObservableObject {
    enum ConnectionState: Equatable {
        case disconnected
        case connecting
        case connected
        case failed(String)
    }

    @Published private(set) var state: ConnectionState = .disconnected {
        didSet { onStateChanged?() }
    }

    /// Which side of the conversation this client transcribes.
    let speaker: Speaker

    /// Only the client that owns conversation context (the "them" side) generates
    /// reply suggestions. The mic client transcribes only.
    let handlesSuggestions: Bool

    init(speaker: Speaker, handlesSuggestions: Bool) {
        self.speaker = speaker
        self.handlesSuggestions = handlesSuggestions
        super.init()
    }

    // Callbacks wired up by the coordinator.
    var onTranscriptDelta: ((String, Speaker) -> Void)?
    var onTranscriptCompleted: ((String, Speaker) -> Void)?
    var onSuggestionDelta: ((String) -> Void)?
    var onSuggestionDone: (() -> Void)?
    var onError: ((String) -> Void)?
    var onStateChanged: (() -> Void)?

    private let log = Logger(subsystem: "com.stealth.app", category: "realtime")
    private var task: URLSessionWebSocketTask?
    private var session: URLSession?
    private var tone: ReplyTone = .professional

    // Tracks which response is a user-requested suggestion vs. background activity.
    private var pendingSuggestionResponseID: String?
    private var pendingRequestID: String?
    private var hasSuggestionText = false
    private var suggestionRequestedAt: DispatchTime?
    private var connectionTimeout: Task<Void, Never>?
    private var suggestionTimeout: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var reconnectAttempts = 0
    private var wantsConnection = false
    private var connectionGeneration = UUID()

    #if DEBUG
    /// Tests capture outgoing events without opening sockets or loading credentials.
    var debugSendEvent: (([String: Any]) -> Void)?
    func debugSetState(_ value: ConnectionState) { state = value }
    func debugExpireSuggestion() { suggestionDidTimeOut() }
    func debugFailConnection(reconnect: Bool = false) {
        wantsConnection = reconnect
        failConnection("Test connection lost")
    }
    var debugReconnectAttempts: Int { reconnectAttempts }
    #endif

    func setTone(_ tone: ReplyTone) { self.tone = tone }

    // MARK: - Connection

    func connect() {
        guard state != .connected, state != .connecting else { return }
        wantsConnection = true
        reconnectAttempts = 0
        openConnection()
    }

    private func openConnection() {
        closeTransport()
        guard let apiKey = KeychainStore.load() else {
            wantsConnection = false
            state = .failed("No API key. Open Settings and paste your OpenAI key.")
            onError?("No API key set.")
            return
        }
        state = .connecting

        var request = URLRequest(url: Config.realtimeURL)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        // GA interface: the `OpenAI-Beta: realtime=v1` header must NOT be sent.

        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        let task = session.webSocketTask(with: request)
        self.session = session
        self.task = task
        // Do NOT start receiving yet — wait for `didOpenWithProtocol`.
        // Calling receive() before the socket is open throws POSIX 57
        // ("Socket is not connected") and tears the connection down.
        DebugLog.log("[\(speaker.rawValue)] connect(): resuming task")
        let generation = connectionGeneration
        connectionTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            guard let self, self.connectionGeneration == generation else { return }
            self.failConnection("Connection timed out.")
        }
        task.resume()
    }

    func disconnect() {
        wantsConnection = false
        reconnectTask?.cancel()
        reconnectTask = nil
        closeTransport()
        clearSuggestion()
        state = .disconnected
    }

    private func closeTransport() {
        connectionGeneration = UUID()
        connectionTimeout?.cancel()
        connectionTimeout = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func clearSuggestion() {
        suggestionTimeout?.cancel()
        suggestionTimeout = nil
        pendingRequestID = nil
        pendingSuggestionResponseID = nil
        suggestionRequestedAt = nil
        hasSuggestionText = false
    }

    private func failSuggestion(_ message: String) {
        clearSuggestion()
        onError?(message)
    }

    nonisolated static func userFacingConnectionMessage(_ message: String, willRetry: Bool) -> String {
        let lower = message.lowercased()
        let isLowLevelTransportFailure =
            lower.contains("socket is not connected") ||
            lower.contains("network connection was lost") ||
            lower.contains("connection reset") ||
            lower.contains("software caused connection abort")

        guard isLowLevelTransportFailure else { return message }
        return willRetry
            ? "Connection lost. Reconnecting; press Reply again when connected."
            : "Connection lost. Press Reply to reconnect."
    }

    private func failConnection(_ message: String, retry: Bool = true) {
        reconnectTask?.cancel()
        reconnectTask = nil
        let willRetry = wantsConnection && retry && reconnectAttempts < 5
        DebugLog.log(
            "[\(speaker.rawValue)] connection failure retry=\(willRetry) wants=\(wantsConnection) attempts=\(reconnectAttempts) message=\(message)"
        )
        closeTransport()
        failSuggestion(Self.userFacingConnectionMessage(message, willRetry: willRetry))
        guard willRetry else {
            state = .failed(message)
            return
        }
        let delay = 1 << reconnectAttempts
        reconnectAttempts += 1
        state = .connecting
        reconnectTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard let self, self.wantsConnection else { return }
            self.openConnection()
        }
    }

    private func suggestionDidTimeOut() {
        guard pendingRequestID != nil else { return }
        // Reopen the socket so a late response cannot collide with a manual retry.
        failConnection("Answer timed out. Reconnecting; press Reply to retry when connected.")
    }

    /// Builds the `session.update` payload (GA schema): a realtime session with
    /// input-audio transcription enabled, but NO automatic responses — we drive the
    /// reply suggestion manually when the user presses the hotkey.
    ///
    /// Pulled out as its own (internal, `@testable`-visible) function so the payload
    /// shape can be asserted in unit tests without a live WebSocket.
    nonisolated static func sessionUpdatePayload(for speaker: Speaker) -> [String: Any] {
        [
            "type": "session.update",
            "session": [
                "type": "realtime",
                "output_modalities": ["text"],
                "reasoning": [
                    "effort": Config.realtimeReasoningEffort,
                ],
                "audio": [
                    "input": [
                        "format": [
                            "type": "audio/pcm",
                            "rate": Int(Config.realtimeSampleRate),
                        ],
                        "transcription": [
                            "model": Config.transcriptionModel,
                            // `gpt-transcribe` / `gpt-live-transcribe` use the plural
                            // `languages` array, not the legacy singular `language`
                            // string — the singular is silently accepted client-side
                            // (untyped dictionary) but rejected by the current schema.
                            "languages": ["en"],
                            "keywords": Config.transcriptionDomainHints,
                        ],
                        // Server VAD detects speech boundaries and auto-commits the
                        // audio buffer, which is what triggers transcription. We keep
                        // `create_response: false` so it NEVER auto-replies — reply
                        // suggestions stay manual (⌥Space). Without VAD the buffer is
                        // never committed, no transcription fires, and the server
                        // eventually closes the idle socket (close code 1001).
                        "turn_detection": [
                            "type": "server_vad",
                            // Per-speaker: the mic side runs AEC so it needs a lower
                            // threshold or VAD never fires and "You" lines never commit.
                            // IMPORTANT: must be a binary-clean Double — JSONSerialization
                            // prints e.g. 0.3 as "0.29999999999999999" (17 dp), which the
                            // API rejects (decimal_max_decimal_places_exceeded). Config only
                            // returns exactly-representable values (0.25, 0.5).
                            "threshold": Config.vadThreshold(for: speaker),
                            // Lead-in audio kept before the detected speech start, so
                            // the first word isn't clipped.
                            "prefix_padding_ms": 500,
                            "silence_duration_ms": Config.vadSilenceMs,
                            "create_response": false,
                            "interrupt_response": false,
                        ],
                    ],
                ],
            ],
        ]
    }

    private func configureSession() {
        send(Self.sessionUpdatePayload(for: speaker))
    }

    // MARK: - Audio in

    private var audioChunkCount = 0

    /// Append a chunk of PCM16 mono 24kHz audio to the input buffer.
    func sendAudio(_ pcm16: Data) {
        guard state == .connected else {
            audioChunkCount += 1
            if audioChunkCount % 50 == 1 {
                DebugLog.log("sendAudio DROPPED (state=\(state)) — \(pcm16.count) bytes")
            }
            return
        }
        audioChunkCount += 1
        if audioChunkCount % 50 == 1 {
            DebugLog.log("sendAudio OK #\(audioChunkCount) — \(pcm16.count) bytes")
        }
        let event: [String: Any] = [
            "type": "input_audio_buffer.append",
            "audio": pcm16.base64EncodedString(),
        ]
        send(event)
    }

    // MARK: - Suggestion request (hotkey)

    /// Transport-level request to generate a text suggestion using explicit instructions and input text.
    func requestSuggestion(instructions: String, inputText: String) {
        guard pendingRequestID == nil else { return }
        guard state == .connected else {
            onError?("Not connected yet.")
            return
        }
        let requestID = "suggestion_" + UUID().uuidString
        let event: [String: Any] = [
            "event_id": requestID,
            "type": "response.create",
            "response": [
                "output_modalities": ["text"],
                "instructions": instructions,
                "metadata": ["request_id": requestID],
                "input": [[
                    "type": "message",
                    "role": "user",
                    "content": [["type": "input_text", "text": inputText]],
                ]],
            ],
        ]
        pendingRequestID = requestID
        pendingSuggestionResponseID = nil
        hasSuggestionText = false
        suggestionRequestedAt = DispatchTime.now()
        suggestionTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            guard let self, self.pendingRequestID == requestID else { return }
            self.suggestionDidTimeOut()
        }
        send(event)
    }

    /// Convenience wrapper for recap and follow-up suggestion modes.
    func requestSuggestion(context: String, mode: SuggestionMode) {
        let task: String
        switch mode {
        case .reply:
            task = "Answer the current question concisely and directly."
        case .recap:
            task = "Recap the conversation so far."
        case .followUp:
            task = "Suggest one follow-up question I could ask."
        }
        let prompt = """
        Recent transcript of the call (most recent line last):
        ---
        \(context.isEmpty ? "(no speech captured yet)" : context)
        ---
        \(task)
        """
        requestSuggestion(
            instructions: Config.suggestionInstructions(mode: mode, tone: tone),
            inputText: prompt
        )
    }

    // MARK: - Send / receive plumbing

    private func send(_ json: [String: Any]) {
        #if DEBUG
        if let debugSendEvent { debugSendEvent(json); return }
        #endif
        guard let task else {
            failConnection("Connection unavailable.")
            return
        }
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let string = String(data: data, encoding: .utf8)
        else { failSuggestion("Could not encode the request."); return }
        task.send(.string(string)) { [weak self] error in
            if let error {
                Task { @MainActor in
                    guard let self, self.task === task else { return }
                    self.failConnection(error.localizedDescription)
                }
            }
        }
    }

    private func receiveLoop() {
        guard let task else { return }
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self, self.task === task else { return }
                switch result {
                case .failure(let error):
                    self.failConnection(error.localizedDescription)
                case .success(let message):
                    if case let .string(text) = message { self.handleEvent(text) }
                    if self.task === task { self.receiveLoop() }
                }
            }
        }
    }

    // MARK: - Event handling

    func handleEvent(_ text: String) {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = obj["type"] as? String
        else { return }

        // Log everything except the high-frequency transcription deltas.
        // Tag with the speaker so You/Them sessions are distinguishable in the log.
        if type != "conversation.item.input_audio_transcription.delta" {
            DebugLog.log("[\(speaker.rawValue)] EVENT: \(type)")
        }

        switch type {
        case "session.created":
            // Configure as soon as the session exists.
            configureSession()

        case "session.updated":
            connectionTimeout?.cancel()
            connectionTimeout = nil
            reconnectAttempts = 0
            state = .connected
            DebugLog.log("STATE = connected")

        // --- Live transcription of this client's audio source ---
        case "conversation.item.input_audio_transcription.delta":
            if let delta = obj["delta"] as? String { onTranscriptDelta?(delta, speaker) }

        case "conversation.item.input_audio_transcription.completed":
            if let transcript = obj["transcript"] as? String {
                onTranscriptCompleted?(transcript, speaker)
            }

        // --- Suggestion text streaming back ---
        case "response.created":
            guard let response = obj["response"] as? [String: Any],
                  matchesPendingRequest(response) else { return }
            pendingSuggestionResponseID = response["id"] as? String

        case "response.text.delta", "response.output_text.delta":
            guard pendingRequestID != nil,
                  let responseID = obj["response_id"] as? String,
                  responseID == pendingSuggestionResponseID else { return }
            if let start = suggestionRequestedAt {
                let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000.0
                suggestionRequestedAt = nil
                InterviewDiagnostics.logFirstTokenLatency(latencyMs: elapsedMs)
            }
            if let delta = obj["delta"] as? String {
                hasSuggestionText = hasSuggestionText || !delta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                onSuggestionDelta?(delta)
            }

        case "response.done", "response.completed":
            guard let response = obj["response"] as? [String: Any],
                  matchesPendingRequest(response) else { return }
            guard response["status"] as? String == "completed", hasSuggestionText else {
                let details = response["status_details"] as? [String: Any]
                let error = details?["error"] as? [String: Any]
                let status = response["status"] as? String ?? "unknown status"
                let reason = error?["message"] as? String ?? details?["reason"] as? String
                    ?? (status == "completed" ? "empty answer" : status)
                failSuggestion("Answer not completed (\(reason)). Press Reply to retry.")
                return
            }
            clearSuggestion()
            onSuggestionDone?()

        case "error":
            let err = obj["error"] as? [String: Any]
            if let eventID = err?["event_id"] as? String,
               eventID.hasPrefix("suggestion_"), eventID != pendingRequestID { return }
            let message = err?["message"] as? String ?? "Unknown realtime error"
            let code = err?["code"] as? String ?? "?"
            let param = err?["param"] as? String ?? "?"
            DebugLog.log("[\(speaker.rawValue)] REALTIME ERROR code=\(code) param=\(param): \(message)")
            log.error("Realtime error: \(message, privacy: .public)")
            if state == .connecting {
                failConnection(message, retry: false)
            } else {
                failSuggestion(message)
            }

        default:
            break
        }
    }

    private func matchesPendingRequest(_ response: [String: Any]) -> Bool {
        guard let pendingRequestID,
              let metadata = response["metadata"] as? [String: Any],
              metadata["request_id"] as? String == pendingRequestID else { return false }
        return pendingSuggestionResponseID == nil || response["id"] as? String == pendingSuggestionResponseID
    }
}

// MARK: - URLSessionWebSocketDelegate

extension RealtimeClient: URLSessionWebSocketDelegate {
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        Task { @MainActor in
            guard self.task === task else { return }
            self.failConnection(error.localizedDescription)
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        // Socket is genuinely open now — safe to start receiving.
        Task { @MainActor in
            guard self.task === webSocketTask else { return }
            self.log.info("WebSocket opened")
            DebugLog.log("WebSocket OPENED — starting receive loop")
            self.receiveLoop()
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        let reasonText = reason.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        Task { @MainActor in
            guard self.task === webSocketTask else { return }
            self.log.info("WebSocket closed: \(closeCode.rawValue)")
            DebugLog.log("WebSocket CLOSED code=\(closeCode.rawValue) reason=\(reasonText)")
            self.failConnection("Connection closed (\(closeCode.rawValue)).")
        }
    }
}
