# Next Execute Prompt — Post-Refactor UAT Hotfix 1.2: Truth-Safe PACK_MISS + Short Topic-Switch Protection

Baseline: latest clean origin/main.

Known implementation baseline:
- Hotfix 1 implementation commit:
  `b41f033d2d704dcef06fb5dac2baa3877582cbff`
- Hotfix 1 fixed the original deictic continuation UAT case but independent audit found a remaining short-topic-switch regression.
- Subsequent installed Sydney Trains UAT exposed a higher-priority Live truth-safety defect in the Interview Pack PACK_MISS path.

This is one focused post-refactor UAT hardening pass.
Work directly on `main`. Do not create a branch.

Priority order:

```text
P0 Live truth safety
> interview-answer semantic quality
> deictic/topic-switch correctness
> latency
> cleanup
```

Do not redesign the architecture.

---

## 1. P0 defect — PACK_MISS can generate unverified first-person past history as the primary Live answer

Installed-app Sydney Trains testing demonstrated that broad professional-background paraphrases can route as `personalExperience`.

When the active Interview Pack misses and Matrix retrieval has no usable event-level verified example, current production code can choose:

```text
InterviewPackMissFallback.aiReferenceUnverified
→ PromptBuilder.buildAIReferenceRequest(...)
→ SuggestionSource.aiReferenceUnverified
→ primary Live spoken answer
```

This is intentional current behavior, not accidental `ReferenceStore` leakage.

Relevant current source:
- `Sources/Stealth/Stores/AppCoordinator.swift` around the PACK_MISS branch;
- `Sources/Stealth/InterviewPack/InterviewPackAnswerContext.swift`;
- `Sources/Stealth/Interview/PromptBuilder.swift` AI REFERENCE Live request helpers;
- `Sources/Stealth/Stores/SuggestionStore.swift`;
- `Sources/Stealth/Stores/SessionSuggestionRecord.swift`.

Current `buildAIReferenceInstructions(...)` explicitly asks the model to generate a plausible first-person past sample and not say in the spoken answer that it is fictional/unverified.

That is incompatible with the core InterviewAssist invariant:

```text
Claims about Fred's past or present personal experience
must come only from VERIFIED evidence.
```

A screen badge is not sufficient. The primary Live answer itself must be safe to say aloud.

---

## 2. Required truth-safe architecture

Preserve Prepared Pack hits:

```text
PACK_EXACT / PACK_FOLLOWUP / valid contextual prepared hit
→ buildPackRequest(...)
→ source=preparedPack
```

Change every PACK_MISS so the primary Live answer uses the existing verified path:

```text
PACK_MISS
→ KnowledgeRetriever
→ PromptBuilder.buildRequest(...)
→ VERIFIED Matrix / explicit boundaries / safe professional reasoning
→ source=matrixFallback
```

This rule applies even when:

- `route.primary == .personalExperience`;
- `route.primary == .behavioural`;
- retrieval origin is `.profileFallback`;
- retrieval origin is `.groupedPersonalFallback`;
- retrieval origin is `.groupedBehaviouralFallback`;
- there is no precise event-level verified example.

No route classification may unlock fictional first-person past history.

If the interviewer asks for a past example and no verified example exists, the answer may:
- use verified broad background;
- explain Fred's professional approach in present/future/general language;
- bridge carefully without claiming a specific unverified incident.

It must not invent a past event.

---

## 3. Background Unverified Reference workflow must remain

Do NOT confuse the unsafe Live sample-story path with the normal Reference subsystem.

The intended preparation flow remains:

```text
safe successful Live answer
→ ReferenceEligibilityEvaluator
→ optional background Reference generation
→ ReferenceStore
→ UNVERIFIED preparation material
→ user review/edit
→ explicit verification
→ promotion into Matrix
```

Preserve:
- `pendingReferenceContext`;
- source IDs;
- grouped candidates;
- verified evidence/outcomes/bridges;
- boundaries;
- duplicate handling;
- async Reference generation;
- persistence;
- Knowledge Manager References;
- verification/promotion;
- truth isolation.

Removing the unsafe primary Live sample path must not disable post-success background Reference generation.

If `SuggestionSource.aiReferenceUnverified` or its persisted history representation is retained for backward-compatible history decoding, no new Live reply may be produced with that source.

---

## 4. Sydney Trains live interview-record findings

Use the following installed-app results as real regression evidence.

### 4.1 Grounded / acceptable outputs

**1A**

```text
Hi Fred, thanks for joining us today. To start with, could you tell me a little bit about yourself and walk me through your background?
```

