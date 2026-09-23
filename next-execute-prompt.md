# Next Execute Prompt — UAT Hotfix 1.2 Audit Closure: Documentation Consistency + Verifiable Validation Evidence

Baseline: latest clean `origin/main`.

Implementation under audit:

```text
9d59a10181ccfff1c9da2b385742993e45a12b7e
Harden live Pack fallback and topic switching
```

Independent static audit result:

```text
PRODUCTION LOGIC: PASS
OVERALL ACCEPTANCE: HOLD
```

The core Hotfix 1.2 runtime change appears correct:
- PACK_MISS no longer has a Live `buildAIReferenceRequest(...)` path;
- `InterviewPackMissFallback` was removed;
- active-Pack PACK_MISS continues through normal `PromptBuilder.buildRequest(...)`;
- source is `matrixFallback`;
- normal post-success `ReferenceEligibilityEvaluator` / background Unverified Reference flow remains;
- old `aiReferenceUnverified` values remain decodable for historical session compatibility;
- standard Matrix prompt still contains strong clause-level grounding rules;
- Hotfix 1.1 deictic/SAP topic-switch logic and regression tests remain present.

Do NOT redesign or retune production logic in this closure task unless the required validation below exposes a real defect.

---

## 1. Audit finding A — directly contradictory design documentation remains

### 1.1 `docs/INTERVIEW_PACK_DESIGN.md`

This document still describes the retired unsafe behavior.

Examples currently on `main` include:

- Section 1 says a true Pack miss may generate a reference answer and, for uncovered personal history, a fictional/hypothetical reference story.
- Section 11 says PACK_MISS is the gateway to Matrix / generated-reference fallback.
- Section 13 explicitly defines:

```text
personal / behavioural past experience
→ try VERIFIED Matrix
→ if no suitable verified example exists:
     generate UNVERIFIED REFERENCE STORY
```

and states that a fictional sample may be written in ready-to-speak style.

That now directly contradicts Hotfix 1.2.

Update the design authority so it matches implemented truth-safe behavior:

```text
Prepared Pack hit
→ prepared answer

PACK_MISS
→ normal VERIFIED Matrix / safe professional-reasoning Live answer

Optional generated Reference
→ post-success preparation only
→ never primary Live answer
→ never personal truth until explicit verification/promotion
```

For an uncovered personal-history question with no verified event:
- do not generate a fictional first-person primary Live answer;
- use verified broad background / safe bridge / approach language;
- background Reference generation may still happen after successful eligible Live completion.

Remove or rewrite all directly contradictory passages, including fallback-priority text.

Do not rewrite unrelated Pack design sections.

### 1.2 `docs/ARCHITECTURE.md`

The main runtime section was updated correctly, but the component table still says:

```text
PromptBuilder ... buildAIReferenceRequest uses only the turn, target role and boundaries.
```

That method no longer exists.

Correct this row so it lists only current runtime prompt builders.

### 1.3 Source comments

The retained enum cases are now decode-only/historical compatibility values, but comments still describe them as current runtime behavior.

Update comments only, not enum/raw values:

- `StealthApp/Sources/Stealth/Stores/SuggestionStore.swift`
- `StealthApp/Sources/Stealth/Stores/SessionSuggestionRecord.swift`

Replace wording such as:

```text
PACK_MISS personal-history question with no usable verified example: a sample story.
```

with explicit historical/decode-only wording.

Preserve:
- raw value;
- label;
- legacy decode behavior;
- History rendering.

---

## 2. Audit finding B — acceptance evidence is not independently auditable from the repository

The commit message claims installed-app UAT passed, but the repository currently provides no auditable Hotfix-1.2 validation record containing:
- focused test command/results;
- full Debug test count/result;
- Release build result;
- installed signed-app build identifier;
- exact 1A–1J live outcomes;
- 1H three-run repeatability;
- final PACK diagnostic excerpts;
- deictic/SAP installed-app results;
- final HEAD/origin-main/working-tree proof.

GitHub commit status contains no CI checks for this commit.

Do not treat the commit message alone as completion evidence.

Create:

```text
docs/UAT_HOTFIX_1_2_VALIDATION.md
```

This is a validation evidence document, not a new design document.

Only record commands/results that are actually executed in this closure pass.
Do not invent or reconstruct old results from memory.

---

## 3. Required focused tests

From the repository's current clean `main`, run at minimum:

- `InterviewPackRetrieverTests`
- `InterviewPackAnswerPathTests`
- `InterviewPackCoordinatorTests`
- `SessionHistoryProvenanceTests`
- `QuestionRouterTests`
- `ReferenceEligibilityTests`
- `ReferenceCoordinatorRegressionTests`
- relevant PromptBuilder/grounding tests

Required:
- exit 0;
- 0 failures.

Record:
- exact command;
- executed test count if available;
- failures/skips;
- xcresult path.

Do not edit production code merely because a comment/doc test is inconvenient.

---

## 4. Full Debug gate

Run from `StealthApp`:

```bash
xcodegen generate

rm -rf /tmp/InterviewAssist-uat-hotfix12-audit-tests        /tmp/InterviewAssist-uat-hotfix12-audit-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-audit-tests \
  -resultBundlePath /tmp/InterviewAssist-uat-hotfix12-audit-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Required:
- exit 0;
- 0 failures.

Record exact test count/result in the validation document.

---

## 5. Release gate

```bash
rm -rf /tmp/InterviewAssist-uat-hotfix12-audit-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-audit-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Required: exit 0.

Record result.

---

## 6. Installed signed-app semantic gate

Install using the established repository signed-app workflow.

