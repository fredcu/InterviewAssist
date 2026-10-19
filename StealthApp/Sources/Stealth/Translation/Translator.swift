import Foundation
import Translation

/// English → Simplified Chinese. Two results per line: a quick on-device draft (Apple Translation,
/// tens of milliseconds) shows first, then a small cloud model's more natural translation replaces it.
/// If the cloud call fails or times out, the draft stays.
@MainActor
final class Translator {
    typealias Update = @MainActor (_ text: String?, _ state: TranslationState) -> Void

    private let source = Locale.Language(identifier: "en")
    private let target = Locale.Language(identifier: "zh-Hans")
    private var draftSession: TranslationSession?
    private var apiKey: String?
    private let http = URLSession(configuration: .ephemeral)

    /// Call at Start: loads the API key (off the main thread — Keychain can block) and sets up
    /// the on-device session if the language pack is installed.
    func prepare() async {
        apiKey = await Task.detached { KeychainStore.load() }.value
        let status = await LanguageAvailability().status(from: source, to: target)
        if status == .installed {
            draftSession = TranslationSession(installedSource: source, target: target, preferredStrategy: .lowLatency)
        } else {
            draftSession = nil
            DebugLog.log("TRANSLATE on-device pack not installed (status=\(status)) — cloud only")
        }
        warmUp()
    }

    /// The first request on a cold connection (TLS, model load) took ~1.9 s against ~0.9 s warm.
    /// Fire both paths once at Start so the first real line is not the slow one. Not awaited.
    private func warmUp() {
        let started = Date()
        if let draftSession {
            Task { _ = try? await draftSession.translate("Hello.") }
        }
        Task {
            _ = await cloud("Hello.")
            DebugLog.log("TRANSLATE warm-up cloud \(Int(Date().timeIntervalSince(started) * 1000)) ms")
        }
    }

    func translate(_ text: String, update: @escaping Update) {
        var cloudDone = false
        let started = Date()
        func ms() -> Int { Int(Date().timeIntervalSince(started) * 1000) }

        if let draftSession {
            Task {
                guard let result = try? await draftSession.translate(text) else { return }
                guard !cloudDone else { return }
                DebugLog.log("TRANSLATE draft \(ms()) ms")
                update(result.targetText, .draft)
            }
        }
        Task {
            let result = await cloud(text)
            cloudDone = true
            if let result {
                DebugLog.log("TRANSLATE cloud \(ms()) ms")
                update(result, .final)
            } else {
                DebugLog.log("TRANSLATE cloud failed after \(ms()) ms")
                update(nil, .failed)  // the store keeps an existing draft
            }
        }
    }

    private func cloud(_ text: String) async -> String? {
        guard let apiKey else { return nil }
        var request = URLRequest(url: Config.translationURL, timeoutInterval: Config.translationTimeout)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "model": Config.translationModel,
            "temperature": 0,
            "messages": [
                ["role": "system", "content": Config.translationInstructions],
                ["role": "user", "content": text],
            ],
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, response) = try? await http.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String
        else { return nil }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
