# Next Execute Prompt — Gemini 3.8 Flash Phase 4: Knowledge Manager Reference Browsing + Delete

## Objective

Implement **Phase 4 only** of the approved Unverified Reference / Prep Knowledge feature.

Current accepted baseline:

```text
c42ef912e45546fc377d084fe00e4f00b8fccb18
Avoid redundant reference generation
```

Phases 1–3 are frozen.

Authoritative documents:

- `docs/UNVERIFIED_REFERENCE_DESIGN.md`
- `docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md`

Phase 4 adds native Knowledge Manager browsing for References, read-only detail, filtering/search, and Reference-only deletion.

Do **not** implement Verify-to-Matrix yet.

Do **not** modify Matrix persistence/compiler semantics.

Do **not** change Live integration.

---

## 1. Implementation Agent

This task is for **Gemini 3.8 Flash**.

Implement one bounded Phase 4 commit only.

Do not redesign the feature.

If a genuine architecture blocker appears, stop and report it rather than broadening scope.

---

## 2. Expected Production Changes

Add:

- `StealthApp/Sources/Stealth/Reference/ReferenceManagerView.swift`

Modify:

- `StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift`
- `StealthApp/Sources/Stealth/KnowledgeManager/KnowledgeManagerView.swift`
- `StealthApp/Sources/Stealth/StealthApp.swift`

Only modify `ReferenceStore.swift` if a **small pure helper** is genuinely needed for deterministic filtering/sorting or selection behavior.

Do not modify production code in:

- AppCoordinator.swift
- RealtimeClient.swift
- PromptBuilder.swift
- QuestionRouter.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- KnowledgeItem.swift
- ReferenceGenerator.swift
- ReferenceEligibilityEvaluator.swift
- ReferencePersistence.swift
- ReferenceModels.swift
- MatrixCompiler.swift
- MatrixPersistence.swift
- EditableMatrixDocument.swift
- Interview Profile production code
- Config.swift
- run.sh
- Info.plist

No Phase 5 promotion logic.

---

## 3. Shared Store Wiring

Knowledge Manager must use the **same retained ReferenceStore** already owned by:

```swift
AppDelegate.coordinator.referenceStore
```

Do not instantiate a second production ReferenceStore for Knowledge Manager.

Update `openKnowledgeManager()` so the root view receives:

- the retained MatrixStore;
- coordinator.referenceStore;
- coordinator.knowledgeStore.

Recommended shape:

```swift
KnowledgeManagerView(
    store: matrixStore,
    referenceStore: coordinator.referenceStore,
    knowledgeStore: coordinator.knowledgeStore
)
```

Names may differ.

The shared ReferenceStore may already contain records generated during Live before Knowledge Manager opens; those must appear immediately.

No additional Application Support writer.

---

## 4. Knowledge Manager Navigation

Extend the existing Knowledge Manager with a native segmented selector:

```text
Verified Facts | References (N)
```

Where:

```text
N = referenceStore.unverifiedCount
```

Promoted rows do not count toward N.

Default section when opening Knowledge Manager remains:

```text
Verified Facts
```

### Important state preservation

Switching:

```text
Verified Facts → References → Verified Facts
```

must preserve the existing Matrix fact editor state:

- selectedFactID;
- draft text;
- draft kind;
- selected runtime item IDs;
- dirty state;
- existing fact search text if practical.

Do not call MatrixStore selection/reset/generate methods merely because the segment changes.

The References section must not mutate MatrixStore.

---

## 5. Reference Manager View

Create:

```swift
ReferenceManagerView
```

It observes the shared ReferenceStore.

It owns Reference UI-only state such as:

- search text;
- selected Reference ID if not using ReferenceStore.selectedReferenceID;
- Show promoted toggle;
- pending delete confirmation.

Prefer small deterministic pure helpers for filtering/sorting so they can be unit tested.

Do not create another window.

Render inside the existing Knowledge Manager window.

---

## 6. Default Filtering

By default:

```text
show promoted = false
```

So the list shows only:

```swift
status == .unverified
```

Provide a native toggle:

```text
Show promoted
```

When enabled:

- include both unverified and promoted records;
- keep textual status badges visible.

Changing this toggle must not mutate persistence.

If the currently selected promoted record becomes hidden when toggled off:

- clear Reference selection safely;
- do not delete anything.

---

## 7. Search Semantics

Search must use deterministic local normalized matching.

Use existing:

```swift
TextNormalizer.normalize(...)
```

Search across:

- title;
- originalQuestion;
- associatedQuestions;
- referenceAnswer;
- STAR situation;
- STAR task;
- STAR action;
- STAR result;
- profileName;
- company;
- roleTitle.

Empty normalized query returns all records allowed by the promoted filter.

Do not search using embeddings or a model.

Do not search Matrix facts from inside the References section.

---

