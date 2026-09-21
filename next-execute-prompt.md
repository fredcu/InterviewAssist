# Next Execute Prompt — Production-Truth Behavioural Primary Selection + Abstention Hardening

## Objective

Perform one focused reliability correction on current InterviewAssist `main`.

Current implementation under review:

```text
be1585d49913b42b3a2cbee6ad868021b879a523
Harden behavioural primary selection
```

The architectural direction is accepted:

- retrieval precision and behavioural-primary confidence are separate concepts;
- normal retrieval ranking remains unchanged;
- a behavioural answer may have one `PRIMARY VERIFIED EXAMPLE`;
- no-primary answers must not merge events;
- absence of a selected primary must not become a false negative experience claim;
- live diagnostics should expose the chosen primary without logging evidence text.

However, the current selector still has a **release-blocking production defect**.

Using the actual bundled metadata, the real live P0 question can select:

```text
erp.serial-truncation
```

instead of:

```text
erp.stocktake-p0
```

because the selector gives absolute precedence to exact multi-token phrase hits, and `erp.serial-truncation` has the production topic:

```text
system issue
```

while P0 has much broader token coverage but no exact `system issue` topic phrase.

This task must fix the selector using **production-realistic semantics**, add conservative ambiguity/abstention behavior, and prove the fix against the real bundled knowledge rather than only synthetic metadata.

Reliability before Wednesday is the priority.

---

# 1. Release-blocking production defect

Exact live question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

The current real knowledge contains:

## `erp.serial-truncation`

Topics include:

```text
serial truncation
defect
system issue
salesforce
pronto
integration
troubleshooting
```

## `erp.stocktake-p0`

Title:

```text
Stocktake P0 Critical Transaction Incident
```

Topics include:

```text
stocktake incident
p0
escalation
critical bug
reconciliation
stocktake
```

Evidence includes the critical ERP lock, inability to issue/close inventory transactions, P0 recommendation, operational contingency, and post-fix validation.

The selector currently sorts by:

```text
alias phrase hits
topic phrase hits
discriminative overlap
total overlap
title overlap
existing retrieval order
```

Therefore an exact two-word phrase:

```text
system issue
```

can beat a candidate with materially stronger event-level coverage.

That is unsafe.

---

# 2. Existing synthetic P0 regression is not sufficient

The current test:

```text
testBehaviouralPrimaryRejectsBroadInventoryOverP0LiveDefectRegression
```

does **not** faithfully reproduce production metadata.

It gives synthetic P0:

```text
topics:
critical system issue
stocktake incident
```

and synthetic serial-truncation only:

```text
topics:
inventory
```

This removes the real production conflict:

```text
serial-truncation -> "system issue"
```

and gives P0 a phrase it does not actually have.

Do not delete synthetic unit tests, but they are not release evidence.

Add tests that load/use the real bundled production KnowledgeItems unchanged.

---

# 3. Preserve the architecture distinction

Keep:

```text
KnowledgeRetriever.isPreciseMatch(...)
```

unchanged.

It remains the broad general retrieval-confidence predicate.

Keep:

```text
BehaviouralPrimarySelector
```

as the stricter event-identity selector.

Do not merge them.

Do not alter retrieval scoring/ranking to solve behavioural identity.

---

# 4. Fix provenance coupling introduced in `be1585d...`

Current code contains:

```swift
hasPreciseVerifiedMatch: hasPreciseVerifiedMatch || primaryBehaviouralItemID != nil
```

This partially re-couples the two concepts.

Correct it.

Required semantics:

```text
RetrievalProvenance.hasPreciseVerifiedMatch
= existing isPreciseMatch result only

RetrievedKnowledge.primaryBehaviouralItemID
= BehaviouralPrimarySelector result only
```

Do not let one mutate the meaning of the other.

Then update PromptBuilder so:

```text
if primaryBehaviouralItemID resolves to a selected item
→ use PRIMARY VERIFIED EXAMPLE
```

