# Next Execute Prompt — Gemini 3.8 Flash Phase 3 Final Performance / Provenance Hardening

## Objective

Perform one **final Phase 3 hardening pass only** before Phase 4.

Current implementation baseline:

```text
f2fe50758548d9167ff1684b5618f4c383a0f85c
Harden live reference presentation and failures
```

Phase 3 architecture is accepted.

Do **not** start Phase 4.

This pass closes four remaining gaps:

1. exact dedupe must happen **before** Reference network generation;
2. known-unwritable / busy / full ReferenceStore states must not trigger wasted network generation;
3. sourceBoundaryItemIDs must correctly capture selected items that carry boundary text even if the item itself is not a hard-boundary item;
4. regression coverage must lock these behaviors without changing frozen Live semantics.

The product priority remains:

```text
Live interview performance first.
Optional Reference work must never add avoidable network work or contaminate verified provenance.
```

---

## 1. Pre-network exact dedupe is mandatory

The approved design requires dedupe before the Reference model call.

Current Phase 3 flow always generates first and lets `ReferenceStore.saveGenerated` dedupe afterward.

Change the background post-success Reference flow so that, after the Live answer is already committed and the Reference job has passed stale-token checks:

```text
exact duplicate lookup in ReferenceStore
→ if duplicate exists:
     recordOccurrence(...)
     DO NOT call ReferenceGenerator
→ else:
     continue to generator
```

Use only the existing store-owned exact policy:

```swift
referenceStore.findDuplicate(
    question:route:kind:profileID:
)
```

and:

```swift
await referenceStore.recordOccurrence(...)
```

Do not reimplement or copy the dedupe key in AppCoordinator.

Do not add fuzzy/semantic matching.

### Duplicate behavior

For an exact duplicate:

- generator call count = 0;
- no new Reference UUID is created;
- occurrenceCount increments through ReferenceStore;
- title / Reference Answer / STAR / source provenance remain unchanged;
- promoted status/linkage remain unchanged;
- presentation resolves to the existing winner ID;
- overlay uses that winner's current status;
- promoted duplicate is **never regenerated**.

Presentation may move:

```text
preparing → saved(existing winner ID)
```

or use another equivalent Reference-only transition.

Do not block Live while occurrence persistence runs.

### Preemption / stale behavior

The occurrence update is still optional background work.

Before admitting `recordOccurrence`:

- validate jobID / epoch / lifecycle tokens.

Once `recordOccurrence` has been admitted to the store and its persistence is in flight, an accepted newer Live action may invalidate the old overlay/job token, but the admitted atomic update may finish.

After it finishes:

- stale old result must not overwrite newer overlay presentation.

Preserve the current admitted-persistence semantics already tested for generated References.

---

## 2. Do not call the generator when Reference persistence is already known to be unavailable

Before a **new** Reference network generation, inspect the current ReferenceStore state on MainActor.

### Read-only / corrupt store

If:

```swift
referenceStore.isWritable == false
```

then:

- do not call ReferenceGenerator;
- do not queue work;
- leave Live success untouched;
- show a short Reference-only unavailable/failed state.

Do not overwrite the store's warning.

Do not write the corrupt file.

### Busy store

If:

```swift
referenceStore.isBusy == true
```

and there is no already-admitted mutation owned by this same Reference job:

- skip optional Reference generation;
- generator call count = 0;
- no queue;
- no wait before Live continues;
- use a short Reference-only unavailable/busy presentation.

Do not wait for the busy operation.

### Full store

If:

```swift
referenceStore.references.count >= ReferenceValidator.maxRecords
```

and **no exact duplicate exists**:

- do not call ReferenceGenerator;
- do not evict records;
- do not queue;
- show Reference-only unavailable/full state.

If an exact duplicate exists, `recordOccurrence` is still allowed even at the 200-record cap.

### Races

These checks are optimization/admission checks, not a substitute for ReferenceStore validation.

If the store becomes busy/unwritable/full after preflight:

- existing save failure handling remains authoritative;
- Live answer remains successful;
- do not retry network generation automatically.

---

## 3. Keep all preflight work off the Live latency path

The Live callback order remains:

```text
suggestion.finish()
→ consumed marker commit
→ retrieval context commit/clear
→ listening status update
→ schedule optional Reference task
→ return
```

Do not await:

- duplicate occurrence persistence;
- ReferenceStore mutation;
- ReferenceGenerator;
- JSON encoding;
- filesystem I/O

