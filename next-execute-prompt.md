# Next Execute Prompt — GPT-5.6 Sol Phase 5 Hardening

## Objective

Perform one **small Phase 5 hardening pass only** before Phase 6.

Current implementation baseline:

```text
e6ffd10f23f08a5764b7e3c89dfce9ddd2319f17
Promote confirmed references through Matrix knowledge
```

Phase 5 architecture and mapping are accepted.

Do **not** start Phase 6.

This pass fixes three remaining correctness/truth-safety gaps:

1. Reference promotion must be blocked when MatrixStore never loaded a valid Matrix.
2. The verification draft must be frozen while promotion is in flight and especially after verified Matrix truth has committed but Reference status cleanup failed.
3. `retryStatusUpdate` must never report an already-promoted Reference as healthy when its verified Matrix/runtime item is missing.

Use **GPT-5.6 Sol, Medium reasoning** for this task.

---

## 1. Block promotion when MatrixStore has no valid loaded Matrix

Current MatrixStore behavior on initialization failure is:

```text
loadOrBootstrapMatrix() throws
→ matrix = EditableMatrixDocument()
→ lastError = "Failed to load Matrix: ..."
```

The new promotion path currently sees that empty Matrix as clean and can build/persist a candidate from it.

That is unsafe.

Example:

```text
existing matrix.json is corrupt/unreadable
existing knowledge.json still contains valid verified knowledge
MatrixStore init fails and publishes an empty in-memory Matrix
user verifies a Reference
promotion persists empty Matrix + one promoted item
→ previous verified Matrix/runtime knowledge can be overwritten
```

The approved design requires promotion to reject a Matrix load failure.

### Add explicit Matrix readiness state

Add a narrow read-only state to MatrixStore, for example:

```swift
@Published public private(set) var isMatrixReady: Bool
```

or an equivalent enum.

Requirements:

- successful initial `loadOrBootstrapMatrix` -> ready;
- failed initial load -> not ready;
- successful `reloadFromDisk` -> ready;
- failed `reloadFromDisk` -> not ready for promotion;
- successful ordinary Matrix generation/promotion from a valid ready state keeps ready;
- do not infer readiness from `matrix.runtimeItems.isEmpty`;
- an intentionally valid empty Matrix is still ready.

Do not use a string-prefix check on `lastError` as the authoritative readiness flag.

### Promotion guard

Both:

```text
ReferencePromotionService.verifyBlockedReason
ReferencePromotionService.promote
```

must reject when Matrix is not ready.

User-facing wording equivalent to:

```text
Matrix is unavailable. Reload or repair Verified Facts before verifying a Reference.
```

The service guard is authoritative; button-disabled UI alone is not sufficient.

### No mutation on load failure

When Matrix is not ready:

- do not compile;
- do not prepare KnowledgeStore reload;
- do not call MatrixPersistence.persistGeneration;
- do not modify MatrixStore.matrix;
- do not modify KnowledgeStore;
- do not mark Reference promoted;
- preserve matrix.json bytes;
- preserve knowledge.json bytes;
- preserve verification draft.

Do not auto-bootstrap over an existing corrupt matrix file as part of Verify.

---

## 2. Matrix load-failure regression test

Add a direct test using a temporary Knowledge directory.

Prepare:

- an existing malformed/corrupt `matrix.json`;
- an existing valid `knowledge.json` containing identifiable verified knowledge;
- MatrixStore created from that MatrixPersistence;
- one unverified Reference.

Assert:

```text
MatrixStore readiness == false
Reference promotion -> failed with Matrix unavailable message
matrix.json bytes unchanged
knowledge.json bytes unchanged
KnowledgeStore active items unchanged
Reference remains unverified
no stable verified-reference runtime item created
```

Then repair the Matrix source and call the normal reload path.

Assert a successful reload restores promotion readiness.

Do not weaken existing Matrix bootstrap semantics.

---

## 3. Freeze verification content during submission

Current ReferenceVerificationView disables action buttons while `isSubmitting`, but the editable TextField/TextEditor/confirmation controls remain editable.

