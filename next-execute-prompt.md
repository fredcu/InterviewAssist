# Next Execute Prompt — Gemini 3.8 Flash — Phase 6A Evidence Closure Only

## 0. Execution model and scope

Use **Gemini 3.8 Flash**.

This is a **very narrow Phase 6A evidence-closure task** for InterviewAssist.

Phase 6A implementation has already been completed, independently audited, and accepted at:

```text
59ad9d78df58406c35d92d6de3481a746a6e3169
Validate offline unverified reference workflow
```

The independent audit found:

- no P0/P1 defects;
- no production defect;
- no truth-contamination defect;
- no required Swift/code change;
- Phase 6A implementation, isolation, restart/corruption, promotion, and regression coverage are accepted;
- the only remaining work is to close **two minor validation-evidence issues**.

Do **not** redesign, reimplement, refactor, or extend the feature.

Do **not** start Phase 6B.

---

## 1. Exact objectives

Complete only these two corrections:

### Objective A — rerun the exact required Release build gate

The Phase 6A validation document currently records a successful Release build, but its recorded command omitted:

```text
-destination 'platform=macOS'
```

Run the exact Release build command required by the Phase 6A gate and record the real result.

### Objective B — close the candidate-SHA evidence gap

Update:

```text
docs/UNVERIFIED_REFERENCE_VALIDATION.md
```

so that its Candidate/evidence section clearly identifies:

```text
59ad9d78df58406c35d92d6de3481a746a6e3169
```

as the **Phase 6A implementation candidate whose source/test tree was validated**.

The document must make clear that:

- `59ad9d78...` is the implementation/test candidate under review;
- the existing 428/428 XCTest result applies to that Phase 6A candidate tree;
- this evidence-closure task changes documentation only;
- no production source or test behavior is changed by this closure pass.

Do not make claims stronger than the available evidence.

---

## 2. Frozen accepted evidence — do not redo unnecessarily

The following Phase 6A evidence is already accepted and should remain recorded accurately:

```text
XCTest: 428 / 428 passed
failures: 0
skipped: 0
xcresult: /tmp/InterviewAssist-reference-phase6-tests.xcresult
Debug build: BUILD SUCCEEDED
Release build: BUILD SUCCEEDED
```

Accepted Phase 6A findings also include:

- UNVERIFIED sentinel absent from KnowledgeStore;
- sentinel absent from Matrix runtime/compiled knowledge;
- sentinel absent from Retriever output;
- sentinel absent from PromptBuilder output;
- sentinel absent from Interview Profile runtime truth;
- sentinel absent from captured AppCoordinator Live request;
- only user-confirmed edited content enters Matrix/Knowledge after promotion;
- original AI Answer/original question/reference metadata do not become verified facts;
- unverified restart round-trip passes;
- promoted restart round-trip passes;
- corrupt `references.json` becomes read-only while verified Live remains functional;
- ERP precise match, SAP boundary, and open-ended questions do not generate Reference;
- eligible hypothetical/scenario paths save Answer References;
- Reply/Recap/Follow-up preemption and Stop/restart stale-completion protection are covered;
- production source audit found no Reference reads in PromptBuilder, KnowledgeRetriever, QuestionRouter, Interview Profile truth construction, KnowledgeStore, or MatrixCompiler;
- no production defect was found in Phase 6A.

Do not rerun the full 428-test suite unless you unexpectedly change source/test code. You should not change source/test code in this task.

---

## 3. Hard scope restrictions

### Allowed modification

Expected modification:

```text
docs/UNVERIFIED_REFERENCE_VALIDATION.md
```

No production source modification is expected or authorized.

### Do not modify

Do not edit any production Swift file, including but not limited to:

```text
StealthApp/Sources/Stealth/**
```

Do not edit Phase 6A XCTest files unless a genuine evidence contradiction is discovered. If that happens, **stop and report instead of fixing it**.

Do not modify architecture/design behavior merely for wording cleanup.

Do not add:

- new tests;
- new abstractions;
- new subsystems;
- journal/recovery systems;
- databases;
- network dependencies;
- retrieval rules;
- prompt rules;
- model changes.

This is evidence closure, not implementation.

---

## 4. Strict Live/production prohibitions

Do **not** run:

```text
./run.sh
```

Do **not** launch:

```text
/Applications/Stealth.app
```

Do **not**:

- start installed-app validation;
- start Phase 6B;
- capture real microphone/system audio;
- perform real transcription validation;
- call OpenAI Reference HTTP;
- make any real OpenAI/API request;
- test provider 429/permission behavior;
- perform first-token/median/p95 latency testing;
- perform visual/keyboard manual validation;
- assess live Reference semantic quality;
- read, modify, delete, reset, or migrate production Application Support data.

Do not touch:

```text
~/Library/Application Support/InterviewAssist/
```

All Phase 6B/live gates must remain explicitly:

```text
NOT YET EXECUTED
```

---

## 5. Preflight

