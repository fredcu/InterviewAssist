import Foundation
import CryptoKit

/// Lightweight structured diagnostics wrapper around DebugLog for interview operations.
public enum InterviewDiagnostics {
    public static func logKnowledgeLoaded(source: String, itemCount: Int, categoryCount: Int, durationMs: Double) {
        DebugLog.log(String(
            format: "KNOWLEDGE source=%@ loaded items=%d categories=%d duration_ms=%.1f",
            source,
            itemCount,
            categoryCount,
            durationMs
        ))
    }

    public static func logKnowledgeFailed(reason: String) {
        DebugLog.log("KNOWLEDGE failed reason=\"\(reason)\"")
    }

    public static func logKnowledgeLocalInvalidFallback(reason: String) {
        DebugLog.log("KNOWLEDGE local_invalid fallback=bundle reason=\"\(reason)\"")
    }

    public static func logMatrixGenerated(items: Int, facts: Int, durationMs: Double) {
        DebugLog.log(String(
            format: "MATRIX generated items=%d facts=%d duration_ms=%.1f",
            items,
            facts,
            durationMs
        ))
    }

    public static func logMatrixGenerationFailed(reason: String) {
        DebugLog.log("MATRIX generation_failed reason=\"\(reason)\"")
    }

    public static func logMatrixBootstrapped(facts: Int) {
        DebugLog.log("MATRIX bootstrapped facts=\(facts)")
    }

    public static func logQuestionAssembled(question: AssembledQuestion) {
        let hash = shortHash(of: question.text)
        DebugLog.log("QUESTION assembled lines=\(question.lineCount) chars=\(question.text.count) scenario=\(question.containsScenarioCue) hash=\(hash)")
    }

    public static func logQuestionRouted(route: QuestionRoute) {
        let secondaries = route.secondary.map { $0.rawValue }.sorted().joined(separator: ",")
        DebugLog.log("QUESTION routed primary=\(route.primary.rawValue) secondary=[\(secondaries)]")
    }

    public static func logQuestionSkipped(reason: String) {
        DebugLog.log("QUESTION skipped reason=\(reason)")
    }

    public static func logRetrieval(
        itemIDs: [String],
        evidenceCount: Int,
        boundariesCount: Int,
        durationMs: Double
    ) {
        DebugLog.log(String(
            format: "RETRIEVAL items=[%@] evidence=%d boundaries=%d duration_ms=%.1f",
            itemIDs.joined(separator: ","),
            evidenceCount,
            boundariesCount,
            durationMs
        ))
    }

    /// Behavioural-primary selection outcome, without logging evidence text — for live
    /// diagnosis of which item (if any) was chosen as the single past-event story.
    public static func logBehaviouralPrimary(_ outcome: BehaviouralPrimarySelector.Outcome) {
        DebugLog.log(behaviouralPrimaryLine(outcome))
    }

    static func behaviouralPrimaryLine(_ outcome: BehaviouralPrimarySelector.Outcome) -> String {
        let top = outcome.top
        let runner = outcome.runner
        return "BEHAVIOURAL primary=\(outcome.itemID ?? "none") confidence=\(outcome.confidence.rawValue)"
            + " top_disc=\(top?.discriminativeOverlap ?? 0) top_overlap=\(top?.totalOverlap ?? 0)"
            + " runner=\(runner?.itemID ?? "none") runner_disc=\(runner?.discriminativeOverlap ?? 0)"
            + " runner_overlap=\(runner?.totalOverlap ?? 0) strong_phrases=\(top?.strongPhrases ?? 0)"
    }

    public static func logAnswerRequest(itemCount: Int, promptChars: Int) {
        DebugLog.log("ANSWER request items=\(itemCount) prompt_chars=\(promptChars)")
    }

    public static func logFirstTokenLatency(latencyMs: Double) {
        DebugLog.log(String(format: "ANSWER first_token latency_ms=%.0f", latencyMs))
    }

    // MARK: - Interview Profiles (never log full JD, role-context text, notes, or API key)

    public static func logProfilesLoaded(count: Int, activeID: String) {
        DebugLog.log("PROFILE loaded count=\(count) active=\(activeID)")
    }

    public static func logProfileLoadFailed(reason: String) {
        DebugLog.log("PROFILE load_failed reason=\"\(reason)\"")
    }

    public static func logProfileActivated(id: String) {
        DebugLog.log("PROFILE activated id=\(id)")
    }

    public static func logProfileAnalysis(focus: Int, support: Int, contextLines: Int) {
        DebugLog.log("PROFILE analysis focus=\(focus) support=\(support) context_lines=\(contextLines)")
    }

    public static func logAnswerProfile(profileID: String, mode: String, roleContextChars: Int) {
        DebugLog.log("ANSWER profile=\(profileID) profile_mode=\(mode) role_context_chars=\(roleContextChars)")
    }

    // MARK: - Interview Pack (IDs only; never answer text)

    public static func logPackAnswer(packID: String, decision: String, itemID: String?, source: String, matrixFallback: Bool) {
        DebugLog.log("PACK answer pack=\(packID) decision=\(decision) item=\(itemID ?? "none") source=\(source) matrix_fallback=\(matrixFallback)")
    }

    private static func shortHash(of text: String) -> String {
        let digest = Insecure.SHA1.hash(data: Data(text.utf8))
        return digest.prefix(4).map { String(format: "%02x", $0) }.joined()
    }
}
