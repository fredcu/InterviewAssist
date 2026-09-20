# Next Execute Prompt — Gemini 3.8 Flash — Phase 6E: Test Isolation Closure

## 0. Objective

Use **Gemini 3.8 Flash**.

This is a narrow engineering-safety closure after Phase 6D.

Phase 6D successfully corrected the UAT truth layer and passed targeted live validation, but independent audit found one **P1 test-isolation defect**:

```text
StealthApp/Tests/StealthTests/UATTruthRegressionTests.swift
testApplyProductionUATCorrectionIfPresent()
```

currently constructs:

```swift
let persistence = MatrixPersistence()
```

The default `MatrixPersistence()` points to the real user directory:

```text
~/Library/Application Support/InterviewAssist/Knowledge/
```

The test can therefore mutate the user's real `matrix.json` and `knowledge.json` when XCTest runs.

On a clean machine where the production Matrix does not exist, the same test can simply return and appear PASS without exercising the persistence workflow.

This task must remove that risk permanently.

Starting baseline:

```text
d531858cfb96c23bd7e54ac6e223ec690a09c1db
Validate corrected UAT live answers
```

---

## 1. Scope

This phase is **test isolation only**.

Expected code change:

```text
StealthApp/Tests/StealthTests/UATTruthRegressionTests.swift
```

Optional evidence/doc change:

```text
docs/UAT_TRUTH_CORRECTION_VALIDATION.md
```

Do **not** modify production Swift unless an unexpected testability defect proves it is necessary.

In particular, do not modify:

- Matrix.md;
- bundled knowledge.json;
- PromptBuilder.swift;
- QuestionRouter.swift;
- KnowledgeRetriever.swift;
- MatrixPersistence.swift unless absolutely required by a newly proven defect;
- OverlayView.swift;
- OverlayWindow.swift;
- Reference code;
- Interview Profile code;
- Unknown-System Knowledge Bridge;
- hotkeys;
- Realtime code.

The existing UAT truth correction is frozen and accepted.

---

## 2. Frozen Phase 6D truth

Do not change the accepted UAT evidence baseline.

It remains:

- 2019/2020 TSM -> IFS: sole Supply Chain UAT representative; subsequent warehouse user training;
- 2022 -> September 2024 IFS -> Pronto 720 + Salesforce;
- six-person UAT team;
- sole Supply Chain representative;
- Supply Chain-side UAT design/planning and end-to-end validation;
- business-side migration/master-data validation;
- 50+ implementation/hypercare issues tracked, clarified, retested and validated;
- SOP/training support;
- approximately 2–3 weeks post-go-live hypercare;
- 2025 Pronto 720 -> Pronto Xi operational/UAT validation;
- not overall ERP project lead;
- technical teams owned extraction/load execution, backend/schema changes and coded fixes.

Do not reintroduce revoked claims.

---

## 3. Defect to fix

Current test:

```swift
func testApplyProductionUATCorrectionIfPresent() throws {
    let persistence = MatrixPersistence()
    guard FileManager.default.fileExists(atPath: persistence.matrixURL.path) else {
        return
    }
    ...
    try persistence.persistGeneration(...)
}
```

This is unacceptable because:

1. default `MatrixPersistence()` resolves to the real Application Support location;
2. XCTest can rewrite production user data;
3. the test behavior depends on whether the user's real Matrix happens to exist;
4. on CI / a fresh machine it may return early and produce a false PASS;
5. test reproducibility is environment-dependent.

Fix the test, not production data.

---

## 4. Required isolated test design

Replace the production-data test with a deterministic temp-directory integration test.

### 4.1 Temporary directory

Create a unique test-owned directory, for example:

```swift
let tempRoot = FileManager.default.temporaryDirectory
    .appendingPathComponent("InterviewAssist-UATTruth-\(UUID().uuidString)", isDirectory: true)
```

Use:

```swift
let persistence = MatrixPersistence(baseDirectory: tempRoot, bundle: ...)
```

