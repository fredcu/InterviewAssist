import Foundation
import CryptoKit

// MARK: - Fixture model

/// One frozen synthetic replay case. Field names are `snake_case` in JSON
/// (`keyDecodingStrategy = .convertFromSnakeCase`).
struct Fixture: Codable {
    struct Profile: Codable {
        let text: String
    }

    struct Line: Codable {
        let ref: String
        let speaker: String
        let atMs: Int
        let text: String
    }

    struct Card: Codable {
        let ref: String
        let lineRef: String
        let question: String
        let english: String
    }

    struct StyleCue: Codable {
        let cue: String
        let evidence: String
    }

    /// Labels are frozen before any output is produced (Phase 0 plan, “回放输入与冻结条件”).
    struct Labels: Codable {
        let frozenAt: String
        let currentQuestionRef: String
        let currentQuestion: String
        let questionType: String
        let styleCues: [StyleCue]
        let styleLabel: String
        let confidence: String
        let allowedFactIds: [String]
        let allowedStoryIds: [String]
        let explicitNotDone: [String]
        let unrecordedFields: [String]
        let forbiddenInference: [String]
        let expectedAction: String
        let requiredPoints: [String]
        let styleRequirements: [String]
    }

    struct Step: Codable {
        let atMs: Int
        let kind: String
        let lineRef: String?
        let requestId: String?
        let status: Int?
        let bodyJson: String?
        let note: String?
    }

    struct Expect: Codable {
        let requests: Int
        let responsesDelivered: Int
        let filtered: Bool
    }

    struct Assertion: Codable {
        let id: String
        let text: String
    }

    struct Privacy: Codable {
        let forbiddenTerms: [String]
    }

    let caseId: String
    let revision: Int
    let caseSet: String
    let approvalRef: String
    let source: String
    let phone: Bool
    let profile: Profile
    let lines: [Line]
    let priorCards: [Card]
    let labels: Labels
    let script: [Step]
    let expect: Expect
    let assertions: [Assertion]
    let privacy: Privacy

    var unitId: String { "\(caseId)-a1" }
    var isQuality: Bool { caseSet == "quality" }
    var expectsAnswerOrClarify: Bool {
        labels.expectedAction == "answer" || labels.expectedAction == "clarify"
    }

    /// Refs that no script step commits. They are seeded into the transcript before the run
    /// (their own reply round is outside this harness window), which is how a case can carry a
    /// previously displayed card without inventing an extra request.
    var seededLineRefs: Set<String> {
        let committed = Set(script.compactMap { $0.kind == "commit_line" ? $0.lineRef : nil })
        return Set(lines.map(\.ref)).subtracting(committed)
    }
}

// MARK: - Terminal states

/// The single immutable terminal state of a unit (Phase 0 plan, “各输出状态与分母”).
enum TerminalState: String {
    case planned
    case filtered
    case notRun = "not-run"
    case missing
    case cancelled
    case failed
    case redacted
    case skip
    case reply
}


// MARK: - Evidence

struct FilterEvidence {
    let branch: String
    let hanCount: Int
    let asciiWordCount: Int
    let chineseCharCount: Int
    let chineseThreshold: Int
    let wordThreshold: Int
    let isChinese: Bool
    let isLongEnough: Bool

    /// The counts are recorded next to the decision so a reviewer can recompute it. The decision
    /// itself always comes from the real `ReplySuggester.isLongEnough`.
    @MainActor
    static func detect(_ text: String) -> FilterEvidence {
        let han = text.unicodeScalars.filter { (0x4E00...0x9FFF).contains($0.value) }.count
        let words = text.split { !($0.isASCII && $0.isLetter) }.count
        let chinese = ReplySuggester.isChinese(text)
        let chineseChars = text.filter { !$0.isWhitespace && !$0.isPunctuation }.count
        return FilterEvidence(
            branch: chinese ? "chinese" : "non_chinese",
            hanCount: han,
            asciiWordCount: words,
            chineseCharCount: chineseChars,
            chineseThreshold: Config.replyMinChineseChars,
            wordThreshold: Config.replyMinWords,
            isChinese: chinese,
            isLongEnough: ReplySuggester.isLongEnough(text))
    }

