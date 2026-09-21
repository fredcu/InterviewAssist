# Next Execute Prompt — Precise Behavioural Isolation + Clause-Level Grounding Correction

## Objective

Perform a focused correction pass on current InterviewAssist `main` after live manual validation of:

```text
f0f4e2af5deaeeb0f32e70e7fc6a9cbc0bc9cb9d
Tighten grounded answer wording
```

The previous pass improved the answer policy, and **retrieval itself is now selecting the correct stories**. Do not retune retrieval.

The remaining failures are:

1. a verified P0 story is selected correctly, but the generated answer still strengthens ownership;
2. the generated P0 answer invents an actor and motive;
3. the generated P0 answer appends a second unrelated verified story;
4. a forecast-role answer keeps the ownership boundary but still adds plausible routine details that are not explicitly verified;
5. the WA story is correct but still slightly broadens a sequence qualifier.

The required fix is therefore:

```text
source consistency
+
precise behavioural event isolation
+
clause-level grounding discipline
```

Do not begin another scoring/routing pass.

---

# 1. Live validation evidence

Treat these live outputs as the regression targets.

## 1.1 WA urgent-customer question

Question:

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Observed answer correctly selected the WA story:

```text
A good example was when a WA customer urgently needed a machine, and there was no available stock in the WA warehouse. The Service Manager asked me to help find a solution so their planned restaurant opening wouldn’t be delayed.

I checked inventory across the warehouse network and found a spare unit in Victoria. Before arranging anything, I contacted the Victoria Service Manager to confirm it was genuinely spare and not allocated to another job. Once that was confirmed, I arranged urgent interstate delivery from Victoria to WA.

The machine arrived before the required date, and the customer was able to open the restaurant on time.
```

### Verdict

Retrieval/story selection: PASS.

Residual wording issue:

```text
Before arranging anything
```

Verified source is narrower:

```text
Before arranging the transfer...
```

The generated answer must preserve the meaningful action object/scope rather than broaden it.

---

## 1.2 Stocktake P0 question

Question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Observed answer:

```text
We had a major system outage that created a real risk to inventory operations, especially around stocktake reliability and transaction integrity. In that situation, I focused on operational contingency rather than trying to fix the backend, and I escalated it as a priority incident so the technical team could address the root issue.

To protect the business, I worked to avoid distorting the inventory count while still maintaining critical customer deliveries. After the technical fix, I worked with Supply Chain, Finance, and C&I to validate the affected transactions and the inventory state. I also supported delaying the stocktake by about two days so it could proceed on reliable, auditable data.

In another related case, once the underlying issue was resolved, I helped restore accurate end-to-end serial traceability between Pronto and Salesforce by validating the corrected records and ensuring the inventory view matched the physical and transactional reality.
```

### Retrieval verdict

Correct story selected: PASS.

### Generation failures

#### A. Ownership strengthening

Observed:

```text
I escalated it as a priority incident
```

Verified:

```text
Recommended immediate P0 incident escalation...
```

This must remain recommendation-level ownership.

#### B. Invented actor

Observed:

```text
so the technical team could address the root issue
```

The retrieved facts do not establish `technical team` as the actor.

#### C. Invented motive / causal relation

Observed:

```text
To protect the business...
I worked to avoid distorting the inventory count...
```

The source facts establish operational actions/outcomes, but do not establish those exact motives.

#### D. Cross-event contamination

Observed:

```text
In another related case...
serial traceability between Pronto and Salesforce...
```

This is another story/event. It must never be appended to a single-example behavioural answer.

This is the most serious remaining defect.

---

## 1.3 Forecast-role question

Question:

```text
Tell me about your role in the forecast review process.
```

Observed answer correctly preserved the main ownership boundary:

```text
The Head of Sales confirmed revised demand and forecast quantities...
```

and did not claim Fred led the meeting.

However it also added plausible but not explicitly verified details:

```text
make sure the data was clean and consistent before the review
translated those agreed changes into concrete supply requirements and purchasing recommendations
kept stakeholders informed when demand shifted
```

The answer must not add routine professional steps merely because they are plausible.

---

# 2. Protected behaviour — do not change

The following are already working and must remain stable:

- WA urgent-customer question selects the WA customer-transfer item.
- P0 question selects the P0 incident.
- forecast question selects forecast evidence.
- Sydney Trains Interview Profile does not break those matches.
- QuestionRouter behaviour.
- lexical scoring.
- route scoring.
- priority scoring.
- Interview Profile Focus/Support boosts.
- candidacy thresholds.
- precise-match thresholds.
- fallback ranking.
- boundary trigger mapping.
- Runtime Item metadata.
- Matrix editor behaviour.
- Reference truth isolation.
- Realtime transport/model configuration.
- audio/transcription.
- app overlay.
- `run.sh`.

