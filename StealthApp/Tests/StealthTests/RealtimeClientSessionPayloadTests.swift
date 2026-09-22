import XCTest
@testable import Stealth

final class RealtimeClientSessionPayloadTests: XCTestCase {
    private func payload() -> [String: Any] {
        RealtimeClient.sessionUpdatePayload(for: .them)
    }

    private func session() -> [String: Any] {
        payload()["session"] as! [String: Any]
    }

    private func transcription() -> [String: Any] {
        let audio = session()["audio"] as! [String: Any]
        let input = audio["input"] as! [String: Any]
        return input["transcription"] as! [String: Any]
    }

    func testRealtimeURLUsesGPTRealtime21() {
        XCTAssertEqual(Config.realtimeURL.absoluteString, "wss://api.openai.com/v1/realtime?model=gpt-realtime-2.1")
    }

    func testReasoningEffortIsLow() {
        let reasoning = session()["reasoning"] as! [String: Any]
        XCTAssertEqual(reasoning["effort"] as? String, "low")
    }

    func testTranscriptionModelIsGPTTranscribe() {
        XCTAssertEqual(transcription()["model"] as? String, "gpt-transcribe")
    }

    func testTranscriptionUsesPluralLanguages() {
        XCTAssertEqual(transcription()["languages"] as? [String], ["en"])
    }

    func testTranscriptionDoesNotContainSingularLanguageKey() {
        XCTAssertNil(transcription()["language"])
    }

    func testTranscriptionContainsConfiguredKeywords() {
        XCTAssertEqual(transcription()["keywords"] as? [String], Config.transcriptionDomainHints)
    }

    func testOutputModalitiesIsTextOnly() {
        XCTAssertEqual(session()["output_modalities"] as? [String], ["text"])
    }

    func testVADValuesUnchanged() {
        let audio = session()["audio"] as! [String: Any]
        let input = audio["input"] as! [String: Any]
        let turnDetection = input["turn_detection"] as! [String: Any]
        XCTAssertEqual(turnDetection["type"] as? String, "server_vad")
        XCTAssertEqual(turnDetection["silence_duration_ms"] as? Int, 700)
        XCTAssertEqual(turnDetection["prefix_padding_ms"] as? Int, 500)
        XCTAssertEqual(turnDetection["threshold"] as? Double, Config.vadThreshold(for: .them))
        XCTAssertEqual(turnDetection["interrupt_response"] as? Bool, false)
    }

    func testCreateResponseIsFalse() {
        let audio = session()["audio"] as! [String: Any]
        let input = audio["input"] as! [String: Any]
        let turnDetection = input["turn_detection"] as! [String: Any]
        XCTAssertEqual(turnDetection["create_response"] as? Bool, false)
    }
}

@MainActor
final class RealtimeClientLifecycleTests: XCTestCase {
    private var client: RealtimeClient!
    private var outgoing: [[String: Any]] = []
    private var deltas = ""
    private var completions = 0
    private var errors: [String] = []

    override func setUp() {
        super.setUp()
        outgoing = []
        deltas = ""
        completions = 0
        errors = []
        client = RealtimeClient(speaker: .them, handlesSuggestions: true)
        client.debugSetState(.connected)
        client.debugSendEvent = { [weak self] in self?.outgoing.append($0) }
        client.onSuggestionDelta = { [weak self] in self?.deltas += $0 }
        client.onSuggestionDone = { [weak self] in self?.completions += 1 }
        client.onError = { [weak self] in self?.errors.append($0) }
    }

    override func tearDown() {
        client.disconnect()
        client = nil
        super.tearDown()
    }

    private func emit(_ event: [String: Any]) throws {
        client.handleEvent(String(decoding: try JSONSerialization.data(withJSONObject: event), as: UTF8.self))
    }

    private func request(_ responseID: String) throws -> [String: Any] {
        client.requestSuggestion(instructions: "Answer honestly", inputText: "Question")
        let event = try XCTUnwrap(outgoing.last)
        let request = try XCTUnwrap(event["response"] as? [String: Any])
        let metadata = try XCTUnwrap(request["metadata"] as? [String: String])
        XCTAssertEqual(metadata["request_id"], event["event_id"] as? String)
        let response: [String: Any] = ["id": responseID, "metadata": metadata]
        try emit(["type": "response.created", "response": response])
        return response
    }

