# Next Execute Prompt — Gemini 3.8 Flash Phase 5: Confirmed Reference Promotion into Matrix Knowledge

## Objective

Implement **Phase 5 only** of the approved Unverified Reference / Prep Knowledge feature.

Current accepted baseline:

```text
ae4bdf60efbb203079d5d57eefd2eefbe9f29cd9
Harden reference manager shared state
```

Phases 1–4 are frozen.

Authoritative documents:

- `docs/UNVERIFIED_REFERENCE_DESIGN.md`
- `docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md`

Phase 5 enables the previously-disabled Verify workflow.

A Reference becomes verified only after the user edits/confirms it and the confirmed content has successfully passed through the existing Matrix compiler/persistence/runtime reload path.

Do **not** redesign Matrix persistence into a journal/transaction subsystem.

Do **not** change Live Reference generation.

Do **not** let original AI-generated text enter verified Knowledge unless the user explicitly confirms the edited verification draft.

---

## 1. Implementation Agent

This task is for **Gemini 3.8 Flash**.

Implement one bounded Phase 5 commit only.

Do not start Phase 6.

If a genuine architecture blocker appears, stop and report it instead of widening scope.

---

## 2. Expected Production Changes

Add:

- `StealthApp/Sources/Stealth/Reference/ReferenceVerificationView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferencePromotionService.swift`

Modify only as needed:

- `StealthApp/Sources/Stealth/Reference/ReferenceManagerView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceStore.swift`
- `StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift`
- `StealthApp/Sources/Stealth/Knowledge/KnowledgeStore.swift`
- `StealthApp/Sources/Stealth/KnowledgeManager/KnowledgeManagerView.swift`
- `StealthApp/Sources/Stealth/StealthApp.swift`

Do not modify production code in:

- AppCoordinator.swift
- RealtimeClient.swift
- PromptBuilder.swift
- QuestionRouter.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- KnowledgeItem.swift unless a compile-only access-level change is strictly required
- ReferenceGenerator.swift
- ReferenceEligibilityEvaluator.swift
- ReferencePersistence.swift
- ReferenceModels.swift
- MatrixCompiler.swift unless an existing validation defect blocks the exact approved mapping
- MatrixPersistence.swift except for a tiny test seam/accessibility change strictly required by the existing persistGeneration path
- Interview Profile production code
- Config.swift
- run.sh
- Info.plist

No Matrix journaling.

No startup crash-recovery framework.

No new database.

No network calls.

---

## 3. Core Truth Invariant

The immutable rule is:

```text
AI Reference draft
!=
verified personal knowledge
```

Promotion may use only:

```text
the user's edited verification draft
+
explicit confirmation
```

Do not automatically copy into verified Matrix:

- the original generated Reference Answer unless it is the edited/confirmed Answer field;
- original generated STAR fields unless they remain in the edited/confirmed draft;
- original interviewer question;
- profile/JD context;
- source evidence text;
- source outcomes;
- generated metrics;
- generated names/dates/systems;
- Reference status/warnings;
- Reference gapReason;
- Reference source IDs as verified facts.

Existing Matrix boundaries remain untouched and authoritative.

---

## 4. Stable Promotion Identity

For Reference UUID `R`, the only allowed runtime item ID is:

```text
verified-reference.<R.uuidString.lowercased()>
```

Example:

```text
verified-reference.0f945e4d-4044-4f06-a1b2-123456789abc
```

Do not create:

- random runtime item IDs;
- suffixed collision IDs;
- fuzzy matches;
- a separate sourceReferenceID field.

The deterministic runtime item ID is the linkage.

ReferenceStore promotion linkage must use that exact string as:

```swift
promotedKnowledgeItemID
```

---

## 5. Verification Draft Model

Create a typed, value-semantic verification draft.

Recommended conceptual shape:

```swift
public enum ReferenceVerificationDraft: Equatable, Sendable {
    case star(VerifiedSTARDraft)
    case answer(VerifiedAnswerDraft)
}
```

You may choose equivalent structs.

### STAR editable fields

- title
- situation
- task
- action
- result
- confirmation Bool

Confirmation label exactly/equivalently:

```text
I confirm that the edited version describes an experience that actually happened.
```

### Answer editable fields

- title
- verifiedWording
- confirmation Bool

Confirmation label exactly/equivalently:

```text
I confirm that the edited wording reflects my real working method or experience.
```

The initial editable text may be prefilled from the saved Reference draft for convenience, but it remains unverified until the user confirms it.

---

## 6. Confirmation Rules

Every time the verification sheet opens:

```text
confirmation = false
```

Any content edit must immediately reset confirmation to false.

Content edits include:

### STAR

- title
- situation
- task
- action
- result

### Answer

- title
- verifiedWording

Changing non-content UI state does not matter.

Service-side validation must independently require confirmation.

A disabled UI button is not sufficient.

If a caller submits:

```text
confirmation == false
```

the promotion service must reject it before any Matrix mutation/persistence.

---

## 7. Draft Bounds and Validation

Reuse existing Reference limits where applicable.

### Title

After normal trim/normalization:

- non-empty
- <= 160 chars

### STAR fields

Each:

- non-empty
- <= 3,000 chars

STAR Situation / Task / Action are three separate Evidence facts.

Result is one Outcome fact.

After MatrixCompiler.normalizeFactText, Situation / Task / Action must be pairwise distinct.

If duplicate normalized evidence fields exist:

- fail visibly;
- keep the sheet open;
- keep edited text;
- do not write Matrix.

Result may equal an evidence string because it is a different payload kind, unless the existing compiler rejects it for another reason.

### Answer wording

After normalization:

- non-empty
- <= 6,000 chars

Do not split Answer into multiple facts automatically.

---

## 8. Runtime Item Mapping

V1 creates a **new runtime item only**.

Do not merge into an existing human-maintained runtime item.

### STAR mapping

Runtime item:

```text
id:
  verified-reference.<uuid lowercase>

title:
  edited title

category:
  behavioural

questionTypes:
  [behavioural, personalExperience]

topics:
  [one normalized full edited-title phrase]

aliases:
  []

priority:
  50
```

Facts:

```text
Situation → evidence
Task      → evidence
Action    → evidence
Result    → outcome
```

Exactly four new MatrixFacts.

### Answer mapping

Runtime item:

```text
id:
  verified-reference.<uuid lowercase>

title:
  edited title

category:
  verified-reference

questionTypes:
  [personalExperience, hypothetical, scenario]

topics:
  [one normalized full edited-title phrase]

aliases:
  []

priority:
  50
```

Facts:

```text
verifiedWording → evidence
```

Exactly one new MatrixFact.

### Topic rule

Use one normalized full title phrase only.

Do **not** tokenize the title into topics.

Example:

```text
edited title = "Managing Competing Priorities"

topics = ["managing competing priorities"]
```

Never produce:

```text
["managing", "competing", "priorities"]
```

---

## 9. Fact Identity Across Retry

For a first promotion candidate, create fresh UUIDs for the new MatrixFacts.

If compile/persist/runtime reload fails and the user retries **without closing/discarding the draft**, preserve the same candidate/fact UUIDs.

Do not create a new set of fact IDs on every retry.

A simple solution is to store the candidate fact IDs inside the value draft/session state created when the verification sheet opens.

Do not persist these IDs until Matrix commit succeeds.

Cancel/discard may abandon them.

A new sheet opening may create new candidate UUIDs because no Matrix mutation was committed.

---

## 10. Verification UI

Enable the currently-disabled Verify flow from Reference Manager.

Use a native sheet:

```text
ReferenceVerificationView
```

No separate app window.

### Sheet read-only context

Show:

