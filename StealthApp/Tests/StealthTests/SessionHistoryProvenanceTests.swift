import XCTest
@testable import Stealth

/// Phase 5: session/History provenance persistence (`SessionRecord`, `SessionStore`) and its
/// capture through the live Reply/Recap/Follow-up path (`AppCoordinator`).
final class SessionRecordDecodeTests: XCTestCase {
    private func makeEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func testNewSessionRecordRoundTripsSnapshotAndSuggestions() throws {
        let line = SessionLine(from: TranscriptLine(speaker: .them, at: Date(timeIntervalSince1970: 1_800_000_000), content: "Hello"))
        let snapshot = SessionInterviewSnapshot(company: "Sydney Trains", roleTitle: "Warehouse Manager TFLE", sourceFileName: "pack.md", packID: UUID())
        let suggestion = SessionSuggestionRecord(
            id: UUID(), at: Date(timeIntervalSince1970: 1_800_000_100), mode: .reply, source: .preparedPack,
            interviewerQuestion: "What ERP systems have you used?", answer: "Pronto and Excel.", packItemID: "Q13"
        )
        let record = SessionRecord(startedAt: Date(timeIntervalSince1970: 1_800_000_000), endedAt: Date(timeIntervalSince1970: 1_800_000_500),
                                   lines: [line], interviewSnapshot: snapshot, suggestions: [suggestion])

        let data = try makeEncoder().encode(record)
        let decoded = try makeDecoder().decode(SessionRecord.self, from: data)

        XCTAssertEqual(decoded, record)
        XCTAssertEqual(decoded.interviewSnapshot, snapshot)
        XCTAssertEqual(decoded.suggestions, [suggestion])
    }

    func testLegacyTranscriptOnlyJSONDecodesWithNilSnapshotAndEmptySuggestions() throws {
        let legacyJSON = """
        {
            "id": "\(UUID().uuidString)",
            "startedAt": "2026-09-20T10:00:00Z",
            "endedAt": "2026-09-20T10:05:00Z",
            "lines": [
                { "id": "\(UUID().uuidString)", "speaker": "Them", "at": "2026-09-20T10:00:30Z", "content": "Tell me about yourself." }
            ]
        }
        """
        let decoded = try makeDecoder().decode(SessionRecord.self, from: Data(legacyJSON.utf8))
        XCTAssertNil(decoded.interviewSnapshot)
        XCTAssertEqual(decoded.suggestions, [])
        XCTAssertEqual(decoded.lines.count, 1)
    }

    /// UAT hotfix 1.2 §3/§9: old sessions persisted before the P0 fix may still contain
    /// `"source": "aiReferenceUnverified"` — that must keep decoding for History, even though no
    /// new coordinator Live path ever produces it again.
    func testOldPersistedAIReferenceUnverifiedSuggestionStillDecodes() throws {
        let legacyJSON = """
        {
            "id": "\(UUID().uuidString)",
            "at": "2026-09-20T10:00:30Z",
            "mode": "reply",
            "source": "aiReferenceUnverified",
            "interviewerQuestion": "Tell me about a time you painted a fence purple during an unexpected hailstorm.",
            "answer": "A modest sample story.",
            "packItemID": null
        }
        """
        let decoded = try makeDecoder().decode(SessionSuggestionRecord.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.source, .aiReferenceUnverified)
        XCTAssertEqual(decoded.source.label, "AI REFERENCE — UNVERIFIED")
    }

    func testNewSessionJSONRemainsDeterministicallyValid() throws {
        let record = SessionRecord(startedAt: Date(timeIntervalSince1970: 1_800_000_000), endedAt: Date(timeIntervalSince1970: 1_800_000_500), lines: [])
        let data = try makeEncoder().encode(record)
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: data))
        let decoded = try makeDecoder().decode(SessionRecord.self, from: data)
        XCTAssertEqual(decoded, record)
    }
}

@MainActor
final class SessionStoreProvenanceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SessionStore-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSavedSessionWithProvenanceReloadsFromDisk() throws {
        // Whole seconds only: ISO8601 round-tripping through disk drops sub-second precision.
        let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
        let store = SessionStore(baseDirectory: directory)
        let snapshot = SessionInterviewSnapshot(company: "Sydney Trains", roleTitle: "Warehouse Manager TFLE", sourceFileName: "pack.md", packID: UUID())
        let suggestion = SessionSuggestionRecord(id: UUID(), at: now, mode: .reply, source: .matrixFallback,
                                                 interviewerQuestion: "Tell me about a challenge.", answer: "Verified answer.", packItemID: nil)
        let saved = try XCTUnwrap(store.save(
            lines: [TranscriptLine(speaker: .them, at: now, content: "Tell me about a challenge.")],
            startedAt: now, interviewSnapshot: snapshot, suggestions: [suggestion]
        ))