    func dictionary(cancelledInFlight: Bool) -> [String: Any] {
        [
            "branch": branch,
            "han_count": hanCount,
            "ascii_word_count": asciiWordCount,
            "chinese_char_count": chineseCharCount,
            "chinese_char_threshold": chineseThreshold,
            "word_threshold": wordThreshold,
            "is_chinese": isChinese,
            "is_long_enough": isLongEnough,
            "below_threshold": !isLongEnough,
            "cancelled_in_flight": cancelledInFlight,
        ]
    }
}

struct LengthCounts {
    let words: Int
    let chars: Int
    let sentences: Int

    static func measure(_ text: String) -> LengthCounts {
        let words = text.split(whereSeparator: \.isWhitespace).count
        let chars = text.filter { !$0.isWhitespace }.count
        let marks = text.reduce(into: 0) { count, character in
            if ".?!。！？".contains(character) { count += 1 }
        }
        return LengthCounts(words: words, chars: chars, sentences: max(marks, 1))
    }

    var dictionary: [String: Any] { ["words": words, "chars": chars, "sentences": sentences] }
}

struct TraceEvent {
    let seq: Int
    let atMs: Int
    let kind: String
    let requestId: String?
    let detail: String
    /// True once the unit/request already had a terminal state: never re-classifies the result.
    let additional: Bool

    var dictionary: [String: Any] {
        var out: [String: Any] = [
            "seq": seq, "at_ms": atMs, "kind": kind, "detail": detail, "additional": additional,
        ]
        if let requestId { out["request_id"] = requestId }
        return out
    }
}

/// One issued request and its own single terminal state.
final class RequestTrace {
    let requestId: String
    let triggerRef: String
    let triggerLineID: UUID
    var issuedAtSeq: Int
    var issuedAtMs: Int
    var windowRefs: [String] = []
    var cardsConsidered: [String] = []
    var cardsIncluded: [String] = []
    var systemSha256 = ""
    var userSha256 = ""
    var bodySha256 = ""
    var terminal: TerminalState?
    var terminalSeq: Int?
    var terminalAtMs: Int?
    var subReason: String?
    var contentPersisted = false

    init(requestId: String, triggerRef: String, triggerLineID: UUID, issuedAtSeq: Int, issuedAtMs: Int) {
        self.requestId = requestId
        self.triggerRef = triggerRef
        self.triggerLineID = triggerLineID
        self.issuedAtSeq = issuedAtSeq
        self.issuedAtMs = issuedAtMs
    }

    var dictionary: [String: Any] {
        var out: [String: Any] = [
            "request_id": requestId,
            "trigger_line_ref": triggerRef,
            "issued_at_seq": issuedAtSeq,
            "issued_at_ms": issuedAtMs,
            "terminal_state": terminal?.rawValue ?? "planned",
            "content_persisted": contentPersisted,
            "window_line_refs": windowRefs,
            "cards_considered": cardsConsidered,
            "cards_included": cardsIncluded,
            "system_sha256": systemSha256,
            "user_sha256": userSha256,
            "body_sha256": bodySha256,
        ]
        if let terminalSeq { out["terminal_seq"] = terminalSeq }
        if let terminalAtMs { out["terminal_at_ms"] = terminalAtMs }
        if let subReason { out["sub_reason"] = subReason }
        return out
    }
}

// MARK: - Virtual clock and serial sequence

/// Monotonic virtual clock plus one serial sequence counter shared by every case, so event order is
/// decided by (monotonic time, serial sequence) as the plan requires. Times are **case-relative**
/// script milliseconds — the same numbers the fixture uses — and every timestamp is virtual: the
/// harness measures no real latency and waits for nothing.
final class VirtualClock {
    /// Global virtual time, monotonic across the whole run.
    private(set) var absoluteMs = 0
    /// Case-relative virtual time, monotonic inside one case.
    private(set) var caseMs = 0
    private var caseBase = 0
    private var sequence = 0

    func beginCase() {
        caseBase = absoluteMs
        caseMs = 0
    }

