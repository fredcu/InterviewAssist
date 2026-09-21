# Next Execute Prompt — Runtime Item Editing Review Fixes + Final Validation

## Objective

Perform a focused post-review correction pass on the current InterviewAssist `main` after:

```text
54dc8af764377427254e85c67a36034d86987240
Add runtime item editing to Knowledge Manager
```

The Runtime Items architecture is accepted. Do **not** redesign it.

Fix only the concrete review findings below, add the missing retrieval regression, run the complete offline test/build gate, then commit and push `main`.

This task must preserve the existing architecture:

```text
Editable Matrix
→ MatrixCompiler
→ MatrixPersistence
→ KnowledgeStore hot reload
```

Do not introduce an LLM, another metadata store, runtime-item rename, runtime-item deletion, retrieval tuning, or story-specific hard-coding.

---

## 1. Accepted baseline — do not rework

The following parts of commit `54dc8af...` are accepted and should remain unless a focused fix requires a minimal change:

- Knowledge Manager sections:
  - Verified Facts
  - Runtime Items
  - References
- Runtime Item add/edit UI.
- Existing runtime IDs read-only in the UI.
- Runtime-item metadata fields:
  - ID
  - title
  - category
  - question types
  - topics
  - aliases
  - priority
- MatrixStore-owned runtime-item draft.
- compile → prevalidate → atomic pair persistence → KnowledgeStore hot reload.
- fact mappings and fact order remain unchanged during metadata edits.
- runtime-item ordering preserved for existing items.
- new runtime items appended deterministically.
- Interview Profile manager observes the shared MatrixStore metadata.
- dirty runtime drafts participate in `isEditorClean` and therefore block Reference promotion.
- FactEditor and RuntimeItemEditor action rows live outside their scrollable form content.
- Retriever, Router, PromptBuilder and Reference truth-isolation semantics remain unchanged.

Do not refactor these working areas for style.

---

# Part A — Fix dirty runtime-item draft loss

## 2. Problem

Current methods:

```swift
addRuntimeItem()
selectRuntimeItem(_:)
```

replace `runtimeDraft` immediately.

Therefore this sequence can silently discard user work:

```text
select runtime item
→ edit title/topics/etc.
→ do not Generate JSON
→ click another runtime item
→ unsaved draft is overwritten
```

Likewise:

```text
dirty runtime-item draft
→ click + Add Runtime Item
→ draft is reset
```

This violates the existing Knowledge Manager rule:

```text
switching/navigation must not silently discard a dirty draft
```

## 3. Required behavior

Before either of these transitions:

- selecting a different Runtime Item;
- `+ Add Runtime Item`;

if `store.isRuntimeItemDraftClean == false`, require an explicit UI decision.

Use a simple native confirmation flow such as:

```text
Discard unsaved Runtime Item changes?

Cancel
Discard
```

Requirements:

- Cancel leaves selection and draft exactly unchanged.
- Discard performs the requested navigation/reset.
- No implicit save.
- No automatic Generate JSON.
- Do not add a general navigation framework.
- Switching between top-level Knowledge Manager sections may continue preserving the draft as it does now; do not discard it.
- A clean runtime draft must not trigger a confirmation.

Prefer keeping the destructive-navigation decision in the SwiftUI layer while MatrixStore continues to own draft state. If a tiny store helper is useful, keep it focused and testable.

## 4. Required tests

Add tests for state/helper logic where practical:

1. dirty draft is detectable before selecting another item;
2. Cancel semantics preserve selected ID and all runtime draft fields;
3. Discard + select loads the target item's exact metadata;
4. Discard + Add resets to a clean new draft;
5. clean draft navigates without a discard warning.

Do not add a large XCUITest target solely for this.

---

# Part B — Tighten new Runtime Item ID validation

## 5. Problem

Current implementation trims the entered ID before regex validation:

```swift
let id = runtimeDraft.id.trimmingCharacters(in: .whitespacesAndNewlines)
```

As a result, an entered value such as:

```text
" behavioural.wa-customer-transfer "
```

can silently become:

```text
behavioural.wa-customer-transfer
```