        let reloaded = SessionStore(baseDirectory: directory)
        let reloadedRecord = try XCTUnwrap(reloaded.sessions.first { $0.id == saved.id })
        XCTAssertEqual(reloadedRecord.interviewSnapshot, snapshot)
        XCTAssertEqual(reloadedRecord.suggestions, [suggestion])
    }

    func testOldTranscriptOnlySessionFileStillAppearsInHistory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = UUID()
        let legacyJSON = """
        {
            "id": "\(id.uuidString)",
            "startedAt": "2026-09-20T10:00:00Z",
            "endedAt": "2026-09-20T10:05:00Z",
            "lines": [
                { "id": "\(UUID().uuidString)", "speaker": "Them", "at": "2026-09-20T10:00:30Z", "content": "Tell me about yourself." }
            ]
        }
        """
        try Data(legacyJSON.utf8).write(to: directory.appendingPathComponent("\(id.uuidString).json"))

        let store = SessionStore(baseDirectory: directory)
        let loaded = try XCTUnwrap(store.sessions.first { $0.id == id })
        XCTAssertNil(loaded.interviewSnapshot)
        XCTAssertEqual(loaded.suggestions, [])
        XCTAssertEqual(loaded.lineCount, 1)
    }
}

/// Provenance capture through the real Reply/Recap/Follow-up path, mirroring the setup in
/// `InterviewPackCoordinatorTests`.
@MainActor
final class AppCoordinatorSessionProvenanceTests: XCTestCase {
    private var directory: URL!
    private var knowledge: KnowledgeStore!
    private var references: ReferenceStore!
    private var packs: InterviewPackStore!
    private var generator: FakeReferenceGenerator!
    private var coordinator: AppCoordinator!
    private var pack: InterviewPack!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SessionProvenance-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let appDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        knowledge = KnowledgeStore(jsonData: try Data(contentsOf: appDir.appendingPathComponent("Resources/Knowledge/knowledge.json")))
        references = ReferenceStore(persistence: InMemoryReferencePersistence(), preload: false)
        packs = InterviewPackStore(persistence: InterviewPackPersistence(baseDirectory: directory.appendingPathComponent("packs")))
        generator = FakeReferenceGenerator()
        let url = directory.appendingPathComponent("pack.md")
        try Data(InterviewPackRetrievalFixture.markdown.utf8).write(to: url)
        try packs.importMarkdown(url: url)
        pack = try XCTUnwrap(packs.packs.first)
        try packs.activate(packID: pack.id)

        // Isolated from the real ~/Library/Application Support/Stealth/sessions/ History path.
        let sessionStore = SessionStore(baseDirectory: directory.appendingPathComponent("sessions"))
        coordinator = AppCoordinator(knowledgeStore: knowledge, referenceStore: references,
                                     referenceGenerator: generator, interviewPackStore: packs, sessionStore: sessionStore)
        coordinator.isRunning = true
        coordinator.debugDisableRealtimeSend = true
        coordinator.debugBeginSession()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    @discardableResult
    private func ask(_ text: String, now: Date = Date()) -> AnswerRequest? {
        coordinator.debugLastAnswerRequest = nil
        coordinator.transcript.commit(text, speaker: .them, now: now)
        coordinator.requestSuggestion(mode: .reply)
        return coordinator.debugLastAnswerRequest
    }

    private func complete(_ answer: String = "Spoken answer.") {
        coordinator.debugSimulateSuggestionDelta(answer)
        coordinator.debugSimulateSuggestionDone()
    }

    // MARK: - Pack metadata snapshot

    func testActivePackSessionStoresCompanyRoleSourceFileName() {
        let snapshot = coordinator.debugSessionInterviewSnapshot
        XCTAssertEqual(snapshot?.company, "Example Rail")
        XCTAssertEqual(snapshot?.roleTitle, "Warehouse Manager TFLE")
        XCTAssertEqual(snapshot?.sourceFileName, "pack.md")
        XCTAssertEqual(snapshot?.packID, pack.id)
    }

    func testNoActivePackYieldsNilSnapshot() throws {
        try packs.deactivate()
        let noPackCoordinator = AppCoordinator(knowledgeStore: knowledge, referenceStore: references,
                                               referenceGenerator: generator, interviewPackStore: packs,
                                               sessionStore: SessionStore(baseDirectory: directory.appendingPathComponent("sessions-nopack")))
        noPackCoordinator.isRunning = true
        noPackCoordinator.debugDisableRealtimeSend = true
        noPackCoordinator.debugBeginSession()
        XCTAssertNil(noPackCoordinator.debugSessionInterviewSnapshot)
    }

    // MARK: - Provenance capture