    func advance(to newMs: Int) throws {
        guard newMs >= caseMs else {
            throw HarnessError.fatal("script time went backwards inside the case: \(newMs) < \(caseMs)")
        }
        caseMs = newMs
        absoluteMs = caseBase + newMs
    }

    func nextSequence() -> Int {
        sequence += 1
        return sequence
    }
}

// MARK: - Response acceptance (mirror of OpenAIChat)

/// Mirrors the response-acceptance rule of `OpenAIChat.complete` (OpenAIChat.swift:30-38) over a
/// canned HTTP response instead of a live `URLSession` call. It is a small, explicitly pinned
/// mirror because the real transport file is deliberately not compiled into the harness.
enum ResponseAcceptance {
    enum Verdict {
        case content(String)
        case rejected(String)
    }

    static func accept(status: Int, body: String) -> Verdict {
        guard status == 200 else { return .rejected("http_\(status)") }
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String
        else { return .rejected("unparseable_body") }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .rejected("empty_content") : .content(trimmed)
    }
}

// MARK: - Privacy scanner

/// Local sensitive-field check that runs on material before it is written (Phase 0 plan,
/// “脱敏、日志与存储”). It reports categories only — never the matched excerpt — so a finding can
/// be recorded without leaking the value.
enum PrivacyScanner {
    private static let patterns: [(String, String)] = [
        ("openai_api_key_like", "[sS][kK]-[A-Za-z0-9_\\-]{12,}"),
        ("aws_key_like", "AKIA[0-9A-Z]{16}"),
        ("authorization_header", "Bearer[ ]+[A-Za-z0-9._\\-]{8,}"),
        ("email_address", "[A-Za-z0-9._%+\\-]+@[A-Za-z0-9.\\-]+\\.[A-Za-z]{2,}"),
        ("au_mobile_like", "(\\+61[ ]?4[0-9]{2}[ ]?[0-9]{3}[ ]?[0-9]{3})|(0[45][0-9]{2}[ ]?[0-9]{3}[ ]?[0-9]{3})"),
        ("home_directory_path", "/Users/[A-Za-z0-9._\\-]+"),
        ("app_data_path", "Library/(Application Support/InterviewAssist|Logs/Stealth)"),
    ]

    static func scan(_ text: String, forbiddenTerms: [String]) -> [String] {
        var findings: [String] = []
        for (category, pattern) in patterns where text.range(of: pattern, options: .regularExpression) != nil {
            findings.append(category)
        }
        for term in forbiddenTerms where !term.isEmpty && text.range(of: term, options: .caseInsensitive) != nil {
            findings.append("forbidden_term")
        }
        var unique: [String] = []
        for finding in findings where !unique.contains(finding) {
            unique.append(finding)
        }
        return unique
    }
}

// MARK: - Frozen label vocabulary

/// The only action labels the plan defines (`answer` / `clarify` / `skip`).
///
/// Review finding 3: `expectedAction` used to be an unchecked string, so an unexpected value silently
/// became "no usable output". It is now validated before the run, and the same vocabulary is used by
/// the self-check.
enum FrozenLabels {
    static let knownExpectedActions: Set<String> = ["answer", "clarify", "skip"]

    static func isKnownExpectedAction(_ action: String) -> Bool {
        knownExpectedActions.contains(action)
    }
}

// MARK: - Persistence gate

/// Fail-closed gate for text that is about to be written (review finding 2).
///
/// Any material that may land on disk — the frozen fixture JSON, the assembled request, a response
/// body (including the body behind a SKIP, which was previously written unchecked) — is scanned
/// first. A finding blocks the write; nothing containing the offending text is persisted.
enum PersistGate {
    struct Decision {
        let findings: [String]
        var allowedToPersist: Bool { findings.isEmpty }
    }

    static func check(_ texts: [String], forbiddenTerms: [String]) -> Decision {
        var findings: [String] = []
        for text in texts {
            for finding in PrivacyScanner.scan(text, forbiddenTerms: forbiddenTerms)
            where !findings.contains(finding) {
                findings.append(finding)
            }
        }
        return Decision(findings: findings)
    }
}

// MARK: - Hashing