- Original Question
- Reference status
- historical profile name/company/role if present
- source knowledge IDs with current title/missing-source wording
- source boundary IDs with current title/missing-source wording
- relevant **current** boundary text from current KnowledgeStore for those source IDs where available

Clearly label current source/boundary information as current, not historical snapshot.

Do not allow editing source IDs or boundaries.

### Editable content

STAR:

- Title
- Situation
- Task
- Action
- Result

Answer:

- Title
- Verified wording

Long text must be selectable/editable with native TextEditor.

### Confirmation

Show the correct checkbox text for STAR vs Answer.

Confirmation starts false.

Any content edit resets it.

### Actions

- Cancel
- Verify

Cancel:

- dismisses sheet;
- mutates nothing;
- discards only the sheet draft.

Verify:

- calls the promotion service;
- stays open on failure;
- dismisses only after fully successful promotion or explicit successful repair flow;
- displays validation/persistence errors inside the sheet.

Do not show a false success before verified runtime knowledge is active.

---

## 11. Block Promotion During Live Interview

Promotion is heavyweight verified-knowledge work.

Block it while:

```swift
coordinator.isRunning == true
```

UI should show a clear message equivalent to:

```text
Stop listening before verifying a Reference.
```

The promotion service / MatrixStore path must also revalidate this condition at submission time through the passed current state/guard.

Do not rely solely on button disabled state.

Do not stop listening automatically.

Do not modify AppCoordinator.

KnowledgeManager may observe the existing coordinator solely to obtain current `isRunning` state.

---

## 12. Matrix Editor Clean-State Guard

Promotion must not silently save unrelated Matrix editor work.

Reject promotion if:

```swift
matrixStore.isDirty == true
```

Also reject if the Fact editor draft differs from its clean source.

### Clean selected-fact editor

If `selectedFactID != nil`, clean means the current:

- normalized draftText;
- draftKind;
- draftItemIDs

exactly match the selected saved MatrixFact.

### Clean new-fact editor

If `selectedFactID == nil`, clean means:

- normalized draftText is empty;
- draftItemIDs is empty;
- draftKind is the default `.evidence`.

If not clean, show message equivalent to:

```text
Save or discard the current Verified Facts edit before verifying a Reference.
```

Do not call `generate()` automatically.

Do not discard the user's editor draft.

---

## 13. Matrix Mutation Serialization

Add a narrow MatrixStore mutation/busy guard if needed.

Promotion must not race:

- Generate JSON;
- another promotion;
- reload/matrix write operation.

Expose a read-only state such as:

```swift
isMutating
```

or equivalent.

Behavior:

- second promotion rejected, not queued;
- Generate JSON during promotion rejected/disabled;
- promotion during Generate rejected;
- UI shows local busy explanation.

Do not create a generic job queue.

Do not rewrite the entire MatrixStore architecture.

---

## 14. KnowledgeStore Prevalidation Before Disk Write

Current `KnowledgeStore.reload(from:)` validates and applies in one call.

Phase 5 needs the exact same validation/index-building logic **before** MatrixPersistence writes.

Refactor KnowledgeStore narrowly so the existing validation path can produce an internal prepared value without mutating live state.

Conceptually:

```swift
prepareReload(from document: KnowledgeDocument) throws -> PreparedKnowledgeReload
applyPreparedReload(_ prepared)   // nonthrowing
```

Names may differ.

Requirements:

- the exact existing schema/duplicate-ID/index validation remains authoritative;
- `reload(from:)` must reuse the same preparation/apply path so ordinary behavior does not diverge;
- preparation does not mutate `items`, `index`, or `state`;
- apply is nonthrowing after successful preparation;
- no new network/disk access inside KnowledgeStore preparation;
- existing KnowledgeStore tests remain green.

Do not add Reference awareness to KnowledgeStore.

---

## 15. Promotion Service Contract

Add:

```text
ReferencePromotionService
```

It coordinates one promotion attempt but does not own global app state.

