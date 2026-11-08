import Foundation

/// Replays one fixture through the production filtering, prompt-assembly and parsing logic without
/// touching the network, the Keychain, the app data folder or the debug log.
///
/// The orchestration below mirrors `AppCoordinator.updateReply` (AppCoordinator.swift:211-227) and
/// `ReplySuggester.suggest` (ReplySuggester.swift:23-40); those call sites cannot be reused because
/// they own the side effects the plan forbids. Everything they delegate to *is* reused:
/// `ReplySuggester.isLongEnough` / `isChinese` / `transcriptPrompt` / `parse`, `TranscriptStore.commit`,
/// `ReplyStore.add` and every `Config` constant.
@MainActor
final class CaseRun {
    private let fixture: Fixture
    private let store: SecureStore
    private let clock: VirtualClock

    private let transcript = TranscriptStore()
    private let replies = ReplyStore()

    private var lineByRef: [String: TranscriptLine] = [:]
    private var refByLineID: [UUID: String] = [:]
    private var cardRefs: [UUID: String] = [:]
    private var replyCardsAdded = 0
    private var pending: RequestTrace?

    private var terminal: TerminalState = .planned
    private var terminalSeq: Int?
    private var terminalAtMs: Int?
    private var terminalDetail: String?
    private var subReason: String?
    private var filter: FilterEvidence?
    private var requests: [RequestTrace] = []
    private var events: [TraceEvent] = []
    private var cardsBefore: [String] = []
    private var cardsAfter: [String] = []
    private var replyText: String?
    private var replyLength: LengthCounts?
    private var privacyFindings: [String] = []
    private var lateResponses = 0
    private var responseSnapshots = 0
    /// No API call happens, so no usage block can ever be recorded; kept explicit for the report.
    private let usageRecorded = false
    private var checks: [String: Bool] = [:]

    init(fixture: Fixture, store: SecureStore, clock: VirtualClock) {
        self.fixture = fixture
        self.store = store
        self.clock = clock
    }

    // MARK: - Entry point

    func run() throws -> CaseResult {
        clock.beginCase()
        try seedTranscript()
        try seedCards()
        cardsBefore = replies.cards.map { cardRefs[$0.id] ?? "unknown" }

        for step in fixture.script {
            try clock.advance(to: step.atMs)
            switch step.kind {
            case "commit_line": try commit(step)
            case "deliver_response": try deliver(step)
            default: throw HarnessError.fatal("unknown script step kind '\(step.kind)' in \(fixture.caseId)")
            }
        }

        cardsAfter = replies.cards.map { cardRefs[$0.id] ?? "unknown" }
        if terminal == .planned {
            // Closed without a verifiable terminal state: never guessed as filtered/timeout/success.
            terminal = .missing
            terminalDetail = "closed without a verifiable terminal state"
        }
        checks["no_request_after_filter_decision"] = !(filter?.isLongEnough == false && !requests.isEmpty)
        checks["expected_request_count"] = requests.count == fixture.expect.requests
        checks["expected_filtered_flag"] = (terminal == .filtered) == fixture.expect.filtered
        checks["every_request_locked_once"] = requests.allSatisfy { $0.terminal != nil }
        checks["window_within_limit"] = requests.allSatisfy { $0.windowRefs.count <= Config.replyContextLines }
        checks["cards_within_limit"] = requests.allSatisfy { $0.cardsIncluded.count <= Config.replyKeepCount }

        return CaseResult(
            fixture: fixture,
            terminal: terminal,
            terminalSeq: terminalSeq,
            terminalAtMs: terminalAtMs,
            terminalDetail: terminalDetail,
            subReason: subReason,
            filter: filter,
            cardsBefore: cardsBefore,
            cardsAfter: cardsAfter,
            requests: requests,
            events: events,
            replyText: replyText,
            replyLength: replyLength,
            privacyFindings: privacyFindings,
            lateResponses: lateResponses,
            usageRecorded: false,
            responseSnapshots: responseSnapshots,
            assertions: try evaluateAssertions(),
            checks: checks)
    }

    // MARK: - Freezing the starting state