## 8. Sort Order

Reference list order must be deterministic:

1. `lastSeenAt` descending;
2. `createdAt` descending;
3. lowercase UUID string ascending.

Do not rely on references.json physical order.

Add pure tests for ties.

---

## 9. Reference List Row

Each row should provide enough information to scan quickly.

Show:

- textual status badge:
  - `UNVERIFIED`
  - `PROMOTED`
- title;
- original-question snippet, maximum two lines;
- kind;
- primary route;
- historical profile name if available;
- last-seen date/time or compact date;
- occurrence count.

Do not communicate status by color alone.

Use native SwiftUI controls and text.

No custom design system.

---

## 10. Reference Detail — Knowledge Manager Mode

Extend `ReferenceDetailView` so it can be reused both:

- compactly in Overlay;
- fully in Knowledge Manager.

Do not break the existing Overlay bounded-height behavior.

A small display-mode parameter is acceptable, for example:

```swift
enum ReferenceDetailMode {
    case overlay
    case manager
}
```

or equivalent.

### Manager detail must show

- current status banner using existing correct promoted/unverified semantics;
- title;
- original question;
- associated questions, if any;
- Reference Answer;
- complete labelled STAR fields when present;
- kind;
- route primary;
- route secondary values;
- gap reason;
- createdAt;
- updatedAt;
- lastSeenAt;
- occurrence count;
- historical profile metadata:
  - profileName;
  - company;
  - roleTitle;
- source knowledge IDs;
- source boundary IDs.

All long answer/STAR/source text should be selectable.

Do not hide the unverified warning.

For promoted record:

```text
A verified edited version exists in Knowledge.
This view shows the original AI-generated reference draft.
```

must remain the semantic message.

Do not call the stored AI draft verified.

---

## 11. Source Item Display

For each source ID, attempt to resolve the **current** KnowledgeStore item.

If found, show:

```text
<item title> (<item ID>)
```

Clearly label this as current source information, for example:

```text
Current source
```

Do not imply that the current item text is an immutable snapshot from Reference generation time.

If the ID no longer exists:

```text
Source no longer available (<item ID>)
```

Do not crash.

Do not silently remove missing IDs from the Reference record.

ReferenceDetailView / ReferenceManagerView may receive KnowledgeStore or a read-only title resolver.

Do not modify KnowledgeStore.

---

## 12. Delete Behavior

Phase 4 adds **Reference-only Delete**.

Provide destructive confirmation before calling:

```swift
await referenceStore.delete(id:)
```

### Confirmation copy

For unverified Reference, wording equivalent to:

```text
Delete this Reference?
This removes only the saved preparation Reference.
```

For promoted Reference, explicitly say:

```text
Deleting this Reference does not delete its verified Matrix/Knowledge item.
```

This is critical.

### Success

On successful deletion:

- Reference row disappears;
- selected Reference clears if it was deleted;
- Reference detail clears;
- Matrix facts and knowledge.json remain unchanged.

### Failure

On failed deletion:

- row remains;
- selected Reference remains;
- detail remains visible;
- show a retryable local error using ReferenceStore.lastError;
- do not fake success.

Delete must remain disabled while:

```swift
referenceStore.isBusy == true
```

Do not queue multiple Reference mutations.

---

## 13. Verify Control — visible but unavailable

Phase 4 must **not** implement verification.

The detail may show a button/control:

```text
Verify
```

but it must be disabled with clear explanatory text/help:

```text
Verification available after Phase 5
```

No hidden Matrix write.

No fake success toast.

No draft verification sheet.

No `markPromoted` call from the UI in Phase 4.

Existing promoted records may be displayed because tests/older data can contain them; Phase 4 itself does not create promoted records.

---

## 14. Reference Store Load / Warning State

References errors must not contaminate Matrix editor state.

If ReferenceStore is read-only/corrupt:

- References section remains browsable using any published snapshot;
- show ReferenceStore.lastError / warning locally in References UI;
- Delete disabled;
- Verify disabled;
- Verified Facts editor continues to work as before.

If ReferenceStore is busy:

- show lightweight busy state;
- list remains readable;
- mutation controls disabled.

Do not put Reference load failures into MatrixStore.statusMessage.

---

## 15. Accessibility / Native UI

Use native SwiftUI components.

Required:

- textual labels, not icon-only status;
- keyboard-selectable list rows;
- selectable long text in detail;
- visible search field;
- visible Show promoted control;
- clear Delete button label;
- disabled Verify has accessible explanatory help/text;
- no status conveyed only by red/green/blue.

No new UI-testing framework is required.

---

## 16. Pure Helper Tests

Add:

- `StealthApp/Tests/StealthTests/ReferenceManagerTests.swift`

Prefer testing pure/static helpers for:

### Filtering

