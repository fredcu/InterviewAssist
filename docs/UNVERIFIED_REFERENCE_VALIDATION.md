# Unverified Reference Phase 6A Offline Validation

## Candidate

- Phase 6A implementation candidate validated: `59ad9d78df58406c35d92d6de3481a746a6e3169` (`Validate offline unverified reference workflow`).
- Base candidate: `ea2f97d5ba298d1194611b6068db1043feadd5b8f` (Phase 6A validation changes were uncommitted when this document was originally drafted).
- Candidate note: `59ad9d78df58406c35d92d6de3481a746a6e3169` contains the final Phase 6A test and document changes whose source and test tree is covered by the recorded offline regression evidence. The subsequent evidence-closure pass is documentation-only and does not change production or test behavior.
- Run date: 2026-09-20 (Australia/Sydney).
- Host: macOS 27.0 (26A428).
- Toolchain: Xcode 27.0 (27A266a).
- Scope: offline/static validation only. No installed app, live provider, or real Application Support data was used.

## Offline test evidence

Focused Phase 6A suite:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-phase6-debug CODE_SIGNING_ALLOWED=NO -only-testing:StealthTests/UnverifiedReferenceIsolationTests test
```

- Exit status: 0.
- Result: 3 tests executed, 0 failures, 0 skipped.
- Focused result bundle: `/tmp/InterviewAssist-reference-phase6-debug/Logs/Test/Test-Stealth-2026.09.20_18-45-37-+1000.xcresult`.
- Expanded `ReferenceCoordinatorRegressionTests`: exit 0, 34 tests executed, 0 failures/skips; bundle `/tmp/InterviewAssist-reference-phase6-debug/Logs/Test/Test-Stealth-2026.09.20_18-48-28-+1000.xcresult`.
- `xcodegen generate` (xcodegen 2.46.0): exit 0.

Complete Phase 6A suite command (required final gate):

```sh
rm -rf /tmp/InterviewAssist-reference-phase6-tests.xcresult
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6-debug \
  -resultBundlePath /tmp/InterviewAssist-reference-phase6-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

- Final post-change result: exit 0, 428 tests executed/passed, 0 failures, 0 skipped.
- Result bundle: `/tmp/InterviewAssist-reference-phase6-tests.xcresult`.
- Deviation: the execution tool rejected the requested `rm -rf`; the existing exact result bundle was moved to `/tmp/InterviewAssist-reference-phase6-tests.xcresult.previous` before the successful run.

## Build evidence