    /// Lines that no script step commits are placed in the transcript before the replayed window
    /// opens. Their own reply round happened earlier, which is how a case can carry a previous card
    /// without inventing an extra request; the seeding is recorded so a reviewer can tell it apart
    /// from the replayed steps.
    private func seedTranscript() throws {
        for line in fixture.lines where fixture.seededLineRefs.contains(line.ref) {
            guard let speaker = Speaker(rawValue: line.speaker) else {
                throw HarnessError.fatal("unknown speaker '\(line.speaker)' in \(fixture.caseId)")
            }
            let now = Date(timeIntervalSince1970: Double(line.atMs) / 1000)
            guard let committed = transcript.commit(line.text, speaker: speaker, now: now) else {
                throw HarnessError.fatal("seeded line \(line.ref) is blank after trimming")
            }
            lineByRef[line.ref] = committed
            refByLineID[committed.id] = line.ref
            record(kind: "line_seeded", requestId: nil,
                   detail: "ref=\(line.ref) speaker=\(line.speaker) (seeded before the replayed window; reply path not run)")
        }
    }

    /// `prior_cards` are declared newest-first; replaying them oldest-first through the real
    /// `ReplyStore.add` reproduces the newest-first cap the coordinator relies on.
    private func seedCards() throws {
        for card in fixture.priorCards.reversed() {
            let lineID = lineByRef[card.lineRef]?.id ?? UUID()
            let id = replies.add(question: card.question, english: card.english, lineID: lineID)
            cardRefs[id] = card.ref
            record(kind: "card_seeded", requestId: nil,
                   detail: "ref=\(card.ref) line_ref=\(card.lineRef) line_in_transcript=\(lineByRef[card.lineRef] != nil)")
        }
    }

    // MARK: - Replayed lines

    /// Mirrors `AppCoordinator.updateReply`: Standard-mode You lines cancel the in-flight request and
    /// never trigger one; short lines return before any cancellation; a newer qualifying line
    /// supersedes the in-flight request.
    private func commit(_ step: Fixture.Step) throws {
        guard let ref = step.lineRef else {
            throw HarnessError.fatal("commit_line step without line_ref in \(fixture.caseId)")
        }
        guard let definition = fixture.lines.first(where: { $0.ref == ref }) else {
            throw HarnessError.fatal("commit_line references unknown line \(ref) in \(fixture.caseId)")
        }
        guard let speaker = Speaker(rawValue: definition.speaker) else {
            throw HarnessError.fatal("unknown speaker '\(definition.speaker)' in \(fixture.caseId)")
        }
        let now = Date(timeIntervalSince1970: Double(definition.atMs) / 1000)
        guard let line = transcript.commit(definition.text, speaker: speaker, now: now) else {
            record(kind: "commit_rejected_blank", requestId: nil,
                   detail: "ref=\(ref): TranscriptStore.commit returned nil (blank after trimming)")
            return
        }
        lineByRef[ref] = line
        refByLineID[line.id] = ref
        record(kind: "line_committed", requestId: nil, detail: "ref=\(ref) speaker=\(definition.speaker)")

        // AppCoordinator.swift:213-216 — a Standard-mode You line means Fred is already answering.
        if !fixture.phone && speaker == .you {
            record(kind: "reply_path_skipped", requestId: nil,
                   detail: "Standard-mode You line: cancel the in-flight request, trigger nothing")
            cancelInFlight(reason: "you-line-standard-mode")
            return
        }

        // AppCoordinator.swift:217 — the length gate comes *before* the cancel, so a filtered line
        // leaves an in-flight request alone.
        let detection = FilterEvidence.detect(line.content)
        filter = detection
        guard detection.isLongEnough else {
            settle(.filtered, request: nil,
                   detail: "ReplySuggester.isLongEnough=false (branch=\(detection.branch)); no request is issued and any in-flight request is left alone")
            return
        }

        // AppCoordinator.swift:219 — the newest request wins.
        cancelInFlight(reason: "superseded-by-newer-line")
        try issueRequest(trigger: line, ref: ref, atMs: definition.atMs)
    }

    private func cancelInFlight(reason: String) {
        guard let inflight = pending, inflight.terminal == nil else { return }
        pending = nil
        inflight.subReason = reason
        record(kind: "request_cancelled", requestId: inflight.requestId, detail: "reason=\(reason)")
        settle(.cancelled, request: inflight, detail: "in-flight request cancelled: \(reason)")
    }



    // MARK: - Requests (assembled, never sent)