- default excludes promoted;
- Show promoted includes both;
- search matches title;
- original question;
- associated question;
- answer;
- STAR fields;
- profile/company/role title;
- normalized/case-insensitive matching;
- no-match returns empty.

### Sorting

- lastSeenAt descending;
- tie -> createdAt descending;
- full tie -> lowercase UUID ascending.

### Count

- segment count uses unverifiedCount only.

### Status / display

- UNVERIFIED textual badge;
- PROMOTED textual badge;
- promoted detail wording remains correct;
- missing source gives `Source no longer available`.

Keep helpers small and production-relevant.

---

## 17. Delete Regression Tests

Extend ReferenceStoreTests or ReferenceManagerTests.

Required:

### Unverified delete success

- record saved;
- delete succeeds;
- record removed;
- selectedReferenceID clears if selected.

### Promoted delete success

- promoted Reference record deleted;
- test does not mutate any MatrixStore / KnowledgeStore fixture.

### Delete persistence failure

Use failing ReferencePersisting:

- delete returns false;
- published record remains;
- selectedReferenceID remains;
- lastError visible;
- persisted prior document unchanged.

### Busy delete

Use suspended mutation/persistence:

- second delete/mutation rejected busy;
- not queued.

Do not weaken existing ReferenceStore tests.

---

## 18. Verified-Facts State Preservation Tests

Add a focused test around KnowledgeManager/MatrixStore state if practical without a UI test framework.

At minimum prove using the existing MatrixStore model that changing the Knowledge Manager section does not call:

- `selectFact`;
- `discardDraft`;
- `generate`;
- `deleteFact`;
- `addFact`.

If the segmented selection is pure SwiftUI state and cannot be meaningfully inspected without UI automation, keep implementation obviously isolated and report that source-level invariant.

Do not add brittle snapshot/UI automation.

---

## 19. File Isolation Proof

Add or extend a regression proving Reference deletion changes only Reference persistence.

Use:

- temporary MatrixPersistence or known Matrix bytes;
- temporary/in-memory Reference persistence.

Capture Matrix state/file bytes before Reference delete.

After delete assert Matrix state/file bytes are unchanged.

If direct file-byte setup is excessive, a focused dependency-level test proving no MatrixStore method is invoked is acceptable.

Do not modify Matrix production code merely to make this test easy.

---

## 20. Existing Regression Scope

Run focused:

- ReferenceManagerTests
- ReferenceStoreTests
- ReferenceCoordinatorRegressionTests
- AppCoordinatorRegressionTests
- ReferenceGenerationContractTests
- ReferenceEligibilityTests
- ReferencePersistenceTests
- KnowledgeRetrieverTests

Then the full XCTest suite.

Existing Live/Reference behavior must remain unchanged.

---

## 21. Build Verification

From `StealthApp`:

```sh
xcodegen generate
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug CODE_SIGNING_ALLOWED=NO test
```

Then Debug build:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

Then Release build:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release CODE_SIGNING_ALLOWED=NO build
```

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 22. Pre-Commit Audit

Confirm:

1. Knowledge Manager uses coordinator.referenceStore, not a second store
2. default tab remains Verified Facts
3. tab switch preserves Matrix draft/selection
4. References count = unverifiedCount
5. promoted hidden by default
6. Show promoted includes promoted rows
7. deterministic local search only
8. deterministic sort order
9. promoted/unverified status textual
10. manager detail shows complete Reference metadata
11. source IDs resolve current titles or show missing-source text
12. Delete calls ReferenceStore only
13. promoted Delete warning says Matrix item is not deleted
14. failed Delete preserves record/selection/detail
15. Verify visible but disabled/unavailable
16. no `markPromoted` UI call
17. no AppCoordinator Live changes
18. no Realtime/Router/Retriever/PromptBuilder changes
19. no Matrix compiler/persistence changes
20. no Phase 5 code
21. no live API calls

---

## 23. Commit

Commit message:

```text
Add reference browsing and deletion to Knowledge Manager
```

Push to `main`.

Do not start Phase 5.

---

## 24. Completion Report

Report:

1. commit SHA
2. exact changed/new files
3. shared-store wiring
4. segmented navigation behavior
5. verified-fact state preservation
6. default promoted filtering
7. search fields and normalization
8. deterministic sort order
9. list-row fields
10. manager detail fields
11. current-source / missing-source behavior
12. Delete confirmation semantics
13. Delete success/failure/busy behavior
14. disabled Verify behavior
15. ReferenceManagerTests count/results
16. ReferenceStore delete regression results
17. full XCTest count/result
18. Debug build result
19. Release build result
20. proof no AppCoordinator/Realtime/Router/Retriever/PromptBuilder/Matrix production changes
21. proof no live OpenAI calls
22. HEAD/origin-main sync
23. working-tree status
24. deviations from this prompt

Stop after Phase 4.

Do not start Phase 5.
