# Next Execute Prompt — GPT-5.6 Sol Phase 6A: Offline End-to-End Hardening & Validation

## Objective

Perform the **offline/static portion of Phase 6 only** for the Unverified Reference / Prep Knowledge feature.

Current accepted baseline:

```text
d79bfa9a79673a76ed963b3b11284420a1ac65b7
Harden reference promotion truth guards
```

Phases 1–5 are now frozen.

Use **GPT-5.6 Sol, Medium reasoning**.

This task must:

1. run the complete offline regression/build gate;
2. add end-to-end truth-contamination regressions;
3. add restart/corruption/integration regressions where still missing;
4. fix only concrete focused defects found by those regressions;
5. create the offline validation evidence document;
6. update architecture documentation only to describe behavior that actually exists.

This task must **not** perform installed-app/live validation yet.

Do not run `./run.sh`.

Do not launch `/Applications/Stealth.app`.

Do not make live OpenAI calls.

Do not use real production Application Support files.

A separate reviewed live-validation gate will follow only after this commit is audited.

---

## 1. Core acceptance invariant

The most important Phase 6 invariant is:

```text
UNVERIFIED Reference text
must never become
Live evidence / Live prompt truth / Profile truth / compiled verified JSON
unless the user explicitly confirms a verification draft and promotion succeeds.
```

Phase 6A must prove this offline.

Do not infer safety merely because stores are in different files.

Exercise actual production components.

---

## 2. Expected production scope

No planned new subsystem.

Production changes are allowed **only** for focused defects discovered by the Phase 6A regressions.

Likely documentation/test-only changes:

- `docs/UNVERIFIED_REFERENCE_VALIDATION.md` — add
- `docs/ARCHITECTURE.md` or existing architecture document — update only if that is the established file
- test files under `StealthApp/Tests/StealthTests/`

Do not proactively redesign:

- AppCoordinator
- RealtimeClient
- Router
- Retriever scoring
- PromptBuilder
- ReferenceGenerator
- Matrix compiler/persistence
- Reference persistence
- Interview Profile model

If a test exposes a genuine defect, make the smallest production correction and document it.

No Matrix journal/startup recovery framework.

No database.

No new network dependency.

---

## 3. Add an end-to-end truth-contamination regression suite

Add a focused suite, recommended name:

```text
UnverifiedReferenceIsolationTests.swift
```

Use a unique sentinel string that cannot accidentally occur elsewhere, for example:

```text
UNVERIFIED_SENTINEL_DO_NOT_GROUND_6A
```

Create an unverified Reference whose:

- title contains the sentinel;
- Reference Answer contains the sentinel;
- STAR fields contain the sentinel;
- original question contains a second unique sentinel if useful.

Save it through the real in-memory/test `ReferenceStore`.

### Before promotion prove the sentinel is absent from verified runtime truth

Using actual production components, assert the unverified sentinel does **not** appear in:

- `KnowledgeStore.items`;
- `KnowledgeStore.index`;
- Matrix runtime items/facts;
- a `MatrixCompiler.compile(...)` result;
- Retriever evidence/outcomes/boundaries/bridges/item titles returned for matching questions;
- PromptBuilder output/instructions/input generated from normal verified retrieval;
- Interview Profile focus/support selectable knowledge items or profile runtime snapshot, using the existing profile APIs/tests where practical.

Do not add test-only Reference filtering to production components; the test should prove they never read ReferenceStore in the first place.

### Live pipeline isolation

Construct an AppCoordinator with:

- in-memory ReferenceStore containing the sentinel;
- normal/fixed KnowledgeStore without the sentinel;
- fake ReferenceGenerator;
- no real Realtime network send.

Request a normal Reply and inspect the outgoing captured request/prompt using existing debug test seams.

Assert the unverified sentinel is absent.

Do not change PromptBuilder just to expose internals if an existing request-capture seam already exists.

---

## 4. Promotion contamination boundary

In the same or separate tests, verify the truth gate.

Start with an unverified Reference containing:

```text
UNVERIFIED_SENTINEL_DO_NOT_GROUND_6A
```

Open/build a verification draft and replace the content with a different confirmed value, for example:

```text
CONFIRMED_VERIFIED_REPLACEMENT_6A
```

Promote through the real:

```text
ReferencePromotionService
→ MatrixStore
→ MatrixCompiler
→ MatrixPersistence
→ KnowledgeStore apply
```

Assert:

- the stable verified runtime item exists;
- the confirmed replacement exists in Matrix/Knowledge;
- the original unverified sentinel does not exist anywhere in the promoted item's evidence/outcomes/title unless the user explicitly left and confirmed that exact field;
- original question/profile/source IDs/gap reason do not become verified facts;
- future Retriever can retrieve the confirmed replacement normally;
- no special Retriever rule exists for `verified-reference.*`.

