import Foundation

/// Compile-time stand-ins for the three production side-effect boundaries.
///
/// The harness compiles the **real** `Config`, `ReplySuggester`, `TranscriptStore` and `ReplyStore`
/// sources, so length filtering, prompt assembly and reply parsing are the production code. The
/// transport, the Keychain and the debug log are *not* compiled in: every symbol below aborts on
/// use, which makes an accidental real request, credential read or log write impossible rather
/// than merely unlikely (Phase 0 plan: “仅复用无副作用的过滤、拼接和解析逻辑”).
///
/// Signatures must keep matching the production files so `ReplySuggester` links unchanged:
///   - `OpenAIChat.complete`  … Sources/Stealth/Support/OpenAIChat.swift:6-15
///   - `DebugLog.log`         … Sources/Stealth/Support/DebugLog.swift:15
///   - `KeychainStore.load`   … Sources/Stealth/Support/KeychainStore.swift:301
enum OpenAIChat {
    static func complete(
        apiKey: String,
        model: String,
        system: String,
        user: String,
        temperature: Double,
        maxTokens: Int? = nil,
        timeout: TimeInterval,
        session: URLSession
    ) async -> String? {
        fatalError("offline harness: OpenAIChat.complete must never be called (no network, no API key)")
    }
}

enum DebugLog {
    static func log(_ message: String) {
        fatalError("offline harness: DebugLog.log must never be called (it writes ~/Library/Logs/Stealth)")
    }
}

enum KeychainStore {
    static func load() -> String? {
        fatalError("offline harness: KeychainStore.load must never be called")
    }
}
