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