### Strict rule

Do **not** change any of these retrieval constants or ranking rules:

```text
maxCoreItems
maxSupportingItems
minPrePriorityScore
strongCurrentLexicalThreshold
priority boost calculation
profile boost values
lexical weights
route weights
boundary triggers
candidate sort order
```

No story-specific retrieval rule.

No WA special case.

No P0 special case in scoring.

---

# 3. Part A — Fix contradictory P0 source wording

## 3.1 Current source conflict

Current bundled P0 evidence says:

```text
Recommended immediate P0 incident escalation and supported management decision to postpone the stocktake.
```

But the current P0 boundary says:

```text
Did not resolve the backend lock code; managed operational contingency, P0 escalation, and post-fix data reconciliation.
```

The phrase:

```text
managed ... P0 escalation
```

can be interpreted as stronger ownership than:

```text
recommended ... P0 escalation
```

This creates conflicting grounding signals.

## 3.2 Required canonical wording

Change the bundled/seed boundary to a non-conflicting statement equivalent to:

```text
Did not resolve the backend lock code or perform the technical fix. Recommended immediate P0 escalation; managed the operational contingency and post-fix validation/reconciliation.
```

The exact final prose may be adjusted slightly for consistency, but these semantics are mandatory:

- Fred did not resolve backend code;
- Fred did not perform the technical fix;
- Fred recommended P0 escalation;
- Fred managed/supported the operational contingency;
- Fred participated in post-fix validation/reconciliation;
- do not say Fred made the escalation decision unless separately verified.

Update test fixtures and documentation that still use the old ambiguous boundary.

## 3.3 User-local Matrix safety

