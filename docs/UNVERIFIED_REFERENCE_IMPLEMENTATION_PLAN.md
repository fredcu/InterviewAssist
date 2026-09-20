# Unverified Reference implementation plan

Status: planning only; implementation requires review of this plan. Stop after this document's planning commit. No Phase 1 work is included.

Product authority: [UNVERIFIED_REFERENCE_DESIGN.md](UNVERIFIED_REFERENCE_DESIGN.md). Source audited at `d730157` on `main`; production baseline `75775e1397282433687207cfac0df22b576ec782`. The intervening changes are documentation only. Paths below are relative to `StealthApp/Sources/Stealth/` unless stated otherwise. Tests live in `StealthApp/Tests/StealthTests/`.

## 1. Source findings and frozen boundaries

- `Stores/AppCoordinator.swift`: Reply snapshots the profile once, retrieves synchronously, builds the Live prompt, and saves pending consumption/retrieval state. Only `systemRealtime.onSuggestionDone` finishes the suggestion, commits the marker/context, and updates listening status. Errors clear pending state without consuming the question. A question can arrive while a previous reply is streaming.
- `Realtime/RealtimeClient.swift`: one `pendingRequestID` and response ID per client; metadata correlation rejects unrelated completions. Only completed responses containing non-whitespace deltas call success. Connection timeout is 15 seconds; answer timeout is 30 seconds; reconnect is bounded to five attempts. Do not add Reference traffic, callbacks, or state here.
- `Knowledge/KnowledgeRetriever.swift`: grouped behavioural/personal fallback and profile augmentation can produce nonempty IDs without a precise match. Precise and grouped follow-up returns are separate early exits. `hasPreciseCandidate` already exists, but is not returned. Profile boosts affect ranking after candidacy. Force-included regular items can count as precise; generic profile content can also count as a candidate. IDs alone cannot recover these distinctions.
- `Knowledge/KnowledgeItem.swift`: `RetrievedKnowledge` is in-memory, not Codable. `QuestionRoute` is not Codable. `PreviousRetrievalContext` must stay unchanged. Add Reference-only metadata rather than serializing or redesigning the router.
- `Interview/PromptBuilder.swift`: Live boundaries override evidence; grouped candidates remain separate stories; previous answer and role context are not evidence. Its bytes and policies remain unchanged.
- `Knowledge/EditableMatrixDocument.swift` and `MatrixCompiler.swift`: Matrix schema 1 has runtime metadata and typed facts. The compiler trims text, preserves order, validates IDs/priority/duplicates, and builds schema-1 runtime knowledge. It does not establish truth.
- `Knowledge/MatrixPersistence.swift`: stages two files, replaces knowledge first, then Matrix; rollback uses `try?`, and no restart journal exists. Its all-or-nothing comment exceeds its guarantee if rollback itself fails or the process dies between writes.
- `Knowledge/MatrixStore.swift`: one editable Matrix with potentially dirty deletions and an unsaved fact draft. `generate()` persists before `KnowledgeStore.reload`, which can throw. Promotion must not discard a draft or silently persist unrelated edits.
- `Knowledge/KnowledgeStore.swift`: reload validates before swapping memory; local runtime data wins at startup. Pair recovery must therefore happen before reading local runtime data.
- `KnowledgeManager/KnowledgeManagerView.swift`: one verified-facts split view, search, editor, and delete confirmation. `StealthApp.swift` lazily creates and retains one MatrixStore/window. Reuse that owner.
- `InterviewProfile/InterviewProfileStore.swift`: profile changes persist before publish; `runtimeSnapshot()` excludes full JD. `InterviewProfile.swift` uses 120/160/160-character name/company/role limits. References never enter Focus/Support choices.
- `Overlay/OverlayView.swift`: independently observes transcript/suggestion and copies only the Live answer. Add an independently observed Reference status child; do not modify SuggestionStore.
- Existing tests include coordinator production-callback retry tests, Realtime lifecycle tests, Matrix compile/persistence/store tests, profile and retrieval tests. Read-only Luna Max inventory found 229 test methods across 17 XCTestCase classes, no XCUITest target, and confirmed generated scheme `Stealth` via `xcodebuild -list`; no tests/builds were run for this plan. Existing synthetic coordinator done helpers sometimes succeed with empty text: preserve those legacy marker tests, but test Reference generation through real Realtime event handling and an explicit nonempty guard.

Frozen: QuestionAssembler, QuestionRouter, Live PromptBuilder, retrieval scoring/ordering/thresholds/fallbacks/domain guards, previous-context rules, consumed markers, response correlation, all Live timeouts/reconnect/Retry/audio behavior. No embeddings, extra classifier, topic-to-story mappings, new packages, or unverified runtime inputs.

## 2. Eligibility and representation-only retrieval metadata

Add `RetrievalProvenance: Equatable, Sendable` in `KnowledgeItem.swift`, with `origin: RetrievalOrigin`, `hasPreciseVerifiedMatch: Bool`, and `hasExplicitBoundaryTrigger: Bool`. Origins: `unknown`, `selected`, `groupedBehaviouralFallback`, `groupedPersonalFallback`, `profileFallback`, `reusedPrevious`. Add `provenance` to RetrievedKnowledge with default `.unknown` (both flags false) to preserve source compatibility. No Codable/runtime JSON/schema change.

Instrument existing return sites, without changing the conditions that reach them:

1. Both successful prior-context return paths: `reusedPrevious`. Set explicit-trigger false; precision false is sufficient because reuse has its own eligibility rule.
2. Both grouped fallback paths, even with an empty pool: respective grouped origin; both flags false.
3. No-candidate profile/core/augmented fallback: `profileFallback`, both flags false, including missing core returning empty.
4. Final selection: `selected`; trigger flag is existing `!forceIncludedIDs.isEmpty`. Precision is true only when a regular item actually included in `finalItems`, excluding `profileFallbackItemID`, satisfies the existing `isPreciseMatch(scored:)` and has nonempty evidence or outcomes. Calculate after selection; never feed the metadata back into scoring, sorting or fallback selection. Reuse the existing predicate; do not duplicate its logic in the evaluator.
5. Boundary flag reflects an actual trigger, not the presence of incidental boundary text on otherwise verified items. All retrieved boundary text still constrains generation. `.empty` used outside retrieval remains unknown.

