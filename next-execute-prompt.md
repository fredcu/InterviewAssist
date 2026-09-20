# Next Execute Prompt — Gemini 3.8 Flash Phase 4 Hardening

## Objective

Perform one **small Phase 4 hardening pass only** before Phase 5.

Current implementation baseline:

```text
df5e1c5702156dbdb507bf4fc7819480384d1641
Add reference browsing and deletion to Knowledge Manager
```

Phase 4 architecture is accepted.

Do **not** start Phase 5.

This pass fixes two cross-view state bugs and one small error-banner UX issue:

1. Overlay must react to shared ReferenceStore changes such as delete/promote.
2. Reference Manager selection must never point to a record hidden by the current filter/search.
3. The local delete-error dismiss control must actually dismiss what it shows.

No Verify-to-Matrix work.

---

## 1. Overlay must observe the shared ReferenceStore directly

Current `OverlayView` observes `AppCoordinator`, `TranscriptStore`, and `SuggestionStore`, but it reads:

```swift
coordinator.referenceStore.reference(for:)
```

without observing `ReferenceStore`.

That means a Reference deleted or later promoted in Knowledge Manager may not cause the Overlay to re-render.

Add the shared ReferenceStore as an observed object in OverlayView, initialized from:

```swift
coordinator.referenceStore
```

Do not instantiate another store.

Required behavior:

### Promoted status update

If the currently displayed saved Reference changes from:

```text
unverified → promoted
```

through the shared store, the overlay header/detail must update immediately to the promoted wording already implemented.

No AppCoordinator presentation reset is required.

### Deleted saved Reference

If the Reference ID currently held by:

```swift
referencePresentation == .saved(..., referenceID: ...)
```

is deleted from the shared ReferenceStore:

- overlay must re-render;
- collapse any expanded Reference detail;
- do not keep showing stale Reference text;
- do not label a missing record as `Reference saved · Unverified`;
- show a compact unavailable state such as:
  ```text
  Reference unavailable
  ```
- no View/Hide control for a missing record.

Do not mutate Live suggestion state.

Do not change AppCoordinator consumed/retrieval state.

Do not automatically recreate the deleted record.

### Header helper

Current:

```swift
savedHeaderTitle(for: nil)
```

must no longer imply an unverified saved record.

For missing status / missing record, return/display an unavailable label.

Update existing tests that previously expected nil -> Unverified.

---

## 2. Clear hidden Reference selection deterministically

Current ReferenceManagerView only clears a selected promoted Reference when the user toggles `Show promoted` from true to false.

There are two uncovered cases:

### Re-enter References with a stale promoted selection

Scenario:

1. Show promoted = true.
2. Select promoted record.
3. Switch to Verified Facts.
4. Switch back to References.

A new ReferenceManagerView starts with:

```swift
showPromoted = false
```

but `ReferenceStore.selectedReferenceID` still points to the promoted record.

The list hides the record while the detail still displays it.

This violates default promoted filtering.

### Search hides the selected row

If search changes so the selected record is not in `filteredReferences`, the right-hand detail must not continue showing a record that is absent from the list.

### Required invariant

At all times in ReferenceManagerView:

```text
selectedReferenceID == nil
OR
selectedReferenceID is contained in filteredReferences
```

Add a small pure/helper function if useful.

Synchronize selection on:

- initial appearance;
- showPromoted changes;
- searchText changes;
- ReferenceStore.references changes.

If selected row becomes hidden:

```swift
referenceStore.selectedReferenceID = nil
```

Do not delete anything.

Do not reset search/showPromoted automatically.

Do not mutate MatrixStore.

---

## 3. Delete-error dismiss must be real

Current References error banner displays:

```swift
localError ?? referenceStore.lastError
```

but its dismiss button only does:

```swift
localError = nil
```

If `referenceStore.lastError` contains the same delete failure, the banner immediately remains visible, so the close button is ineffective.

Use one of these simple approaches:

### Preferred

For mutation failures initiated by ReferenceManagerView:

- copy the message into `localError`;
- render the dismissible mutation banner from `localError` only;
- separately show persistent store warning/read-only state when appropriate.

Do not add a general ReferenceStore error-reset API solely for this.

Or remove the close affordance if the banner is intentionally persistent.

The UI must not show a close button that cannot close the displayed local error.

Do not hide a read-only/corrupt storage warning.

---

## 4. Scope

Expected production changes:

- `StealthApp/Sources/Stealth/Overlay/OverlayView.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceManagerView.swift`