inside the Live completion callback.

In-memory exact lookup is allowed only inside the already-scheduled optional Reference post-processing path.

Do not move disk/network work into `requestSuggestion`.

---

## 4. Fix sourceBoundaryItemIDs provenance

Current coordinator mapping uses only:

```swift
item.isBoundary
```

to populate sourceBoundaryItemIDs.

That misses ordinary selected KnowledgeItems whose:

```swift
item.boundaries.isEmpty == false
```

Examples in current knowledge include regular items such as ERP / WMS / planning records that carry factual limits.

For every ID already admitted to `sourceKnowledgeItemIDs`, include it in `sourceBoundaryItemIDs` when:

```swift
item.isBoundary || !item.boundaries.isEmpty
```

Requirements:

- sourceBoundaryItemIDs must remain a subset of sourceKnowledgeItemIDs;
- preserve sourceKnowledgeItemIDs order;
- preserve sourceBoundaryItemIDs deterministic source order;
- no duplicates;
- continue excluding `profile.core` from personal sourceKnowledgeItemIDs under the existing Phase 3 rule;
- do not add arbitrary item IDs solely because similar boundary text exists elsewhere;
- do not change Retriever output;
- do not change ReferenceGenerator validation.

The actual `boundaries: [String]` sent to ReferenceGenerator must remain the complete retrieved boundary text snapshot.

---

## 5. Grouped candidate provenance

For grouped behavioural / personal fallback:

- sourceKnowledgeItemIDs already include the grouped selected item IDs;
- if a grouped candidate's underlying KnowledgeItem has non-empty boundaries, its item ID must also appear in sourceBoundaryItemIDs;
- keep each `ReferenceGenerationCandidate.boundaries` intact;
- do not flatten candidate stories;
- do not invent a separate provenance mapping.

Add a deterministic regression fixture if current bundled knowledge does not guarantee a stable eligible case.

---

## 6. Existing promoted-reference semantics remain frozen

Do not regress the latest Phase 3 hardening.

For exact duplicate where existing winner is `.promoted`:

```text
ReferenceGenerator call count = 0
ReferenceStore.recordOccurrence updates count only
status remains promoted
promotedKnowledgeItemID remains unchanged
overlay = Reference already promoted
detail = original AI draft + verified edited version exists in Knowledge
```

Do not overwrite the original draft with newly generated text because there must be no new generation.

---

## 7. AppCoordinator structure

You may refactor the private Reference post-success flow for clarity, for example:

```text
startReferencePostProcessing(...)
  → exact duplicate?
      yes → record occurrence path
      no  → store admission preflight
             → generator path
```

Keep all job/epoch stale checks.

Do not create a second coordinator or a generic job queue.

Only one optional Reference job remains active.

Do not alter:

- consumed-marker state machine;
- pendingRetrievalDisposition semantics;
- previousRetrievalContext semantics;
- Realtime request/response correlation;
- new-question suppression;
- accepted action preemption;
- no-new-question Reply behavior.

---

## 8. Scope

Expected production change:

- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift`

Test changes:

- `StealthApp/Tests/StealthTests/ReferenceCoordinatorRegressionTests.swift`

Only change Overlay / ReferenceDetailView if a tiny presentation correction is genuinely required by the new zero-generation duplicate path. Existing wording should normally remain unchanged.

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
- Info.plist

No Phase 4 code.

No Verify/Delete.

No Matrix promotion.

---

## 9. Required tests — exact duplicate before network

### Unverified duplicate

1. prepopulate ReferenceStore with one unverified exact-match record;
2. run eligible Live Reply successfully;
3. wait for Reference post-processing;
4. assert:
   - generator call count == 0;
   - exactly one Reference remains;
   - same reference ID;
   - occurrenceCount incremented by 1;
   - existing title / answer / STAR unchanged;
   - presentation resolves existing ID;
   - status remains unverified.

### Promoted duplicate

1. prepopulate exact-match promoted record with promotedKnowledgeItemID;
2. run eligible Live Reply successfully;
3. assert:
   - generator call count == 0;
   - same record ID;
   - occurrenceCount increments;
   - status remains promoted;
   - promotedKnowledgeItemID unchanged;
   - AI draft content unchanged;
   - presentation resolves promoted existing ID.

Update any existing test that currently expects a second model generation for an exact duplicate. The new correct contract is **zero network generation on exact duplicate**.

---

## 10. Required tests — ReferenceStore admission preflight

### Read-only

Use test persistence/load state to make ReferenceStore read-only.

Eligible successful Live:

- generator call count == 0;
- no new record;
- Live suggestion/marker/context remain successful;
- Reference presentation becomes unavailable/failed only.

### Busy

Use a controlled suspended ReferenceStore mutation/load to keep:

```swift
referenceStore.isBusy == true
```

Eligible successful Live:

- must not wait for busy store;
- generator call count == 0;
- no queued generation;
- Live state unchanged.

Use continuations/gates rather than arbitrary sleeps.

### Full store

Load a valid 200-record ReferenceDocument with no exact match for the incoming question.

Eligible successful Live:

- generator call count == 0;
- record count remains 200;
- no eviction;
- Live state successful.

Then separately prove:

```text
full store + exact duplicate
→ recordOccurrence allowed
→ generator call count 0
→ occurrenceCount increments
```

---

## 11. Required tests — boundary provenance

Add a test with an eligible Reference request whose sourceKnowledgeItemIDs include a regular non-boundary item containing one or more boundaries.

Assert the captured fake generator request contains:

```text
sourceKnowledgeItemIDs includes item ID
sourceBoundaryItemIDs includes same item ID
boundaries includes the boundary text
```

Also assert:

- sourceBoundaryItemIDs subset sourceKnowledgeItemIDs;
- no duplicate IDs;
- profile.core remains excluded from personal source provenance under the current rule.

Add grouped-candidate coverage if needed to prove an ordinary behavioural candidate with boundary text is captured.

Do not mutate production knowledge.json merely to make this test pass. A small test fixture KnowledgeDocument is preferred.

---

## 12. Required regression preservation

All existing Phase 3 behaviors must remain green:

- Live success occurs before Reference work;
- failed/cancelled/incomplete/transport Live creates no Reference;
- empty Live answer creates no Reference;
- retry works;
- newer completed interviewer line suppresses old Reference;
- interviewer speech alone does not cancel active Reference;
- accepted Reply/Recap/Follow-up preempts without awaiting;
- no-new-question Reply does not cancel;
- suspended Reference never blocks Live;
- stale generator completion cannot mutate current overlay;
- admitted persistence may finish without overlay corruption;
- Reference failure cannot mutate completed Live state;
- Reference cancellation cannot mutate completed Live state;
- profile snapshot remains immutable;
- promoted/unverified overlay semantics remain correct;
- terminal Reference bookkeeping remains correct.

Do not weaken existing assertions.

---

## 13. Verification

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

Then run full XCTest.

Then Debug and Release builds with signing disabled.

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 14. Pre-Commit Audit

Confirm:

1. exact duplicate check occurs before ReferenceGenerator
2. unverified duplicate calls generator zero times
3. promoted duplicate calls generator zero times
4. duplicate occurrence persistence remains stale-safe
5. full store duplicate can still update occurrence
6. read-only store calls generator zero times
7. busy store calls generator zero times
8. full nonduplicate store calls generator zero times
9. none of these conditions affect Live answer success
10. sourceBoundaryItemIDs includes ordinary selected items with boundary text
11. sourceBoundaryItemIDs remains subset of sourceKnowledgeItemIDs
12. grouped candidate boundaries preserve provenance
13. no RealtimeClient change
14. no Router/Retriever/PromptBuilder change
15. no ReferenceStore/Generator/Persistence/Models change
16. no Matrix/Knowledge Manager change
17. no Phase 4 work
18. no live API calls

---

## 15. Commit

Commit message:

```text
Avoid redundant reference generation
```

Push to main.

Stop after this pass.

Do not start Phase 4.

---

## 16. Completion Report

Report:

1. commit SHA
2. exact changed files
3. exact pre-network dedupe flow
4. unverified duplicate test result
5. promoted duplicate test result
6. read-only zero-generator behavior
7. busy zero-generator behavior
8. full-store zero-generator behavior
9. full-store duplicate occurrence behavior
10. sourceBoundaryItemIDs mapping change
11. boundary-provenance tests
12. focused test results
13. full XCTest result
14. Debug build result
15. Release build result
16. proof no RealtimeClient/Router/Retriever/PromptBuilder/ReferenceStore/Generator/Matrix changes
17. proof no live OpenAI calls
18. HEAD/origin-main sync
19. working-tree status
20. deviations from this prompt

Stop.