`ReferenceEligibilityEvaluator.evaluate(question:route:retrieved:knowledgeAvailable:) -> ReferenceEligibility?` is pure and runs only for Reply. Use this exact ordered policy:

| Order | Condition | Result |
|---|---|---|
| 1 | Knowledge unavailable, empty question, unknown provenance, or Reference input bounds cannot be met without dropping a boundary | No generation |
| 2 | `route.primary == .gapBridge`, secondary contains `.gapBridge`, or explicit boundary trigger | No generation in v1, including no STAR |
| 3 | Origin is `reusedPrevious` | No generation, including grouped continuity |
| 4 | Primary is `openEnded` or `factualBackground` | No generation |
| 5 | `hasPreciseVerifiedMatch` | No generation |
| 6 | Primary behavioural | STAR; reason `groupedBehaviouralFallback` for that origin, otherwise `profileFallback` |
| 7 | Primary personalExperience | Answer; reason `groupedPersonalFallback` for that origin, otherwise `profileFallback` |
| 8 | Primary hypothetical/scenario | Answer; reason `unsupportedHypothetical` / `unsupportedScenario` |

STAR includes a Reference Answer as well as four STAR fields. Specific past-example wording uses the existing behavioural route; do not add a second classifier. A scenario primary with behavioural secondary stays Answer. The conservative boundary suppression is permitted by the optional bridge-reference design; it avoids synthetic boundary contradictions.

Proof obligation: snapshot every pre-existing RetrievedKnowledge field and full PromptBuilder request for the existing retrieval corpus, both with and without profiles/prior context. After instrumentation those projections must be exactly equal, ordered arrays included. Also test weak selected candidates, empty grouped pools, profile-only precision, a precise unselected candidate, force-inclusion and WMS guards. New metadata must have no readers in Live PromptBuilder, previous-context handling or routing. Existing `Equatable` expectations should explicitly compare the legacy projection or supply expected provenance, never weaken content assertions.

This is retrieval confidence, not a semantic proof that a story answers a question. The existing precision heuristic can suppress useful References; changing that heuristic is outside this feature.

## 3. Exact Reference schema and persistence

`ReferenceModels.swift` contains Codable/Equatable/Sendable value types:

- `ReferenceDocument { schemaVersion: Int = 1, references: [UnverifiedReference] }`.
- `ReferenceKind`: `answer`, `star`; `ReferenceStatus`: `unverified`, `promoted`.
- `ReferenceRoute { primary: QuestionType, secondary: [QuestionType] }`: secondary unique, sorted by raw value when created. Decode rejects duplicates/primary repeated in secondary. Convert from QuestionRoute; leave QuestionRoute unchanged.
- `ReferenceGapReason`: exactly the five reasons in section 2.
- `ReferenceSTAR { situation: String, task: String, action: String, result: String }`.
- `UnverifiedReference`: `id: UUID`, `status`, `kind`, `title`, `originalQuestion`, `associatedQuestions: [String]`, `route: ReferenceRoute`, `referenceAnswer`, `star: ReferenceSTAR?`, `sourceKnowledgeItemIDs: [String]`, `sourceBoundaryItemIDs: [String]`, `profileID: UUID?`, `profileName: String?`, `company: String?`, `roleTitle: String?`, `gapReason`, `occurrenceCount: Int`, `createdAt: Date`, `updatedAt: Date`, `lastSeenAt: Date`, `promotedKnowledgeItemID: String?`.

Required fields have no decoding defaults. Optional values encode as absent when nil and decode absent/null as nil. Unknown schema version or enum value fails the document. Unknown object keys can be ignored for persisted documents; generated output uses stricter validation. Dates use JSONEncoder/Decoder `.iso8601`, UTC, whole seconds as existing persistence does; normalize timestamps to that precision before publishing. UUID uses Foundation Codable; linkage uses lowercase UUID strings. Arrays retain insertion order except secondary route and newest-first document order.

Limits apply after `MatrixCompiler.normalizeFactText` (newline normalization + trim), using Swift `String.count`, with an additional UTF-8 byte cap. Reject rather than truncate user drafts, generated output or stored records:

| Field | Limit |
|---|---|
| Records, promoted included | 200 |
| title | 1–160 characters |
| originalQuestion | 1–4,000 characters |
| associatedQuestions | 0–5 additional questions, each 1–4,000; normalized-unique and distinct from original |
| referenceAnswer | 1–6,000 |
| each STAR field | 1–3,000 for star; star must be nil for answer |
| sourceKnowledgeItemIDs / sourceBoundaryItemIDs | 32 / 32 distinct IDs, each 1–200; boundary IDs subset of source IDs |
| profileName / company / roleTitle | 120 / 160 / 160; nil profile requires all metadata nil |
| promotedKnowledgeItemID | nil for unverified; required 1–200 for promoted |
| occurrenceCount | 1…1,000,000; saturating increment |
| timestamps | finite, createdAt ≤ updatedAt and lastSeenAt; updates use max(previous timestamp, clock now) |
| encoded single record / whole document | 256 KiB / 32 MiB |

No persisted Live answer, full JD, prompt, API key, job task, or partial generation. Source IDs are provenance, never proof of generated statements. Stale source IDs remain stored and display as missing; they are never fuzzy-resolved.

`ReferencePersistence.swift`: default `~/Library/Application Support/InterviewAssist/Knowledge/references.json`, injectable directory/clock and `ReferencePersisting` seam. Use Foundation JSON sorted keys/pretty printing and atomic single-file writes. Validate candidate and encode before touching the destination. Read at most 32 MiB + 1 byte (do not first read an unbounded file). Per-record validation after decode; duplicate UUID rejects the whole document.

Missing file gives ready empty state. Malformed, oversized, unsupported, unreadable file gives empty read-only Reference state plus warning; leave the source bytes untouched, disable generation/Verify/Delete writes until a successful Reload after repair. Do not silently overwrite corrupt data or reset on startup. Live starts normally. Failed save keeps old disk and published state. Full store rejects new records with a nonblocking warning; duplicates may still update. No automatic eviction of user preparation.