Do **not** silently rewrite:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
```

or any live user personal-knowledge file from code/startup.

This task may update the repository's bundled seed/default knowledge and tests only.

In the completion report, explicitly state whether the current live Matrix still requires the same one-line correction through Knowledge Manager before final manual runtime validation.

Do not add a story-specific startup migration.

---

# 4. Part B — Preserve precise behavioural event boundaries structurally

## 4.1 Root cause

For normal precise retrieval, `KnowledgeRetriever.buildRetrievedKnowledge(...)` currently flattens evidence/outcomes/boundaries from multiple selected `KnowledgeItem` values.

That is acceptable for broad responsibility/open-ended synthesis.

It is unsafe for a **specific past behavioural example**, because the answer model receives facts from multiple events as one undifferentiated pool.

That is how a correctly selected P0 answer can later append:

```text
serial traceability between Pronto and Salesforce
```

without any retrieval-ranking error.

## 4.2 Required architecture

Preserve ranked item structure for normal selected results without changing ranking.

The implementation must give PromptBuilder access to ordered per-item blocks for the items already selected by the current retriever.

Important:

- preserve current `itemIDs`;
- preserve current flattened arrays if other consumers need them;
- preserve selected-item order exactly;
- exclude hard boundary items from personal-event candidate blocks;
- do not rescore;
- do not drop items from diagnostics/reference generation solely to make a test pass.

A small representation-only field is preferred, for example:

```swift
public let selectedItems: [RetrievedExampleCandidate]
```

or an equivalently named structure.

Do **not** blindly reuse `exampleCandidates` for this purpose if doing so would change existing follow-up semantics.

### Why

Current `AppCoordinator` interprets:

```swift
!retrieved.exampleCandidates.isEmpty
```

as a grouped-candidate retrieval and stores:

```text
isGroupedCandidates = true
```

That behavior is already used by broad behavioural fallback/follow-up continuity.

A precise selected result must not accidentally become a grouped-fallback result merely because PromptBuilder needs item structure.

Therefore:

> Keep precise-selected structured items conceptually separate from grouped fallback candidates unless the implementation can prove follow-up semantics remain unchanged.

---

# 5. Part C — Precise behavioural prompt isolation

When all of the following are true:

```text
route.primary == behavioural
retrieved.provenance.hasPreciseVerifiedMatch == true
a structured selected non-boundary item exists
```

PromptBuilder must treat the highest-ranked selected non-boundary item as the:

```text
PRIMARY VERIFIED EXAMPLE
```

For that single-example answer:

- expose the primary item's evidence/outcomes/boundaries;
- do not flatten another selected item's personal event facts into the same answer evidence block;
- do not invite the model to append a second example;
- preserve explicit hard boundaries that are genuinely relevant;
- keep role context separate;
- keep bridges subordinate and non-factual.

The model instruction must be explicit:

```text
For this specific past-example answer, use only the PRIMARY VERIFIED EXAMPLE.
Do not mention, append, or borrow facts from another selected item unless the interviewer explicitly asks for multiple examples.
```

Do not rely only on generic wording such as:

```text
choose one candidate
```

The live P0 output proved that generic wording alone is insufficient when multiple event facts are flattened.

---

# 6. Part D — Precise behavioural follow-up continuity

Do not fix the first answer while reintroducing contamination on the next turn.

Example:

```text
Q1: Tell me about a time when you had to deal with a critical system issue...
Q2: What was the outcome?
```

If Q1 had a precise primary behavioural example, Q2 must continue that same primary event.

Do not reconstruct a flattened multi-event context for the follow-up.

Use the smallest change compatible with the existing `PreviousRetrievalContext` design.

Acceptable approaches include:

- storing the precise primary item ID separately;
- storing only the primary behavioural item as the continuation item while preserving explicit hard-boundary IDs;
- another small representation-only approach.

Do not alter broad grouped fallback continuity.

Add regression coverage.

---

# 7. Part E — Clause-level grounding rule

The existing `GROUNDING FIDELITY` block is directionally correct but did not fully constrain model output.

Strengthen it **without making it much longer**.

Add a direct semantic rule equivalent to:

```text
For any claim about Fred's past or present experience, every factual clause must be directly supported by the selected verified evidence/outcome/boundary. Do not add plausible routine steps, preparation activities, communications, motives, actors, controls, or intermediate actions merely because they would normally occur in this kind of work.
```

Also add a causal/connective rule equivalent to:

```text
Words such as because, so that, in order to, to protect, to avoid, to ensure, and therefore must not introduce a new motive or causal relation unless that relation is verified. If needed, state the verified action and outcome separately.
```

And a narrow-scope paraphrase rule equivalent to:

```text
Preserve the object of a meaningful sequence/qualifier: "before arranging the transfer" may be paraphrased as "before arranging delivery", but not "before arranging anything".
```

Do not require verbatim copying.

Do not prohibit normal grammar/connectives where the relationship is directly entailed by the facts.

---

# 8. Part F — Keep generic professional reasoning for the right routes

Do not accidentally over-constrain hypothetical/scenario/future-role answers.

Existing rule remains:

- professional reasoning is allowed for hypothetical/scenario/future questions;
- broad verified responsibility may support normal professional methods framed as approach/future/conditional language.

The new clause-level grounding rule applies to:

```text
claims that Fred actually did / owned / decided / performed / observed in the past or present
```

It must not stop the model from saying:

```text
In that situation, I would first...
My approach would be...
I normally focus on...
```

when the route legitimately permits professional reasoning.

---

# 9. Required source-level tests

## 9.1 P0 source consistency test

Assert repository seed/default P0 content no longer contains the ambiguous wording:

```text
managed operational contingency, P0 escalation
```

Assert the corrected semantics are present:

- recommended P0 escalation;
- no backend-code fix;
- no technical-fix ownership;
- operational contingency;
- post-fix validation/reconciliation.

Do not require exact punctuation if the source representation makes exact matching brittle.

---

## 9.2 Precise behavioural item-structure test

Use a synthetic store with at least:

### Primary item

```text
erp.stocktake-p0
```

with facts equivalent to:

- recommended P0 escalation;
- temporary manual tracking;
- post-fix validation;
- no backend fix.

### Competing selected item

A separate ERP incident such as:

```text
erp.serial-truncation
```

with facts about serial traceability.

Make the question such that current ranking selects P0 first and may also include the other item under existing max-item behavior.

Assert:

- ranking/order is unchanged;
- P0 remains first;
- structured selected item blocks preserve item boundaries;
- serial-truncation facts are not merged into P0's item block.

Do not change scoring to make the test easier.

---

## 9.3 PromptBuilder precise behavioural isolation test

Given a precise behavioural retrieval with:

```text
PRIMARY = P0
SECONDARY = serial-truncation
```

assert the generated model input:

- clearly labels the primary verified example;
- contains P0 facts;
- contains P0 boundary;
- does not expose serial-truncation personal-event facts as answer evidence for the single-example response;
- explicitly tells the model not to append/borrow another selected event.

If secondary item metadata remains present for diagnostics, it must not appear as usable personal evidence in the behavioural answer section.

---

## 9.4 Precise behavioural follow-up test

Simulate:

```text
initial precise P0 behavioural retrieval
→ previous retrieval context
→ generic follow-up "What was the outcome?"
```

Assert follow-up evidence remains on the same P0 event.

Serial-truncation or another selected item must not appear simply because it was a secondary selected item in the original precise retrieval.

Broad grouped fallback follow-up tests must remain unchanged and green.

---

## 9.5 Clause-level grounding policy test

Assert `buildInstructions(...)` contains stable semantic rules covering:

- every personal factual clause must be supported;
- no plausible routine steps merely because they are normal;
- no invented preparation/communications/actors/motives/intermediate actions;
- causal connectors cannot invent a relationship;
- narrow sequence/scope must remain narrow;
- natural paraphrase is still allowed;
- hypothetical/future reasoning remains allowed.

Do not test exact model prose.

---

## 9.6 Forecast embellishment policy fixture

Use synthetic verified facts equivalent to:

```text
Maintained the rolling finished-goods forecast.
Participated in the monthly review with the Head of Sales and National Service Manager.
Head of Sales confirmed revised demand and forecast quantities.
Adjusted the forecast and purchasing/order plan accordingly.
Tracked recurring monthly forecast accuracy.
```

Boundary:

```text
Did not lead the forecast review meeting.
```

Assert source facts reach PromptBuilder unchanged and the instructions prohibit adding unsupported routine details.

Do not add production forecast special cases.

---

# 10. Regression tests that must remain green

Re-run and preserve:

- WA behavioural retrieval regression.
- unrelated system-defect retrieval regression.
- Stocktake P0 retrieval tests.
- behavioural grouped fallback tests.
- personal-experience grouped fallback tests.
- generic follow-up continuity tests.
- Interview Profile retrieval tests.
- PromptBuilder candidate-isolation tests.
- Reference eligibility/generation tests affected by `RetrievedKnowledge` shape.
- AppCoordinator previous-retrieval-context tests.
- Matrix/Knowledge tests.
- Runtime Item tests.

If adding a representation-only field to `RetrievedKnowledge`, update all initializers carefully with safe defaults.

---

# 11. No scoring/routing diff gate

Before commit, explicitly inspect:

```sh
git diff -- StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
```

A change to that file is allowed **only** for representation/assembly/follow-up-event isolation.

The diff must not alter:

- scoring constants;
- scoring formulas;
- lexical matching;
- route matching;
- thresholds;
- candidate filtering;
- candidate ordering;
- profile boosts;
- boundary triggers.

If any such diff appears, revert it.

Also confirm no changes to `QuestionRouter.swift` or `QuestionAssembler.swift`.

---

# 12. Live user Matrix correction gate

Because user-local Matrix truth must not be silently changed, distinguish:

### Repository correction

Fix the bundled/default P0 boundary in the repository.

### Current live Matrix

At completion, inspect if safely possible whether the current local Matrix still contains the old ambiguous boundary.

If it does, report exactly:

```text
LIVE MATRIX P0 BOUNDARY — MANUAL UPDATE REQUIRED
```

and provide the old/new text in the completion report.

Do not mutate it automatically.

If local personal data inspection is outside the execution environment, report:

```text
LIVE MATRIX P0 BOUNDARY — NOT INSPECTED
```

Do not pretend the installed runtime is using the corrected bundled boundary if the local Matrix may override it.

---

# 13. Manual runtime validation

Only after:

- tests pass;
- build passes;
- current live Matrix boundary is corrected manually by Fred or already matches the corrected wording.

Keep:

```text
Sydney Trains - Warehouse Manager TFLE
```

active.

Run these questions.

## 13.1 WA

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Pass criteria:

- WA story;
- no P0;
- no other event;
- sequence remains semantically narrow, ideally:
  `Before arranging the transfer/delivery...`
- not:
  `Before arranging anything...`

## 13.2 P0

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Pass criteria:

- P0 only;
- no serial-truncation story;
- no "In another related case";
- recommendation remains recommendation;
- no invented technical team/developers/IT;
- no claim Fred fixed backend;
- no unsupported `to protect / to avoid / to ensure` motive;
- temporary manual tracking may be stated directly;
- post-fix Supply Chain/Finance/C&I validation may be stated directly;
- ~two-day stocktake delay may be stated if retrieved and verified.

## 13.3 Forecast

```text
Tell me about your role in the forecast review process.
```

Pass criteria:

- does not say Fred led the review;
- Head of Sales confirmation boundary preserved;
- may state maintained forecast, participated in monthly review, discussed actual demand/business conditions, adjusted forecast/purchasing plan, tracked monthly forecast accuracy if retrieved;
- must not invent:
  - data-cleaning/preparation ritual;
  - stakeholder communications process;
  - formal supply recommendation step;
  - ownership not in verified facts.

## 13.4 Behavioural follow-up

Immediately after P0 answer ask:

```text
What was the outcome?
```

Pass criteria:

- continues P0;
- does not switch to serial-truncation or another event.

If runtime/manual validation cannot be performed safely, report:

```text
MANUAL RUNTIME GATE — NOT EXECUTED
```

Do not claim PASS from unit tests alone.

---

# 14. Debug test gate

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-event-isolation-tests
rm -rf /tmp/InterviewAssist-event-isolation-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-event-isolation-tests \
  -resultBundlePath /tmp/InterviewAssist-event-isolation-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

- exact command;
- exit status;
- test count;
- failures;
- skips;
- xcresult path.

Do not claim PASS unless exit status is 0.

---

# 15. Release build

```sh
rm -rf /tmp/InterviewAssist-event-isolation-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-event-isolation-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Record exact result.