Recommended dependencies:

- shared ReferenceStore
- shared MatrixStore
- shared KnowledgeStore
- current interview-running guard/state

It must not write KnowledgeStore directly except through the approved prepared-apply step after Matrix persistence succeeds.

It must not call ReferenceGenerator.

It must not call RealtimeClient.

### Input

At minimum:

- Reference ID
- typed verification draft
- explicit confirmation embedded in draft/session

Resolve the current Reference from ReferenceStore at submission time.

If missing:

- fail visibly;
- do not recreate it.

If already promoted:

- do not create a second runtime item;
- route to reconciliation/status checks described below.

---

## 16. Candidate Build and Validation Order

For a new unverified promotion:

1. resolve still-existing Reference;
2. require `.unverified`;
3. validate confirmation;
4. validate edited fields/bounds/distinct STAR evidence;
5. reject active Live session;
6. reject dirty Matrix/editor;
7. reject Matrix mutation busy state;
8. compute stable runtime item ID;
9. collision-check Matrix and KnowledgeStore;
10. build **candidate Matrix value** by appending:
    - one new runtime item;
    - exact mapped new facts;
11. compile candidate with existing MatrixCompiler;
12. prepare/prevalidate compiled KnowledgeDocument with KnowledgeStore exact validation path;
13. persist candidate pair through existing:
    ```swift
    MatrixPersistence.persistGeneration(matrix:document:)
    ```
14. only after persistence succeeds:
    - apply prepared KnowledgeStore runtime indexes;
    - publish candidate Matrix into MatrixStore;
    - leave verified editor draft/selection clean and otherwise unchanged;
15. only after verified runtime knowledge is active:
    - call ReferenceStore.markPromoted(id:promotedKnowledgeItemID:).

Do not mark Reference promoted before step 14.

---

## 17. MatrixStore Promotion API

Add a narrow API such as:

```swift
promoteReference(...)
```

The exact signature may differ.

It should own the verified Matrix candidate transaction because MatrixStore already owns:

- current EditableMatrixDocument;
- MatrixCompiler;
- MatrixPersistence;
- shared KnowledgeStore.

ReferencePromotionService should not reach into MatrixStore private persistence/compiler via hacks.

The MatrixStore promotion API must:

- not fold the ordinary FactEditor draft into the candidate;
- not change selectedFactID/draftText/draftKind/draftItemIDs;
- not call ordinary `generate()`;
- persist through existing `persistGeneration`;
- publish matrix only after persistence + prepared runtime activation path succeeds;
- return stable promoted item ID / success information.

On ordinary compile/prevalidation/persist failure:

- current Matrix stays unchanged;
- active KnowledgeStore stays unchanged;
- editor draft stays unchanged;
- Reference remains unverified.

---

## 18. Collision Rules

Let stable ID be:

```text
verified-reference.<uuid lowercase>
```

### Fresh promotion

If stable ID is absent from both:

- current Matrix runtimeItems;
- current KnowledgeStore index

continue normally.

### Matrix or Knowledge collision

If stable ID already exists unexpectedly for an unverified Reference:

- do not overwrite it;
- do not suffix the ID;
- do not guess;
- fail with a visible collision error.

### Already promoted Reference

If Reference.status == `.promoted`:

- promotedKnowledgeItemID must equal the deterministic stable ID;
- Matrix and KnowledgeStore should both contain that ID.

If they do:

- treat verified truth as present;
- do not create facts/item again.

If either is missing:

```text
Verified item missing
```

Do not automatically unverify.

Do not automatically recreate.

### In-session cleanup-repair state

If Matrix/runtime activation succeeded in the current promotion attempt but ReferenceStore.markPromoted then failed:

- verified truth remains;
- do not roll back Matrix;
- keep sheet open or show clear repair state;
- disable a second full promotion for that Reference;
- offer:
  ```text
  Retry status update
  ```
