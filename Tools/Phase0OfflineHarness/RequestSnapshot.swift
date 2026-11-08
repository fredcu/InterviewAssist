import Foundation

/// The request the production code *would* send, mirrored from
/// `OpenAIChat.complete` (OpenAIChat.swift:16-29) and the `ReplySuggester.suggest` call site
/// (ReplySuggester.swift:26-30). The harness only writes it as evidence; nothing is sent.
enum RequestSnapshot {
    /// Call-site literals: `temperature: 0.5, maxTokens: 300` (ReplySuggester.swift:30).
    static let temperature = 0.5
    static let maxTokens = 300

    static func body(system: String, user: String) -> [String: Any] {
        [
            "model": Config.replyModel,
            "temperature": temperature,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user],
            ],
            "max_tokens": maxTokens,
        ]
    }

    /// Canonical (sorted-key) rendering so the recorded hash is stable across runs. The production
    /// HTTP bytes differ only in key order, never in content — disclosed in `report.md`.
    static func canonicalJSON(_ body: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(
            withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    static func snapshot(
        caseId: String,
        unitId: String,
        requestId: String,
        trace: RequestTrace,
        phone: Bool,
        body: [String: Any],
        bodyJSON: String,
        atMs: Int
    ) -> [String: Any] {
        [
            "request_id": requestId,
            "case_id": caseId,
            "unit_id": unitId,
            "attempt_id": 1,
            "artifact_origin": "simulated",
            "note": "Request assembled offline from the production rules. It is written as evidence and never sent: no socket, no credential.",
            "sent": false,
            "method": "POST",
            "endpoint": Config.chatURL.absoluteString,
            "headers": [
                "Content-Type": "application/json",
                "Authorization": "<omitted: no credential is read or stored>",
            ],
            "timeout_seconds": Config.replyTimeout,
            "streaming": false,
            "url_session": "ephemeral (OpenAIChat.swift:16 in production; not created here)",
            "app_layer_retry": false,
            "seed": NSNull(),
            "issued_at_virtual_ms": atMs,
            "body": body,
            "body_canonical_json": bodyJSON,
            "context": [
                "window_line_count": trace.windowRefs.count,
                "window_line_refs": trace.windowRefs,
                "trigger_line_ref": trace.triggerRef,
                "cards_considered": trace.cardsConsidered,
                "cards_included": trace.cardsIncluded,
                "phone": phone,
                "window_limit": Config.replyContextLines,
                "card_limit": Config.replyKeepCount,
            ],
            "hashes": [
                "system_sha256": trace.systemSha256,
                "user_sha256": trace.userSha256,
                "body_canonical_sha256": trace.bodySha256,
                "reply_instructions_sha256": Hash.sha256(Config.replyInstructions),
            ],
            "mirrors": [
                "system = Config.replyInstructions + \"\\n\\n# Fred's profile\\n\" + profile (ReplySuggester.swift:28)",
                "user = ReplySuggester.transcriptPrompt(lines:answers:phone:) (ReplySuggester.swift:29)",
                "context = transcript.lines.suffix(Config.replyContextLines) (AppCoordinator.swift:221)",
                "answers = cards newest-first, first card per line id wins (AppCoordinator.swift:223)",
                "body keys = model/temperature/max_tokens/messages (OpenAIChat.swift:20-28)",
            ],
        ]
    }
}