    private func issueRequest(trigger: TranscriptLine, ref: String, atMs: Int) throws {
        // AppCoordinator.swift:221-223 — last 8 lines, cards newest-first, first card per line wins.
        let context = Array(transcript.lines.suffix(Config.replyContextLines))
        let answers = Dictionary(
            replies.cards.map { ($0.lineID, $0.english) }, uniquingKeysWith: { first, _ in first })
        let user = ReplySuggester.transcriptPrompt(lines: context, answers: answers, phone: fixture.phone)
        // ReplySuggester.swift:28-29
        let system = Config.replyInstructions + "\n\n# Fred's profile\n" + fixture.profile.text

        let promptFindings = PrivacyScanner.scan(
            system + "\n" + user, forbiddenTerms: fixture.privacy.forbiddenTerms)
        guard promptFindings.isEmpty else {
            privacyFindings = promptFindings
            settle(.redacted, request: nil,
                   detail: "request material failed the pre-write privacy check (\(promptFindings.joined(separator: ","))); no request snapshot written")
            return
        }

        let body = RequestSnapshot.body(system: system, user: user)
        let bodyJSON = try RequestSnapshot.canonicalJSON(body)
        let trace = RequestTrace(
            requestId: "RQ\(requests.count + 1)", triggerRef: ref, triggerLineID: trigger.id,
            issuedAtSeq: 0, issuedAtMs: atMs)
        let windowIDs = Set(context.map(\.id))
        trace.windowRefs = context.map { refByLineID[$0.id] ?? "seeded-unmapped" }
        trace.cardsConsidered = replies.cards.map { cardRefs[$0.id] ?? "unknown" }
        trace.cardsIncluded = replies.cards
            .filter { windowIDs.contains($0.lineID) }
            .map { cardRefs[$0.id] ?? "unknown" }
        trace.systemSha256 = Hash.sha256(system)
        trace.userSha256 = Hash.sha256(user)
        trace.bodySha256 = Hash.sha256(bodyJSON)

        requests.append(trace)
        pending = trace
        trace.issuedAtSeq = record(
            kind: "request_assembled", requestId: trace.requestId,
            detail: "trigger=\(ref) window=\(trace.windowRefs.count) cards_in_prompt=\(trace.cardsIncluded.count) sent=false")
        try store.write(
            "requests/\(fixture.unitId)-\(trace.requestId).json",
            json: RequestSnapshot.snapshot(
                caseId: fixture.caseId, unitId: fixture.unitId, requestId: trace.requestId,
                trace: trace, phone: fixture.phone, body: body, bodyJSON: bodyJSON, atMs: atMs))
    }

    // MARK: - Scripted responses

    private func deliver(_ step: Fixture.Step) throws {
        guard let requestId = step.requestId, let status = step.status, let body = step.bodyJson else {
            throw HarnessError.fatal("deliver_response step is incomplete in \(fixture.caseId)")
        }
        guard let trace = requests.first(where: { $0.requestId == requestId }) else {
            lateResponses += 1
            record(kind: "response_for_unknown_request", requestId: requestId,
                   detail: "response discarded (status=\(status)); content not persisted", additional: true)
            return
        }
        guard trace.terminal == nil, pending === trace else {
            // Phase 0 plan: everything after the terminal state is an additional event only.
            lateResponses += 1
            record(kind: "response_after_terminal", requestId: requestId,
                   detail: "late response discarded (status=\(status), terminal=\(trace.terminal?.rawValue ?? "none")); content not persisted",
                   additional: true)
            return
        }
        pending = nil

        switch ResponseAcceptance.accept(status: status, body: body) {
        case .rejected(let reason):
            trace.subReason = reason
            subReason = reason
            settle(.failed, request: trace,
                   detail: "response rejected by the acceptance rule (\(reason)); failure metadata keeps the case id and category only, never the body")
        case .content(let raw):
            switch ReplySuggester.parse(raw) {
            case .failed:
                trace.subReason = "model_output_unparseable"
                subReason = trace.subReason
                settle(.failed, request: trace, detail: "ReplySuggester.parse -> failed (empty model output)")
            case .skip:
                // The raw body is scanned before it is persisted, because a SKIP response would
                // otherwise write text that never passed a privacy check (review finding 2).
                let gate = PersistGate.check([raw, body], forbiddenTerms: fixture.privacy.forbiddenTerms)
                guard gate.allowedToPersist else {
                    privacyFindings = gate.findings
                    trace.subReason = "privacy_" + gate.findings.joined(separator: "_")
                    subReason = trace.subReason
                    settle(.redacted, request: trace,
                           detail: "skip response body failed the privacy check (\(gate.findings.joined(separator: ","))); nothing from this response is persisted")
                    return
                }
                settle(.skip, request: trace,
                       detail: "ReplySuggester.parse -> skip; the previously displayed card is kept (ReplyStore untouched)")
                try writeResponse(trace, status: status, body: body, accepted: "skip", content: nil)
            case .reply(let text):
                // Content *and* the raw body are scanned before the card is added, the terminal state
                // is locked or any file is written, so a finding can never leave text on disk.
                let gate = PersistGate.check([text, raw, body], forbiddenTerms: fixture.privacy.forbiddenTerms)
                guard gate.allowedToPersist else {
                    privacyFindings = gate.findings
                    trace.subReason = "privacy_" + gate.findings.joined(separator: "_")
                    subReason = trace.subReason
                    settle(.redacted, request: trace,
                           detail: "reply text or its response body failed the privacy check (\(gate.findings.joined(separator: ","))); the original text is not persisted and stays out of R")
                    return
                }
                replyText = text
                replyLength = LengthCounts.measure(text)
                let question = transcript.lines.first(where: { $0.id == trace.triggerLineID })?.content ?? ""
                let cardID = replies.add(question: question, english: text, lineID: trace.triggerLineID)
                replyCardsAdded += 1
                cardRefs[cardID] = "RC\(replyCardsAdded)"
                trace.contentPersisted = true
                settle(.reply, request: trace,
                       detail: "ReplySuggester.parse -> reply; card added, text and body pass the privacy check, text counts in R")
                try writeResponse(trace, status: status, body: body, accepted: "reply", content: text)
            }
        }
    }

