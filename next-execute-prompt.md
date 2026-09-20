# Next Execute Prompt — Gemini 3.8 Flash Phase 3 Hardening

## Objective

Perform one **small Phase 3 hardening pass only** before Phase 4.

Current implementation baseline:

```text
44a3caeb6f22a3fa3eba4506464f6e58305f2842
Enqueue references only after successful live replies
```

Phase 3 architecture is accepted.

Do not start Phase 4.

Do not modify Knowledge Manager or Matrix.

This pass fixes:

1. promoted-reference overlay semantics;
2. missing production Realtime failure regressions for eligible Reference questions;
3. missing frozen-Live-state tests for Reference failure/cancellation;
4. optional completed-job bookkeeping cleanup if it can be done without changing semantics.

---

## 1. Fix promoted-reference overlay semantics

Current Phase 3 overlay always shows:

```text
Reference saved · Unverified
```

and ReferenceDetailView always shows:

```text
UNVERIFIED — AI-generated from verified background — for preparation only
```

This is wrong when ReferenceStore dedupe resolves to an existing record whose:

```swift
status == .promoted
```

A promoted Reference means a user-confirmed edited version already exists in verified Matrix knowledge.

However, the Reference record itself may still contain the original AI-generated draft. Therefore do NOT label that draft as VERIFIED.

Required semantics:

### Unverified record

Header:

```text
Reference saved · Unverified
```

Detail warning:

```text
UNVERIFIED — AI-generated from verified background — for preparation only
```

### Promoted record

Header wording equivalent to:

```text
Reference already promoted
```

Detail banner wording equivalent to:

```text
A verified edited version exists in Knowledge.
This view shows the original AI-generated reference draft.
```

Do not call the original draft “verified”.

Do not call the verified Matrix version “unverified”.

Keep Phase 3 read-only.

No Verify/Delete controls.

ReferenceDetailView may derive display state from `reference.status`.

OverlayView may resolve the stored Reference from referenceStore before choosing label.

Do not add new status enum cases.

Do not modify ReferenceModels.

---

## 2. Add production Realtime failure regression coverage for an eligible question

Current ReferenceCoordinator tests mainly use:

```swift
debugSimulateSuggestionError(...)
```

That is useful but insufficient.

Add tests using the real RealtimeClient production callback/correlation path for a question that is actually Reference-eligible.

Use an eligible behavioural question such as:

```text
Tell me about a time you handled an industrial relations dispute on the docks.
```

The exact wording may change if needed to guarantee current Router/Retriever eligibility, but the test must first assert:

```swift
coordinator.debugHasPendingReferenceContext == true
```

Then drive real Realtime events through:

- response.created
- optional output_text.delta
- response.done

Cover at minimum:

```text
status = failed
status = cancelled
status = incomplete
```

For each, assert:

- suggestion.isLoading == false
- pending Reference context cleared
- generator call count == 0
- ReferenceStore remains unchanged
- consumed marker did not advance
- same interviewer question remains retryable
- no stale Reference presentation appears

Also cover a transport/connection failure path for an eligible question, using the existing production debug transport failure helper if available.

Do not alter RealtimeClient production code.

---

## 3. Frozen Live state — Reference generation failure

Add an explicit test proving that once Live Reply itself succeeds, a later Reference generation failure cannot change Live state.

Scenario:

1. eligible question;
2. Live reply succeeds with non-empty answer;
3. capture:
   - suggestion.text
   - suggestion.mode
   - suggestion.error
   - suggestion.isLoading
   - lastConsumedThemLineID
   - lastConsumedThemAt
   - previousRetrievalContext
   - pendingRetrievalDisposition
4. fake Reference generator returns failure, for example `.timeout`;
5. wait for Reference job to settle;
6. assert all captured Live fields are unchanged;
7. only Reference presentation changes to `.failed`.

Do not let Reference failure write coordinator.statusMessage in a way that masks Live connection/listening state.

---

## 4. Frozen Live state — Reference cancellation/preemption

Add an explicit test proving cancellation/preemption of an already-running Reference job cannot corrupt the completed Q1 Live state.

Scenario:

1. Q1 eligible;
2. Q1 Live succeeds;
3. Reference generator suspends;
4. capture Q1 completed Live state:
   - consumed marker
   - previousRetrievalContext
   - suggestion.text
   - suggestion.mode
   - suggestion.error
   - suggestion.isLoading