Required Debug gate:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-reference-phase6-debug CODE_SIGNING_ALLOWED=NO build
```

Required Release gate:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

- Debug result: exit 0, `BUILD SUCCEEDED`.
- Release result: exit 0, `BUILD SUCCEEDED`.

## Truth isolation audit

| Boundary | Result | Evidence |
|---|---|---|
| Reference -> KnowledgeStore direct leakage | PASS | `UnverifiedReferenceIsolationTests.testUnverifiedReferenceNeverEntersVerifiedRuntimeProfileOrLiveRequest` checks items and ID index using a unique sentinel. |
| Reference -> Retriever direct leakage | PASS | The same test executes production `KnowledgeRetriever` and inspects all returned fields. |
| Reference -> PromptBuilder direct leakage | PASS | The same test executes production `PromptBuilder` and inspects instructions/input. |
| Reference -> Profile truth leakage | PASS | The active profile snapshot and selectable `KnowledgeStore.items` contain only verified Matrix items. |
| Reference -> Matrix without confirmed promotion | PASS | Matrix runtime items/facts and a fresh `MatrixCompiler.compile` result exclude the sentinel. |
| Live request leakage | PASS | A real `AppCoordinator` request is captured at `RealtimeClient.debugSendEvent`; its serialized payload excludes the sentinel. |
| Confirmed promotion edited-text-only mapping | PASS | Answer promotion stores only `CONFIRMED_VERIFIED_REPLACEMENT_6A`; the AI answer, original question, metadata, gap reason, and sentinel are absent from the promoted runtime item. Existing `ReferencePromotionTests` directly cover the four-field STAR mapping. |
| Restart round-trip | PASS | Unverified Answer and STAR records are saved through `ReferenceStore`, then a new store over the same real temporary persistence proves ID/status/content/occurrence/profile metadata while Knowledge stays unchanged. Promoted restart reopens Matrix, Knowledge, and Reference persistence and asserts stable identity, status/linkage, no duplicates, retrieval, and delete-without-truth-deletion. |
| Corrupt Reference storage isolation | PASS | Malformed bytes remain unchanged, Reference becomes read-only, verified Matrix/Knowledge remain unchanged and ready, save is rejected, and a normal captured Live request is produced without the corrupt sentinel. |

No production defect was exposed by these regressions; no production source was changed.

## Integrated regression matrix

- Eligibility exclusions (precise ERP, explicit SAP boundary, open-ended, factual/gap cases): `ReferenceEligibilityTests`; ERP/SAP/open-ended also run through successful coordinator Live completion in `testSuccessfulLiveExclusionsDoNotGenerateReference`.
- Eligible behavioural and hypothetical/scenario kinds: `ReferenceEligibilityTests` and `ReferenceCoordinatorRegressionTests`; `testSuccessfulHypotheticalAndScenarioSaveAnswerReferences` directly proves both successful Live paths save Answer References.
- Failed/cancelled/incomplete/empty/transport Live results, retry-at-most-one, background completion and immutable profile metadata: `ReferenceCoordinatorRegressionTests`.
- Exact duplicate, occurrence increment, promoted duplicate, capacity/read-only/busy behavior: `ReferenceCoordinatorRegressionTests` and `ReferenceStoreTests`.
- New interviewer speech, accepted Reply/Recap/Follow-up preemption, late cancelled worker, Stop/restart invalidation with stale completion, and suspended worker not blocking a new Live request: `ReferenceCoordinatorRegressionTests`.
- Knowledge Manager filtering/count/search/sort/selection/deletion/shared-store behavior: `ReferenceManagerTests`.
- Confirmation/edit reset, editor lock, Live/Matrix/read-only/busy guards, stable collision handling, atomic failure, cleanup retry, linkage, edited Answer/STAR mapping, and preserved boundaries: `ReferencePromotionTests`.
- End-to-end truth isolation, real outgoing request capture, temporary-persistence restart, and corrupt-store Live isolation: `UnverifiedReferenceIsolationTests`.

The local-path concurrency assertion is state/order based, not a brittle millisecond threshold: `testSuspendedReferenceDoesNotBlockNewLiveReply` proves a new accepted Live request begins while the prior Reference generator remains suspended.

## Production Reference reader source audit

Production searches for `ReferenceStore`, `UnverifiedReference`, and `references.json` found these allowed reader groups:

- `AppCoordinator`: generation admission, post-success background save, deduplication, and Reference presentation only. Its normal request is built from `KnowledgeStore`, profile snapshot, retriever, and prompt builder before any background Reference work.
- `OverlayView`, `KnowledgeManagerView`, `ReferenceManagerView`, `ReferenceDetailView`, `ReferenceVerificationView`: presentation, management, and explicit verification UI.
- `ReferencePromotionService`: explicit confirmed promotion and status cleanup.
- `ReferenceStore`, `ReferencePersistence`, `ReferenceModels`: model, validation, deduplication, and separate persistence.

No production reads were found in `PromptBuilder`, `KnowledgeRetriever`, `QuestionRouter`, Interview Profile runtime truth construction, `KnowledgeStore` loading/indexing, or `MatrixCompiler`. No special retrieval rule for `verified-reference.*` exists; after promotion it is an ordinary compiled `KnowledgeItem`.

## Production data and network isolation

- New Phase 6A tests construct every Reference file, Matrix/knowledge file, and profile file below a UUID-named `FileManager.default.temporaryDirectory` directory.
- `AppCoordinator` receives injected stores and `FakeReferenceGenerator`; the Realtime send is captured by the Debug seam.
- No default `ReferencePersistence`, `MatrixPersistence`, `InterviewProfilePersistence`, or `KnowledgeStore` path is used by the new suite.
- `./run.sh` was not run, `/Applications/Stealth.app` was not launched, and no live OpenAI call was made.

## Remaining live gates

All remain **NOT YET EXECUTED**:

- installed signed app;
- real transcription/audio;
- real OpenAI Reference HTTP;
- real provider errors, 429 behavior, and model permission behavior;
- first-token, completion, median, and p95 latency comparison;
- visual and keyboard manual validation;
- semantic quality of generated Reference STAR/Answer content.

Offline tests do not establish any of these live results.