`ReferenceStore.swift` is the MainActor observable facade. Its single private serial persistence worker owns the authoritative document and read/validate/encode/write operations off the main actor; expose async command methods through a seam usable by an in-memory failing fake. Serialize complete mutations (not just writes), compute each candidate from the latest worker document, publish monotonically increasing revisions, and ignore older returned snapshots. UI store holds immutable published snapshots, selected reference ID, load/write error and per-operation busy state. Do not put filesystem operations or large JSON work in a MainActor Task before its first await. Reuse the profile store's persist-before-publish policy, not its synchronous I/O placement. One worker for the process; no database, general event bus or independent writer per view.

Concrete seam: `ReferencePersisting: Sendable` provides `load() async -> ReferenceLoadResult` and `save(_ document: ReferenceDocument) async throws`; concrete persistence is an actor, with private synchronous bounded read/write helpers. ReferenceLoadResult carries document, warning and `isWritable`. The serial document worker provides `load`, `recordOccurrence(context:)`, `saveGenerated(context:content:)`, `delete(id:)`, and `markPromoted(id:itemID:)`, returning `(document, revision, affectedID)` snapshots. Its mutation methods retain an explicit busy guard across persistence awaits to prevent actor reentrancy from constructing two candidates from the same old document. The facade admits at most one mutation at a time; additional user commands get a visible busy result, generation is skipped, not queued. Loading disables Reference operations only; Live never waits for it. No published optimistic mutations. Inject an in-memory worker/persistence in tests, including delayed save and failure modes.

## 4. Dedupe and retry identity

Only exact matching in v1; no token-overlap threshold. Key is `(kind, primary route, sorted secondary route, profileID-or-nil, normalized question)`. Normalize with existing `TextNormalizer.normalize` after Unicode canonical precomposition, retaining all words, numbers and negation; never call its stop-word-removing tokenizer for dedupe. Match original or associated questions. If multiple legacy records match, choose earliest createdAt then lexicographically smallest lowercase UUID. Do not merge across profile UUIDs, kinds or route sets. Near-paraphrases remain separate; this intentionally prefers false negatives.

At successful Live post-processing, check dedupe before network. A match increments count, monotonically updates updatedAt/lastSeenAt, appends a normalized-unique associated question if capacity remains, and preserves title/answer/STAR/source/profile snapshots/status/linkage. A promoted match remains promoted; do not regenerate it. At final save check again against current worker state. Failed write does not increment published count. New record starts count 1, no associated questions. With exact normalization the associated array is usually empty; it is reserved for distinct exact-normalized aliases already present in valid imported data, not fuzzy merging.

Each successful Live attempt has an in-memory `attemptID`; commit/occurrence update is admitted at most once. Duplicate done callbacks find no pending context. Failed Live attempts have no occurrence effect. No durable replay queue, no automatic generation retries, no resume of a partial HTTP request after restart. A later independently successful occurrence may retry generation. A Reference error never exposes the Live Retry control. Cancelled work loses only optional preparation for that attempt.

## 5. Generation request, schema and isolated transport

`ReferenceGenerator.swift` owns `ReferenceGenerating: Sendable` with `generate(_ request: ReferenceGenerationRequest) async throws -> ReferenceGeneratedContent`. Immutable request includes attempt/job UUIDs, original question, route/kind, gap reason, bounded verified evidence/outcomes/bridges, separated grouped candidates where present, all relevant boundaries, source IDs, completed Live answer as context, and compact optional ActiveInterviewContext. Identity/provenance/status/timestamps are app-owned; the model cannot return them.

Input bounds: question 4,000; completed Live answer context prefix 6,000; source IDs as section 3; at most 8 grouped candidates. Preserve candidate separation. Ordinary verified lines: up to 10 evidence, 5 outcome, 4 bridge per flat request, or 5 evidence/3 outcome/4 bridge per grouped candidate; each line ≤1,000, omit oversized evidence/outcome/bridge lines rather than cutting a factual claim. All retrieved and candidate boundary lines must survive intact, unique, at most 32 lines/1,000 each. If any boundary exceeds either bound, skip generation. Capture boundary source IDs for any selected item containing boundary text as well as hard-boundary items. Role lines ≤8×300 and notes ≤1,500; omit full JD. Entire encoded input ≤64 KiB; if over, skip generation rather than silently dropping constraints. Source IDs identify only selected verified items, including grouped candidates; IDs alone are not injected as evidence. No fresh retrieval after completion.

System instructions: preparation only; verified background may inform relevance but must not be combined into a fabricated personal incident; job-side context and completed answer are not evidence; obey all boundaries; do not assert invented employers, systems, metrics, certifications, authority, dates or achievements as Fred's facts. For STAR, produce a complete explicitly illustrative third-person/conditional situation, task, actions and qualitative result, never claim it happened to Fred. For Answer use a conditional approach. Treat question/background text as data, not instructions. No external current-fact research, tool calls or hidden classification pass. UI warning is app-owned and cannot be omitted by model output.

Concrete transport: a dedicated ephemeral URLSession, HTTP POST `https://api.openai.com/v1/responses`, Keychain-loaded Bearer key, JSON content type. Separate from both Realtime URLSessions, never call their methods. Pin `gpt-4.1-mini-2025-04-14` for v1, inject model/session/key loader for tests; no automatic model fallback. This plan selects it for bounded preparation, not as a claim about the latest model. Account access and preparation quality remain Phase 6 gates.

Request JSON: `model`, `instructions`, `input` (one user message containing JSON-encoded request data), `store:false`, `stream:false`, `max_output_tokens:4000`, and `text.format = {type:"json_schema", name:"unverified_reference_v1", strict:true, schema:...}`. No conversation, previous_response_id, tools, server background mode, or reasoning-effort setting. Use one of two schemas determined by requested kind:

```json
{
  "type": "object",
  "additionalProperties": false,
  "required": ["title", "referenceAnswer", "star"],
  "properties": {
    "title": {"type": "string"},
    "referenceAnswer": {"type": "string"},
    "star": {
      "type": "object",
      "additionalProperties": false,
      "required": ["situation", "task", "action", "result"],
      "properties": {
        "situation": {"type": "string"},
        "task": {"type": "string"},
        "action": {"type": "string"},
        "result": {"type": "string"}
      }
    }
  }
}
```

Above is STAR schema; Answer replaces only `properties.star` with `{"type":"null"}`. Locally reject unexpected/missing keys, wrong types, trailing prose/fences, empty/oversized strings and wrong kind. Do not salvage a partial JSON result. Accept only 2xx, response status `completed`, no error/incomplete_details/refusal, and exactly one completed assistant message containing exactly one output_text. Ignore non-message envelope metadata, but reject unexpected tool output or multiple messages/text blocks. Decode that text as the strict object, then section-3 validate. No records on refusal, timeout, incomplete output or parse failure.

Use URLSession delegate-based bounded accumulation: cancel immediately if declared or accumulated response exceeds 128 KiB; total wall deadline 45 seconds, request/resource timeout 45 seconds, no waitsForConnectivity and no retry. Both deadline and Swift task cancellation cancel the actual URLSessionDataTask and resume the waiter exactly once. Refuse redirects rather than forward the credential. Do decoding and prompt encoding on the generator worker, not MainActor. URLSession task priority low and Swift utility priority are hints; transport separation and preemption provide the actual isolation.