---

# 16. Diff audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Verify no unintended changes to:

- scoring/threshold constants;
- QuestionRouter;
- QuestionAssembler;
- Interview Profile data;
- user Application Support Matrix;
- References;
- transcripts;
- API keys;
- Realtime model settings;
- audio;
- `run.sh`.

Do not commit generated Xcode noise, DerivedData, xcresult, live personal data, or caches.

---

# 17. Commit and push

Use one focused commit.

Recommended message:

```text
Isolate precise behavioural examples
```

Push `main`.

Verify:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
```

Expected:

- HEAD == origin/main;
- clean worktree.

---

# Acceptance Criteria

This task is complete only if all applicable criteria pass:

1. WA/P0/forecast retrieval ranking remains unchanged.
2. No scoring or threshold changes.
3. QuestionRouter unchanged.
4. QuestionAssembler unchanged.
5. Bundled P0 boundary no longer says Fred managed/performed P0 escalation.
6. Bundled P0 boundary explicitly preserves no-backend-fix/no-technical-fix ownership.
7. User-local Matrix is not silently rewritten.
8. Precise normal retrieval preserves ordered per-item structure.
9. Precise behavioural answer input identifies one primary verified example.
10. Secondary selected personal-event facts are not flattened into that single-example answer.
11. Broad grouped behavioural fallback semantics remain unchanged.
12. Precise behavioural follow-up stays on the same primary event.
13. P0 answer cannot legitimately borrow serial-truncation facts from prompt packaging.
14. Clause-level grounding policy rejects plausible routine details not in evidence.
15. Clause-level grounding policy rejects invented actors.
16. Clause-level grounding policy rejects unsupported motive/causal connectors.
17. Clause-level grounding policy preserves narrow sequence/scope.
18. Natural paraphrasing remains allowed.
19. Hypothetical/future professional reasoning remains allowed.
20. Existing explicit boundaries remain authoritative.
21. WA retrieval regression passes.
22. P0 retrieval regression passes.
23. grouped fallback regressions pass.
24. follow-up regressions pass.
25. Active Profile regressions pass.
26. Reference regressions pass.
27. full Debug suite exits 0.
28. Release build exits 0.
29. manual WA/P0/forecast/follow-up tests pass, or are explicitly NOT EXECUTED.
30. `git diff --check` passes.
31. main is pushed.
32. HEAD == origin/main.
33. working tree is clean.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit SHA/message;
4. changed files;
5. exact P0 source conflict found;
6. corrected bundled P0 boundary;
7. live Matrix boundary status: corrected / manual update required / not inspected;
8. selected-item structural representation design;
9. why it does not change scoring;
10. why it does not break grouped fallback semantics;
11. precise behavioural primary-example PromptBuilder behavior;
12. precise follow-up continuity behavior;
13. clause-level grounding rule added;
14. causal-connective rule added;
15. narrow-sequence rule added;
16. P0 + competing-event structural test result;
17. follow-up contamination test result;
18. forecast embellishment policy test result;
19. WA regression result;
20. confirmation Router/Assembler unchanged;
21. confirmation retrieval weights/thresholds/order unchanged;
22. focused test results;
23. full Debug suite result/test count/xcresult;
24. Release build result;
25. manual WA result or NOT EXECUTED;
26. manual P0 result or NOT EXECUTED;
27. manual forecast result or NOT EXECUTED;
28. manual P0 follow-up result or NOT EXECUTED;
29. `git diff --check`;
30. HEAD/origin-main sync;
31. worktree status;
32. residual risks.

Stop after this correction pass. Do not start another retrieval-tuning cycle.