    private func delta(_ responseID: String, _ text: String = "A verified answer.") throws {
        try emit(["type": "response.output_text.delta", "response_id": responseID, "delta": text])
    }

    private func finish(_ response: [String: Any], status: String) throws {
        var response = response
        response["status"] = status
        try emit(["type": "response.done", "response": response])
    }

    func testOnlyCompletedNonemptyAnswerSucceedsOnce() throws {
        let response = try request("response_1")
        try delta("unrelated", "Wrong answer")
        XCTAssertEqual(deltas, "")
        try delta("response_1")
        try finish(response, status: "completed")
        try finish(response, status: "completed")
        try delta("response_1", "Late text")
        XCTAssertEqual(completions, 1)
        XCTAssertEqual(deltas, "A verified answer.")
        XCTAssertTrue(errors.isEmpty)
    }

    func testFailedCancelledAndIncompleteResponsesAllowRetry() throws {
        for status in ["failed", "cancelled", "incomplete"] {
            let response = try request(status)
            try delta(status, "Partial")
            try finish(response, status: status)
        }
        XCTAssertEqual(completions, 0)
        XCTAssertEqual(errors.count, 3)
        let retry = try request("retry")
        try delta("retry")
        try finish(retry, status: "completed")
        XCTAssertEqual(completions, 1)
    }

    func testEmptyCompletedAnswerIsFailure() throws {
        let response = try request("empty")
        try delta("empty", " \n")
        try finish(response, status: "completed")
        XCTAssertEqual(completions, 0)
        XCTAssertEqual(errors.count, 1)
    }

    func testLateResponseAndErrorCannotCompleteOrFailNewRequest() throws {
        let old = try request("old")
        try finish(old, status: "failed")
        let current = try request("new")
        let oldMetadata = try XCTUnwrap(old["metadata"] as? [String: String])
        try emit(["type": "response.created", "response": old])
        try delta("old", "Stale")
        try finish(old, status: "completed")
        try emit(["type": "error", "error": ["event_id": oldMetadata["request_id"]!, "message": "Late error"]])
        XCTAssertEqual(errors.count, 1)
        XCTAssertEqual(completions, 0)
        XCTAssertEqual(deltas, "")
        try delta("new")
        try finish(current, status: "completed")
        XCTAssertEqual(completions, 1)
    }

    func testTimeoutAndDisconnectDiscardPendingResponse() throws {
        let timedOut = try request("timed_out")
        client.debugExpireSuggestion()
        XCTAssertEqual(errors.count, 1)
        XCTAssertEqual(completions, 0)
        try delta("timed_out")
        try finish(timedOut, status: "completed")
        XCTAssertEqual(completions, 0)
        XCTAssertEqual(deltas, "")

        client.debugSetState(.connected)
        let stopped = try request("stopped")
        client.disconnect()
        try delta("stopped")
        try finish(stopped, status: "completed")
        XCTAssertEqual(completions, 0)
        XCTAssertEqual(errors.count, 1)
    }

    func testConnectionFailuresHaveBoundedReconnects() {
        for attempt in 1...5 {
            client.debugFailConnection(reconnect: true)
            XCTAssertEqual(client.state, .connecting)
            XCTAssertEqual(client.debugReconnectAttempts, attempt)
        }
        client.debugFailConnection(reconnect: true)
        XCTAssertEqual(client.state, .failed("Test connection lost"))
        client.disconnect()
        XCTAssertEqual(client.state, .disconnected)
    }

    func testLowLevelSocketFailureUsesFriendlyReconnectMessage() {
        XCTAssertEqual(
            RealtimeClient.userFacingConnectionMessage(
                "The operation couldn’t be completed. Socket is not connected",
                willRetry: true
            ),
            "Connection lost. Reconnecting; press Reply again when connected."
        )
        XCTAssertEqual(
            RealtimeClient.userFacingConnectionMessage(
                "The operation couldn’t be completed. Socket is not connected",
                willRetry: false
            ),
            "Connection lost. Press Reply to reconnect."
        )
    }
}