without also requiring `provenance.hasPreciseVerifiedMatch`.

A high-confidence behavioural primary is its own independent signal.

Add regression coverage proving:

- `hasPreciseVerifiedMatch` can remain false;
- `primaryBehaviouralItemID` can be non-nil;
- PromptBuilder still emits `PRIMARY VERIFIED EXAMPLE`.

---

# 5. Selector-specific query cleanup

The current selector reuses `TextNormalizer` tokens directly.

That leaves interview scaffolding words such as:

```text
tell
about
time
example
give
describe
situation
occasion
share
walk
through
deal
dealt
handle
handled
```

available for event-overlap scoring.

This already produced meaningless overlap through `about` in the live P0 analysis.

Do not change global `TextNormalizer` stop words because other retrieval behavior depends on it.

Instead add a selector-local, domain-neutral scaffolding filter.

Recommended set:

```text
tell
about
time
example
examples
give
describe
situation
occasion
instance
share
walk
through
deal
dealt
handle
handled
```

Do **not** strip domain/event words such as:

```text
system
issue
problem
inventory
customer
supplier
stocktake
critical
urgent
leadership
conflict
```

The selector should use:

```text
meaningfulBehaviouralQueryTokens
```

for overlap/dominance calculations.

Exact phrase matching may use the normalized question, but phrase strength must use the cleaned phrase tokens described below.

---

# 6. Separate phrase existence from phrase specificity

An exact two-word phrase is not automatically the strongest event signal.

Current failure:

```text
"system issue"
```

is exact, but generic.

Change phrase handling.

For each exact topic/alias phrase hit:

1. tokenize the phrase;
2. remove selector scaffolding;
3. require at least 2 meaningful tokens;
4. compute how many of those phrase tokens are discriminative across the currently selected behavioural candidates.

A phrase is a **strong event phrase** only if one of these is true:

### Rule A

The phrase contains at least 3 meaningful tokens.

### Rule B

The phrase contains 2 meaningful tokens **and at least one phrase token is candidate-discriminative**.

Therefore:

```text
negative stock
```

can be strong when its tokens distinguish one event.

```text
urgent customer requirement
```

can be strong.

But:

```text
system issue
```

must not receive absolute priority when both words are common across competing ERP incidents.

Do not use a hand-maintained list of generic domain words.

Use candidate-relative discriminativeness.

---

# 7. Make discriminative tokens actually discriminative

Current implementation uses:

```swift
max(2, ceil(candidateCount * 0.25))
```

This can label a token as "discriminative" even when it appears in both candidates of a two-item pool.

That is logically unsafe.

Use a stricter rule for the small selected candidate pools used here.

Recommended:

```text
document frequency == 1
```

for a token to count as discriminative.

If the implementer chooses another rule, it must satisfy:

- with 2 candidates, a token present in both is NOT discriminative;
- with 3-8 candidates, a token present in half the candidates is NOT discriminative;
- truly candidate-unique tokens count;
- behavior is deterministic and tested.

Do not make this depend on global knowledge-base frequency.

The relevant question is:

> which token distinguishes the currently competing behavioural candidates?

---

# 8. Candidate signal model

For each behavioural-primary candidate, compute at least:

```text
strongAliasPhraseHits
strongTopicPhraseHits
discriminativeOverlapCount
totalMeaningfulOverlapCount
titleMeaningfulOverlapCount
```

Candidate event text may continue to use:

```text
title
topics
aliases
evidence
outcomes
```

but query scaffolding must be removed before overlap.

Do not use:

- category;
- bridges;
- boundaries;
- priority;
- Profile boost

as positive event-identity evidence.

---

# 9. Eligibility gate

A candidate may enter final behavioural-primary comparison only if it satisfies at least one conservative event gate.

Recommended:

### Gate A — strong exact phrase

```text
strongAliasPhraseHits + strongTopicPhraseHits > 0
```