The accepted design explicitly requires:

```text
no whitespace
never silently rewrite the entered ID
```

## 6. Required behavior

For a **new** runtime item:

- do not silently normalize/trim the ID into another value;
- leading/trailing whitespace must fail validation;
- any whitespace anywhere must fail;
- lowercase only;
- maximum 200 characters;
- first character alphanumeric;
- remaining allowed characters:
  - a-z
  - 0-9
  - dot
  - underscore
  - hyphen
- collision with Matrix runtime item IDs must fail;
- collision with active KnowledgeStore IDs must fail.

The conceptual syntax remains:

```regex
^[a-z0-9][a-z0-9._-]{0,199}$
```

It is acceptable to compute a trimmed copy only to detect the error, but the entered ID must not be rewritten.

Existing runtime-item IDs remain immutable/read-only and must not be migrated or normalized.

Title/category may continue trimming as already implemented.

## 7. Required tests

Add explicit regressions for:

- leading space rejected;
- trailing space rejected;
- embedded whitespace rejected;
- uppercase rejected;
- empty ID rejected;
- invalid punctuation rejected;
- 201 characters rejected;
- valid 200-character ID accepted if it matches syntax;
- duplicate Matrix ID rejected;
- duplicate active KnowledgeStore ID rejected;
- failed ID validation preserves the entered draft exactly.

---

# Part C — Make cross-editor dirty blocking understandable

## 8. Problem

The store already correctly prevents cross-editor commits:

- dirty Runtime Item draft blocks Fact Generate;
- dirty Fact draft blocks Runtime Item Generate;
- either dirty editor blocks Reference promotion.

However, the Generate buttons become disabled through `canGenerate` / `canGenerateRuntimeItem`, so the user can see a greyed-out button without knowing why.

The guard is correct. Improve only the UX explanation.

## 9. Required behavior

When the Verified Facts editor has otherwise-generatable content but generation is blocked specifically because the Runtime Item draft is dirty, show a visible non-destructive message such as:

```text
Unsaved changes exist in Runtime Items.
Save or discard them before generating Verified Facts.
```

When Runtime Items generation is blocked specifically because the Verified Facts editor/draft or pending Matrix deletion is dirty, show a visible message such as:

```text
Unsaved changes exist in Verified Facts.
Save or discard them before generating Runtime Items.
```

Requirements:

- do not enable an unsafe Generate button merely to surface an error;
- do not auto-switch sections;
- do not auto-save either editor;
- do not overwrite `lastError` continuously while the user types;
- use derived UI/helper state where practical;
- Reference verification/promotion guard stays unchanged;
- existing actual validation/persistence errors continue to display normally.

Add small tests for any extracted blocker-reason helper.

---

# Part D — Add the missing WA behavioural retrieval regression

## 10. Why this regression is required

The motivating use case for Runtime Item editing is a verified behavioural story about an urgent WA customer requirement.

The feature must solve this through general runtime metadata representation — **not** hard-coded routing or Retriever tuning.

The existing implementation added Runtime Item editor tests but did not add the required end-to-end retrieval regression proving that a newly created behavioural item can become the strong match.

## 11. Synthetic regression fixture

Use a **test-only Matrix**. Do not write Fred's personal WA story into bundled production resources.

Create a runtime item in the test with metadata equivalent to:

```text
ID: behavioural.wa-customer-transfer
Title: Urgent WA Customer Interstate Stock Transfer
Category: behavioural

Question Types:
- behavioural
- personalExperience

Topics:
- urgent customer requirement
- customer service
- stock shortage
- interstate stock transfer
- material availability
- warehouse coordination
- inventory
- service support

Aliases:
- urgent customer request
- urgent customer need
- customer requirement
- customer service example
- no stock available
- interstate transfer
- stock transfer
- urgent material request

Priority: 60
```

Attach concise synthetic/verified-style test facts representing the scenario; they may mirror the already-confirmed use case, but remain test fixtures only.

At minimum the fixture should establish:

- WA customer urgently needed a machine;
- WA had no available stock;
- stock/material availability was checked across the network;
- an interstate transfer/dispatch solution was coordinated;
- the item arrived before required date / customer opening remained on time.

Do not put these facts in bundled `Resources/Knowledge/knowledge.json`.

## 12. Required retrieval assertion

Run the **actual production**:

```text
QuestionRouter
→ KnowledgeRetriever
```

against:

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Assert the new runtime item is selected as a precise/strong relevant item and its evidence is present in the retrieved result.

Also include a competing stocktake/P0 behavioural item in the fixture so the regression proves the customer-service item is not merely selected because it is the only behavioural option.

Do **not**:

- add an `urgent customer` special case to QuestionRouter;
- modify Retriever weights;
- suppress `erp.stocktake-p0`;
- create a topic-to-story mapping;
- change behavioural fallback semantics;
- change production knowledge just to satisfy the test.

If the existing general metadata and current scoring cannot satisfy the test, stop and report the exact scoring evidence before changing Retriever behavior. Do not tune retrieval automatically in this task.

## 13. Additional retrieval safety assertion

Verify an unrelated behavioural question still does not become hard-wired to this WA item.

Use one unrelated example such as:

```text
Tell me about a time you found a system transaction defect.
```

and confirm the customer-transfer fixture does not incorrectly displace the relevant system incident solely because of priority.

---

# Part E — Layout final verification

## 14. Static layout requirements

The current code moved editor forms into ScrollViews and pinned action rows below them. Preserve this design.

Confirm source still satisfies:

### Verified Facts
- Fact content can scroll;
- RuntimeItemSelector can scroll;
- Delete action row is outside scrollable content;
- Generate JSON action row is outside scrollable content;
- status row is below the HSplitView and not overlaying it.

### Runtime Items
- metadata form can scroll;
- Generate JSON action row remains fixed/visible;
- status row remains outside HSplitView.

Do not fix layout by only increasing minimum/default window height.

## 15. Manual UI validation

After offline tests and Release build pass, perform native/manual validation if the execution environment permits launching the installed app safely.

At Knowledge Manager minimum size:

### Verified Facts
- full Delete button visible;
- full Generate JSON button visible;
- full status row visible;
- no overlap;
- selector scrolls;
- editor usable.

### Runtime Items
- full Generate JSON button visible;
- status row visible;
- metadata editor scrolls;
- select/edit controls usable;
- dirty draft → click another item produces confirmation;
- Cancel preserves edit;
- Discard changes selection;
- dirty draft → Add Runtime Item produces confirmation.

If installed/manual UI validation cannot be executed safely, report:

```text
MANUAL UI GATE — NOT EXECUTED
```

Do not claim visual PASS from source inspection alone.

---

# Part F — Preserve truth and integration invariants

## 16. Reference promotion

Re-run existing Reference promotion tests.

Must remain true:

- unverified References are not runtime truth;
- explicit confirmation required;
- runtime-item dirty draft makes Matrix editor dirty;
- dirty Matrix editor blocks promotion;
- stable `verified-reference.<UUID>` IDs remain unchanged;
- manual Runtime Item creation does not create/update ReferenceStore;
- no truth-boundary changes.

Do not modify Reference promotion behavior unless a regression directly exposes a defect caused by this feature.

## 17. Interview Profile integration

Preserve:

- profile selections remain stored by runtime-item ID;
- metadata edits do not invalidate the ID;
- new runtime items become visible to profile selector through current shared MatrixStore flow;
- boundary items remain excluded from Focus/Support;
- no automatic profile assignment.

Add/fix a test only if current coverage does not prove the affected behavior.

## 18. No production story seeding

Do **not** add:

```text
behavioural.wa-customer-transfer
```

or its personal facts to:

- bundled knowledge.json;
- bundled Matrix;
- bootstrap migration;
- production Swift constants.

It is permitted only as test fixture data in this task.

Fred will create the real verified item later through the UI.

---

# Part G — Full validation gate

## 19. Baseline and diff safety

