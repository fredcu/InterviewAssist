import XCTest
@testable import Stealth

/// Paste must work from a cold launch — no Start, no audio capture, no permission prompt — and its
/// history must stay recoverable. The coordinator's seams supply the Keychain answer, a stand-in for
/// the service warm-up (never run for real here), and the history directory. Nothing here touches
/// the user's Keychain, the network, or an audio device: with the warm-up stubbed out the real
/// `Translator`/`ReplySuggester` hold no API key, so they fail locally instead of calling OpenAI.
@MainActor
final class AppCoordinatorPasteTests: XCTestCase {
    /// Counts how often a seam was called, so "prepared once" is observable.
    private final class Counter { var count = 0 }

    private let question = "Tell me about your UAT work at Culligan."
    private let followUp = "What was the result of that?"

    private func tempDir() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("paste-history-\(UUID().uuidString)")
    }

    private func makeCoordinator(
        directory: URL,
        key: KeychainAvailability = .available,
        keyChecks: Counter? = nil,
        preparations: Counter? = nil,
        suggest: AppCoordinator.SuggestProvider? = nil
    ) -> AppCoordinator {
        AppCoordinator(
            history: HistoryLog(directory: directory),
            keyStateProvider: {
                keyChecks?.count += 1
                return key
            },
            servicePreparer: { preparations?.count += 1 },
            suggestProvider: suggest
        )
    }

    private func historyFiles(in directory: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func events(in file: URL) throws -> [[String: Any]] {
        try String(contentsOf: file, encoding: .utf8)
            .split(separator: "\n")
            .map { try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
    }

    /// Translation and reply results land a moment after `submitText` returns.
    private func waitFor(_ what: String, condition: () throws -> Bool) async throws {
        for _ in 0..<150 {
            if try condition() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("timed out waiting for \(what)")
    }

    /// Polls until `condition` holds, then returns; a timeout is left to the caller's assertions so a
    /// wedged run still reaches them instead of hanging the suite.
    private func waitUpTo(_ seconds: Double, until condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    /// Holds one preparation until the test releases it, so a key change can land mid-preparation.
    @MainActor
    private final class Gate {
        private var opened = false
        private var waiting: CheckedContinuation<Void, Never>?

        func wait() async {
            if opened { return }
            await withCheckedContinuation { waiting = $0 }
        }

        func open() {
            opened = true
            waiting?.resume()
            waiting = nil
        }
    }

    func testPasteCommitsExactlyOneThemLineWithoutListening() async throws {
        let coordinator = makeCoordinator(directory: tempDir())

        let accepted = await coordinator.submitText(question)

        XCTAssertTrue(accepted)
        XCTAssertEqual(coordinator.transcript.lines.count, 1)
        XCTAssertEqual(coordinator.transcript.lines.first?.speaker, .them)
        XCTAssertEqual(coordinator.transcript.lines.first?.content, question)
        XCTAssertFalse(coordinator.isRunning, "Paste must not change the listening lifecycle")
        XCTAssertFalse(coordinator.systemAudio.isCapturing, "Paste must not start system-audio capture")
        XCTAssertFalse(coordinator.mic.isCapturing, "Paste must not start the microphone")
    }

    func testBlankPasteCreatesNoLineNoHistoryAndNoKeychainProbe() async throws {
        let directory = tempDir()
        let keyChecks = Counter()
        let preparations = Counter()
        let coordinator = makeCoordinator(directory: directory, keyChecks: keyChecks, preparations: preparations)

        let accepted = await coordinator.submitText("  \n\t ")

        XCTAssertFalse(accepted)
        XCTAssertTrue(coordinator.transcript.lines.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path), "no history session for blank input")
        XCTAssertEqual(keyChecks.count, 0, "blank input must not even probe the Keychain")
        XCTAssertEqual(preparations.count, 0)
    }

    func testPasteWithoutAKeyIsRefusedHonestlyAndLeavesNoLine() async throws {
        let directory = tempDir()
        let preparations = Counter()
        let coordinator = makeCoordinator(directory: directory, key: .missing, preparations: preparations)

        let accepted = await coordinator.submitText(question)

        XCTAssertFalse(accepted, "the caller keeps the text when nothing was accepted")
        XCTAssertTrue(coordinator.transcript.lines.isEmpty, "no half-processed line without a translation")
        XCTAssertEqual(coordinator.statusMessage, KeychainAvailability.missing.userMessage)
        XCTAssertEqual(preparations.count, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testSecondPasteReusesThePreparedServices() async throws {
        let directory = tempDir()
        let preparations = Counter()
        let coordinator = makeCoordinator(directory: directory, preparations: preparations)

        _ = await coordinator.submitText(question)
        _ = await coordinator.submitText(followUp)

        XCTAssertEqual(preparations.count, 1, "a second Paste must reuse the warm-up, not repeat or race it")
        XCTAssertEqual(coordinator.transcript.lines.map(\.content), [question, followUp])
        XCTAssertFalse(coordinator.isRunning)
    }

    func testKeyChangeInvalidatesPreparedServicesSoTheNextPastePreparesAgain() async throws {
        let directory = tempDir()
        let preparations = Counter()
        let coordinator = makeCoordinator(directory: directory, preparations: preparations)

        _ = await coordinator.submitText(question)
        XCTAssertEqual(preparations.count, 1)

        // What Settings > Save Key does after a successful Keychain write (Clear does the same).
        coordinator.invalidatePreparedServices()

        _ = await coordinator.submitText(followUp)

        XCTAssertEqual(preparations.count, 2, "a replacement key must be loaded by the next Paste")
        XCTAssertEqual(coordinator.transcript.lines.map(\.content), [question, followUp])
        XCTAssertFalse(coordinator.isRunning, "re-preparing must not start audio capture")
        XCTAssertFalse(coordinator.systemAudio.isCapturing)
        XCTAssertFalse(coordinator.mic.isCapturing)
    }

    /// A key change can land while a preparation is still running; a Paste started after it must not
    /// wait on that older work, which loaded the previous key.
    func testPasteAfterAKeyChangeDoesNotJoinAStalePreparation() async throws {
        let directory = tempDir()
        let preparations = Counter()
        let gate = Gate()
        let coordinator = AppCoordinator(
            history: HistoryLog(directory: directory),
            keyStateProvider: { .available },
            servicePreparer: {
                preparations.count += 1
                if preparations.count == 1 { await gate.wait() }  // hold the first preparation
            }
        )

        let firstSend = Task { await coordinator.submitText(question) }
        try await waitFor("the first preparation to start") { preparations.count == 1 }

        // Settings > Save Key while that preparation is still running.
        coordinator.invalidatePreparedServices()

        let secondSend = Task { await coordinator.submitText(followUp) }
        // The post-change Paste has to start its own preparation, not join the held one.
        try await waitUpTo(2) { preparations.count == 2 }
        gate.open()

        let secondAccepted = await secondSend.value
        let firstAccepted = await firstSend.value
        XCTAssertEqual(preparations.count, 2,
                       "a Paste after the key change must prepare again, not join the stale preparation")
        XCTAssertTrue(secondAccepted)
        XCTAssertTrue(firstAccepted)
        XCTAssertEqual(Set(coordinator.transcript.lines.map(\.content)), [question, followUp])
        XCTAssertFalse(coordinator.isRunning)
        XCTAssertFalse(coordinator.systemAudio.isCapturing)
        XCTAssertFalse(coordinator.mic.isCapturing)
    }

    func testPasteOnlyHistoryKeepsItsLinesAndLateResultsInOnePasteSession() async throws {
        let directory = tempDir()
        let coordinator = makeCoordinator(directory: directory)

        _ = await coordinator.submitText(question)
        _ = await coordinator.submitText(followUp)
        let lineIDs = coordinator.transcript.lines.map { $0.id.uuidString }

        try await waitFor("both pasted lines to be translated") {
            guard let file = try historyFiles(in: directory).first else { return false }
            let events = try self.events(in: file)
            return events.filter { $0["type"] as? String == "zh" }.count == lineIDs.count
        }

        let files = try historyFiles(in: directory)
        XCTAssertEqual(files.count, 1, "one Paste session file for the run, not one file per submission")
        let events = try events(in: files[0])
        XCTAssertEqual(events.first?["type"] as? String, "session")
        XCTAssertEqual(events.first?["mode"] as? String, "Paste")
        let lines = events.filter { $0["type"] as? String == "line" }
        XCTAssertEqual(lines.compactMap { $0["id"] as? String }, lineIDs)
        XCTAssertEqual(lines.compactMap { $0["speaker"] as? String }, ["Them", "Them"])
        XCTAssertEqual(lines.compactMap { $0["text"] as? String }, [question, followUp])
        XCTAssertEqual(events.filter { $0["type"] as? String == "zh" }.compactMap { $0["id"] as? String }.sorted(),
                       lineIDs.sorted(), "every result must carry the id of the line it belongs to")
        // A reply either records its own outcome or is superseded by the newer pasted line; either
        // way it must stay in this file and name one of the pasted lines.
        for event in events where (event["type"] as? String)?.hasPrefix("reply") == true
            || event["type"] as? String == "skip" {
            XCTAssertTrue([question, followUp].contains(event["q"] as? String ?? ""), "\(event)")
        }
    }

    func testPasteDuringAnOpenSessionJoinsThatSession() async throws {
        let directory = tempDir()
        let coordinator = makeCoordinator(directory: directory)
        // Stands in for an open audio session: Start itself cannot run without an audio device.
        coordinator.history.beginSession(mode: "Standard")

        _ = await coordinator.submitText(question)

        try await waitFor("the pasted line to be translated") {
            guard let file = try historyFiles(in: directory).first else { return false }
            return try self.events(in: file).contains { $0["type"] as? String == "zh" }
        }
        let files = try historyFiles(in: directory)
        XCTAssertEqual(files.count, 1, "a paste while a session is open must not open a Paste session")
        let events = try events(in: files[0])
        XCTAssertEqual(events.first?["mode"] as? String, "Standard")
        XCTAssertEqual(events.filter { $0["type"] as? String == "line" }.count, 1)
    }

    // MARK: - Regenerate

    /// Regenerate asks for a second answer to the newest Them line. The only visible effect is a new
    /// card: the line is not submitted again, the transcript is untouched, and history gains a `reply`
    /// for that same line instead of a second `line`.
    func testRegenerateAddsASecondCardForTheSameLineWithoutANewLineEvent() async throws {
        let directory = tempDir()
        let calls = Counter()
        let coordinator = makeCoordinator(directory: directory, suggest: { _, _, _, _ in
            calls.count += 1
            return .reply("Answer \(calls.count)")
        })

        _ = await coordinator.submitText(question)
        try await waitFor("the first suggestion") { !coordinator.replies.cards.isEmpty }
        let lineID = try XCTUnwrap(coordinator.transcript.lines.last?.id)

        XCTAssertTrue(coordinator.canRegenerateReply)
        coordinator.regenerateReply()
        try await waitFor("the second suggestion") { coordinator.replies.cards.count == 2 }

        XCTAssertEqual(calls.count, 2)
        XCTAssertEqual(coordinator.replies.cards.map(\.lineID), [lineID, lineID],
                       "both cards answer the same line")
        XCTAssertEqual(coordinator.replies.cards.first?.english, "Answer 2", "the new card is on top")
        XCTAssertEqual(coordinator.transcript.lines.count, 1, "regenerate never re-submits or adds a line")
        XCTAssertEqual(coordinator.transcript.lines.first?.content, question)
        XCTAssertFalse(coordinator.replies.isThinking)

        try await waitFor("both replies to be recorded") {
            guard let file = try self.historyFiles(in: directory).first else { return false }
            return try self.events(in: file).filter { $0["type"] as? String == "reply" }.count == 2
        }
        let events = try events(in: try XCTUnwrap(historyFiles(in: directory).first))
        XCTAssertEqual(events.first?["type"] as? String, "session")
        XCTAssertEqual(events.filter { $0["type"] as? String == "line" }.count, 1,
                       "one line event for the one line, however many answers it got")
        XCTAssertEqual(events.filter { $0["type"] as? String == "reply" }.compactMap { $0["q"] as? String },
                       [question, question])
    }

    /// Stop cancels the request in flight, so an answer that arrives afterwards must not appear —
    /// the same guard the audio path relies on.
    func testAnswerArrivingAfterStopIsDropped() async throws {
        let directory = tempDir()
        let gate = Gate()
        let calls = Counter()
        let coordinator = makeCoordinator(directory: directory, suggest: { _, _, _, _ in
            calls.count += 1
            await gate.wait()
            return .reply("Answer \(calls.count)")
        })

        _ = await coordinator.submitText(question)
        try await waitFor("the request to reach the model") { calls.count == 1 }
        XCTAssertTrue(coordinator.replies.isThinking)

        await coordinator.stop()   // the same cancel path the Stop button uses
        gate.open()
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertTrue(coordinator.replies.cards.isEmpty, "a late answer must not appear after Stop")
        XCTAssertFalse(coordinator.replies.isThinking)
    }

    /// No line, a line under the word floor, or no key: Regenerate sends nothing and changes nothing.
    func testRegenerateWithNothingToAnswerSendsNoRequest() async throws {
        let calls = Counter()
        let coordinator = makeCoordinator(directory: tempDir(), suggest: { _, _, _, _ in
            calls.count += 1
            return .reply("Answer")
        })

        XCTAssertFalse(coordinator.canRegenerateReply)
        coordinator.regenerateReply()

        coordinator.transcript.commit("Yeah right.", speaker: .them)
        XCTAssertFalse(coordinator.canRegenerateReply, "a two-word line is never answered")
        coordinator.regenerateReply()

        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(calls.count, 0)
        XCTAssertTrue(coordinator.replies.cards.isEmpty)
    }

    func testRegenerateWithoutAKeySendsNoRequest() async throws {
        let calls = Counter()
        let coordinator = makeCoordinator(directory: tempDir(), key: .missing, suggest: { _, _, _, _ in
            calls.count += 1
            return .reply("Answer")
        })
        coordinator.transcript.commit(question, speaker: .them)
        await coordinator.refreshKeyStateAsync()

        XCTAssertFalse(coordinator.canRegenerateReply)
        coordinator.regenerateReply()

        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(calls.count, 0)
        XCTAssertTrue(coordinator.replies.cards.isEmpty)
    }

    /// Phone mode has one microphone for both sides, so the newest line is re-asked whatever it is
    /// labelled, and the request still goes out in Phone terms.
    func testPhoneModeRegeneratesTheNewestLineWhicheverSideItIs() async throws {
        final class Seen {
            var last = ""
            var phone = false
        }
        let seen = Seen()
        let coordinator = makeCoordinator(directory: tempDir(), suggest: { lines, _, phone, _ in
            seen.last = lines.last?.content ?? ""
            seen.phone = phone
            return .reply("Answer")
        })
        coordinator.setAudioMode(.phone)
        coordinator.transcript.commit("Tell me about your UAT work.", speaker: .them)
        coordinator.transcript.commit("I ran the UAT for the WMS rollout.", speaker: .you)
        await coordinator.refreshKeyStateAsync()

        coordinator.regenerateReply()
        try await waitFor("the phone-mode request") { !seen.last.isEmpty }

        XCTAssertEqual(seen.last, "I ran the UAT for the WMS rollout.", "the newest line is the one re-asked")
        XCTAssertTrue(seen.phone)
    }
}
