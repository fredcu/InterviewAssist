# Next Execute Prompt — Gemini 3.8 Flash Phase 1 Hardening

## Objective

Perform one small Phase 1 hardening pass before Phase 2.

Current implementation baseline:

`a53f6e991c081e42999d2e30fd6d10191502aeef`
`Add isolated reference storage and eligibility`

Do not start Phase 2.

The overall Phase 1 architecture is accepted. This task fixes only two concrete store-contract defects and one missing concurrency regression test.

## 1. Deterministic duplicate selection

The approved implementation plan requires:

- when multiple legacy records match the same exact dedupe key, choose:
  1. earliest `createdAt`
  2. then lexicographically smallest lowercase UUID

`ReferenceDeduplicator.findDuplicate(...)` already implements this rule.

However, `ReferenceWorker.recordOccurrence(...)` and `ReferenceWorker.saveGenerated(...)` currently use `firstIndex(where:)`, which makes mutation target depend on document order and can disagree with `findDuplicate`.

Fix this.

### Required behavior

Both mutation paths must use the same deterministic winner as `ReferenceDeduplicator.findDuplicate`.

Recommended pattern:

1. call `ReferenceDeduplicator.findDuplicate(...)`
2. get the chosen reference ID
3. locate that exact ID in `currentDocument.references`
4. mutate only that record

Do not change the dedupe key.

Do not add fuzzy matching.

Do not reorder the whole document merely to solve this.

## 2. Validate generated candidate before dedupe mutation

`ReferenceWorker.saveGenerated(_ candidate:)` currently can detect an existing duplicate and increment that existing record without first validating the incoming candidate.

That means a malformed generated candidate could still produce a successful mutation if its question happens to match an existing reference.

Fix this.

Before any duplicate lookup or mutation:

```swift
try ReferenceValidator.validateReference(candidate)
```

or an equivalent centralized validation path.

Required result:

- invalid generated candidate -> fail
- existing stored reference remains unchanged
- occurrenceCount does not increment
- no persistence write occurs
- published ReferenceStore state remains unchanged

Do not weaken validator rules.

## 3. Add the missing busy/concurrency regression test

The Phase 1 prompt required deterministic concurrent/busy mutation behavior.

Add a test using a controlled delayed/fake persistence implementation that holds one mutation across an await.

Required scenario:

1. first store mutation enters persistence and remains suspended
2. while `ReferenceStore.isBusy == true`, attempt a second mutation
3. second mutation returns false / busy result immediately
4. second mutation is not queued
5. release the first persistence operation
6. first mutation succeeds
7. final published document contains only the first accepted mutation
8. no stale or double publish occurs

Keep this test deterministic. Do not use arbitrary sleep-based timing if a continuation/gate can be used.

## 4. Tests for deterministic legacy duplicate winner

Add tests for both:

### recordOccurrence

Prepare a valid document containing two references with the same dedupe key but different IDs / createdAt.

Assert:
- earliest createdAt wins
- if createdAt ties, smallest lowercase UUID wins
- only the chosen record increments

### saveGenerated

Same legacy duplicate setup.

Assert:
- the same deterministic winner is updated
- generated duplicate content does not overwrite existing content
- the other duplicate remains unchanged

## 5. Invalid duplicate candidate regression

Add a test:

1. save one valid reference
2. construct a duplicate candidate with the same dedupe key but invalid generated content, for example:
   - empty title, or
   - star kind with nil STAR
3. call `saveGenerated`
4. assert failure
5. assert original occurrenceCount unchanged
6. assert persistence write count unchanged for that failed attempt
7. assert published state unchanged

## 6. Scope

Expected production change:

- `StealthApp/Sources/Stealth/Reference/ReferenceStore.swift`

Only change `ReferenceModels.swift` if a tiny helper is genuinely needed.

Expected test changes:

- `ReferenceStoreTests.swift`

You may add a small test-only delayed persistence fake in the test file or a clearly test-only helper.

Do NOT modify:

- KnowledgeRetriever production
- ReferenceEligibilityEvaluator production
- ReferencePersistence production unless a concrete testability seam is strictly necessary
- AppCoordinator
- RealtimeClient
- PromptBuilder
- Router
- UI
- Matrix
- Config
- network code

## 7. Verification

Run:

- ReferenceStoreTests
- ReferencePersistenceTests
- ReferenceEligibilityTests
- KnowledgeRetrieverTests
- full XCTest suite
- Debug build
- Release build

Do not run `./run.sh`.

Do not make live OpenAI calls.

## 8. Commit

Commit message:

```text
Harden reference duplicate mutations
```

Push to main.

## 9. Completion report

Report:

1. commit SHA
2. exact changed files
3. deterministic duplicate-selection implementation
4. invalid-candidate validation implementation
5. legacy duplicate tests and results
6. invalid duplicate candidate test result
7. busy/concurrency test result
8. focused test results
9. full XCTest result
10. Debug build result
11. Release build result
12. proof no Phase 2/network/UI/AppCoordinator changes
13. HEAD/origin-main sync
14. working-tree status

Stop after this hardening pass.

Do not start Phase 2.