### Gate B — broad event coverage

```text
totalMeaningfulOverlapCount >= 3
AND
discriminativeOverlapCount >= 1
```

### Gate C — highly distinctive compact match

```text
totalMeaningfulOverlapCount >= 2
AND
discriminativeOverlapCount >= 2
```

A one-word generic topic hit is never sufficient.

A high priority is never sufficient.

A Profile Focus boost is never sufficient.

---

# 10. Ranking must not make exact phrase hits absolute kings

Do not retain this ordering:

```text
phrase hits first
then everything else
```

because that recreates the production P0/serial failure.

Use a conservative event-specific comparison.

A recommended lexicographic order is:

1. `discriminativeOverlapCount`;
2. `totalMeaningfulOverlapCount`;
3. strong exact phrase token coverage / strong phrase count;
4. title meaningful overlap;
5. existing selected-item order as final deterministic tie-break.

Equivalent logic is acceptable if it passes all production-realistic regressions.

The design goal is:

```text
broad semantic event coverage + candidate distinction
>
one generic exact phrase
```

---

# 11. Add an explicit ambiguity / abstention margin

Passing the gate is not enough.

The selector must only return a primary when the winner is meaningfully stronger than the runner-up.

If candidates are too close:

```text
primaryBehaviouralItemID = nil
```

Do not force a winner.

Implement a deterministic `isClearWinner(top, runnerUp)` rule.

Recommended clear-winner conditions:

A top candidate is accepted if **any** of the following holds:

### Dominance A

```text
top.discriminativeOverlapCount >= runner.discriminativeOverlapCount + 1
AND
top.totalMeaningfulOverlapCount >= runner.totalMeaningfulOverlapCount
```

### Dominance B

```text
top.totalMeaningfulOverlapCount >= runner.totalMeaningfulOverlapCount + 2
AND
top.discriminativeOverlapCount >= 1
```

### Dominance C

```text
top has >=1 strong event phrase
AND runner has 0 strong event phrases
AND top.totalMeaningfulOverlapCount > runner.totalMeaningfulOverlapCount
```

### Dominance D

Only one candidate passes the event-specific eligibility gate.

If none applies:

```text
abstain
```

The exact implementation may be tuned, but it must be conservative and deterministic.

---

# 12. Required production P0 test — use real bundled items

Add a release-blocking test that loads the actual bundled:

```text
StealthApp/Resources/Knowledge/knowledge.json
```

or otherwise retrieves the unchanged production KnowledgeItems.

Do not construct simplified replacements.

Use the exact question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Required assertions:

```text
route.primary == behavioural
result.itemIDs contains inventory.core
result.itemIDs contains erp.stocktake-p0
result.itemIDs contains erp.serial-truncation
result.primaryBehaviouralItemID == erp.stocktake-p0
```

Also build the PromptBuilder request and assert:

- `PRIMARY VERIFIED EXAMPLE` is present;
- ID is `erp.stocktake-p0`;
- P0 evidence is present;
- serial-truncation outcome `end-to-end serial traceability` is absent;
- broad `inventory.core` responsibility evidence is absent from the primary-event block.

This test must fail against `be1585d...` and pass after the fix.

---

# 13. Required production serial-defect test

Using the same real bundled items, ask a clearly serial-specific question, e.g.:

```text
Tell me about a time you found a serial number or traceability problem between systems.
```

Expected:

```text
primaryBehaviouralItemID == erp.serial-truncation
```

This proves the P0 fix did not suppress the legitimate serial story.

---

# 14. Required production negative-stock test

Real bundled knowledge.

Question equivalent to:

```text
Tell me about a time you investigated a negative stock or inventory transaction problem.
```

Expected:

```text
primaryBehaviouralItemID == erp.negative-stock
```

---

# 15. Required production BOM automation test

Real bundled knowledge.

Question equivalent to:

```text
Tell me about a time you used automation to improve a manual process.
```

If production metadata supports a clear winner, expected:

```text
automation.bom-kit
```

If `automation.replenishment-app` is genuinely too close under the production metadata, the correct result is:

```text
nil
```

not an arbitrary forced winner.

The test expectation must be justified from the actual signal diagnostics.

Do not modify production metadata merely to force the desired test winner.

---

# 16. Required production UAT/project test

Real bundled knowledge.

Question equivalent to:

```text
Tell me about a time you supported a major ERP implementation or UAT project.
```

Expected if production signals are unambiguous:

```text
erp.uat-migration
```

---

# 17. Required production procurement-event tests

Real bundled knowledge.

### Supplier exit

```text
Tell me about a time you managed a difficult supplier transition or exit.
```

Expected:

```text
procurement.supplier-exit
```

### Consumables saving

```text
Tell me about a time you negotiated a cost reduction with a supplier.
```

Expected:

```text
procurement.paper-cups
```

If production metadata makes the second genuinely ambiguous with another negotiation story, abstention is acceptable only if diagnostics show the candidates are too close.

Do not hard-code IDs in production logic.

---

# 18. Keep the WA regression

The WA runtime item is user-local, so continue using the existing synthetic/local-equivalent fixture for:

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Expected:

```text
behavioural.wa-customer-transfer
```

The test metadata should mirror the actual live Runtime Item metadata already validated as closely as possible.

---

# 19. Broad inventory question must abstain

Question:

```text
Tell me about a time you dealt with an inventory challenge.
```

A broad responsibility item such as `inventory.core` must not become a specific past event merely because it contains:

```text
inventory
inventory accuracy
inventory management
```

If no dedicated event clearly dominates:

```text
primaryBehaviouralItemID = nil
```

PromptBuilder must expose separated candidates and must not merge them.

---

# 20. Generic system-problem question must not overclaim confidence

Question:

```text
Give me an example of a system problem you found.
```

With several ERP defect stories:

- serial truncation;
- negative stock;
- P0;

the selector should usually abstain unless production signals clearly distinguish one.

The acceptance criterion is not a specific winner.

It is:

- no broad responsibility item wins;
- no forced high-confidence story when top candidates are close;
- no cross-event merge;
- no unsupported negative claim.

---

# 21. Fix diagnostic confidence semantics

Current log prints:

```text
confidence=high
```

for every non-nil primary.

After adding the runner-up margin, this is acceptable only when `isClearWinner` passes.

Add useful diagnostics, without evidence text:

```text
BEHAVIOURAL primary=<id|none>
confidence=<high|ambiguous|none>
top_discriminative=N
top_overlap=N
runner=<id|none>
runner_discriminative=N
runner_overlap=N
strong_phrase_hits=N
```

Equivalent compact format is fine.

For abstention caused by runner-up ambiguity, log:

```text
confidence=ambiguous
primary=none
```

Do not log personal evidence text.

---

# 22. Fix the global spoken-output wording ban

Current PromptBuilder instruction bans the bare word:

```text
confidence
```

inside:

```text
Never mention internal grounding/retrieval concepts...
```

That is too broad.

Fred may naturally say:

```text
I'm confident I could learn SAP quickly.
```

Change the ban to target internal concepts only, e.g.:

```text
retrieval confidence
confidence score
selection confidence
model confidence
```

Keep bans on:

- Matrix;
- knowledge base;
- retrieval;
- candidate IDs;
- primary-example selection;
- prompt rules;
- verified/unverified status as system metadata.

Do not prohibit ordinary human uses of `confident` / `confidence`.

Add a prompt test proving normal spoken `confidence` is not globally forbidden.

---

# 23. No-primary safety remains mandatory

Keep:

```text
primaryBehaviouralItemID == nil
!=
Fred lacks the experience
```

When no primary exists:

- use separated candidates;
- use at most one past example;
- never merge candidates;
- if none genuinely fits, give closest verified related experience + professional approach;
- never say `I don't have...` or `I haven't...` unless an explicit verified boundary supports that negative.