Expected test changes:

- `StealthApp/Tests/StealthTests/ReferenceManagerTests.swift`
- existing Overlay/helper regression test file if one already fits

Only modify `ReferenceDetailView.swift` if required for the missing-record presentation.

Do NOT modify:

- AppCoordinator.swift
- RealtimeClient.swift
- PromptBuilder.swift
- QuestionRouter.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- ReferenceGenerator.swift
- ReferenceEligibilityEvaluator.swift
- ReferenceStore.swift
- ReferencePersistence.swift
- ReferenceModels.swift
- MatrixStore.swift
- MatrixCompiler.swift
- MatrixPersistence.swift
- EditableMatrixDocument.swift
- KnowledgeManager verified-fact behavior
- Interview Profile production code
- Config.swift
- run.sh

No Phase 5 code.

No Verify implementation.

No `markPromoted` UI call.

---

## 5. Required tests

### Overlay shared-store observation semantics

Use pure/helper/state tests where possible; no UI automation framework.

Prove:

- saved existing unverified record -> `Reference saved · Unverified`;
- saved existing promoted record -> `Reference already promoted`;
- saved missing/deleted record -> `Reference unavailable`;
- missing/deleted record does not offer stale detail content;
- existing promoted banner wording remains unchanged.

Source audit must also show OverlayView directly observes the same `coordinator.referenceStore`.

### Selection visibility helper

Add deterministic helper tests:

- selected unverified + default filter -> retained;
- selected promoted + showPromoted false -> cleared;
- selected promoted + showPromoted true -> retained;
- selected record hidden by search -> cleared;
- selected record visible by search -> retained;
- selected ID no longer exists after deletion -> cleared.

### Re-entry scenario

At model/helper level prove:

```text
stored selected promoted ID
+ new ReferenceManagerView default showPromoted=false
→ selection is cleared on appearance/synchronization
```

No UI automation required.

### Error-banner behavior

Test helper/state semantics if extracted:

- local delete error can be dismissed;
- read-only/store warning is still shown independently;
- successful delete clears local mutation error.

Do not weaken existing Phase 4 tests.

---

## 6. Regression Preservation

Keep all Phase 4 behavior green:

- shared coordinator.referenceStore wiring;
- default Verified Facts section;
- Matrix draft/selection preservation;
- References count = unverifiedCount;
- promoted hidden by default;
- Show promoted;
- normalized local search;
- deterministic sort;
- textual status badges;
- complete detail metadata;
- current source / missing source display;
- Delete confirmation;
- promoted Delete warning;
- delete success/failure/busy semantics;
- Verify visible but disabled;
- Reference deletion does not touch Matrix files.

Keep all Phase 3 Live/Reference regression tests green.

---

## 7. Verification

Run focused:

- ReferenceManagerTests
- ReferenceStoreTests
- ReferenceCoordinatorRegressionTests
- AppCoordinatorRegressionTests
- ReferenceGenerationContractTests
- ReferenceEligibilityTests

Then full XCTest.

Then Debug and Release builds with signing disabled.

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 8. Pre-Commit Audit

Confirm:

1. Overlay observes coordinator.referenceStore directly
2. promoted store mutation updates overlay wording
3. deleted saved Reference cannot leave stale overlay text
4. missing record is labelled unavailable, not unverified
5. expanded deleted Reference collapses
6. ReferenceManager selected ID is always visible under current filters
7. stale promoted selection clears on re-entry with default filter
8. search-hidden selection clears
9. deleted selection clears
10. local mutation error dismiss control works
11. read-only warning remains visible
12. no AppCoordinator change
13. no ReferenceStore change
14. no Matrix change
15. no Phase 5 work
16. no live API calls

---

## 9. Commit

Commit message:

```text
Harden reference manager shared state
```

Push to main.

Stop after this hardening pass.

Do not start Phase 5.

---

## 10. Completion Report

Report:

1. commit SHA
2. exact changed files
3. Overlay ReferenceStore observation
4. deleted/missing overlay behavior
5. promoted overlay update behavior
6. selection visibility synchronization
7. re-entry promoted-selection behavior
8. search-hidden selection behavior
9. local error-dismiss behavior
10. focused test results
11. full XCTest result
12. Debug build result
13. Release build result
14. proof no AppCoordinator/ReferenceStore/Matrix production changes
15. proof no live OpenAI calls
16. HEAD/origin-main sync
17. working-tree status
18. deviations

Stop.