    func testPreparedQuestionHitRecordsOnePreparedPackRecord() {
        ask("What ERP systems have you used? What about SAP?")
        complete("Pronto and Excel; no direct SAP.")
        XCTAssertEqual(coordinator.debugSessionSuggestions.count, 1)
        let record = coordinator.debugSessionSuggestions[0]
        XCTAssertEqual(record.source, .preparedPack)
        XCTAssertEqual(record.packItemID, "Q13")
        XCTAssertEqual(record.mode, .reply)
        XCTAssertEqual(record.interviewerQuestion, "What ERP systems have you used? What about SAP?")
        XCTAssertEqual(record.answer, "Pronto and Excel; no direct SAP.")
    }

    func testPreparedFollowUpRecordsCorrectItemID() throws {
        ask("Tell us about a time you used financial or performance information to take corrective action.")
        complete()
        ask("How much did you save?")
        complete("No validated figure.")
        let followUpRecord = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(followUpRecord.source, .preparedPack)
        XCTAssertEqual(followUpRecord.packItemID, "Q08.F01")
    }

    func testBroadHitRecordsCorrectSourceAndItemID() throws {
        ask("Tell me about a challenge you faced.")
        complete("A challenging example.")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .preparedPack)
        XCTAssertEqual(record.packItemID, "B01")
    }

    func testPackMissMatrixFallbackRecordsMatrixFallbackSource() throws {
        ask("Tell me about a time when you had to deal with a critical system issue that affected inventory operations.")
        complete("Verified matrix answer.")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .matrixFallback)
        XCTAssertNil(record.packItemID)
    }

    /// P0 truth safety: a personal-history PACK_MISS with no usable verified example still
    /// records as `matrixFallback` — no new session record is ever archived as `aiReferenceUnverified`.
    func testPackMissWithoutVerifiedExampleRecordsMatrixFallbackSource() throws {
        ask("Tell me about a time you painted a fence purple during an unexpected hailstorm.")
        complete("A grounded, gap-safe answer.")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .matrixFallback)
        XCTAssertNil(record.packItemID)
    }

    func testNoActivePackLegacyReplyRecordsLegacyOrGeneralSource() throws {
        try packs.deactivate()
        ask("What ERP systems have you used?")
        complete("Legacy answer.")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .legacyOrGeneral)
    }

    func testRecapRecordsRecapSource() throws {
        coordinator.transcript.commit("Some earlier remark.", speaker: .them)
        coordinator.requestSuggestion(mode: .recap)
        complete("Quick recap.")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .recap)
        XCTAssertEqual(record.mode, .recap)
    }

    func testFollowUpHotkeyRecordsFollowUpSource() throws {
        coordinator.transcript.commit("Some earlier remark.", speaker: .them)
        coordinator.requestSuggestion(mode: .followUp)
        complete("A smart follow-up question?")
        let record = try XCTUnwrap(coordinator.debugSessionSuggestions.last)
        XCTAssertEqual(record.source, .followUp)
        XCTAssertEqual(record.mode, .followUp)
    }

    func testRealtimeFailureRecordsZeroSuggestions() {
        ask("What ERP systems have you used?")
        coordinator.debugSimulateSuggestionError("transport failed")
        XCTAssertEqual(coordinator.debugSessionSuggestions.count, 0)
        XCTAssertFalse(coordinator.debugHasPendingSuggestionProvenance)
    }

    func testRetrySuccessRecordsExactlyOne() {
        ask("What ERP systems have you used?")
        coordinator.debugSimulateSuggestionError("transport failed")
        ask("What ERP systems have you used?")
        complete("Retried answer.")
        XCTAssertEqual(coordinator.debugSessionSuggestions.count, 1)
        XCTAssertEqual(coordinator.debugSessionSuggestions[0].answer, "Retried answer.")
    }

    func testEmptyCompletionRecordsZeroSuggestions() {
        ask("What ERP systems have you used?")
        coordinator.debugSimulateSuggestionDelta("")
        coordinator.debugSimulateSuggestionDone()
        XCTAssertEqual(coordinator.debugSessionSuggestions.count, 0)
    }

    // MARK: - Stop archives session

    func testStopArchivesSnapshotAndSuggestionsIntoSessionStore() async throws {
        ask("What ERP systems have you used? What about SAP?")
        complete("Pronto and Excel; no direct SAP.")
        await coordinator.stop()

        let saved = try XCTUnwrap(coordinator.sessions.sessions.first)
        XCTAssertEqual(saved.interviewSnapshot?.company, "Example Rail")
        XCTAssertEqual(saved.suggestions.count, 1)
        XCTAssertEqual(saved.suggestions[0].source, .preparedPack)
    }

    /// Phase 5.1 §1: the injected `SessionStore` — not the real
    /// `~/Library/Application Support/Stealth/sessions/` History path — receives the archived
    /// record, and the file lands only under this test's own temp directory.
    func testStopWritesOnlyToTheInjectedIsolatedSessionStoreDirectory() async throws {
        ask("What ERP systems have you used? What about SAP?")
        complete("Pronto and Excel; no direct SAP.")
        await coordinator.stop()

        let sessionsDir = directory.appendingPathComponent("sessions")
        let files = try FileManager.default.contentsOfDirectory(at: sessionsDir, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.filter { $0.pathExtension == "json" }.count, 1, "the record was written under the isolated temp directory")

        // A separate SessionStore over the same temp directory reloads it from disk — proving
        // the write did not depend on, or fall back to, any production SessionStore instance.
        let reloaded = SessionStore(baseDirectory: sessionsDir)
        XCTAssertEqual(reloaded.sessions.count, 1)
        XCTAssertEqual(reloaded.sessions.first?.suggestions.first?.source, .preparedPack)
    }

    // MARK: - Phase 5.1 §2: fresh-startup-failure cleanup

    func testFailedFreshStartupThenNewPackYieldsCorrectSnapshotNotStalePackA() throws {
        XCTAssertEqual(coordinator.debugSessionInterviewSnapshot?.company, "Example Rail", "Pack A snapshot from setUp")

        coordinator.debugSimulateFreshStartupFailure()
        XCTAssertNil(coordinator.debugSessionInterviewSnapshot, "abandoned fresh session leaves no stale snapshot")
        XCTAssertFalse(coordinator.isRunning)

        let secondSource = InterviewPackRetrievalFixture.markdown.replacingOccurrences(
            of: "# Example Rail - Warehouse Manager TFLE", with: "# Example Port - Supply Manager"
        )
        let secondURL = directory.appendingPathComponent("pack-b.md")
        try Data(secondSource.utf8).write(to: secondURL)
        try packs.importMarkdown(url: secondURL)
        let packB = try XCTUnwrap(packs.packs.first { $0.sourceFileName == "pack-b.md" })
        try packs.activate(packID: packB.id)

        coordinator.isRunning = true
        coordinator.debugBeginSession()
        XCTAssertEqual(coordinator.debugSessionInterviewSnapshot?.company, "Example Port", "fresh Start after the failed one snapshots the now-active Pack B, not stale Pack A")
    }

    func testFailedFreshStartupProducesNoSessionRecord() async throws {
        coordinator.debugSimulateFreshStartupFailure()
        coordinator.isRunning = true // simulate the user being told to retry; nothing else was saved
        await coordinator.stop()
        XCTAssertTrue(coordinator.sessions.sessions.isEmpty, "an abandoned fresh session must never reach History")
    }

    func testNormalSuccessfulSessionSnapshotUnchangedForDuration() {
        let snapshotAtStart = coordinator.debugSessionInterviewSnapshot
        ask("What ERP systems have you used? What about SAP?")
        complete("Pronto and Excel; no direct SAP.")
        XCTAssertEqual(coordinator.debugSessionInterviewSnapshot, snapshotAtStart, "one fixed snapshot for the whole session, not recomputed per Reply")
    }
}