    private func writeResponse(_ trace: RequestTrace, status: Int, body: String, accepted: String, content: String?) throws {
        var out: [String: Any] = [
            "request_id": trace.requestId,
            "case_id": fixture.caseId,
            "unit_id": fixture.unitId,
            "artifact_origin": "simulated",
            "note": "Canned fixture response delivered by the offline harness. It is not a model output.",
            "http_status": status,
            "raw_body": body,
            "raw_body_sha256": Hash.sha256(body),
            "accepted_output": accepted,
            "content_persisted": content != nil,
            "usage": "unknown (no API call)",
        ]
        if let content {
            out["content"] = content
            out["content_sha256"] = Hash.sha256(content)
        }
        try store.write("responses/\(fixture.unitId)-\(trace.requestId).json", json: out)
        responseSnapshots += 1
    }


    // MARK: - Terminal state handling

    /// Locks the single terminal state of the request and of the case in one monotonic step. The
    /// first lock wins; every later terminal event is recorded as an additional event that cannot
    /// reclassify the unit or re-enter a denominator (Phase 0 plan, “各输出状态与分母”).
    ///
    /// Two terminal candidates can never share an instant here: every settle consumes its own serial
    /// sequence, so the plan's cancelled &gt; failed &gt; redacted &gt; skip/reply tie-break cannot be the
    /// deciding rule and is not simulated.
    private func settle(_ state: TerminalState, request: RequestTrace?, detail: String) {
        let alreadyLocked = terminal != .planned
        let seq = clock.nextSequence()
        if let request, request.terminal == nil {
            request.terminal = state
            request.terminalSeq = seq
            request.terminalAtMs = clock.caseMs
        }
        if !alreadyLocked {
            terminal = state
            terminalSeq = seq
            terminalAtMs = clock.caseMs
            terminalDetail = detail
        }
        events.append(TraceEvent(
            seq: seq, atMs: clock.caseMs,
            kind: alreadyLocked ? "terminal_ignored" : "terminal_locked",
            requestId: request?.requestId,
            detail: alreadyLocked
                ? "case terminal already \(terminal.rawValue), so this is an additional event only: \(detail)"
                : "terminal=\(state.rawValue): \(detail)",
            additional: alreadyLocked))
    }

    @discardableResult
    private func record(kind: String, requestId: String?, detail: String, additional: Bool? = nil) -> Int {
        let seq = clock.nextSequence()
        let flagged = additional ?? (terminal != .planned)
        events.append(TraceEvent(
            seq: seq, atMs: clock.caseMs, kind: kind, requestId: requestId,
            detail: detail, additional: flagged))
        return seq
    }


    // MARK: - Lifecycle assertions

    /// Lifecycle cases are scored by explicit assertions, never by content. An unknown assertion id
    /// is an error rather than a silent pass, so a missing check can never count as satisfied.
    private func evaluateAssertions() throws -> [(id: String, text: String, passed: Bool, reason: String)] {
        var results: [(id: String, text: String, passed: Bool, reason: String)] = []
        for assertion in fixture.assertions {
            let outcome = try evaluate(assertion.id)
            results.append((assertion.id, assertion.text, outcome.passed, outcome.reason))
        }
        return results
    }