Before editing anything, run read-only Git checks and record the results:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -1 --oneline
```

Expected baseline:

```text
HEAD = 59ad9d78df58406c35d92d6de3481a746a6e3169
origin/main = 59ad9d78df58406c35d92d6de3481a746a6e3169
```

If HEAD/origin-main do not match this baseline, inspect why before continuing.

If there are unrelated working-tree changes, do not overwrite, discard, stash, or include them. Report them and keep the closure change isolated.

Read:

```text
next-execute-prompt.md
docs/UNVERIFIED_REFERENCE_VALIDATION.md
```

Do not alter accepted Phase 6A facts without evidence.

---

## 6. Run the exact Release build gate

From:

```text
StealthApp
```

run exactly:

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

Record:

- exact command;
- exit status;
- final build result (`BUILD SUCCEEDED` or failure);
- any material warning that affects validity.

Do not claim PASS unless the command exits successfully.

If this exact Release command fails:

1. do not change production code;
2. do not weaken the command;
3. do not substitute a different build;
4. stop and report the failure with the relevant error output.

---

## 7. Update the validation document

Edit only what is necessary in:

```text
docs/UNVERIFIED_REFERENCE_VALIDATION.md
```

### 7.1 Candidate section

Replace/clarify the current wording so it unambiguously records:

```text
Phase 6A implementation candidate:
59ad9d78df58406c35d92d6de3481a746a6e3169
```

Use precise language such as:

```text
- Phase 6A implementation candidate validated: `59ad9d78df58406c35d92d6de3481a746a6e3169` (`Validate offline unverified reference workflow`).
- This SHA contains the final Phase 6A test/document changes whose source/test tree is covered by the recorded offline regression evidence.
- The subsequent evidence-closure pass is documentation-only and does not change production or test behavior.
```

Adapt wording to fit the document naturally; do not blindly paste if it would be misleading.

Do not remove useful historical baseline information if it helps auditability, but make the validated candidate explicit.

### 7.2 Release build evidence

Replace the Release command with the exact command from Section 6, including:

```text
-destination 'platform=macOS'
```

Record the actual exit status/result from this run.

### 7.3 Preserve the live-gate boundary

The document must continue to state that these remain **NOT YET EXECUTED**:

- installed signed app;
- real transcription/audio;
- real OpenAI Reference HTTP;
- real provider errors / 429 / model permission;
- first-token/completion/median/p95 latency comparison;
- visual/keyboard manual validation;
- semantic quality of generated Reference STAR/Answer.

Do not convert any offline evidence into a live-validation claim.

### 7.4 Preserve the prior tool deviation accurately

Keep the already documented deviation that the execution environment rejected the requested `rm -rf` and the previous xcresult was instead moved to:

```text
/tmp/InterviewAssist-reference-phase6-tests.xcresult.previous
```

This deviation is accepted and requires no further action.

---

## 8. Documentation audit

After editing, verify the validation document does **not** contain any of these stale/misleading states:

- final full-suite result still described as pending;
- Debug or Release result described as pending;
- implication that Phase 6B/live validation passed;
- implication that production source changed in the closure task;
- implication that the old uncommitted base SHA is the only candidate identifier;
- Release build command missing `-destination 'platform=macOS'`.

Do not rewrite unrelated sections just for style.

---

## 9. Required closure checks

Run:

```sh
git diff --check
git diff -- docs/UNVERIFIED_REFERENCE_VALIDATION.md
git status --short
```

Confirm:

1. validation doc is the only intended product/project file changed by this closure pass;
2. no `.swift` file changed;
3. no test file changed;
4. no Application Support file changed;
5. no live app was launched;
6. no live OpenAI request occurred;
7. exact Release build with macOS destination passed;
8. all Phase 6B gates still say NOT YET EXECUTED.

If any unexpected source/test change appears, stop and report rather than committing it.

---

## 10. Commit and push

After all checks pass, commit the evidence closure.

Preferred commit message:

```text
Close Phase 6A validation evidence
```

Push to:

```text
main
```

Then run:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
git log -2 --oneline
```

Required end state:

- `HEAD == origin/main`;
- working tree clean, except for any pre-existing unrelated user change that was explicitly left untouched;
- the closure commit contains no production Swift change;
- Phase 6B has not started.

Do not amend/rewrite `59ad9d78...`.

---

## 11. Stop conditions

Stop and report instead of expanding scope if any of these occur:

- exact Release build fails;
- production/test code appears to require a fix;
- current source no longer matches the audited `59ad9d78...` baseline unexpectedly;
- evidence in the validation document contradicts the repository;
- an unrelated working-tree change prevents an isolated commit;
- anything would require `./run.sh`, installed app launch, live OpenAI, real audio, or production Application Support access.

Do not solve a new product defect in this task.

---

## 12. Completion report

Report concisely:

1. starting HEAD and origin/main;
2. exact Release command used;
3. Release exit status/result;
4. exact file changed;
5. candidate-SHA wording added/updated;
6. confirmation that 428/428 prior offline XCTest evidence remains unchanged;
7. confirmation that no Swift/test files changed;
8. `git diff --check` result;
9. closure commit SHA;
10. HEAD/origin-main sync;
11. working-tree status;
12. explicit statement that Phase 6B/live validation is still NOT YET EXECUTED;
13. explicit statement that `./run.sh` was not run;
14. explicit statement that `/Applications/Stealth.app` was not launched;
15. explicit statement that no live OpenAI call occurred;
16. explicit statement that production Application Support was not touched;
17. any deviation.

---

## 13. Definition of done

This task is complete only when:

```text
Phase 6A implementation candidate 59ad9d78... is explicitly recorded
+
exact macOS Release gate passes with -destination 'platform=macOS'
+
validation document records that exact evidence
+
no production/test code changes
+
closure commit is pushed to main
+
HEAD == origin/main
+
working tree is clean
+
Phase 6B remains untouched
```

Stop after this evidence closure.

**Do not start Phase 6B or any live validation.**