The test must never instantiate default `MatrixPersistence()`.

Use `defer` cleanup.

### 4.2 Seed a deterministic legacy fixture

Do not depend on real Application Support.

Construct a synthetic `EditableMatrixDocument` fixture that contains:

- `erp.uat-migration` runtime item with the old title or pre-correction shape;
- at least one unrelated runtime item;
- old/revoked UAT facts sufficient to prove replacement;
- unrelated facts that must survive unchanged.

The fixture should include representative revoked content, such as:

```text
200+ UAT scenarios
50+ defects
30+ per week -> 2 per week
```

Do not need to reproduce every historical production fact.

The fixture must be entirely test-local.

Persist/seed it into the temp directory using supported persistence APIs.

### 4.3 Apply the correction logic inside the isolated fixture

The test may perform the same correction semantics currently encoded in the Phase 6D test:

- update UAT item title;
- add system-validation aliases;
- remove old UAT facts;
- add approved evidence/boundaries/bridge;
- compile with `MatrixCompiler`;
- persist with `MatrixPersistence.persistGeneration`;
- reload and validate.

### 4.4 Assertions

At minimum assert:

- UAT item title is corrected;
- approved evidence count/content is present;
- outcomes are empty;
- approved boundaries are present;
- revoked claims are absent;
- unrelated runtime item count/content survives unchanged;
- unrelated facts survive unchanged;
- reloaded Matrix and compiled Knowledge agree;
- temp `matrix.json` and `knowledge.json` both exist;
- no early-return path exists merely because a user's production file is absent.

Do not assert production-specific fixed totals such as:

```text
25 runtime items
192 facts
```

inside this isolated test.

Those counts belonged to one real user's Phase 6D migration evidence and should not be test prerequisites.

---

## 5. Strong production-data isolation assertion

Add a test-level guard so accidental future reintroduction of default production persistence is detectable.

Preferred approaches, in order:

### Option A — source/test design makes production access impossible

All persistence objects used by `UATTruthRegressionTests` that can write disk must explicitly receive a temp `baseDirectory`.

### Option B — additionally snapshot the real production path externally during the full test run

Before running the full suite, collect **read-only metadata/hash** of:

```text
~/Library/Application Support/InterviewAssist/Knowledge/
```

for existing:

```text
matrix.json
knowledge.json
references.json
```

Do not print file contents.

Record:

- whether each file exists;
- size;
- SHA-256 hash.

After the entire XCTest suite completes, collect the same values.

Required result:

```text
identical before/after hashes and sizes
```

If the directory does not exist, record that and verify the test suite does not create it.

Do not modify, backup, migrate, reset, or touch production files during Phase 6E.

This phase is read-only with respect to production Application Support.

---

## 6. Audit all tests for the same class of bug

Search all test sources for:

```text
MatrixPersistence()
ReferencePersistence()
InterviewProfilePersistence()
FileManager.default.urls(for: .applicationSupportDirectory
Application Support/InterviewAssist
~/Library/Application Support/InterviewAssist
```

Review every match.

The rule is:

> Unit/integration tests must not read or write real InterviewAssist production Application Support unless explicitly designed as a separate opt-in/manual migration tool outside normal XCTest.

If another normal XCTest uses a default production persistence object and can mutate disk, fix it in this same pass using injectable temp directories.

Do not broaden into unrelated refactoring.

Document every match and disposition.

---

## 7. Test naming

Rename the risky test so it no longer implies that normal XCTest should apply a correction to production.

Preferred semantic name:

```text
testUATCorrectionPersistsAtomicallyInIsolatedStore
```

or equivalent.

Do not keep:

```text
testApplyProductionUATCorrectionIfPresent
```

because production mutation is no longer a test responsibility.

---

## 8. Regression suite

Run:

```sh
xcodegen generate
```

Then a fresh full test suite:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6e-debug \
  -resultBundlePath /tmp/InterviewAssist-phase6e-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