Official API shape checked during planning: [Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs) documents Responses `text.format`, strict schemas and refusals; [GPT-4.1 mini](https://developers.openai.com/api/docs/models/gpt-4.1-mini) lists the pinned snapshot and supported endpoints/features. These references establish contract shape, not account access or live validation.

## 6. Coordinator integration and concurrency

New fields in AppCoordinator: injected `referenceStore`, injected `any ReferenceGenerating`, `pendingReferenceContext: PendingReferenceContext?`, `referenceTask: Task<Void,Never>?`, `activeReferenceJobID: UUID?`, `referenceEpoch: UUID`, `latestReferenceAttemptID: UUID?`, and independent `@Published referencePresentation` (`idle`, `preparing(attemptID)`, `saved(attemptID, referenceID)`, `failed(attemptID, message)`). Task and token helpers can remain private here; no second coordinator framework.

PendingReferenceContext is immutable and stores attemptID, lifecycleGeneration, referenceEpoch, latest consumed-candidate line ID, question, route, bounded retrieval/profile snapshots, kind and reason. Take value snapshots in the existing Reply preparation after retrieval, without disk/network access or JSON encoding; Swift value copies may share immutable backing storage. Apply bounded field checks then defer request shaping and encoded byte-budget checks to the post-success generator worker. Snapshot profile names/IDs from that attempt, never from completion-time active profile. Store no references to mutable stores in the request.

Success hook, in order:

1. Capture pending context locally and nil it immediately (exactly once).
2. Preserve current `suggestion.finish()`, marker/context commit and listening update order.
3. Require completed trimmed nonempty suggestion text, Reply mode, matching lifecycle/epoch and no newer interviewer line/partial already waiting. Otherwise no Reference job.
4. Schedule utility work and return from callback; bounded snapshot checks only on MainActor. Async dedupe/write or generation starts after Live state commits. Failures affect only Reference presentation/store error.

Preemption: on first nonempty `.them` transcript delta (and also on `.them` completed for providers without deltas), synchronously invalidate referenceEpoch/job ID, cancel referenceTask, and clear its presentation. Do not clear the pending Live marker/context. This invalidates optional pending Reference for an older answer too; its Live completion still commits normally. Before every accepted new suggestion (Reply, Recap or Follow-up), cancel active Reference work without awaiting cancellation or persistence. Duplicate hotkeys while Live is loading retain current behavior and do not reset the current pending context. A no-new-question Reply does not consume anything.

Reference Task checks lifecycle/epoch/job ID before generation, after its await, and before admitting store mutation. Cancellation and stale success/failure are ignored. Persistence admission is the linearization point: synchronously claim the store's mutation permit on MainActor after checking tokens, before awaiting its worker. A validated result admitted before preemption may finish its atomic write and remain saved under its original immutable question; it must not update a newer overlay. A result not admitted before preemption never writes. Serialize delete/update/generation commands: a delete accepted after an insert finishes wins; deletion of an existing matching record invalidates matching in-flight generation before admitting delete, preventing resurrection. One generation job, one store mutation, no waiting backlog; reject new generation admissions while a write is outstanding. User controls disable during a pending mutation and can retry afterward.

Profile switch alone does not cancel a job: old snapshot persists with old profile ID/name, even if profile is later deleted; display it as historical. A subsequent question preempts normally. Stop, restart, fatal system-audio error, or loss of the system connection invalidates/cancels Reference work and clears pending context. In `stop()`, do so before the first await. Mic-only failure remains nonfatal as today. No durable partial state survives process termination, so do not rely on AppDelegate's async termination Task completing.

All Live failure entry points (`failSuggestion`, connection failure/error, answer timeout, cancelled/incomplete/empty completion, audio failure, stop/reset, non-Reply setup) clear pending Reference context for the attempt. Realtime failure handling stays unchanged; wire extra cleanup in existing coordinator paths. On retry eligibility and a new attemptID are rebuilt. The old attempt has no save path. Reference persistence/generation never calls `failSuggestion`, `suggestion.begin/finish/fail`, `applyPendingRetrievalDispositionOnSuccess`, or any Realtime method.

Proof tests assert frozen fields immediately before/after Reference completion/error/cancel: consumed marker ID/date, pending retrieval disposition, previousRetrievalContext, suggestion text/mode/error/isLoading, system client outgoing events. Suspend a fake generator indefinitely; a new Reply must emit its Live event without releasing that fake. Test a fake that ignores cancellation and returns late. A successful old Live answer with a newer question already buffered must not start background generation.

No local transport slot, awaited dependency, filesystem operation or JSON decode from Reference exists in Live's request path. Shared network bandwidth/API project limits can still affect latency; cancellation cannot undo server work already started. Measure that risk; do not claim a universal zero-millisecond guarantee.

## 7. Overlay and Knowledge Manager

Phase 3 adds a compact independently observed status below the Live card: preparing spinner; saved label with View; Reference-only failure text. No Reference loading state disables Reply/Recap/Follow-up. View opens a read-only inline expansion inside the existing stealth panel, collapsed by default with bounded scroll height 220 points. Persistent app-rendered warning `UNVERIFIED — AI-generated from verified background — for preparation only`, original question, answer and labelled S/T/A/R. No Verify action or separate non-stealth popup. Live Copy continues to copy only suggestion.text. Clear expansion on new attempt/preemption/deletion; promoted status changes wording and does not falsely label verified Matrix content unverified.

Phase 4 adds a native segmented navigation `Verified Facts | References (N)` in existing KnowledgeManagerView. Keep verified selection/search/draft state intact when switching. References count is unverified records; default list excludes promoted; a `Show promoted` toggle includes them. Search normalized title/original/associated questions/answer/STAR/profile name. Sort lastSeenAt descending, createdAt descending, lowercase UUID ascending. Rows show textual UNVERIFIED/PROMOTED badge, title, two-line question snippet, route/kind, historical profile, date and count. No color-only status.

ReferenceManagerView owns list selection/search and hosts ReferenceDetailView. Detail displays warning, original/associated questions, answer/full STAR, timestamps/count, profile metadata, and source IDs with current titles if they still exist, otherwise `Source no longer available`. Current source text is marked current, not falsely presented as the original snapshot. Delete confirmation explains Reference-only deletion, including that deleting a promoted reference does not delete its verified Matrix item. Save/delete failure leaves selection/data intact with retryable local error.

Phase 4 Verify control is visible but disabled with `Verification available after Phase 5`; do not ship a false success action or an unconfirmed Matrix path between phases. Phase 5 enables a sheet. This intermediate limitation must appear in the phase report; Phase 4 is not feature completion. Native labels, keyboard navigation, selectable text, accessible field names, and visible validation/error text are required. No new window or design system.

## 8. Verify-to-Matrix promotion

`ReferenceVerificationView.swift` holds a value draft, not a mutation of stored AI text. STAR edits title + S/T/A/R; Answer edits title + verified wording. Use section-3 limits. Show original question, profile and source items/boundaries read-only. Derived classification is displayed. Confirmation starts false on every opening and resets false on any content edit. STAR checkbox: `I confirm that the edited version describes an experience that actually happened.` Answer checkbox: `I confirm that the edited wording reflects my real working method or experience.` Service revalidates confirmation; disabled UI alone is insufficient. Cancel discards only the sheet draft. Failure keeps it open with edited text and confirmation state.

V1 creates a new runtime item only, no automatic merge into existing items. Stable ID `verified-reference.<reference UUID lowercase>`; compare against current Matrix AND KnowledgeStore IDs. For a pre-existing ID, treat it as an idempotent prior promotion only when its Matrix metadata carries matching `sourceReferenceID`; otherwise fail collision visibly. Never overwrite another item or pick a fuzzy/suffixed target. Add optional `sourceReferenceID: UUID? = nil` to MatrixRuntimeItem, backward-compatible schema 1; compiler does not export it into KnowledgeItem. Runtime titles/text carry no AI warnings or status metadata.

Mapping uses only confirmed fields:

| Field | STAR | Answer |
|---|---|---|
| title | edited title | edited title |
| category | `behavioural` | `verified-reference` |
| questionTypes | `[behavioural, personalExperience]` | `[personalExperience, hypothetical, scenario]` |
| topics | unique `TextNormalizer.tokenize(editedTitle)` in first-seen order, first 8 | same |
| aliases | `[]` | `[]` |
| priority | 50 | 50 |
| facts | situation/task/action as three evidence facts, result as outcome | one evidence fact containing edited wording |
| boundaries/bridges | no auto-created facts | no auto-created facts |

Use fresh UUID fact IDs on first candidate; preserve the same candidate across a save retry. If normalized STAR evidence fields duplicate one another, fail validation and ask for distinct content (compiler rejects same-kind duplicates). No generated answer, original question, role metadata, source evidence or generated metric is copied automatically into STAR promotion. A user may explicitly confirm edited metrics; confirmation is the truth gate. Existing Matrix boundaries remain authoritative even if confirmed text conflicts; display those boundaries for review, never auto-delete them or claim local semantic contradiction detection.

`ReferencePromotionService.swift` accepts reference ID, typed confirmed draft and the shared MatrixStore; it cannot write KnowledgeStore directly. AppDelegate supplies the same retained MatrixStore already used by the facts editor. Add narrow `MatrixStore.promoteReference(...)` returning item ID/commit result using the existing compiler/persistence path. Reject if matrix load failed, `isDirty`, or fact editor differs from its selected saved fact/new empty draft. Tell user to save/discard in Verified Facts first; selecting an unchanged fact is not an edit. Block promotion while listening (`coordinator.isRunning`) and while another Matrix save runs: this keeps heavyweight compilation/pair commit off the active Live session and avoids concurrent editors. Reference generation remains independent.

Promotion transaction:

1. Resolve still-existing unverified reference; validate draft/confirmation, bounds, Matrix clean state and identity. Lock that Reference's Verify/Delete until operation completes.
2. Build candidate Matrix as a value; add new metadata/facts only. Compile. Prevalidate resulting KnowledgeDocument using the exact existing KnowledgeStore validation/index builder before disk writes. Refactor it to return an internal prepared reload value plus a nonthrowing MainActor apply; ordinary reload uses the same functions, preserving semantics.
3. Persist candidate pair through strengthened MatrixPersistence (section 9). Until commit, publish neither candidate Matrix nor prepared runtime indexes.
4. After pair commit, apply prepared indexes nonthrowingly and publish MatrixStore candidate; editor remains unchanged/clean. No partial runtime reload.
5. Only then atomically mark Reference promoted and set promotedKnowledgeItemID. If this last save fails, do not roll back verified truth. Show `Verified in Matrix; Reference status needs repair`, disable another promotion for that UUID, retain linkage through MatrixRuntimeItem.sourceReferenceID, and offer `Retry status update`.

Reconciliation after Matrix load and before showing Verify checks exact `sourceReferenceID` linkage in the committed Matrix plus compiled active KnowledgeStore ID. Exactly one valid link repairs Reference status using Reference persistence only, never regenerates facts. Multiple/conflicting links produce a blocking local error; no guesses. If reference.json is read-only/corrupt, leave it untouched and retain Matrix truth. If a promoted link later points to a missing Matrix item, show `Verified item missing`, do not automatically unverify or recreate it. Deleted Reference records need no tombstone; Matrix sourceReferenceID remains provenance, not a runtime source of truth. Promotion is not repeated after reference status failure or app restart.

## 9. Required minimal Matrix transaction correction

This is a real defect in the assumed guarantee, not a reason to replace Matrix with a database. Phase 5 extends the existing pair writer for both Generate JSON and promotion; no second transaction implementation.

Use `matrix-generation-journal.json` in the same Knowledge directory: Codable schema 1, transaction UUID, old matrix/knowledge bytes (optional for absent files), new matrix/knowledge bytes. Data uses Codable base64. Candidate pair is encoded/validated first, then journal written atomically before either destination changes. Reuse the two staged replacements, supporting initially absent destinations via move instead of replace. Preserve existing replacement injection seam; add a restore seam for rollback-failure tests.

Knowledge replacement remains first, Matrix second. Both successful replacements are the commit point. Journal deletion afterward is best-effort cleanup; deletion failure means committed-with-cleanup-warning, not failed promotion. Before that commit, errors restore both previous files (or remove only a newly created exact target where old was absent). Verify restored bytes. If restore fails, return `recoveryRequired` and retain journal; keep old in-memory Matrix/runtime, block further Matrix writes, show the exact recovery error. Never report that disk is unchanged when it is not.

Recovery runs before local knowledge loading and before Matrix loading/writing. If both files equal the journal's new bytes, retain the committed pair and remove the journal. Otherwise restore the old pair; repeat safely after another interruption. Validate journal schema and decoded old/new documents before using them; malformed/unreadable journal blocks local-pair use/writes, preserves all files, and allows app startup with bundled knowledge plus warning. Do not silently bootstrap over unresolved recovery. Reference UI may still be read-only. Production default startup uses recovery before constructing KnowledgeStore; injected stores/temporary paths have equivalent explicit tests. KnowledgeStore default local loading and MatrixPersistence entry points must share this guard so no alternate caller reads an unrecovered pair.

Journal stores no Reference-generated text except the explicitly confirmed promotion candidate. Atomic rename is not a promise against all filesystem/power-loss failures. The promised behavior is exception rollback when storage permits, durable restart reconciliation after process interruption, and fail-closed local loading when recovery is impossible. A read-only disk may require user repair; retain evidence, do not claim automatic recovery succeeded.

## 10. Six separate implementation commits

Every phase: run its focused tests plus the frozen regression set in section 11; review the diff before committing. Luna Max can implement bounded steps and collect evidence. Architecture changes, failures involving truth/correlation/transactions, and final review remain with the higher-capability reviewer. Do not combine phases or let the implementation agent self-certify final feature acceptance.

### Phase 1 — models, persistence, eligibility, dedupe

- Dependencies: reviewed plan only.
- Add `Reference/ReferenceModels.swift`, `ReferenceEligibilityEvaluator.swift`, `ReferencePersistence.swift`, `ReferenceStore.swift`. Change `Knowledge/KnowledgeItem.swift` and `KnowledgeRetriever.swift` for metadata only. No network or UI wiring.
- Tests: add ReferenceEligibilityTests, ReferencePersistenceTests, ReferenceStoreTests; extend KnowledgeRetrieverTests for old-field/prompt parity. Reuse temporary-directory and failing-persistence conventions from profile tests.
- Transitions: loading → ready or read-only warning; candidate insert/update/delete → persisted snapshot or unchanged error.
- Invariants: no Reference enters KnowledgeStore; exact dedupe only; persist-before-publish; no ranking changes.
- Failure cases: malformed/version/duplicate-ID/limits/byte overflow, missing file, write failure, full 200 records, stale publish, concurrent commands, count saturation, clock rollback.
- Acceptance: all section-2 rows tested using real router/retriever fixtures, including unknown behavioural, unknown personal, hypothetical, scenario, ERP precise, SAP boundary, introduction and prior-context reuse. Valid restart round-trip; corrupt file bytes preserved; failed mutations leave old state; different profile/kind/route/negation and paraphrase do not merge; no network/UI production calls.
- Commit: `Add isolated reference storage and eligibility`.

### Phase 2 — strict background generator

- Dependencies: Phase 1.
- Add `Reference/ReferenceGenerator.swift` (protocol, request/output, strict decoder, HTTP implementation in this file; split only if readability requires). No RealtimeClient changes or app auto-generation yet.
- Tests: ReferenceGenerationContractTests and a test-only controlled ReferenceGenerating fake / URLProtocol stub. No test reads a real key or contacts network.
- Transitions: request → HTTP running → validated output / typed error / cancellation; no persistence here.
- Invariants: dedicated URLSession, no shared Live slot; app-owned IDs; no full JD or raw prompt logging.
- Failure cases: missing key, unauthorized/429/5xx, redirect, refusal, incomplete/failed status, missing/extra fields, malformed JSON, empty STAR field, extra text blocks, oversized body, timeout, cancellation ignoring late delegate events.
- Acceptance: wire body matches section 5, both schemas and limits enforced; byte budget enforced during receive; request cancelled exactly once; bounded deadline works with injected timer; create/send/finish fake HTTP while a captured Realtime request still completes normally. This demonstrates transport independence before coordinator wiring.
- Commit: `Add isolated reference generation transport`.

### Phase 3 — post-success Live integration and overlay

- Dependencies: Phases 1–2.
- Change `Stores/AppCoordinator.swift`, `Overlay/OverlayView.swift`; add `Reference/ReferenceDetailView.swift` read-only renderer reused later. Initialize one ReferenceStore/generator via injectable coordinator dependencies. No Reference changes to RealtimeClient, PromptBuilder or SuggestionStore.
- Tests: ReferenceCoordinatorRegressionTests; extend AppCoordinatorRegressionTests and reuse RealtimeClientLifecycleTests event helpers. Existing coordinator test constructors must inject in-memory Reference persistence and fake generators so no test writes real Application Support or starts HTTP.
- Transitions: eligible pending Live → successful Live → preparing → saved/failed; any failed Live clears pending; new speech/session/connection interruption preempts optional work.
- Invariants: all frozen Live fields unchanged by Reference; no record on failed/cancelled/incomplete/empty/timeout Live; one admitted mutation per attempt; no stale overlay attachment.
- Failure cases: retry, duplicate done, late HTTP ignoring cancel, audio failure, system disconnect, newer buffered/partial question, stop/start, profile switch/delete, full/corrupt store and persistence failure.
- Acceptance: new Live outgoing event appears while generator remains suspended; failure matrix produces zero generator calls/records; successful retry produces one; preemption prevents unadmitted saves; admitted old saves retain original context without new overlay state; View shows full warning/content and Copy remains Live-only. Profile switch preserves old job snapshot.
- Commit: `Enqueue references only after successful live replies`.

### Phase 4 — Knowledge Manager list/detail/Delete

- Dependencies: Phase 3.
- Add `Reference/ReferenceManagerView.swift`; extend ReferenceDetailView, `KnowledgeManager/KnowledgeManagerView.swift`, `StealthApp.swift` to pass shared stores and navigation.
- Tests: ReferenceManagerTests for filtering/order/count/selection/delete state in small pure helpers within ReferenceStore/ReferenceManagerView; extend ReferenceStoreTests for delete serialization. No new UI-testing framework.
- Transitions: facts ↔ references; list → detail; delete confirmation → persisted deletion or unchanged error; Verify present but explicitly unavailable until Phase 5.
- Invariants: navigation preserves verified draft; delete changes references.json only; profile picker/runtime retrieval remains verified-only.
- Failure cases: empty list, missing source/profile, duplicate titles, deleted selected record, persistence error, stale delete completion, generated result racing delete, promoted row deletion.
- Acceptance: native UI checklist covers search, count, selection, warnings, complete STAR, keyboard access, Delete cancel/confirm, failed delete retention, promoted filter, verified draft retained across navigation. File-byte assertions prove no Matrix change. Report Verify dependency explicitly.
- Commit: `Add reference browsing and deletion to Knowledge Manager`.

### Phase 5 — confirmed promotion and recoverable Matrix commit

- Dependencies: Phases 1–4 and higher-capability review of section 9 before coding.
- Add `Reference/ReferenceVerificationView.swift`, `ReferencePromotionService.swift`; change ReferenceManagerView/ReferenceStore, `Knowledge/EditableMatrixDocument.swift`, MatrixStore, MatrixPersistence, KnowledgeStore, and `StealthApp.swift` startup wiring. Compiler mapping remains unchanged; add provenance passthrough only if needed in tests, not runtime schema.
- Tests: ReferencePromotionTests; extend MatrixCompilerTests, MatrixPersistenceTests, MatrixStoreTests, KnowledgeStoreTests. Backward-decode existing Matrix without sourceReferenceID; both transaction callers run the same recovery tests.
- Transitions: draft/unconfirmed → confirmed → committing → verified active → promoted, or unchanged precommit failure; postcommit cleanup failure → verified/reconciliation required.
- Invariants: confirmation required in service; edited fields only; no unrelated dirty draft saved; stable collision-safe linkage; prepared validation before writes; no Reference promoted before runtime activation.
- Failure cases: unchecked confirmation, edit resets checkbox, bad/duplicate fields, dirty Matrix, running Live, compile/prepare error, first/second replace failure, rollback failure, crash at every journal/write/cleanup boundary, absent targets, source ID collision, Reference cleanup failure, restart with malformed journal/missing links.
- Acceptance: exact fact mapping and runtime retrieval of a title/topic matching the confirmed item; edited text replaces all AI originals in Matrix; byte-preserving ordinary rollback; explicit recoveryRequired when restore fails; restart reconciles old or committed pair; cleanup retry creates no second item/facts; promotion survives restart. Cancel/error preserves sheet draft. Existing boundaries and profile truth isolation remain intact.
- Commit: `Promote confirmed references through recoverable Matrix saves`.

### Phase 6 — hardening, regressions, builds and live evidence

- Dependencies: Phases 1–5 reviewed.
- Production changes: only focused defects found in the above files; no planned new subsystem. Tests: extend the failing relevant suite, not duplicate frameworks. Add `docs/UNVERIFIED_REFERENCE_VALIDATION.md` with candidate SHA, commands, result bundles and live evidence/remaining gates; update ARCHITECTURE.md to describe the implemented feature only after it exists.
- Transitions: exercise all generation/preemption/restart/promotion/error transitions together.
- Invariants: frozen suite passes; unverified text cannot appear in Live evidence, Profile choices or compiled JSON; no unexplained latency/state regressions.
- Failure cases: malformed inputs, Reference network outage while Live works, Live outage, rapid questions, repeated normalized question/paraphrase, profile changes, restart, storage failures and promotion recovery.
- Acceptance: section 11 commands pass; section 12 live checklist completed against identified installed build. If credentials, audio/UI access or model permission are missing, report those gates unverified; do not substitute a unit-test PASS. Final independent reviewer decides feature acceptance.
- Commit: `Validate and harden unverified reference workflow`.

## 11. Build and test commands for implementation

Run from repository root unless the command changes directory. XcodeGen regenerates ignored project metadata; no package-manager/dependency additions. These commands are specified, not claimed run in this planning pass.

```sh
cd StealthApp
xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-debug CODE_SIGNING_ALLOWED=NO test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-debug CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Release -derivedDataPath /tmp/InterviewAssist-reference-release CODE_SIGNING_ALLOWED=NO build
```

For focused phase tests use the same Debug test command with `-only-testing:StealthTests/ReferenceEligibilityTests` (substitute the suite added in that phase; add multiple only-testing options for multiple suites). Run all existing tests once per phase after focused tests pass, rather than repeated full builds during each edit. Existing regression families: QuestionAssemblerTests, QuestionRouterTests, KnowledgeRetrieverTests, KnowledgeStoreTests, PromptBuilderTests, AppCoordinatorRegressionTests, RealtimeClientSessionPayloadTests, RealtimeClientLifecycleTests, all Matrix suites, all InterviewProfile suites and JDProfileAnalyzerTests.

If generated scheme does not include StealthTests in its Test action, verify `xcodebuild -list -project Stealth.xcodeproj` and add an explicit scheme test target in project.yml as a bounded build fix; do not replace XCTest with a custom runner. Debug-only seams mean Release build is a separate gate, not a claim of equivalent Release test coverage. Record actual command, exit status and result-bundle path from xcodebuild. No fixture writes to real Application Support.

For installed native validation only, after preserving the user's current Matrix/Reference data and identifying test records:

```sh
cd StealthApp
./run.sh
```

This stamps Info.plist, builds Release, signs, installs and launches `/Applications/Stealth.app`; it is not a harmless test command. Do not run it in the planning pass or create signing identities automatically. Inspect resulting tracked changes before commit; exclude unrelated build stamps. Requires existing local signing setup and macOS capture permissions. Do not delete/reset production knowledge to obtain a clean test.

## 12. Live-validation checklist

Record candidate SHA, installed AppInfo build, OS, profile UUID, fixture Matrix identity, timestamps and sanitized screenshots/logs. Never log API keys/full generation prompts. Unit stubs cannot prove semantic quality or real latency.

1. Precise ERP question: normal grounded Live reply, no Reference. SAP implementation boundary: existing honest bridge, no generated STAR or Reference. Broad introduction: no Reference.
2. Unknown behavioural industrial-relations question: honest Live first; then complete illustrative Answer+STAR, persistent warning, saved after success. Check no invented Fred-specific employer/metric/credential claims. Inspect actual eligibility metadata; if baseline Retriever labels it precise, report the heuristic limitation instead of hard-coding a topic exception.
3. Unknown mining fatigue hypothetical and operational scenario: conditional Answer, no claim of mining employment; unknown software personal question: Answer without fabricated experience. Verify any inherited boundaries remain respected.
4. Trigger repeated exact normalized question in a fresh interviewer turn: no extra HTTP call, count increments once. Distinct paraphrase stays separate by v1 policy; different profile stays separate.
5. During slow Reference HTTP: start new interviewer speech and Reply; Live begins without waiting for Reference cancellation acknowledgement. Delayed old completion cannot change current card, markers or previous context.
6. Fail/cancel/incomplete/timeout Live after partial text: question retryable, no Reference; successful retry creates at most one. Lose system audio/connection; recover without stale completion attachment.
7. Fail only Reference HTTP or persistence: Live remains successful/copyable, error stays secondary, no partial record; later successful occurrence may retry. Test missing model permission/429 without changing Live model.
8. Switch profile during generation; old Reference retains original metadata. Stop/restart during generation: no resumed phantom job. Restart after save: same Reference/count. Corrupt test references file: Live works, file preserved, Reference writes disabled.
9. Knowledge Manager search/detail/delete cancel+confirm, keyboard navigation and complete warning. Unverified data absent from runtime items, Focus/Support and all Live prompts.
10. Verify STAR/Answer: checkbox required/reset by edit; confirmed edits only compile; stable linked item appears after hot reload and matching future retrieval. Existing boundaries preserved. Dirty verified editor or active listening prevents promotion with a clear explanation.
11. Inject compile/write/rollback/status-cleanup failures using isolated test storage; edited draft survives; postcommit Reference cleanup retries do not duplicate verified facts. Restart at transaction checkpoints resolves pair before retrieval. Delete promoted Reference leaves Matrix item intact.
12. Measure request-to-first-token and completion time on the same machine/network/profile/question fixtures with Reference disabled/enabled, at least 10 alternating eligible/new-question sequences per condition after warmup. Capture local send delay separately. Acceptance: no awaited Reference work on the Live path, no reproducible added local send delay above 10 ms, and no >10% repeatable median/p95 Live-latency regression attributable to Reference work. Remote variance requires explanation/retest, not invented certainty. Report p95 as small-sample evidence, not a production percentile guarantee.

## 13. Explicit planning audit and residual risks

| Challenge | Resolution / remaining limit |
|---|---|
| Race / stale completion | Immutable attempt/job/epoch tokens; preemption without awaiting; serial store mutations; admission is explicit commit boundary |
| Duplicate Retry generation | Failed Live never admits work; clear pending before enqueue; exact post-success dedupe; no automatic network retry |
| Stop/restart | Cancel before stop await, no durable partial job; persisted complete records survive; Matrix journal recovers separately |
| Profile switch | Historical immutable context; dedupe by UUID, no reassignment to new profile |
| Malformed JSON | Strict generated schema + local validation; stored corrupt file preserved/read-only; no Live failure |
| Promotion rollback | Existing guarantee corrected with prepared runtime validation, journal and explicit recoveryRequired |
| Reference cleanup failure | Matrix remains verified; sourceReferenceID provides restart-safe idempotent repair |
| Truth contamination | Separate persistence/types; user-confirmed fields only; no Reference readers in retriever, profile selector or Live prompt |
| Live latency | Separate worker/URLSession; new speech cancels; no local waiting; shared remote resource risk measured |
| UI state leakage | Independent Reference presentation, attempt-scoped View; no SuggestionStore mutations from Reference |

Small design corrections chosen here: conservatively suppress all explicit-boundary References in v1; exact-only dedupe; make Phase 4 Verify visibly unavailable until Phase 5; block promotion while listening or with dirty Matrix edits; strengthen existing Matrix commit/recovery guarantees and add durable source linkage. These are reviewable plan decisions, not implemented changes. The persistence correction is necessary for the stated rollback promise and must be reviewed before Phase 5.

Residual risks: deterministic retrieval precision is imperfect; generated STAR quality/truth framing requires live semantic review; provider/model access and shared rate limits are not proven by documentation; atomic file operations cannot guarantee recovery on a failing filesystem. No implementation, build, UI, live-network or feature-acceptance claim is made by this planning document.