This creates a truth-display race.

Scenario:

```text
user confirms Draft A
→ Verify & Promote
→ Matrix truth for Draft A commits
→ ReferenceStore.markPromoted is awaiting/fails
→ user edits visible sheet to Draft B while request is in flight
→ UI enters "Verified in Matrix; Reference status needs repair"
→ visible draft can now differ from the content actually verified in Matrix
```

That must not happen.

### Required editor lock

While:

```swift
isSubmitting == true
```

disable editing of:

- title;
- Situation;
- Task;
- Action;
- Result;
- Answer verified wording;
- confirmation checkbox.

When ordinary promotion fails **before verified Matrix activation**:

```text
isSubmitting -> false
isCleanupNeeded == false
```

editing becomes available again with the exact draft and confirmation state preserved.

---

## 4. Freeze cleanup-needed draft permanently within that sheet

If promotion returns:

```swift
.statusCleanupNeeded(...)
```

verified Matrix/runtime truth already exists.

From that point until the sheet is resolved:

- all verification content fields are read-only/disabled;
- confirmation checkbox is disabled;
- no content edit may reset/change the displayed committed draft;
- normal `Verify & Promote` cannot run again;
- only `Retry status update` may perform a mutation;
- Retry remains ReferenceStore-only;
- no second Matrix compile/persist.

The displayed draft must remain the exact value that was submitted for the successful Matrix transaction.

Do not reconstruct the draft from the original AI Reference.

Do not silently change it after cleanup failure.

A small pure helper such as:

```swift
editingLocked(isSubmitting:isCleanupNeeded:)
```

is acceptable if it improves testability.

---

## 5. Add editor-lock regressions

Use pure/state-level tests; no UI automation framework.

Prove:

### In-flight

```text
isSubmitting=true
→ verification editor considered locked
```

### Cleanup-needed

```text
isCleanupNeeded=true
→ editor considered locked
→ confirmation/content mutation path is unavailable in UI
```

### Ordinary pre-commit failure

```text
promotion fails normally
→ isSubmitting=false
→ isCleanupNeeded=false
→ editor unlocked
→ edited content preserved
→ confirmation preserved
```

Also source-audit the SwiftUI view so the actual editable section and confirmation control are disabled from that lock state.

Do not merely test a helper that the view does not use.

---

## 6. Harden retryStatusUpdate linkage validation

Current `retryStatusUpdate` has this behavior:

```swift
if reference.status == .promoted {
    if promotedKnowledgeItemID == stableID {
        return .alreadyPromoted
    }
}
```

It does not re-check that the deterministic verified item still exists in both:

- MatrixStore.matrix;
- KnowledgeStore.

That conflicts with the promoted-link contract used by `promote` and `linkState`.

### Required behavior

For a Reference already marked `.promoted`:

1. `promotedKnowledgeItemID` must equal deterministic stable ID;
2. Matrix must contain stable ID;
3. KnowledgeStore must contain stable ID.

Only then return:

```swift
.alreadyPromoted(promotedItemID: stableID)
```

If linkage ID is correct but Matrix or Knowledge is missing:

```text
Verified item missing.
```

Do not recreate it.

Do not unverify the Reference.

Do not run Matrix promotion.

If linkage ID is inconsistent, preserve the existing visible inconsistent-link error.

Add direct tests for:

- promoted + correct ID + both stores present -> alreadyPromoted;
- promoted + correct ID + Matrix missing -> Verified item missing;
- promoted + correct ID + Knowledge missing -> Verified item missing;
- promoted + wrong linkage ID -> inconsistent-link failure.

---

## 7. Preserve existing Phase 5 transaction semantics

Do not change the accepted transaction:

```text
confirmed edited draft
→ stable deterministic runtime ID
→ candidate Matrix
→ MatrixCompiler
→ KnowledgeStore prepare/prevalidate
→ MatrixPersistence.persistGeneration
→ KnowledgeStore apply prepared reload
→ MatrixStore publish
→ ReferenceStore.markPromoted
```

Keep:

- STAR exact mapping;
- Answer exact mapping;
- one full normalized-title topic;
- aliases empty;
- priority 50;
- existing boundaries untouched;
- no source/question/profile AI text automatically copied as verified facts;
- deterministic stable ID;
- status-cleanup failure keeps verified Matrix truth;
- retry status does not recompile/re-persist Matrix;
- promoted Reference deletion leaves Matrix/runtime truth;
- no Router/Retriever special case.

---

## 8. Scope

Expected production changes:

- `StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift`
- `StealthApp/Sources/Stealth/Reference/ReferencePromotionService.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceVerificationView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift` only if needed to surface Matrix-unavailable blocked reason

Expected test changes:

- `StealthApp/Tests/StealthTests/ReferencePromotionTests.swift`
- MatrixStore tests only if required for readiness-state coverage

Do NOT modify:

- AppCoordinator.swift
- RealtimeClient.swift
- PromptBuilder.swift
- QuestionRouter.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- ReferenceGenerator.swift
- ReferenceEligibilityEvaluator.swift
- ReferencePersistence.swift
- ReferenceModels.swift
- MatrixCompiler.swift
- MatrixPersistence.swift
- run.sh
- Info.plist

Do not start Phase 6.

No Matrix journal.

No startup recovery framework.

No network.

---

## 9. Regression preservation

Keep all current Phase 5 tests green, including:

- confirmation resets;
- unchecked rejection;
- field bounds;
- STAR exact mapping;
- Answer exact mapping;
- Retriever sees promoted Answer;
- Live guard;
- dirty editor guards;
- clean selected fact allowed;
- Matrix/Knowledge collision handling;
- already-promoted idempotence;
- compile/prevalidation/persistence atomicity;
- candidate fact ID retry stability;
- status cleanup + Reference-only retry;
- restart-style unverified collision does not guess repair;
- boundary preservation;
- promoted Reference delete isolation.

Keep all Phase 1–4 focused regression suites green.

---

## 10. Verification

Run focused:

- ReferencePromotionTests
- ReferenceManagerTests
- ReferenceStoreTests
- MatrixStoreTests
- MatrixCompilerTests
- MatrixPersistenceTests
- KnowledgeStoreTests
- ReferenceCoordinatorRegressionTests
- AppCoordinatorRegressionTests
- KnowledgeRetrieverTests

Then full XCTest.

Then Debug and Release builds with signing disabled.

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 11. Pre-Commit Audit

Confirm:

1. failed Matrix initial load cannot promote
2. failed Matrix reload cannot promote
3. valid empty Matrix can still be promotion-ready
4. Matrix readiness is explicit state, not inferred from item count
5. Matrix-load failure promotion changes zero disk/runtime/Reference truth
6. verification fields are locked while submitting
7. confirmation is locked while submitting
8. cleanup-needed sheet cannot edit committed draft
9. ordinary pre-commit failure unlocks draft without losing edits/confirmation
10. retryStatusUpdate validates Matrix + Knowledge for already-promoted Reference
11. retryStatusUpdate never recreates a missing verified item
12. no second Matrix persistence during status repair
13. no AppCoordinator/Realtime/Router/Retriever changes
14. no Matrix journal/recovery framework
15. no live API calls
16. no Phase 6 work

---

## 12. Commit

Commit message:

```text
Harden reference promotion truth guards
```

Push to `main`.

Stop after this pass.

Do not start Phase 6.

---

## 13. Completion Report

Report:

1. commit SHA
2. exact changed files
3. Matrix readiness-state design
4. initial-load failure behavior
5. reload-failure behavior
6. valid-empty-Matrix behavior
7. verification editor lock behavior
8. cleanup-needed lock behavior
9. ordinary failure draft preservation
10. retryStatusUpdate linkage checks
11. focused test results
12. full XCTest count/result
13. Debug build result
14. Release build result
15. proof no AppCoordinator/Realtime/Router/Retriever/MatrixPersistence production changes
16. proof no live OpenAI calls
17. HEAD/origin-main sync
18. working-tree status
19. deviations

Stop.