    private func evaluate(_ id: String) throws -> (passed: Bool, reason: String) {
        func firstEvent(_ kind: String, _ requestId: String? = nil) -> TraceEvent? {
            events.first { $0.kind == kind && (requestId == nil || $0.requestId == requestId) }
        }
        switch id {
        case "L1-A1":
            guard requests.count == 1, let only = requests.first else {
                return (false, "expected exactly one request, saw \(requests.count)")
            }
            let ok = only.windowRefs.count <= Config.replyContextLines && only.windowRefs.contains(only.triggerRef)
            return (ok, "requests=1 window=\(only.windowRefs) trigger=\(only.triggerRef)")
        case "L1-A2":
            let cancelled = firstEvent("request_cancelled", "RQ1")
            let ok = cancelled != nil && (cancelled?.detail.contains("you-line-standard-mode") ?? false)
            return (ok, cancelled.map { "event seq \($0.seq): \($0.detail)" } ?? "no request_cancelled event for RQ1")
        case "L1-A3":
            guard let request = requests.first else { return (false, "no request recorded") }
            guard let terminalSeq = request.terminalSeq else { return (false, "RQ1 has no terminal state") }
            guard let late = firstEvent("response_after_terminal", "RQ1") else {
                return (false, "no response_after_terminal event for RQ1")
            }
            let ok = request.terminal == .cancelled && terminalSeq < late.seq
            return (ok, "RQ1 terminal=\(request.terminal?.rawValue ?? "none") at seq \(terminalSeq), late response at seq \(late.seq)")
        case "L1-A4":
            guard let late = firstEvent("response_after_terminal", "RQ1") else {
                return (false, "no response_after_terminal event for RQ1")
            }
            let persisted = requests.first?.contentPersisted ?? false
            return (!persisted && late.additional,
                    "additional=\(late.additional) content_persisted=\(persisted) snapshots=\(responseSnapshots)")
        case "L1-A5":
            guard let late = firstEvent("response_after_terminal", "RQ1") else {
                return (false, "no response_after_terminal event for RQ1")
            }
            let laterRequest = events.contains { $0.kind == "request_assembled" && $0.seq > late.seq }
            let ok = terminal == .cancelled && requests.count == 1 && !laterRequest
            return (ok, "terminal=\(terminal.rawValue) requests=\(requests.count) later_request=\(laterRequest)")
        case "L1-A6":
            let ok = cardsAfter == cardsBefore && terminal != .reply
            return (ok, "cards_before=\(cardsBefore) cards_after=\(cardsAfter) terminal=\(terminal.rawValue)")
        case "L2-A1":
            guard let first = requests.first else { return (false, "no request recorded") }
            let ok = first.terminal == .failed && first.subReason == "unparseable_body"
                && !first.contentPersisted && responseSnapshots == 0
            return (ok, "RQ1 terminal=\(first.terminal?.rawValue ?? "none") sub_reason=\(first.subReason ?? "none") snapshots=\(responseSnapshots)")
        case "L2-A2":
            let ok = cardsAfter == cardsBefore
            return (ok, "cards_before=\(cardsBefore) cards_after=\(cardsAfter)")
        case "L2-A3":
            guard requests.count == 2 else { return (false, "expected 2 requests, saw \(requests.count)") }
            let firstSeq = requests[0].terminalSeq ?? Int.max
            let ok = requests[0].requestId != requests[1].requestId && requests[1].issuedAtSeq > firstSeq
            return (ok, "RQ1 terminal seq \(firstSeq), RQ2 issued seq \(requests[1].issuedAtSeq)")
        case "L2-A4":
            guard requests.count == 2 else { return (false, "expected 2 requests, saw \(requests.count)") }
            let second = requests[1]
            let ok = second.terminal == .failed && second.subReason == "http_500"
            return (ok, "RQ2 terminal=\(second.terminal?.rawValue ?? "none") sub_reason=\(second.subReason ?? "none")")
        case "L2-A5":
            let ok = requests.count == fixture.expect.requests && requests.allSatisfy { $0.terminal != nil }
            return (ok, "requests=\(requests.count) terminals=\(requests.map { $0.terminal?.rawValue ?? "none" })")
        case "L2-A6":
            let ok = !usageRecorded && responseSnapshots == 0 && !(subReason ?? "").isEmpty
            return (ok, "usage_recorded=\(usageRecorded) response_snapshots=\(responseSnapshots) sub_reason=\(subReason ?? "none")")
        default:
            throw HarnessError.fatal("unknown assertion id '\(id)' in \(fixture.caseId); fix the fixture instead of letting it pass silently")
        }
    }
}

