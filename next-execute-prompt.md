# Next Execute Prompt — Interview Pack Phase 5.1: Provenance Test-Isolation Hardening

Baseline: latest clean `origin/main`.

Phase 5 implementation at `d9b046d65ecb8f04c8f1c8727bfb4aea05497d7c` is structurally sound, but independent review found one clear blocker and one provenance-lifecycle edge case that must be fixed before final Phase 5 acceptance.

Work directly on `main`.
Do not create a branch.
Do not change Pack retrieval, PromptBuilder behavior, Matrix ranking, AI Reference policy, audio models, VAD, or Phase 4 UI structure.

---

## 1. Blocker: AppCoordinator tests must never write to the real user History directory

Current production code owns:

```swift
let sessions = SessionStore()
```

inside `AppCoordinator`.

Phase 5 added `AppCoordinatorSessionProvenanceTests.testStopArchivesSnapshotAndSuggestionsIntoSessionStore()`, which creates real transcript content and calls:

```swift
await coordinator.stop()
```

Because `SessionStore` is not injectable, that test writes a synthetic session into the production path:

```text
~/Library/Application Support/Stealth/sessions/
```

on the developer/user Mac.

This is unacceptable test pollution.

### Required fix

Make `SessionStore` injectable into `AppCoordinator`.

Preferred contract:

```swift
let sessions: SessionStore

init(
    knowledgeStore: KnowledgeStore = KnowledgeStore(),
    profileStore: InterviewProfileStore? = nil,
    referenceStore: ReferenceStore? = nil,
    referenceGenerator: (any ReferenceGenerating)? = nil,
    interviewPackStore: InterviewPackStore? = nil,
    sessionStore: SessionStore? = nil
) {
    ...
    self.sessions = sessionStore ?? SessionStore()
}
```

Exact parameter ordering/name is flexible.

Production default behavior/path must remain unchanged.

### Test isolation rule

Every test suite that constructs `AppCoordinator` and can call `stop()`, generate session History, or otherwise touch SessionStore must inject a temp-isolated SessionStore.

Use a test-owned temporary directory, e.g.:

```swift
SessionStore(baseDirectory: tempDirectory.appendingPathComponent("sessions"))
```

At minimum audit:

- `SessionHistoryProvenanceTests.swift`
- `AppCoordinatorRegressionTests.swift`
- `InterviewPackCoordinatorTests.swift`
- `ReferenceCoordinatorRegressionTests.swift`
- any other test that creates `AppCoordinator`

Do not rely on “this test currently does not save lines”; isolation should be explicit for coordinator test fixtures where practical.

### Required regression

Add a focused test proving:

- injected SessionStore receives the archived record;
- the test uses only the temporary directory;
- no production SessionStore instance is required by AppCoordinator under test.

Do not write a test that deletes or probes the real user History folder.

---

## 2. Provenance lifecycle edge: failed startup must not pin a stale Pack snapshot

Current `start()` calls `beginNewSession()` before audio startup fully succeeds.

If initial audio startup fails:

```text
Pack A active
-> Start
-> session snapshot = Pack A
-> audio startup fails
-> isRunning becomes false
-> user activates Pack B
-> Start again
```

`sessionStartedAt` can remain non-nil, so the second Start may reuse Pack A's stale `sessionInterviewSnapshot`.

That would archive a successful Pack B interview under the wrong Pack identity.

### Required behavior

A failed **initial startup attempt** must not leave a half-open History session.

If a fresh Start attempt opened the session and then fails before listening is established:

- clear `sessionStartedAt`;
- clear `sessionInterviewSnapshot`;
- clear `sessionSuggestions`;
- clear pending suggestion provenance / conversational state as appropriate;
- leave no saved History record.

Then a later successful Start snapshots the currently active Pack.

Do not redesign reconnect behavior for an already-running interview.
Do not add deactivate/reactivate observers or live pack switching.

### Required tests

1. Pack A active -> fresh session bookkeeping -> simulate initial startup failure cleanup -> activate Pack B -> begin new successful session -> snapshot is Pack B.
2. Failed fresh startup produces no SessionRecord.
3. Normal successful session snapshot remains unchanged for the duration of that session.

Use the smallest clean helper if necessary.

---

## 3. History labels: add direct regression coverage

Phase 5 production code has user-facing archival labels:

- Prepared Pack
- Verified Matrix
- AI REFERENCE — UNVERIFIED
- Legacy / General
- Recap
- Follow-up

Add simple unit tests for `SessionSuggestionSource.label`, especially:

```text
aiReferenceUnverified -> AI REFERENCE — UNVERIFIED
```

This is a safety label and should not be untested.

Do not build brittle SwiftUI pixel tests.

---

## 4. Preserve accepted Phase 5 behavior

Do not change:

- `SessionRecord` backward-compatible decoding;
- session-level Active Interview snapshot shape;
- successful-only suggestion archival;
- selected Q/B/follow-up item ID archival;
- Pack/profile isolation;
- no-Pack legacy Profile compatibility;
- History Transcript / Replies UI;
- stale import-error cleanup;
- archived History remaining non-evidentiary.

Do not rename source values already persisted in Phase 5 unless there is a migration reason.

---

## 5. Optional local cleanup check

Because the Phase 5 test suite may already have written synthetic records to the real History directory during development, do **not** automatically delete user files.

In the final report, state that the previous unisolated test could have created synthetic History records and identify the likely production directory:

```text
~/Library/Application Support/Stealth/sessions/
```

Do not mutate that directory in code/tests.

The owner can inspect/delete any obvious synthetic test session manually if desired.

---

## 6. Tests

Run focused suites including:

- SessionHistoryProvenanceTests
- AppCoordinatorRegressionTests
- InterviewPackCoordinatorTests
- ReferenceCoordinatorRegressionTests
- ActiveInterviewViewModelTests
- SessionRecord/SessionStore tests
- relevant Profile/Reference isolation tests

Required focused result: 0 failures.

Then run the complete Debug suite.

---

## 7. Full gates

Before editing:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Use the actual latest clean `origin/main`.

Then:

```sh
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-pack-phase5-1-tests /tmp/InterviewAssist-pack-phase5-1-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-phase5-1-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-phase5-1-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required:

```text
exit 0
0 failures
```

Release:

```sh
rm -rf /tmp/InterviewAssist-pack-phase5-1-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-phase5-1-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage DerivedData, result bundles, build artifacts, personal interview packs, or user History files.

---

## 8. Commit / push

Work directly on `main`.
Do not create a branch.

Only commit/push if all gates pass.

Suggested commit:

```text
Isolate Phase 5 History persistence in tests
```

Push `origin/main`.

Stop after Phase 5.1.
Do not start Phase 6.

---

## 9. Final report

Report:

1. starting/final SHA;
2. changed files;
3. AppCoordinator SessionStore injection design;
4. which coordinator test fixtures now inject isolated SessionStore;
5. proof no Phase 5 coordinator test requires the real user History path;
6. fresh-start failure cleanup behavior;
7. Pack A -> failed start -> Pack B snapshot regression result;
8. SessionSuggestionSource label regression result;
9. focused test count/result;
10. full Debug total/failures;
11. Release build result;
12. `git diff --check`;
13. confirmation no branch;
14. confirmation no user History directory was modified by the repair;
15. note about possible synthetic History records from the previous unisolated Phase 5 test run;
16. confirmation Phase 6 was not started.

Stop after the report.