enum Hash {
    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func sha256(_ text: String) -> String { sha256(Data(text.utf8)) }

    static func sha256(file url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return sha256(data)
    }
}

// MARK: - Errors

enum HarnessError: Error, CustomStringConvertible {
    case fatal(String)

    var description: String {
        switch self {
        case .fatal(let message): return "HARNESS STOP: \(message)"
        }
    }
}


// MARK: - Path safety

/// Pure, filesystem-free path validation for every path the harness writes.
///
/// Review finding 1: `SecureStore.write` only checked the first path segment and built file names
/// from fixture strings, so a `../` component could leave both the allow-list and the run directory.
/// Everything written now goes through this validator *and* a resolved-prefix check.
enum PathSafety {
    private static let allowedScalars = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")

    /// Run ids become directory names, so they are restricted to a safe character set and may not be
    /// a traversal token.
    static func isValidRunId(_ runId: String) -> Bool {
        guard !runId.isEmpty, runId.count <= 64, !runId.hasPrefix(".") else { return false }
        guard runId != ".", runId != ".." else { return false }
        return runId.unicodeScalars.allSatisfy { allowedScalars.contains($0) }
    }

    /// One path component: no separators, no `.`/`..`, printable safe characters only.
    static func isValidComponent(_ component: some StringProtocol) -> Bool {
        guard !component.isEmpty, component != ".", component != ".." else { return false }
        return component.unicodeScalars.allSatisfy { allowedScalars.contains($0) }
    }

    /// A relative path inside the run directory: 1…3 components, no absolute path, no backslash, no
    /// empty component, no `.`/`..`, and an allow-listed top level.
    static func isValidRelativePath(_ path: String) -> Bool {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\") else { return false }
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        guard (1...3).contains(components.count) else { return false }
        guard components.allSatisfy({ isValidComponent($0) }) else { return false }
        return SecureStore.allowedTopLevel.contains(String(components[0]))
    }

    /// Resolved-prefix check: the candidate must stay strictly inside `base`.
    static func isInside(base: URL, candidate: URL) -> Bool {
        let basePath = base.standardizedFileURL.path
        let candidatePath = candidate.standardizedFileURL.path
        guard basePath != candidatePath else { return false }
        return candidatePath.hasPrefix(basePath.hasSuffix("/") ? basePath : basePath + "/")
    }
}

// MARK: - Approved storage root

/// Writes only inside the owner-approved root
/// `/Users/fredcu/InterviewAssist-Evaluation/phase0/<run-id>/`: 0700 directories, 0600 files, no
/// symlink component, no overwrite, and no file outside the plan's whitelist.
struct SecureStore {
    static let approvedRoot = "/Users/fredcu/InterviewAssist-Evaluation/phase0"
    static let allowedTopLevel: Set<String> = [
        "manifest.json", "fixtures", "requests", "responses", "ratings", "report.md",
    ]

    let runDir: URL
    let runId: String

    static func prepare(rootPath: String, runId: String) throws -> SecureStore {
        guard rootPath == approvedRoot else {
            throw HarnessError.fatal("--root must be exactly \(approvedRoot), got \(rootPath)")
        }
        guard !runId.isEmpty, PathSafety.isValidRunId(runId) else {
            throw HarnessError.fatal("invalid run id: \(runId)")
        }
        let rootURL = URL(fileURLWithPath: rootPath, isDirectory: true)
        try requireNoSymlinkComponents(rootURL)
        let runDir = rootURL.appendingPathComponent(runId, isDirectory: true)
        guard !FileManager.default.fileExists(atPath: runDir.path) else {
            throw HarnessError.fatal("run directory already exists, refusing to overwrite: \(runDir.path)")
        }
        try makePrivateDirectory(rootURL)
        try makePrivateDirectory(runDir)
        for sub in ["fixtures", "requests", "responses", "ratings"] {
            try makePrivateDirectory(runDir.appendingPathComponent(sub, isDirectory: true))
        }
        try requireNoSymlinkComponents(runDir)
        return SecureStore(runDir: runDir, runId: runId)
    }

    static func makePrivateDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(
            at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }

    /// Refuses to continue if any path component is a symlink (plan: “拒绝 symlink 越界”).
    static func requireNoSymlinkComponents(_ url: URL) throws {
        var probe = URL(fileURLWithPath: "/")
        for component in url.pathComponents.dropFirst() {
            probe.appendPathComponent(component)
            var info = stat()
            guard lstat(probe.path, &info) == 0 else { continue }
            if (info.st_mode & S_IFMT) == S_IFLNK {
                throw HarnessError.fatal("symlink component in path, refusing to continue: \(probe.path)")
            }
        }
    }

    func write(_ relativePath: String, data: Data) throws {
        // Fail closed: validate every component, the allow-listed top level, and the resolved
        // location before anything touches the filesystem.
        guard PathSafety.isValidRelativePath(relativePath) else {
            throw HarnessError.fatal("refusing to write a path outside the approved file list: \(relativePath)")
        }
        let url = runDir.appendingPathComponent(relativePath)
        guard PathSafety.isInside(base: runDir, candidate: url) else {
            throw HarnessError.fatal("refusing to write outside the run directory: \(relativePath)")
        }
        try Self.requireNoSymlinkComponents(url)
        if FileManager.default.fileExists(atPath: url.path) {
            throw HarnessError.fatal("refusing to overwrite an existing file: \(relativePath)")
        }
        guard FileManager.default.createFile(
            atPath: url.path, contents: data, attributes: [.posixPermissions: 0o600])
        else {
            throw HarnessError.fatal("could not create file: \(relativePath)")
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    func write(_ relativePath: String, json: [String: Any]) throws {
        let data = try JSONSerialization.data(
            withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try write(relativePath, data: data + Data([0x0A]))
    }

    func write(_ relativePath: String, text: String) throws {
        try write(relativePath, data: Data(text.utf8))
    }
}


// MARK: - Freezing helpers

enum Freeze {
    /// Canonical label rendering hashed before the first line is committed.
    static func labelsDigest(_ fixture: Fixture) -> String {
        let labels = fixture.labels
        let parts: [String] = [
            labels.frozenAt, labels.currentQuestionRef, labels.currentQuestion, labels.questionType,
            labels.styleLabel, labels.confidence, labels.expectedAction,
            labels.allowedFactIds.joined(separator: "+"),
            labels.allowedStoryIds.joined(separator: "+"),
            labels.explicitNotDone.joined(separator: "+"),
            labels.unrecordedFields.joined(separator: "+"),
            labels.forbiddenInference.joined(separator: "+"),
            labels.requiredPoints.joined(separator: "|"),
            labels.styleRequirements.joined(separator: "|"),
            labels.styleCues.map { "\($0.cue)::\($0.evidence)" }.joined(separator: "|"),
        ]
        return Hash.sha256(parts.joined(separator: "\u{1F}"))
    }

    /// Material that will land on disk (review finding 2): the **whole** frozen fixture JSON, minus
    /// the `privacy` block that intentionally contains the scan terms themselves.
    ///
    /// Derived from the bytes on disk rather than from a hand-maintained field list, so a field the
    /// decoder ignores is still scanned. Returns nil — which the caller treats as a hard stop —
    /// when the fixture cannot be parsed.
    static func materialText(fixtureJSON data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              var dictionary = object as? [String: Any]
        else { return nil }
        dictionary.removeValue(forKey: "privacy")
        guard let stripped = try? JSONSerialization.data(
            withJSONObject: dictionary, options: [.sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: stripped, encoding: .utf8)
        else { return nil }
        return text
    }
}

// MARK: - Australia/Sydney time

enum SydneyTime {
    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_AU")
        formatter.timeZone = TimeZone(identifier: "Australia/Sydney")
        formatter.dateFormat = format
        return formatter
    }

    static func stamp(_ date: Date = Date()) -> String {
        formatter("yyyy-MM-dd HH:mm:ss zzz").string(from: date)
    }

    static func clock(_ date: Date = Date()) -> String {
        formatter("HH:mm").string(from: date)
    }

    static func compactRunId(_ date: Date = Date()) -> String {
        formatter("yyyyMMdd-HHmmss").string(from: date)
    }
}