- retry only ReferenceStore.markPromoted with the same deterministic stable ID;
- do not compile/persist Matrix again.

On app restart, if linkage is ambiguous, do not guess. A deterministic ID collision without trustworthy linkage is a blocking local error.

---

## 19. Reference Status Cleanup Failure Contract

This failure is special.

Scenario:

```text
Matrix candidate compiled
→ prevalidated
→ matrix.json + knowledge.json persisted
→ KnowledgeStore activated
→ MatrixStore published candidate
→ ReferenceStore.markPromoted fails
```

Required state:

```text
verified Matrix truth = KEEP
runtime verified knowledge = KEEP
Reference status = may remain unverified
UI = "Verified in Matrix; Reference status needs repair"
```

Never roll back verified Matrix because the optional Reference status write failed.

Never call full promotion again during the same repair state.

Retry status update must be Reference-only.

If ReferenceStore is read-only/corrupt:

- leave its bytes untouched;
- retain verified Matrix truth;
- surface repair blocked until Reference storage is writable.

---

## 20. Reference Mutation Locking

While Verify/promotion or status repair for a Reference is active:

- disable Verify for that Reference;
- disable Delete for that Reference;
- do not allow two promotion tasks for the same ID.

Other read-only browsing remains available.

Do not globally disable Live due to a Reference promotion; instead promotion itself is blocked while Live is running.

If ReferenceStore is busy with another mutation when final markPromoted is attempted:

- treat it as Reference-status cleanup failure;
- verified Matrix remains active;
- offer retry status update.

---

## 21. Existing Delete Semantics After Promotion

Do not change Phase 4 delete contract.

Deleting a promoted Reference removes only the Reference record.

It must not delete:

- verified Matrix runtime item;
- verified Matrix facts;
- runtime KnowledgeItem.

The existing confirmation warning remains.

Add a regression after real promotion:

```text
promote successfully
→ delete promoted Reference
→ verified Matrix/runtime item still exists
```

---

## 22. Reference Manager / Detail State

Replace the Phase 4 disabled Verify control with actual behavior.

### Unverified Reference

Show enabled Verify only when basic UI prerequisites permit.

If blocked by:

- active Live;
- dirty Matrix/editor;
- Matrix busy;
- Reference mutation busy;

disable or intercept with visible explanation.

### Promoted Reference

Do not show normal Verify action.

Show status:

```text
Verified edited version exists in Knowledge
```

If linked item missing:

```text
Verified item missing
```

No automatic repair/recreation.

### Cleanup-needed Reference

Show:

```text
Verified in Matrix; Reference status needs repair
```

and:

```text
Retry status update
```

No second full Verify.

---

## 23. Tests

Add:

- `StealthApp/Tests/StealthTests/ReferencePromotionTests.swift`

Extend only the relevant existing suites:

- MatrixStoreTests
- MatrixCompilerTests
- KnowledgeStoreTests
- ReferenceManagerTests
- ReferenceStoreTests

Do not add a UI automation framework.

Use temporary MatrixPersistence directories and in-memory/failing Reference persistence.

No production Application Support writes.

No network.

---

## 24. Required Tests — Draft and Confirmation

Prove:

- STAR sheet draft initially mirrors Reference text but confirmation false;
- Answer draft initially mirrors Reference text but confirmation false;
- title edit resets confirmation;
- every STAR field edit resets confirmation;
- Answer wording edit resets confirmation;
- unchecked confirmation rejected by service;
- Cancel produces zero mutations;
- invalid/empty/oversized fields rejected;
- duplicate normalized STAR evidence fields rejected;
- failure preserves edited draft and confirmation state for retry.

Use pure draft helpers/state tests where possible.

---

## 25. Required Tests — Exact Mapping

### STAR

After confirmed promotion, inspect Matrix:

- runtime item ID = stable deterministic ID;
- title = edited title;
- category = behavioural;
- questionTypes exactly behavioural + personalExperience in approved deterministic order;
- topics exactly one normalized full edited-title phrase;
- aliases empty;
- priority 50;
- exactly three Evidence facts from edited Situation/Task/Action;
- exactly one Outcome fact from edited Result;
- no generated boundary/bridge facts;
- original AI answer/question/profile/source text not copied as facts.

### Answer

Inspect Matrix:

- stable deterministic ID;
- category = verified-reference;
- questionTypes exactly personalExperience + hypothetical + scenario;
- one full normalized-title topic;
- aliases empty;
- priority 50;
- exactly one Evidence fact containing edited verified wording;
- no outcome/boundary/bridge facts.

---

## 26. Required Tests — Retrieval After Promotion

Use the actual:

```text
MatrixCompiler
→ KnowledgeStore activation
→ KnowledgeRetriever
```

After a confirmed promotion, a matching future question should be able to retrieve the new verified runtime item according to normal deterministic retrieval.

Do not add a Router/ Retriever special case for verified-reference IDs.

Do not modify retrieval scoring to make the test pass.

Choose a title/evidence/question fixture that naturally satisfies existing retrieval rules.

Prove Reference original AI draft is not read directly by Retriever.

---

## 27. Required Tests — Dirty / Live / Busy Guards

Prove promotion is rejected with zero Matrix/Reference mutation when:

- coordinator/listening state says Live is running;
- MatrixStore.isDirty == true;
- selected fact editor draft differs from saved fact;
- new-fact editor is non-empty;
- new-fact editor has selected item IDs;
- new-fact editor kind changed from default with otherwise empty draft;
- another Matrix mutation is busy.

Also prove selecting an unchanged saved fact is allowed.

No guard may auto-save or auto-discard editor data.

---

## 28. Required Tests — Collision and Idempotence

Prove:

- fresh stable ID absent -> promotion allowed;
- stable ID already in Matrix for unverified Reference -> collision error;
- stable ID already only in KnowledgeStore -> collision error;
- stable ID already only in Matrix -> collision error;
- already-promoted Reference with correct linkage + Matrix + Knowledge item -> no duplicate item/facts;
- already-promoted Reference with missing linked Matrix/runtime item -> `Verified item missing`;
- no suffixed fallback ID ever created.

---

## 29. Required Tests — Failure Atomicity

### Compile/validation failure

Inject or construct failure before persistence:

- Matrix unchanged;
- KnowledgeStore unchanged;
- Reference unverified;
- verification draft preserved.

### Matrix persistence failure

Use existing MatrixPersistence failure seam:

- disk pair remains previous generation according to current persistence contract;
- MatrixStore published state unchanged;
- KnowledgeStore active state unchanged;
- Reference unverified;
- draft preserved.

### Prepared runtime validation failure

Must occur before disk write.

Assert:

- no Matrix persistence call;
- no published state change.

### Reference status cleanup failure

Force `markPromoted` save failure after verified Matrix activation:

- Matrix contains stable verified item/facts;
- KnowledgeStore contains stable verified item;
- Reference may remain unverified;
- service returns cleanup-needed state;
- Retry status update calls only ReferenceStore promotion path;
- no second Matrix runtime item/facts;
- after retry success Reference becomes promoted with correct linkage.

---

## 30. Required Tests — Existing Boundary Preservation

Start with a Matrix containing existing boundary facts.

Promote a Reference whose confirmed text could be adjacent to those boundaries.

Assert:

- all pre-existing boundary facts remain byte/text-equivalent in candidate Matrix;
- promoted runtime item gets no auto-created boundary facts;
- service does not delete, weaken, or rewrite boundaries;
- runtime KnowledgeStore still contains the existing boundary items/facts.

No semantic contradiction detector is required.

---

## 31. Required Test — Promoted Reference Delete Isolation

Full flow:

1. promote Reference successfully;
2. confirm Matrix + KnowledgeStore stable ID exists;
3. delete the now-promoted Reference through ReferenceStore;
4. assert Reference removed;
5. assert Matrix runtime item/facts still present;
6. assert KnowledgeStore item still active.

This locks the Phase 4 deletion promise.

---

## 32. KnowledgeStore Regression

Refactoring preparation/apply must preserve existing behavior.

Tests must prove:

- valid `reload(from:)` still replaces items/index/state;
- invalid reload still throws and leaves active knowledge untouched;
- prepare valid document causes **zero live mutation** until apply;
- prepared apply produces same index/items as ordinary reload;
- duplicate runtime IDs still rejected;
- no Reference data type or persistence introduced into KnowledgeStore.

---

## 33. MatrixStore Regression

Existing `generate()` behavior must remain green.

If a mutation/busy guard is added:

- ordinary Generate JSON still works;
- failed Generate retains draft;
- deletion + generate still works;
- promotion does not alter selectedFactID/draftText/draftKind/draftItemIDs;
- promotion success sets Matrix clean/published state without pretending the user's unrelated editor draft was generated.

Do not weaken existing Matrix tests.

---

## 34. Existing Frozen Regression Scope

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
- ReferenceGenerationContractTests
- ReferenceEligibilityTests

Then full XCTest.

Phases 1–4 must remain unchanged in behavior.

---

## 35. Build Verification

From `StealthApp`:

```sh
xcodegen generate
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-debug CODE_SIGNING_ALLOWED=NO test
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-debug CODE_SIGNING_ALLOWED=NO build
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release -derivedDataPath /tmp/InterviewAssist-reference-release CODE_SIGNING_ALLOWED=NO build
```

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 36. Pre-Commit Audit

Confirm:

1. confirmation false on every verification opening
2. every editable content change resets confirmation
3. service independently requires confirmation
4. only edited/confirmed fields enter Matrix
5. stable ID exactly `verified-reference.<uuid lowercase>`
6. no provenance schema field added to MatrixRuntimeItem
7. STAR exact mapping correct
8. Answer exact mapping correct
9. topic is one normalized full-title phrase only
10. existing Matrix boundaries untouched
11. no Reference marked promoted before verified runtime activation
12. KnowledgeStore prevalidation occurs before disk write
13. Matrix pair persists through existing persistGeneration path
14. failed compile/prevalidate/persist leaves Reference unverified
15. status-cleanup failure keeps verified Matrix truth
16. status repair does not recompile/re-persist Matrix
17. dirty fact editor blocks promotion without mutating draft
18. active Live blocks promotion
19. concurrent Matrix mutation blocks promotion
20. promoted Reference delete leaves verified Matrix item intact
21. no Router/Retriever special case
22. no AppCoordinator production change
23. no Realtime production change
24. no Matrix journal/startup recovery framework
25. no live network calls
26. no Phase 6 work

---

## 37. Commit

Commit message:

```text
Promote confirmed references through Matrix knowledge
```

Push to `main`.

Do not start Phase 6.

---

## 38. Completion Report

Report:

1. commit SHA
2. exact changed/new files
3. verification draft types
4. confirmation/reset behavior
5. STAR mapping
6. Answer mapping
7. stable linkage ID behavior
8. Matrix editor/live/busy guards
9. KnowledgeStore prepare/apply refactor
10. MatrixStore promotion transaction
11. collision/idempotence handling
12. status-cleanup failure/repair behavior
13. promoted-delete isolation
14. ReferencePromotionTests count/results
15. Matrix/Knowledge focused regression results
16. full XCTest count/result
17. Debug build result
18. Release build result
19. proof no AppCoordinator/Realtime/Router/Retriever generation-path changes
20. proof no Matrix journal/startup recovery framework added
21. proof no live OpenAI calls
22. HEAD/origin-main sync
23. working-tree status
24. deviations from this prompt

Stop after Phase 5.

Do not start Phase 6.