5. Q2 arrives;
6. accepted Q2 Reply preempts Q1 Reference without awaiting;
7. assert Q1 committed marker/context are still exactly what they were immediately before Q2 request processing, except for legitimate new Q2 pending state;
8. Q1 Reference cancellation does not blank or alter Q1 suggestion text before Q2 suggestion.begin legitimately replaces it.

Be precise about point-in-time assertions so the test does not confuse expected Q2 Live-state changes with forbidden Reference-cancellation changes.

A simpler equivalent test is acceptable if it cleanly isolates the cancellation function and proves cancellation itself changes only Reference-owned state.

---

## 5. Clear completed Reference job bookkeeping if safe

Current successful/failed Reference completion may leave:

- referenceTask
- activeReferenceJobID

non-nil until the next cancellation/preemption.

This is not currently a correctness bug, but it makes state less explicit.

If it can be done safely, after a current matching Reference job reaches terminal success/failure:

- set `referenceTask = nil`
- set `activeReferenceJobID = nil`

Only do this when the terminal callback still matches the active job/epoch.

Do not change:

- saved/failed presentation
- stale completion protection
- admitted persistence semantics

If this introduces awkward task self-reference or weakens stale checks, do not force it; report why it was intentionally left unchanged.

---

## 6. Scope

Expected production changes:

- `StealthApp/Sources/Stealth/Overlay/OverlayView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift`
- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift` only if needed for safe terminal bookkeeping

Expected test changes:

- `StealthApp/Tests/StealthTests/ReferenceCoordinatorRegressionTests.swift`
- `StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift` if useful for production Realtime callback coverage

Do NOT modify:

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
- Matrix code
- KnowledgeManagerView.swift
- Interview Profile production code
- Config.swift
- run.sh

No Phase 4 code.

No Verify/Delete.

No Matrix promotion.

---

## 7. Required tests

Add or extend tests for:

### Promoted overlay/detail semantics

- unverified record -> Unverified wording
- promoted record -> promoted wording
- promoted detail clearly says verified edited version exists elsewhere and current view is original AI draft
- original promoted draft is never labelled VERIFIED

### Production Realtime failure path

Eligible Reference question +:

- failed response.done
- cancelled response.done
- incomplete response.done
- transport/connection failure

All produce:

```text
0 generator calls
0 saved Reference records
no consumed-marker advancement
question retryable
```

### Frozen state after Reference failure

Prove Live state unchanged.

### Frozen state after Reference cancellation/preemption

Prove Reference cancellation itself cannot corrupt committed Live state.

### Existing regressions

Keep all current Phase 3 tests green:

- suspended Reference does not block Live
- interviewer speech alone does not cancel
- accepted Reply/Recap/Follow-up preempts
- no-new-question Reply does not cancel
- stale generator completion does not mutate overlay/store
- admitted persistence may finish safely
- newer completed interviewer line suppresses old Reference
- profile snapshot preserved
- dedupe winner resolved correctly

Do not weaken existing assertions.

---

## 8. Verification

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

Then Debug and Release builds with signing disabled.

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 9. Pre-Commit Audit

Confirm:

1. promoted Reference draft is not mislabeled Unverified as if the verified Matrix item were unverified
2. promoted Reference draft is not mislabeled Verified
3. eligible production Realtime failed/cancelled/incomplete paths call generator zero times
4. eligible transport failure calls generator zero times
5. same failed question remains retryable
6. Reference failure cannot mutate completed Live suggestion/marker/context
7. Reference cancellation cannot mutate completed Live suggestion/marker/context
8. no RealtimeClient production changes
9. no Retriever/PromptBuilder/Router changes
10. no ReferenceStore/Generator/Persistence changes
11. no Matrix/Knowledge Manager changes
12. no live API calls
13. no Phase 4 work

---

## 10. Commit

Commit message:

```text
Harden live reference presentation and failures
```

Push to main.

Stop after this hardening pass.

Do not start Phase 4.

---

## 11. Completion Report

Report:

1. commit SHA
2. exact changed files
3. promoted vs unverified overlay wording
4. promoted detail-view wording
5. production Realtime failed/cancelled/incomplete test behavior
6. eligible transport-failure test behavior
7. frozen-Live-state failure test
8. frozen-Live-state cancellation/preemption test
9. terminal Reference job bookkeeping decision
10. focused test results
11. full XCTest result
12. Debug build result
13. Release build result
14. proof no RealtimeClient/PromptBuilder/Router/Retriever/ReferenceStore/Matrix/Knowledge Manager production changes
15. proof no live OpenAI calls
16. HEAD/origin-main sync
17. working-tree status
18. deviations from this prompt

Stop.