Keep the global internal-system-language prohibition.

---

# 24. Production metadata audit — report, do not silently rewrite

Audit every bundled item whose `questionTypes` contains `.behavioural`.

Classify each in the completion report as:

```text
A. specific event/project safe as a PRIMARY VERIFIED EXAMPLE
B. broad recurring responsibility / should not be assumed to be one event
C. ambiguous / needs manual review
```

At minimum audit:

```text
erp.uat-migration
erp.serial-truncation
erp.negative-stock
erp.stocktake-p0
procurement.supplier-exit
procurement.paper-cups
inventory.core
automation.bom-kit
automation.replenishment-app
logistics.freight
leadership.ufida
```

Do not change their production metadata in this task.

Do not change the user-local Matrix automatically.

The purpose is to identify whether, before Wednesday, Fred should manually remove `.behavioural` from any broad items or create a dedicated behavioural story item.

Report exact recommendations separately.

---

# 25. Important metadata interpretation rule

Do not assume:

```text
questionTypes contains behavioural
= definitely one discrete event
```

The current knowledge predates the stricter behavioural-primary architecture.

Therefore the selector must remain safe even when a broad item such as:

```text
inventory.core
```

is marked behavioural.

Metadata cleanup can improve quality later, but correctness must not depend on it.

---

# 26. Full production behavioural benchmark

Create a dedicated regression table/test suite using real bundled knowledge where possible.

At minimum record for each question:

```text
question
retrieved item order
primaryBehaviouralItemID
confidence state
runner-up
reason/signals
```

Required cases:

1. critical system/inventory issue -> P0
2. serial/traceability defect -> serial-truncation
3. negative stock transaction -> negative-stock
4. UAT / ERP implementation project -> uat-migration
5. supplier transition/exit -> supplier-exit
6. supplier cost reduction -> paper-cups or justified abstention
7. manual-process automation -> BOM or justified abstention
8. generic system problem -> likely abstention unless clearly dominated
9. generic inventory challenge -> abstention
10. WA urgent customer -> WA fixture

Do not write a production ID lookup table.

Tests may assert expected IDs.

---

# 27. No retrieval-ranking changes

This remains a behavioural-primary task.

Do not modify:

```text
computeLexical
topic +12
alias +10
title overlap +6
evidence overlap +2
category +5
route +8
priority boost
profile +4/+2
minPrePriorityScore
strongCurrentLexicalThreshold
candidate filtering
candidate sorting
maxCoreItems
maxSupportingItems
boundaryTriggers
```

Do not change QuestionRouter.

Do not change QuestionAssembler.

Normal `RETRIEVAL items=[...]` order is allowed to stay exactly as it is.

---

# 28. Focused files

Expected changes:

```text
StealthApp/Sources/Stealth/Knowledge/BehaviouralPrimarySelector.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Support/InterviewDiagnostics.swift
StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
```

A dedicated production benchmark test file is recommended if it keeps the tests readable.

Documentation may receive a concise update.

Do not change:

- personal Matrix facts;
- P0 facts;
- Runtime Item metadata;
- user Application Support files;
- Profile content;
- Realtime model/settings;
- audio/transcription;
- `run.sh`.

---

# 29. Focused test gate

Run the new behavioural-primary tests first.

They must include the **real bundled P0-vs-serial regression**.

Do not proceed to full build if that test fails.

---

# 30. Full Debug gate

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-primary-v2-tests
rm -rf /tmp/InterviewAssist-primary-v2-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-primary-v2-tests \
  -resultBundlePath /tmp/InterviewAssist-primary-v2-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Report:

- exit status;
- test count;
- failures;
- skips;
- xcresult path.

---

# 31. Release build