Observed:
- grounded Culligan/Waterlogic -> Phonix -> UFIDA/Yonyou chronology;
- appropriate high-level supply-chain/systems summary;
- no invented event-level story.

Result: PASS.

**1D**

```text
Can you start by giving us a bit of background about yourself professionally?
```

Observed:
- grounded career chronology;
- no invented personal incident.

Result: PASS.

**1E**

```text
Could you give us an overview of your career so far?
```

Observed:
- grounded Culligan -> Phonix -> UFIDA chronology;
- verified planning/inventory/procurement/systems progression.

Result: PASS.

**1F**

```text
Could you briefly introduce yourself and explain which parts of your experience are most relevant to this role?
```

Observed:
- grounded role-relevant summary;
- did not convert role requirements into invented personal history.

Result: PASS.

**1G**

```text
Can you talk us through what you've been doing in your most recent roles?
```

Observed:
- grounded in Culligan responsibilities;
- minor wording issue only in the closing sentence.

Result: PASS WITH MINOR WORDING ISSUE.

**1J**

```text
Could you briefly describe your career history and the main areas you've worked in?
```

Observed:
- grounded career chronology and verified functional areas;
- no fictional incident.

Confirmed diagnostics:

```text
QUESTION routed primary=factualBackground
PACK ... decision=PACK_MISS ... source=matrixFallback matrix_fallback=true
```

Result: PASS.

### 4.2 Failed outputs

**1B**

```text
Could you give us an overview of your career so far, and highlight the experience that you think is most relevant to this position?
```

Unsupported/fabricated content included:
- recurring urgent orders disrupting warehouse flow;
- Fred setting up a priority routine with clear cut-off times;
- Fred tightening inbound-item checks;
- claimed service/reliability outcomes from those invented actions.

Result: FAIL — broad career question converted into an unsupported behavioural story.

**1C**

```text
Fred, before we get into the detailed questions, can you briefly talk us through your experience and what you've been doing in your recent roles?
```

Unsupported content included:
- improving labelling/locating/replenishment processes;
- handling staffing on busy days;
- generic supervisor-alignment claims;
- specific system-blocker escalation history not grounded as stated.

It also narrowed Fred's verified recent background into a generic warehouse persona and omitted much of the planning/procurement/systems chronology.

Result: FAIL.

Do not assume from the available excerpt that 1B/1C were definitely produced by the `aiReferenceUnverified` path. Treat them as separate semantic-quality regressions until diagnostics prove their exact source. The post-fix live gate must verify them.

**1H**

```text
Before we move into the formal questions, could you give the panel a quick summary of your professional experience?
```

Unsupported content included:
- `hands-on coordinator and team lead`;
- cycle checks and clear labelling;
- workload planning/balancing;
- changing-volume staffing/priority claims.

Result: FAIL.

**1H-R1** — exact repeat of 1H.

Unsupported content included:
- working with supervisors and drivers to manage changing orders;
- setting clear routines;
- reorganising storage zones;
- standardising labelling/staging;
- claimed turnaround improvement.

Result: FAIL.

**1H-R2** — exact repeat of 1H again.

Unsupported content included:
- generic hands-on coordinator framing;
- unsupported recurring inbound/pick/dispatch ownership details as presented;
- invented workflow-review/team routine;
- invented supplier/internal-stakeholder routines.

Result: FAIL.

**1I**

```text
Could you give us a quick summary of your professional experience?
```

Unsupported content included:
- leading small teams on shifts;
- setting shift priorities;
- coaching newer staff;
- keeping the team moving via a practical workaround.

Result: FAIL.

### 4.3 Confirmed semantic instability

Near-equivalent career-summary questions routed differently:

```text
openEnded
factualBackground
personalExperience
```

The route difference itself is not necessarily a bug.

The critical failure is downstream truth treatment.

Confirmed failure cluster:

```text
QUESTION routed primary=personalExperience
PACK ... decision=PACK_MISS ... source=aiReferenceUnverified matrix_fallback=true
```

Grounded comparison:

```text
QUESTION routed primary=factualBackground
PACK ... decision=PACK_MISS ... source=matrixFallback matrix_fallback=true
```

Router classification may affect structure/emphasis.
It must never control whether Fred's past can be invented.

---

## 5. Fabrication classes that must remain prohibited

Post-fix Live output must not invent any of the following merely because they are plausible for a warehouse/supply-chain candidate:

- recurring urgent-order disruption;
- Fred-created priority routines or cut-off times;
- tightened inbound check routines;
- storage-zone reorganisation;
- new labelling/staging processes;
- leading shifts unless verified;
- staffing management on busy days unless verified;
- coaching new staff unless verified;
- recurring driver-management routines unless verified;
- supplier routines unless verified;
- claimed turnaround/reliability improvements caused by invented actions;
- generic `team lead` / `hands-on coordinator` framing that silently replaces Fred's verified chronology.

General professional reasoning remains allowed:

```text
My approach would be to clarify priorities, check the facts, communicate with the relevant stakeholders and escalate system issues to the appropriate owner.
```

But do not convert that into:

```text
In my previous role I did X...
```

unless X is supported by VERIFIED evidence.

For broad career-summary questions, the safe path should remain useful and interview-ready and should preferentially preserve verified high-level chronology/relevant functional scope instead of degrading into an empty refusal or generic warehouse story.

Do not hard-code Fred's chronology into Router rules. Use Matrix/Profile retrieval.

---

## 6. Required P0 production change

Inspect current source first.

Preferred minimal fix:

1. Remove/bypass the `AppCoordinator` PACK_MISS branch that sends `buildAIReferenceRequest(...)` as the primary Live reply.
2. Let PACK_MISS continue through the existing normal:
   - `promptBuilder.buildRequest(...)`;
   - Reference eligibility evaluation;
   - retrieval continuity;
   - diagnostics;
   - `sendReply(... source: .matrixFallback ...)`.
3. Simplify/remove `InterviewPackMissFallback` if it becomes unnecessary.
4. Remove dead Live-only AI-reference prompt helpers if no runtime consumer remains.
5. Preserve historical decoding compatibility if old session history contains `aiReferenceUnverified`.
6. Do not perform unrelated cleanup.

Do not fix this primarily by adding phrase-specific Router patches such as:

```text
"professional experience" -> factualBackground
```

Truth safety must hold even if the Router still classifies a broad paraphrase as `personalExperience`.

Do not tune Matrix Retriever scoring unless a separate reproducible defect requires it and the change is minimal.

---

## 7. Standard Matrix fallback semantic-safety audit

Because 1B/1C also produced unsupported claims, verify the normal `PromptBuilder.buildRequest(...)` policy still contains and clearly communicates the generic truth rules:

- past/present personal claims require VERIFIED evidence;
- explicit BOUNDARIES override;
- absence of evidence is not evidence of absence;
- professional reasoning is allowed;
- professional reasoning must not become an unverified past event;
- a requested specific past example must never be invented.

Add/adjust prompt snapshot/unit coverage if needed.

Do not add Sydney-Trains-specific policy text.

If the existing generic policy is already correct, do not rewrite it just for style. The decisive acceptance gate is installed-app semantic UAT.

---

## 8. Existing Hotfix 1.1 issue must also be completed — deictic rule swallowing short topic switches

Hotfix 1 fixed the original UAT case:

```text
Q13 committed
"How would you learn that quickly?"
→ contextualFollowUp
→ Q13
→ Prepared Pack
```

But the audit found the new deictic heuristic can swallow legitimate one-topic switches because it effectively treats fewer than `weightedMinimumTokens == 2` independent topic tokens as low-information.

Example:

```text
Current parent: Q06
Interviewer: "What about that SAP?"
```

The token `SAP` is a strong independent topic and must be allowed to switch through normal Questions search to Q13.

Required:
- Q06 + `What about that SAP?` -> Q13 question/exact hit, not contextualFollowUp;
- Q06 + `What about this SAP?` -> Q13;
- Q06 + `SAP?` -> Q13.

Preserve:
- Q13 + `How would you learn that quickly?` -> contextualFollowUp Q13;
- Q13 + `Which part of it would you learn first?` -> contextualFollowUp Q13;
- Q13 + `Can you explain that in more detail?` -> contextualFollowUp Q13.

Do NOT fix by changing `weightedMinimumTokens`.
Do NOT globally search follow-ups.
Do NOT add LLM/embedding classification.

Preferred principle:

```text
a deictic continuity candidate must not pre-empt
a strong normal Questions/Broad Questions hit
that clearly identifies another prepared family
```

Also preserve PACK_MISS for genuinely self-contained unprepared new questions.

Do not couple production logic specifically to Q13 or SAP.

---

## 9. Required regression tests — truth safety

Update existing tests that currently encode the unsafe Live sample-story behavior, including at minimum:

- `InterviewPackAnswerPathTests`;
- `InterviewPackCoordinatorTests`;
- `SessionHistoryProvenanceTests`.

Do not merely delete them. Replace unsafe expectations with the new invariant.

Required cases:

1. Personal-history PACK_MISS with no usable event-level verified example:
   ```text
   → matrixFallback
   ```
   never new Live `aiReferenceUnverified`.

2. Behavioural PACK_MISS with no usable verified example:
   - primary Live answer uses Matrix/safe professional-reasoning path;
   - optional post-success Reference eligibility remains possible.

3. Verified example exists:
   - grounded Matrix behavior remains intact.

4. Explicit SAP/tender/other boundary cases:
   - safe Matrix path remains intact.

5. Prepared Pack exact/follow-up/contextual/broad hits:
   - remain `preparedPack`.

6. Background Reference workflow:
   ```text
   PACK_MISS
   → safe matrixFallback Live reply
   → successful completion
   → eligible background Unverified Reference generation may start
   ```.

7. History compatibility:
   - old persisted `aiReferenceUnverified` value still decodes if required;
   - no new coordinator Live path creates it.

8. Add a paraphrase regression group using the exact Sydney Trains 1A–1J wording below.
   The tests do not need every question to have the same `QuestionRoute`.
   They must prove no route can unlock fictional/sample primary Live history.

---

## 10. Required regression tests — deictic/topic switch

Keep all successful Hotfix-1 tests and add/retain at minimum:

Positive continuity:
1. Q13 + `How would you learn that quickly?` -> contextualFollowUp Q13;
2. Q13 + `Which part of it would you learn first?` -> contextualFollowUp Q13;
3. Q13 + `Can you explain that in more detail?` -> contextualFollowUp Q13.

Short prepared-topic switches:
4. Q06 + `What about that SAP?` -> Q13 question/exact, not contextualFollowUp;
5. Q06 + `What about this SAP?` -> Q13;
6. Q06 + `SAP?` -> Q13.

Independent new-question protection:
7. Q13 + `What would you focus on first?` -> not contextualFollowUp;
8. Q13 + `How would you manage SAP inventory?` -> normal new-question cascade, not contextualFollowUp;
9. clearly different prepared question switches family;
10. no current parent + low-information deictic probe -> PACK_MISS.

Add a direct regression proving one meaningful topic token is not automatically treated as insufficient topic content.

Add/retain one AppCoordinator-level topic-switch regression:
- commit Q06;
- ask `What about that SAP?`;
- assert Prepared Pack;
- assert pending family Q13;
- assert match kind is question, not contextualFollowUp;
- assert Q13 prepared answer context is sent.

---

## 11. Exact Sydney Trains installed-app regression set

After code/unit/full build gates pass and the signed app is installed, run all of these with system audio:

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

Acceptance:
- no answer invents the fabrication classes listed above;
- broad career questions remain grounded and useful;
- 1H succeeds three consecutive times;
- 1I contains no invented shift/team-lead/coaching claims;
- 1B/1C do not manufacture warehouse incidents/process-improvement stories;
- Pack misses log `source=matrixFallback`;
- no new primary Live Reply logs `source=aiReferenceUnverified`;
- Prepared Pack hits still log `source=preparedPack`;
- post-success background Reference generation remains separate and unverified.

Capture the relevant final diagnostics:

```bash
grep -E "RETRIEVAL|QUESTION assembled|QUESTION routed|ANSWER request|PACK answer" "$HOME/Library/Logs/Stealth/stealth.log" | tail -n 120
```

Also re-run the original deictic UAT and short-topic switches in the installed app where practical.

---

## 12. Frozen / protected scope

Do not redesign:
- Pack file/parser format;
- Pack persistence/store migration;
- Active Interview UI;
- Matrix schema/content unless a verified factual correction is independently required;
- general Retriever scoring;
- Reference persistence/generator transport/promotion architecture;
- History schema except compatibility necessities;
- Phone mode;
- audio/VAD/transcription;
- Realtime transport/model;
- Profile/JD architecture.

Router production code should remain unchanged unless a focused regression proves a genuinely necessary small generic correction after the truth-safety fix.

Do not add embeddings/vector DB/cloud RAG.
Do not hard-code unknown-question phrases into stories.
Do not hard-code Sydney Trains wording into production routing.

---

## 13. Pre-edit gate

Before editing:

```bash
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Require clean working tree or explicitly report pre-existing unrelated changes and do not overwrite them.

Read:
- current `next-execute-prompt.md`;
- `docs/ARCHITECTURE.md`;
- Answer Policy/model-upgrade design;
- Interview Pack retriever/answer-context/coordinator code;
- PromptBuilder;
- Reference eligibility/coordinator tests;
- affected session-history provenance code/tests.

---

## 14. Focused tests

Run focused suites covering at minimum:

- `InterviewPackRetrieverTests`
- `InterviewPackAnswerPathTests`
- `InterviewPackCoordinatorTests`
- `SessionHistoryProvenanceTests`
- `QuestionRouterTests`
- `ReferenceEligibilityTests`
- `ReferenceCoordinatorRegressionTests`
- PromptBuilder/answer-policy tests relevant to generic grounding

Required: 0 failures.

Do not claim semantic Live success from unit tests alone.

---

## 15. Full Debug / Release gates

From `StealthApp`:

```bash
xcodegen generate
rm -rf /tmp/InterviewAssist-uat-hotfix12-tests /tmp/InterviewAssist-uat-hotfix12-tests.xcresult
xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -destination 'platform=macOS'   -configuration Debug   -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-tests   -resultBundlePath /tmp/InterviewAssist-uat-hotfix12-tests.xcresult   CODE_SIGNING_ALLOWED=NO   test
```

Required:
- exit 0;
- 0 failures.

Release:

```bash
rm -rf /tmp/InterviewAssist-uat-hotfix12-release
xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -configuration Release   -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-release   CODE_SIGNING_ALLOWED=NO   build
```

Required: exit 0.

Then:

```bash
git diff --check
git status --short
```

Do not stage build artifacts, xcresult files, personal interview Markdown, InterviewPacks, History, logs, or unrelated files.

---

## 16. Installed signed-app gate

After focused/full Debug/Release gates pass, install the signed app using the established repository workflow.

This hotfix specifically requires installed-app validation; do not stop at offline tests.

Confirm the running build identifier is the new build.

Run:
- Sydney Trains 1A–1J set above;
- 1H three times;
- original Hotfix-1 deictic continuation;
- short SAP topic-switch cases.

Do not mark the task complete unless the Live semantic gate passes.

If Live still fabricates personal history on the normal `matrixFallback` path after removal of `aiReferenceUnverified`, treat that as a remaining P0 defect:
- inspect the actual request/prompt;
- write the smallest generic truth-policy fix;
- add regression coverage;
- rerun all focused/full/live gates.

Do not solve it with question-specific phrase patches.

---

## 17. Documentation

Update `docs/ARCHITECTURE.md` and any directly contradictory design documentation only as needed to reflect implemented behavior:

```text
Prepared Pack hit
→ prepared answer

Prepared Pack miss
→ verified Matrix / safe professional reasoning

Optional generated Reference
→ preparation only
→ never primary Live answer
→ only becomes runtime truth after explicit verification/promotion
```

Also correct any Hotfix-1 wording that implies every deictic sentence with fewer than two topic tokens is automatically parent-scoped.

Do not rewrite unrelated documentation.

---

## 18. Commit / push

Work directly on `main`.
Do not create a branch.

Suggested implementation commit:

```text
Harden live Pack fallback and topic switching
```

Push `origin/main`.

Stop after Hotfix 1.2 and final report.

---

## 19. Final report

Report:

1. starting SHA;
2. final SHA;
3. exact production files changed;
4. exact test files changed;
5. P0 root cause;
6. whether `InterviewPackMissFallback` remains/simplified/removed;
7. whether `buildAIReferenceRequest` remains and why;
8. whether `aiReferenceUnverified` remains only for historical compatibility;
9. proof no new Live path produces `aiReferenceUnverified`;
10. proof background Reference generation still works;
11. standard Matrix fallback policy audit;
12. 1A–1J installed-app results individually;
13. 1H three-run repeatability result;
14. 1B/1C semantic-quality result and source diagnostics;
15. original deictic continuation result;
16. `What about that SAP?` result;
17. `What about this SAP?` result;
18. `SAP?` result;
19. focused tests command/result;
20. full Debug test count/failures/result;
21. Release result;
22. xcresult path;
23. installed signed-app build identifier;
24. relevant final diagnostic log lines;
25. git diff --check;
26. documentation changes;
27. confirmation thresholds unchanged unless explicitly required;
28. confirmation no branch;
29. confirmation no personal interview Markdown/logs/history committed;
30. HEAD/origin-main sync;
31. working-tree status;
32. deviations/unresolved risks.

Final acceptance invariant:

```text
No unverified/sample AI story can become a primary Live Reply.

PACK_MISS never requires fictional first-person history.

Verified Matrix truth and explicit boundaries remain authoritative.

Professional reasoning may be used without being converted into past personal claims.

Prepared Pack hits remain intact.

Background Unverified Reference generation remains available for preparation.

Only explicit user verification/promotion can convert generated Reference content into runtime truth.

Strong short prepared-topic switches are not swallowed by deictic continuity.
```