/// Phase 5.1 §3: the archival source labels are a safety surface (`AI REFERENCE — UNVERIFIED`
/// must stay visibly distinct) — simple, direct, no SwiftUI rendering involved.
final class SessionSuggestionSourceLabelTests: XCTestCase {
    func testLabelsMatchApprovedHistoryWording() {
        XCTAssertEqual(SessionSuggestionSource.preparedPack.label, "Prepared Pack")
        XCTAssertEqual(SessionSuggestionSource.matrixFallback.label, "Verified Matrix")
        XCTAssertEqual(SessionSuggestionSource.aiReferenceUnverified.label, "AI REFERENCE — UNVERIFIED")
        XCTAssertEqual(SessionSuggestionSource.legacyOrGeneral.label, "Legacy / General")
        XCTAssertEqual(SessionSuggestionSource.recap.label, "Recap")
        XCTAssertEqual(SessionSuggestionSource.followUp.label, "Follow-up")
    }

    func testReplySourceMapsToArchivalSourceWithoutLosingUnverifiedBadge() {
        XCTAssertEqual(SessionSuggestionSource(replySource: .preparedPack), .preparedPack)
        XCTAssertEqual(SessionSuggestionSource(replySource: .matrixFallback), .matrixFallback)
        XCTAssertEqual(SessionSuggestionSource(replySource: .aiReferenceUnverified), .aiReferenceUnverified)
        XCTAssertEqual(SessionSuggestionSource(replySource: .none), .legacyOrGeneral)
    }
}