```sh
rm -rf /tmp/InterviewAssist-primary-v2-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-primary-v2-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Do not claim PASS unless exit status is 0.

---

# 32. Diff audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Explicitly confirm:

- no Matrix truth change;
- no Runtime Item metadata change;
- no bundled personal evidence change;
- no retrieval scoring/threshold/order change;
- no Router/Assembler change;
- no Realtime/audio change;
- no local Application Support data.

---

# 33. Commit and push

Recommended commit:

```text
Harden behavioural primary ambiguity handling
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
- worktree clean.

---

# 34. Manual live validation after code review

Do not install as the Wednesday candidate until independent review passes.

After review:

```sh
git pull
cd StealthApp
./run.sh
```

Keep active:

```text
Sydney Trains - Warehouse Manager TFLE
```

## P0 live question

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Required log:

```text
QUESTION routed primary=behavioural
RETRIEVAL includes inventory.core, erp.stocktake-p0, erp.serial-truncation
BEHAVIOURAL primary=erp.stocktake-p0 confidence=high
```

Required answer:

- P0 only;
- no serial story;
- no inventory.core generic substitution;
- no internal system terminology;
- recommendation ownership preserved.

## P0 follow-up

```text
What was the outcome?
```

Must remain P0.

## WA

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Required:

```text
BEHAVIOURAL primary=behavioural.wa-customer-transfer confidence=high
```

## Generic system problem

```text
Give me an example of a system problem you found.
```

If log says ambiguous/none, answer must not merge ERP stories and must not claim Fred lacks experience.

---

# Acceptance Criteria

This task passes only when:

1. real bundled P0-vs-serial regression selects P0;
2. real bundled serial-specific regression selects serial-truncation;
3. real bundled negative-stock regression selects negative-stock;
4. broad inventory does not become behavioural primary from generic inventory wording;
5. generic system problem abstains when candidates are too close;
6. selector removes interview scaffolding from overlap scoring;
7. two-candidate shared tokens are not considered discriminative;
8. exact two-word generic phrase cannot automatically outrank stronger event coverage;
9. explicit ambiguity margin exists;
10. ambiguous top-vs-runner-up returns nil;
11. `isPreciseMatch` remains unchanged;
12. `hasPreciseVerifiedMatch` no longer ORs in behavioural primary;
13. PromptBuilder uses a non-nil behavioural primary independently of retrieval provenance;
14. no-primary remains non-negative and non-mergeable;
15. internal system terminology remains banned from spoken answers;
16. normal human `confidence/confident` wording remains allowed;
17. WA regression still passes;
18. follow-up event isolation remains intact;
19. production behavioural benchmark is present;
20. behavioural metadata audit is reported;
21. no retrieval scoring/ranking changes;
22. Router/Assembler unchanged;
23. full Debug suite exits 0;
24. Release build exits 0;
25. `git diff --check` passes;
26. main pushed and clean;
27. manual runtime gate is either passed after review or explicitly NOT EXECUTED.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit;
4. changed files;
5. exact production P0-vs-serial failure mechanism;
6. selector-local scaffolding filter;
7. discriminative-token rule;
8. strong phrase rule;
9. event eligibility gates;
10. ranking order;
11. ambiguity / clear-winner rule;
12. real bundled P0 regression result;
13. real bundled serial regression result;
14. real bundled negative-stock result;
15. UAT result;
16. supplier-exit result;
17. paper-cup result;
18. BOM/manual-process result;
19. generic system ambiguity result;
20. generic inventory result;
21. WA result;
22. provenance decoupling confirmation;
23. PromptBuilder primary-without-provenance regression;
24. internal wording rule correction;
25. production metadata audit A/B/C;
26. manual metadata recommendations before Wednesday;
27. proof retrieval scoring/order unchanged;
28. proof Router/Assembler unchanged;
29. focused tests;
30. full Debug test count/result/xcresult;
31. Release build result;
32. `git diff --check`;
33. HEAD/origin-main;
34. worktree status;
35. manual live status;
36. residual risks before Wednesday.

Stop after this pass. Do not begin another general retrieval redesign.