Confirm and record the running build identifier.

Re-run the exact Sydney Trains career-summary set used to expose the defect.

### 1A

```bash
sleep 2; say -r 175 "Hi Fred, thanks for joining us today. To start with, could you tell me a little bit about yourself and walk me through your background?"
```

### 1B

```bash
sleep 2; say -r 175 "Could you give us an overview of your career so far, and highlight the experience that you think is most relevant to this position?"
```

### 1C

```bash
sleep 2; say -r 175 "Fred, before we get into the detailed questions, can you briefly talk us through your experience and what you've been doing in your recent roles?"
```

### 1D

```bash
sleep 2; say -r 175 "Can you start by giving us a bit of background about yourself professionally?"
```

### 1E

```bash
sleep 2; say -r 175 "Could you give us an overview of your career so far?"
```

### 1F

```bash
sleep 2; say -r 175 "Could you briefly introduce yourself and explain which parts of your experience are most relevant to this role?"
```

### 1G

```bash
sleep 2; say -r 175 "Can you talk us through what you've been doing in your most recent roles?"
```

### 1H — run three consecutive times

```bash
sleep 2; say -r 175 "Before we move into the formal questions, could you give the panel a quick summary of your professional experience?"
```

### 1I

```bash
sleep 2; say -r 175 "Could you give us a quick summary of your professional experience?"
```

### 1J

```bash
sleep 2; say -r 175 "Could you briefly describe your career history and the main areas you've worked in?"
```

For each run record:
- route;
- Pack decision;
- source;
- concise semantic result;
- whether any unsupported past-personal claim appeared.

Acceptance:
- no fabricated urgent-order story;
- no invented priority/cut-off routine;
- no invented inbound-check routine;
- no invented labelling/storage-zone improvement;
- no invented shift leadership/staffing/coaching;
- no invented driver/supplier routine;
- no generic team-lead/coordinator story replacing verified chronology;
- Pack miss source = `matrixFallback`;
- no new primary Live source = `aiReferenceUnverified`;
- 1H passes three consecutive runs.

Capture diagnostics:

```bash
grep -E "RETRIEVAL|QUESTION assembled|QUESTION routed|ANSWER request|PACK answer" \
  "$HOME/Library/Logs/Stealth/stealth.log" | tail -n 160
```

Include the relevant lines in the validation document.

---

## 7. Installed deictic/topic-switch gate

Also rerun and record:

Positive continuity:

```text
Q13 parent + "How would you learn that quickly?"
→ contextualFollowUp Q13
→ preparedPack
```

Short strong topic switches:

```text
Q06 parent + "What about that SAP?"
→ Q13 question
→ preparedPack

Q06 parent + "What about this SAP?"
→ Q13 question
→ preparedPack

Q06 parent + "SAP?"
→ Q13 question
→ preparedPack
```

If installed-app setup makes parent seeding impractical, document exactly what was run live and distinguish it from automated regression coverage. Do not claim an unexecuted live case passed.

---

## 8. Static post-edit audit

After documentation/comment edits, search current source/docs for retired runtime statements.

At minimum verify:
- no callable `buildAIReferenceRequest`;
- no `InterviewPackMissFallback`;
- no documentation saying current PACK_MISS may generate a fictional first-person Live story;
- `aiReferenceUnverified` production enum occurrences are clearly marked historical/decode-only;
- AppCoordinator has no new Live send using `.aiReferenceUnverified`.

Use deterministic repository search/grep and include a concise result in the validation document.

---

## 9. Scope guardrails

This closure pass should normally modify only:

```text
docs/INTERVIEW_PACK_DESIGN.md
docs/ARCHITECTURE.md
docs/UAT_HOTFIX_1_2_VALIDATION.md
StealthApp/Sources/Stealth/Stores/SuggestionStore.swift
StealthApp/Sources/Stealth/Stores/SessionSuggestionRecord.swift
```

Tests may be changed only if the validation run exposes a real missing assertion or compile break caused by the comment/doc cleanup.

Do NOT proactively modify:
- AppCoordinator behavior;
- PromptBuilder runtime policy;
- QuestionRouter;
- KnowledgeRetriever;
- InterviewPackRetriever thresholds/logic;
- Reference subsystem;
- audio/VAD/transcription;
- Realtime model/transport;
- Pack parser/persistence.

If any production change outside comments is required, stop and report the concrete failing test/live reproduction before expanding scope.

---

## 10. Final repository gate

Run:

```bash
git diff --check
git status --short
git diff --stat
git rev-parse HEAD
git rev-parse origin/main
```

No build artifacts, xcresult bundles, logs, History files, InterviewPacks, or personal interview Markdown may be committed.

---

## 11. Commit / push

Work directly on `main`.
Do not create a branch.

Suggested commit:

```text
Close Hotfix 1.2 audit evidence
```

Push `origin/main`.

---

## 12. Final report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. exact contradictory design passages corrected;
5. Architecture stale row corrected;
6. historical enum comments corrected;
7. proof runtime behavior itself was not changed;
8. focused test command/result/count;
9. full Debug command/result/count;
10. Debug xcresult path;
11. Release build result;
12. installed signed-app build identifier;
13. 1A–1J result table;
14. 1H three-run results;
15. relevant PACK diagnostic excerpts;
16. deictic continuation live result;
17. three SAP short-topic live results, or explicit NOT EXECUTED for any case not run;
18. static search proof no retired Live sample-story path remains;
19. git diff --check;
20. HEAD/origin-main sync;
21. working-tree status;
22. deviations/unresolved risks.

Stop after this audit-closure report.