Before editing record:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -5 --oneline
```

Expected starting baseline is at least:

```text
54dc8af764377427254e85c67a36034d86987240
```

If origin/main has moved forward, inspect the intervening commits before editing.

Do not discard unrelated user work.

## 20. Focused tests first

Run focused tests covering:

- Runtime Item validation;
- dirty-draft navigation/discard logic;
- cross-editor blocker reason;
- WA customer retrieval regression;
- MatrixStore runtime-item persistence/hot reload;
- Interview Profile compatibility if touched;
- Reference promotion compatibility if touched.

Do not stop after focused tests.

## 21. Full Debug suite

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-runtime-review-tests
rm -rf /tmp/InterviewAssist-runtime-review-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-runtime-review-tests \
  -resultBundlePath /tmp/InterviewAssist-runtime-review-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

- exact command;
- exit status;
- test count;
- failures;
- skips;
- xcresult path.

Do not claim PASS unless the command actually exits 0.

## 22. Release build

Run:

```sh
rm -rf /tmp/InterviewAssist-runtime-review-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-runtime-review-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Record exact result.

## 23. Diff audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Verify no:

- Application Support data;
- references.json;
- transcripts;
- API keys;
- DerivedData;
- xcresult;
- generated Xcode project noise;
- unrelated retrieval changes;
- personal WA story in production resources.

---

# Part H — Commit and push

## 24. Commit

Use one focused commit unless the implementation naturally separates cleanly.

Recommended commit message:

```text
Harden runtime item editing workflow
```

Push to `main`.

Verify:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
```

Expected:

- HEAD == origin/main;
- clean worktree.

---

# Acceptance Criteria

This correction pass is complete only if all are true:

1. Dirty Runtime Item edits cannot be silently lost by selecting another item.
2. Dirty Runtime Item edits cannot be silently lost by clicking Add Runtime Item.
3. Cancel preserves the original dirty draft exactly.
4. Discard explicitly performs the requested navigation/reset.
5. Clean Runtime Item navigation needs no confirmation.
6. New Runtime Item ID with leading/trailing whitespace is rejected rather than rewritten.
7. Embedded whitespace is rejected.
8. Existing IDs remain immutable.
9. Cross-editor dirty blocking displays a clear reason.
10. No unrelated draft is auto-saved.
11. Reference promotion remains blocked by dirty Runtime Item edits.
12. WA customer-service behavioural test uses a test-only runtime item/facts.
13. The production QuestionRouter is unchanged for this story.
14. The production KnowledgeRetriever scoring/weights are unchanged unless execution stops for review first.
15. WA customer question retrieves the customer-transfer test item as a precise/strong relevant item despite a competing behavioural/P0 fixture.
16. An unrelated system-defect behavioural question is not incorrectly forced to the WA item.
17. No WA personal story is added to bundled production knowledge.
18. Verified Facts action row remains structurally pinned outside scrollable form content.
19. Runtime Items action row remains structurally pinned outside scrollable form content.
20. Manual minimum-size UI validation passes, or is explicitly reported NOT EXECUTED.
21. Full Debug XCTest suite exits 0.
22. Release build exits 0.
23. Existing Reference promotion tests pass.
24. Existing Interview Profile tests pass.
25. `git diff --check` passes.
26. main is pushed.
27. HEAD equals origin/main.
28. working tree is clean.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit created;
4. exact changed files;
5. dirty Runtime Item navigation root cause and fix;
6. discard-confirmation behavior;
7. ID-whitespace validation fix;
8. cross-editor blocker-message implementation;
9. WA behavioural retrieval regression design and result;
10. competing P0 fixture result;
11. unrelated behavioural regression result;
12. confirmation that Router/Retriever scoring was not story-hard-coded;
13. Reference promotion regression result;
14. Interview Profile regression result;
15. layout source audit;
16. manual minimum-size UI result or explicit NOT EXECUTED;
17. focused test results;
18. full Debug test command/result/test count;
19. xcresult path;
20. Release build command/result;
21. `git diff --check`;
22. HEAD/origin-main sync;
23. worktree status;
24. deviations/residual risks.

Stop after this correction pass. Do not create Fred's real WA runtime item automatically and do not begin retrieval tuning.