For an Answer reference, explicitly prove original AI Reference Answer is absent after the user replaces it before confirmation.

For STAR, prove only edited Situation/Task/Action/Result mapping enters verified Matrix.

---

## 5. Reference restart round-trip

Using temporary or in-memory persistence only:

### Unverified restart

1. save an unverified Reference;
2. construct a new ReferenceStore over the same test persistence;
3. load;
4. assert:
   - same ID;
   - status unverified;
   - answer/STAR preserved;
   - occurrence count preserved;
   - profile metadata preserved;
   - no KnowledgeStore mutation.

### Promoted restart

1. promote a confirmed Reference;
2. reload MatrixStore/KnowledgeStore from temporary persisted files;
3. reload ReferenceStore from its test persistence;
4. assert:
   - deterministic stable ID exists in Matrix and KnowledgeStore;
   - Reference status/linkage are promoted and correct;
   - no duplicate item/facts;
   - ordinary retrieval still sees confirmed verified item;
   - deleting the promoted Reference after restart still leaves Matrix/Knowledge truth intact.

Do not introduce automatic promotion reconciliation beyond the frozen Phase 5 rules.

---

## 6. Corrupt Reference storage isolation

Use a temporary References file/persistence fixture with malformed data.

Prove:

- ReferenceStore becomes read-only / warning state according to existing contract;
- corrupt bytes are preserved;
- Live AppCoordinator can still produce/capture a normal Reply request from verified Knowledge;
- verified KnowledgeStore stays ready;
- Matrix editor/runtime data stay unchanged;
- Reference generation/save is suppressed/fails secondarily;
- no Live suggestion/marker/retrieval state is contaminated by the Reference storage failure.

Use fake Realtime/generator seams; no network.

---

## 7. Cross-feature regression matrix

Ensure direct coverage exists for all of these integrated transitions; add a missing test only where current suites do not already prove it.

### Live / Reference

- precise verified ERP question -> no Reference
- explicit SAP boundary -> no Reference
- introduction/open-ended -> no Reference
- eligible unknown behavioural -> Live success then Reference
- eligible hypothetical/scenario -> Answer Reference
- failed/cancelled/incomplete/transport Live -> zero Reference
- successful retry -> at most one Reference
- exact duplicate -> zero new generator call + occurrence increment
- new interviewer speech alone -> does not cancel Reference
- accepted new Reply/Recap/Follow-up -> preempts without waiting
- late cancelled generator -> no stale overlay/store mutation
- profile switch during generation -> old immutable metadata preserved
- Stop/restart invalidates optional in-flight work
- Reference store full/read-only/busy -> Live unaffected

### Knowledge Manager

- References count = unverified only
- promoted hidden by default
- search/filter/sort deterministic
- filtered selection never shows hidden detail
- delete failure preserves row/selection
- promoted deletion does not delete verified Matrix item
- Overlay observes shared ReferenceStore deletion/promotion

### Promotion

- confirmation required
- edit resets confirmation
- submission/cleanup editor lock
- active Live blocks promotion
- Matrix unavailable/dirty/busy blocks promotion
- stable ID collision safe
- prevalidation before disk write
- persistence failure atomic
- status-cleanup retry Reference-only
- promoted linkage requires both Matrix + Knowledge
- existing boundaries preserved

Prefer existing tests; do not duplicate equivalent scenarios unnecessarily.

---

## 8. Prompt/Profile isolation source audit

Perform a source audit in addition to tests.

Search production code for reads of:

- `ReferenceStore`
- `UnverifiedReference`
- `references.json`

Classify every production reader.

Expected allowed categories:

- Reference generation/post-processing coordinator code
- Overlay Reference presentation
- Reference Manager/detail/verification UI
- Reference promotion service
- Reference persistence/store

Flag any reader inside:

- PromptBuilder
- KnowledgeRetriever
- QuestionRouter
- InterviewProfile focus/support truth construction
- normal KnowledgeStore load/index logic

unless it is strictly part of explicit verified promotion.

Do not merely grep and report; fix a real truth leak if one exists.

Record the audit in the validation document.

---

## 9. Offline local-path latency/state audit

Do not claim real network latency from unit tests.

Instead prove structurally and with deterministic tests that:

```text
Live request assembly/send path
does not await
Reference lookup persistence / Reference HTTP / Reference save
```

Use existing suspended fake generator/persistence tests.

If practical, add a local elapsed-time assertion only around a suspended Reference worker proving a new Live request begins before the suspended Reference is released.

Do **not** use a brittle millisecond threshold as the primary correctness assertion.

In the validation document mark real first-token/median/p95 latency as:

```text
LIVE GATE — NOT YET EXECUTED
```

---

## 10. Full offline test command

From `StealthApp`:

```sh
xcodegen generate
```

Then run the complete Debug test suite with an explicit result bundle:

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

Record:

- exact command;
- exit status;
- test count;
- failures/skips;
- result-bundle path.

Do not claim PASS unless command exits successfully.

---

## 11. Debug / Release build gate

Run:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Then:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Record exact exit results.

Do not run `./run.sh`.

---

## 12. No production data writes

Tests and validation must not write to:

```text
~/Library/Application Support/InterviewAssist/
```

Use:

- temporary MatrixPersistence directories;
- in-memory/test ReferencePersisting;
- injected KnowledgeStore data/files;
- fake ReferenceGenerating;
- debug Realtime test seams.

Add a test/source assertion if needed to prove new Phase 6 tests use injected storage.

Do not delete/reset the user's real Matrix or References.

---

## 13. Add validation document

Create:

```text
docs/UNVERIFIED_REFERENCE_VALIDATION.md
```

Include:

### Candidate

- candidate commit SHA used for the run;
- date/time;
- macOS version if available from local command;
- compiler/Xcode version if available.

### Offline test evidence

- exact test command;
- exit status;
- total tests;
- failed/skipped count;
- result-bundle path.

### Build evidence

- Debug build command/result;
- Release build command/result.

### Truth isolation audit

Record PASS/FAIL for:

- Reference -> KnowledgeStore direct leakage
- Reference -> Retriever direct leakage
- Reference -> PromptBuilder direct leakage
- Reference -> Profile truth leakage
- Reference -> Matrix without confirmed promotion
- confirmed promotion edited-text-only mapping

### Integrated regression matrix

Summarize covered automated scenarios and point to test suites.

### Remaining live gates

Explicitly state:

```text
NOT YET EXECUTED
```

for:

- installed signed app;
- real transcription/audio;
- real OpenAI Reference HTTP;
- real provider errors/429/model permission;
- first-token and completion latency comparison;
- visual/keyboard manual validation;
- semantic quality of generated Reference STAR/Answer.

Do not turn offline tests into a claim that these live gates passed.

---

## 14. Architecture documentation

Update the existing architecture document only if it already exists.

Document implemented architecture factually:

```text
Live verified path
Reference eligibility
post-success background generation
separate references persistence
Knowledge Manager References
explicit user verification
deterministic verified-reference.<UUID> promotion
Matrix compiler/persistence/runtime activation
Reference status cleanup
```

Clearly distinguish:

- VERIFIED knowledge;
- BOUNDARY;
- unverified Reference;
- promoted verified Matrix item.

Do not document future Phase 6B live results as completed.

---

## 15. Focused fixes only

If regressions uncover a defect:

- write a failing regression first where practical;
- make the smallest fix;
- rerun relevant focused suite;
- rerun full suite;
- document the defect/fix.

Do not refactor stable Router/Retriever/Realtime code for style.

Do not tune retrieval scoring based on Phase 6 fixtures unless there is a systematic product defect and you stop for review first.

Do not hard-code unknown-question phrases to stories.

---

## 16. Pre-commit audit

Confirm:

1. no unverified sentinel enters KnowledgeStore before promotion
2. no unverified sentinel enters Retriever output before promotion
3. no unverified sentinel enters PromptBuilder/Live request before promotion
4. no unverified sentinel enters profile truth/focus context
5. no unverified sentinel enters compiled Matrix JSON before promotion
6. confirmed replacement enters Matrix only after explicit confirmation
7. AI original is absent when user replaced it before confirmation
8. restart preserves Reference and promoted truth correctly
9. corrupt Reference storage cannot break Live verified flow
10. full regression suite passes
11. Debug build passes
12. Release build passes
13. tests use no production Application Support
14. no live OpenAI call occurred
15. `./run.sh` was not run
16. live evidence remains explicitly unverified
17. no new subsystem/journal/database was added

---

## 17. Commit

Commit message:

```text
Validate offline unverified reference workflow
```

Push to `main`.

Do not start installed/live validation.

---

## 18. Completion report

Report:

1. commit SHA
2. exact changed/new files
3. truth-contamination test design/results
4. AppCoordinator Live prompt isolation result
5. Profile isolation result
6. confirmed-promotion replacement result
7. restart round-trip results
8. corrupt Reference storage isolation result
9. any production defects found/fixed
10. full XCTest command/result/test count
11. xcresult path
12. Debug build result
13. Release build result
14. production Application Support write proof
15. source audit of Reference readers
16. validation-document summary
17. architecture-doc update summary
18. explicit list of live gates still NOT EXECUTED
19. proof `./run.sh` was not run
20. proof no live OpenAI calls
21. HEAD/origin-main sync
22. working-tree status
23. deviations

Stop after Phase 6A.

Do not run Phase 6B/live validation.