If the result-bundle path already exists, move it aside if deletion is restricted.

Record actual test count.

Expected count may remain 436 or change slightly depending on test restructuring. Do not hard-code success to 436.

Required:

- 0 failures;
- 0 skipped unless a pre-existing intentionally skipped test is independently explained;
- no production Application Support mutation.

---

## 9. Build gates

Because only test code should change, production behavior does not require a new installed-app live validation.

Still run compilation gates:

### Debug

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6e-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

### Release

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-phase6e-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Both must pass.

Do **not** run `./run.sh` merely for this test-only correction.

Do **not** relaunch or reinstall the app unless an unexpected production source change occurs.

Do **not** repeat the three Live UAT fixtures.

Their Phase 6D evidence remains valid because Matrix/knowledge/production behavior is unchanged.

---

## 10. Documentation correction

Update:

```text
docs/UAT_TRUTH_CORRECTION_VALIDATION.md
```

with a concise Phase 6E post-audit closure note.

It must state:

- independent audit found the Phase 6D test-isolation defect;
- Phase 6D production UAT truth and live answers remain accepted;
- the old test could access real Application Support;
- the test was replaced with a deterministic temp-directory fixture;
- production Application Support hashes/sizes were unchanged before/after the full test suite;
- no production Swift/Matrix/knowledge/Live behavior changed;
- no live retest was required;
- Phase 6D truth remains authoritative.

Do not rewrite or delete historical Phase 6D evidence.

---

## 11. Git diff expectations

Expected changed files should be approximately:

```text
StealthApp/Tests/StealthTests/UATTruthRegressionTests.swift
docs/UAT_TRUTH_CORRECTION_VALIDATION.md
```

Potentially another test file may change only if the audit discovers the same unsafe persistence pattern.

No expected production source/resource change.

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Stop if unexpected changes appear in:

- Matrix.md;
- knowledge.json;
- PromptBuilder.swift;
- Overlay files;
- Config.swift;
- Info.plist;
- production Application Support data.

---

## 12. Commit / push

Preferred commit:

```text
Isolate UAT persistence regression test
```

A second docs-only commit is optional but not required.

Push to `main`.

Then:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
git log -4 --oneline
```

Required:

- HEAD == origin/main;
- clean worktree.

---

## 13. Acceptance criteria

Phase 6E is **CLOSED / ACCEPTED** only if:

1. no UAT XCTest uses default production `MatrixPersistence()` for disk mutation;
2. UAT correction persistence test uses a unique temp directory;
3. the test runs deterministically even on a machine with no real Application Support data;
4. unrelated fixture items/facts are proven preserved;
5. MatrixCompiler + persistGeneration + reload are still genuinely exercised;
6. repo-wide test audit finds no equivalent unsafe production-persistence mutation left unaddressed;
7. full XCTest suite passes;
8. Debug build passes;
9. Release build passes;
10. production Application Support file hashes/sizes are identical before/after test execution;
11. no production Swift, Matrix, bundled knowledge, or Live behavior changes;
12. git diff check passes;
13. HEAD == origin/main;
14. worktree clean.

---

## 14. Completion report

Report:

1. starting commit;
2. final commit;
3. exact files changed;
4. old unsafe test behavior;
5. new isolated test name;
6. temp-directory strategy;
7. fixture contents at a high level;
8. unrelated fixture preservation result;
9. MatrixCompiler/persist/reload result;
10. audit of other persistence tests;
11. production Application Support pre-test metadata/hashes;
12. production Application Support post-test metadata/hashes;
13. explicit before/after equality result;
14. XCTest count/pass/fail/skip;
15. Debug build result;
16. Release build result;
17. confirmation that `./run.sh` was not run;
18. confirmation no installed-app live retest was performed;
19. confirmation Matrix/knowledge/PromptBuilder/UI remained unchanged;
20. `git diff --check`;
21. HEAD / origin-main;
22. worktree status;
23. residual issues;
24. final Phase 6E state.

Stop after Phase 6E.
