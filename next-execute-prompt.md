# Next Execute Prompt — Gemini 3.8 Flash Phase 3: Post-Success Live Reference Integration + Overlay

## Objective

Implement **Phase 3 only** of the approved Unverified Reference / Prep Knowledge feature.

Current accepted baseline:

```text
e729ab4b86cac3fa6dbcba05135978c5b4193628
Clarify reference safety boundaries
```

Authoritative documents:

- `docs/UNVERIFIED_REFERENCE_DESIGN.md`
- `docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md`

Phases 1 and 2 are now frozen.

This phase integrates the already-approved Reference subsystem into the Live interview flow **without adding latency to the Live answer path**.

The feature goal is interview performance:

```text
Live Reply first
→ successful non-empty completion
→ optional background Reference generation
→ save UNVERIFIED Reference
→ lightweight overlay status / read-only view
```

Do not implement Knowledge Manager browsing, Verify, Delete UI, or Matrix promotion in this phase.

---

## 1. Implementation Agent

This task is for **Gemini 3.8 Flash**.

Implement one bounded Phase 3 commit only.

Do not redesign Router, Retriever, PromptBuilder, Realtime, Reference generator, or persistence.

If a true architecture blocker appears, stop and report it rather than broadening scope.

---

## 2. Expected Production Changes

Modify:

- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift`
- `StealthApp/Sources/Stealth/Overlay/OverlayView.swift`

Add:

- `StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift`

You may add a small private/helper type in AppCoordinator.swift or ReferenceDetailView.swift if needed.

Do not modify production code in:

- RealtimeClient.swift
- PromptBuilder.swift
- QuestionRouter.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- KnowledgeItem.swift
- ReferenceGenerator.swift
- ReferenceEligibilityEvaluator.swift
- ReferenceStore.swift
- ReferencePersistence.swift
- ReferenceModels.swift
- MatrixStore.swift
- MatrixPersistence.swift
- MatrixCompiler.swift
- EditableMatrixDocument.swift
- KnowledgeManagerView.swift
- InterviewProfile persistence/editor code
- Config.swift
- run.sh
- Info.plist

No Phase 4 or Phase 5 code.

---

## 3. AppCoordinator Dependencies

Add retained dependencies to AppCoordinator:

```swift
let referenceStore: ReferenceStore
private let referenceGenerator: any ReferenceGenerating
```

Update initializer so both are injectable.

Recommended shape:

```swift
init(
    knowledgeStore: KnowledgeStore = KnowledgeStore(),
    profileStore: InterviewProfileStore? = nil,
    referenceStore: ReferenceStore? = nil,
    referenceGenerator: (any ReferenceGenerating)? = nil
)
```

Production defaults may use:

```swift
ReferenceStore()
ReferenceGenerator()
```

Tests must inject:

- in-memory / fake `ReferencePersisting` through ReferenceStore;
- fake `ReferenceGenerating`.

Existing AppCoordinator regression tests must not start real Reference HTTP or write real Application Support.

Do not create a second coordinator.

---

## 4. Reference Presentation State

Add an AppCoordinator-owned independent presentation state.

Recommended:

```swift
enum ReferencePresentation: Equatable {
    case idle
    case preparing(attemptID: UUID)
    case saved(attemptID: UUID, referenceID: UUID)
    case failed(attemptID: UUID, message: String)
}
```

Publish it independently:

```swift
@Published private(set) var referencePresentation: ReferencePresentation = .idle
```

Reference state must never mutate:

- `SuggestionStore.text`
- `SuggestionStore.mode`
- `SuggestionStore.error`
- `SuggestionStore.isLoading`
- Live consumed marker
- pendingConsumedMarker
- pendingRetrievalDisposition
- previousRetrievalContext
- RealtimeClient request/response correlation

Reference errors are **Reference-only** errors.

Do not put Reference errors into `statusMessage` if doing so would replace the important Live connection/listening state.

---

## 5. Pending Reference Context

Add a private immutable snapshot type, for example:

```swift
private struct PendingReferenceContext: Sendable
```

It must capture at Live request time:

- attemptID
- original question text
- ReferenceRoute
- QuestionRoute if needed locally
- ReferenceKind
- ReferenceGapReason
- verifiedEvidence
- verifiedOutcomes
- verifiedBridges
- grouped ReferenceGenerationCandidate values
- boundaries
- sourceKnowledgeItemIDs
- sourceBoundaryItemIDs
- immutable ActiveInterviewContext snapshot or equivalent compact fields
- the interviewer consumed-marker ID/time associated with this Live request

It must not contain a full JD.

It must not retain mutable Retriever/Transcript state as its source of truth.

The completed Live answer is added only after successful Live completion.

### Source mapping

Use the already-retrieved `RetrievedKnowledge` from the Live request. Do not retrieve again later.

For grouped candidates:

```swift
retrieved.exampleCandidates
→ ReferenceGenerationCandidate
```

Preserve candidate boundaries; do not flatten different candidates into one synthetic factual event.

For source knowledge IDs:

- use retrieved item IDs relevant to the snapshot;
- exclude `profile.core` from personal provenance;
- keep max bounds compatible with Phase 2 generator.

For source boundary IDs:

- derive from source item IDs whose current KnowledgeItem is boundary-backed / `isBoundary == true`;
- preserve all boundary constraints supplied to the generator;
- explicit boundary-trigger cases should already be ineligible via ReferenceEligibilityEvaluator.

Role/profile context is relevance context only.

---

## 6. Eligibility Timing

For Reply only, after:

```text
assemble
→ route
→ retrieve
```

evaluate:

```swift
ReferenceEligibilityEvaluator.evaluate(
    question: assembled,
    route: route,
    retrieved: retrieved,
    knowledgeAvailable: ...
)
```

`knowledgeAvailable` is true only when KnowledgeStore is ready.

If eligibility is nil:

- do not create PendingReferenceContext;
- normal Live behavior remains unchanged.

If eligible:

- create the immutable pending snapshot before Live streaming begins;
- do **not** call ReferenceGenerator yet;
- do **not** access disk;
- do **not** encode Reference JSON;
- do **not** wait on ReferenceStore.

Reference work must not enter the Live request latency path.

Recap and Follow-up do not create Reference eligibility.

---

## 7. Live Success Gate

Reference generation may start only after the existing Live suggestion completes successfully and has a **non-empty final answer**.

The existing successful Live behavior must remain first and authoritative:

```text
suggestion.finish()
→ commit consumed marker
→ apply pending retrieval disposition
→ update normal listening status
```

Then, and only then, consider starting Reference work.

Do not start Reference generation on:

- failed response
- cancelled response
- incomplete response
- timeout
- transport error
- empty successful response
- audio failure
- connection failure

Every Live failure path must clear that attempt's pending Reference snapshot.

A Retry of the same interviewer question must be able to succeed later and then generate at most one saved Reference, subject to exact dedupe.

---

## 8. Suppress Stale Post-Success Generation When a Newer Completed Interviewer Line Already Exists

This is mandatory.

Scenario:

```text
Q1 interviewer line
→ Reply for Q1 starts streaming
→ interviewer asks Q2 before Q1 answer finishes
→ Q2 completed Them line is already in transcript
→ Q1 Live answer finishes
```

Expected:

- Q1 Live success still commits its normal consumed marker and retrieval context;
- **do not start Q1 Reference generation**, because the interview has already moved on and Live performance for Q2 is now higher priority;
- Q2 remains available for the next Reply.

Use the immutable consumed marker snapshot and current completed transcript lines to detect a newer completed `.them` line.

Do not use partial transcript alone for this suppression.

Do not consume or delete Q2.

Add a direct regression test.

---

## 9. Background Reference Job State

Add private job state such as:

```swift
private var pendingReferenceContext: PendingReferenceContext?
private var referenceTask: Task<Void, Never>?
private var activeReferenceJobID: UUID?
private var referenceEpoch = UUID()
```

Names may differ, but semantics must be explicit.

Only one active optional Reference generation job is needed in v1.

### Start

On eligible successful Live completion:

1. capture the final non-empty Live answer;
2. create `ReferenceGenerationRequest` from the immutable pending snapshot;
3. set `referencePresentation = .preparing(attemptID)`;
4. start a background Task;
5. immediately return to normal Live behavior.

Do not await generation in the Live completion callback.

---

## 10. Preemption Rules

Interview performance always wins.

### Do NOT cancel merely because interviewer speech starts

These events alone do not cancel an already-running Reference:

- `.them` transcript delta
- new partial Them transcript
- new completed Them line by itself

This allows a useful Reference to finish while the interviewer gives a short acknowledgement or begins the next question.

### Cancel/preempt only when a new higher-priority assistant action is actually accepted

Before starting a newly accepted:

- Reply
- Recap
- Follow-up

cancel/invalidate an active Reference job **without awaiting cancellation**.

For Reply, cancel only after all guards prove there is an actual new question and the new Live request is about to begin.

A Reply press with:

```text
No new interviewer question detected yet.
```

must not destroy useful Reference work.

For Recap/Follow-up, cancel when the action passes the normal running/loading/connection guards and is about to start.

Also cancel/invalidate Reference work on:

- Stop
- restart/lifecycle invalidation
- fatal system-audio failure
- session termination
- connection teardown when cleanup requires it

Mic-only failure remains nonfatal as today.

Do not await Reference cancellation before starting Live model work.

---

## 11. Stale Completion Protection

A fake or real Reference generator may ignore cancellation and return late.

Late/stale completion must not:

- update current Reference overlay state;
- attach to a newer interviewer question;
- alter Live suggestion;
- alter consumed marker;
- alter previousRetrievalContext.

Use attemptID/jobID/referenceEpoch/lifecycle tokens.

Before:

- starting generation;
- accepting generated output;
- admitting store mutation;
- updating presentation;

validate the current tokens.

### Persistence admission

Once a valid generated result has already been admitted into `ReferenceStore.saveGenerated` before preemption, its atomic save may finish.

That saved old Reference is allowed to remain associated with its original immutable question.

However, a late old save must not overwrite the overlay state for a newer attempt.

Do not build a waiting queue.

---

## 12. Constructing UnverifiedReference

After generator returns valid `ReferenceGeneratedContent`, construct an app-owned `UnverifiedReference`.

Required:

- new UUID for a new Reference record;
- status = `.unverified`;
- kind from eligibility;
- title from generated content;
- originalQuestion from immutable snapshot;
- associatedQuestions initially empty;
- ReferenceRoute from immutable route;
- referenceAnswer from generated content;
- STAR from generated content;
- sourceKnowledgeItemIDs from snapshot;
- sourceBoundaryItemIDs from snapshot;
- profile metadata from immutable profile snapshot;
- gapReason from eligibility;
- occurrenceCount = 1;
- createdAt / updatedAt / lastSeenAt = same whole-second timestamp;
- promotedKnowledgeItemID = nil.

Pass it through:

```swift
await referenceStore.saveGenerated(reference)
```

ReferenceStore owns exact dedupe.

Do not duplicate dedupe logic in AppCoordinator.

If ReferenceStore merges with an existing exact duplicate, determine the saved/reference row for presentation using the store's exact dedupe lookup after save.

Do not assume the newly-created UUID survived dedupe.

---

## 13. Profile Snapshot Semantics

Profile switching after a Live request starts must not change the Reference context for that request.

Example:

```text
Q1 starts under Profile A
→ user switches to Profile B
→ Q1 Live completes
→ Reference saved
```

Expected Reference metadata remains Profile A.

If Profile A is later deleted, the saved Reference still retains its historical profile metadata.

Do not re-read active profile during background generation.

---

## 14. Reference Store Failure

Reference persistence/generation failure must not fail the interview answer.

Expected:

```text
Live Reply succeeds
Reference generation/save fails
→ Live suggestion remains successful
→ consumed marker remains committed
→ previousRetrievalContext remains committed
→ referencePresentation = failed(...)
```

Use a short non-sensitive failure message.

Never expose:

- API key
- Authorization header
- full model request body

Do not replace coordinator Live connection status.

---

## 15. Overlay UX

Extend the existing OverlayView below/after the normal suggestion card.

Reference UI is strictly secondary.

### Preparing

Show compact non-blocking state:

```text
Preparing reference…
```

with a small progress indicator.

It must not disable:

- Reply
- Recap
- Follow-up
- Copy
- Start/Stop

### Saved

Show:

```text
Reference saved · Unverified
[View]
```

### Failed

Show small secondary text:

```text
Reference unavailable
```

Optionally include a short safe reason.

Do not show it as the Live suggestion error.

### View

Add/reuse:

```swift
ReferenceDetailView
```

In Phase 3 it is read-only.

Inline expansion in the existing overlay only.

Collapsed by default.

Bounded scroll height approximately 220 pt.

Required persistent warning:

```text
UNVERIFIED — AI-generated from verified background — for preparation only
```

Display:

- Original Question
- Reference Answer
- for STAR: labelled Situation / Task / Action / Result

No Verify button in Phase 3.

No Delete button in Phase 3.

No separate new window.

No Knowledge Manager integration yet.

### Copy behavior

The existing footer Copy action must continue to copy **only**:

```swift
suggestion.text
```

Never copy Reference text automatically.

---

## 16. Overlay Stale-State Behavior

Clear/collapse old Reference presentation when a new accepted assistant action begins.

But do not cancel a background job merely because new interviewer speech arrives.

If an older already-admitted store save completes after a newer attempt starts:

- stored record may remain;
- overlay must stay on the newer attempt state.

If Reference record is unavailable/deleted later, View must fail gracefully.

---

## 17. Test Infrastructure

Add:

- `StealthApp/Tests/StealthTests/ReferenceCoordinatorRegressionTests.swift`

Extend:

- `StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift`

Existing AppCoordinator test setup must inject:

- in-memory Reference persistence or equivalent test-only fake;
- fake ReferenceGenerating.

No AppCoordinator test may:

- write real Application Support references.json;
- use real Keychain for Reference generation;
- make HTTP calls.

A controlled fake generator must support:

- immediate success;
- immediate failure;
- suspend until explicitly released;
- cancellation observation;
- intentionally ignore cancellation and complete late.

---

## 18. Required Regression Tests — Live Success / Failure

Must prove:

### Successful eligible Live

```text
eligible question
→ Live completion with non-empty answer
→ normal marker/context commit occurs
→ generator called exactly once after Live success
→ Reference saved
→ presentation saved
```

### Failed Live

For each relevant failure path:

- failed
- cancelled
- incomplete
- timeout / transport failure

Expected:

```text
0 generator calls
0 Reference records
pending Reference snapshot cleared
same interviewer question remains retryable
```

### Empty completion

Successful completion with empty/whitespace final suggestion:

- no generator call;
- no saved Reference.

### Retry

```text
attempt 1 fails
→ no Reference
attempt 2 same question succeeds
→ exactly one generation/save
```

---

## 19. Required Regression Tests — Frozen Live State

Capture these immediately before and after Reference success/failure/cancel:

- consumed marker ID/date
- pending retrieval disposition
- previousRetrievalContext
- suggestion.text
- suggestion.mode
- suggestion.error
- suggestion.isLoading
- Live Realtime outgoing event state/count where practical

Reference activity must not change them.

The only Reference-owned changes are:

- ReferenceStore
- referencePresentation
- Reference task/token state

---

## 20. Required Regression Tests — Concurrency / Priority

### Suspended Reference must not block new Live Reply

1. Q1 eligible Live succeeds.
2. fake Reference generator suspends indefinitely.
3. Q2 completed interviewer question arrives.
4. press Reply.
5. assert Q2 Live request begins/emits without releasing Q1 Reference generator.
6. Q1 Reference job is cancelled/invalidated without awaiting.
7. Q2 Live state remains normal.

### New interviewer speech alone does not cancel

1. Q1 Reference generation is suspended.
2. append Them partial/delta and/or commit a new interviewer line.
3. do not request Reply yet.
4. assert Reference generator has not been cancelled merely because speech arrived.

### New accepted Recap / Follow-up preempts

- active Reference suspended;
- request Recap or Follow-up;
- Reference invalidated/cancelled;
- Live action starts immediately.

### No-new-question Reply does not cancel

- active Reference suspended;
- press Reply with no new completed Them line;
- normal “No new interviewer question detected yet.” behavior;
- Reference remains active.

---

## 21. Required Regression Tests — Stale Completion

### Generator ignores cancellation

1. old Reference job starts;
2. new accepted Live action preempts it;
3. fake ignores cancellation and returns old content late;
4. assert no stale overlay overwrite;
5. assert no mutation if old result had not been admitted before preemption.

### Admitted persistence may finish

Use a controlled delayed Reference persistence:

1. generated result admitted to `saveGenerated`;
2. persistence suspends;
3. a newer Live action starts;
4. release old persistence;
5. old record may be saved with old immutable question;
6. newer overlay state must not be overwritten.

---

## 22. Required Regression Test — Newer Completed Interviewer Line Before Old Live Completion

This is mandatory.

```text
Q1 → Reply starts
Q2 completed Them line arrives before Q1 response.done
Q1 response.done succeeds
```

Assert:

- Q1 normal Live marker/context commit remains correct;
- Q2 remains unconsumed and available;
- Q1 Reference generator call count remains zero;
- no Q1 Reference record is created.

This suppression is about interview pace, not truth safety.

---

## 23. Required Regression Tests — Profile Snapshot

- eligible Q1 under Profile A;
- switch active profile to B before Reference generation completes;
- saved Reference retains A metadata.

Also test no active profile:

- all profile metadata stays nil.

Do not persist full JD.

---

## 24. Required Regression Tests — Overlay/Presentation State

At coordinator-state level prove:

- idle → preparing → saved
- idle → preparing → failed
- new accepted attempt clears old saved/failed presentation
- stale old completion cannot replace newer presentation
- saved reference ID resolves to actual stored record
- dedupe save presentation resolves the existing winner, not necessarily the candidate UUID

For SwiftUI, keep tests at small pure/helper/state level if possible; do not add a UI-testing framework.

---

## 25. Existing Regression Scope

Run focused:

- ReferenceCoordinatorRegressionTests
- AppCoordinatorRegressionTests
- ReferenceGenerationContractTests
- ReferenceEligibilityTests
- ReferenceStoreTests
- ReferencePersistenceTests
- KnowledgeRetrieverTests
- RealtimeClientLifecycleTests
- RealtimeClientSessionPayloadTests

Then run the full XCTest suite.

Do not weaken old tests.

---

## 26. Build Verification

From `StealthApp`:

```sh
xcodegen generate
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug CODE_SIGNING_ALLOWED=NO test
```

Then Debug and Release builds with signing disabled.

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 27. Pre-Commit Audit

Verify:

1. Reference generation starts only after successful non-empty Live completion
2. no failed/cancelled/incomplete/timeout Live creates Reference
3. newer completed interviewer line suppresses old post-success Reference generation
4. ordinary interviewer speech alone does not cancel Reference
5. accepted new Reply/Recap/Follow-up preempts without awaiting
6. no-new-question Reply does not cancel Reference
7. suspended Reference never blocks Live
8. stale generator completion cannot mutate current overlay
9. admitted old persistence may finish without overlay corruption
10. Reference never mutates suggestion state
11. Reference never mutates consumed marker/retrieval context
12. immutable old profile snapshot is preserved
13. exact dedupe remains ReferenceStore-owned
14. Overlay warning clearly says UNVERIFIED/preparation-only
15. Copy remains Live-suggestion-only
16. no RealtimeClient change
17. no PromptBuilder/Router/Retriever change
18. no Matrix/Knowledge Manager change
19. tests use fake generator + non-production Reference persistence
20. no live Reference HTTP call in tests

---

## 28. Commit

Commit message:

```text
Enqueue references only after successful live replies
```

Push to main.

Do not start Phase 4.

---

## 29. Completion Report

Report:

1. commit SHA
2. exact changed/new files
3. AppCoordinator dependency injection design
4. PendingReferenceContext fields
5. exact eligibility timing
6. exact Live success gate
7. newer-buffered-question suppression logic
8. preemption/cancellation logic
9. stale-completion protection
10. generated Reference construction and dedupe handling
11. profile snapshot handling
12. overlay state/UI behavior
13. focused test counts/results
14. full XCTest count/result
15. Debug build result
16. Release build result
17. proof no RealtimeClient/PromptBuilder/Router/Retriever/Matrix/Knowledge Manager changes
18. proof tests made no live OpenAI calls
19. HEAD/origin-main sync
20. working-tree status
21. deviations from this prompt

Stop after Phase 3.

Do not start Phase 4.
