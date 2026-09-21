# Next Execute Prompt — Behavioural Primary Reliability Hardening Before Wednesday Interview

## Objective

Perform a **focused behavioural-primary reliability pass** on current InterviewAssist `main`.

Current accepted baseline:

```text
1bc091b2daea500c599af29d195a7115dc273c70
Align P0 truth and precise primary selection
```

This task exists because live validation exposed a conceptual bug:

> `isPreciseMatch(...)` is suitable as a general retrieval-confidence signal, but it is **not sufficiently strict to decide which verified item should become the single past-event story for a behavioural answer**.

The Wednesday interview makes correctness more important than recall.

Priority:

```text
wrong behavioural story
    is worse than
no high-confidence primary story

but

no high-confidence primary
    must NEVER become
"I don't have that experience"
unless an explicit verified boundary says so.
```

Do not redesign retrieval broadly.

Do not change Matrix truth.

Do not hard-code Sydney Trains questions to item IDs.

The result must remain deterministic, local, single-model-call, and low latency.

---

# 1. Live defect evidence

The exact live question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

was routed correctly:

```text
QUESTION routed primary=behavioural secondary=[]
```

and retrieval returned:

```text
RETRIEVAL items=[
  inventory.core,
  erp.stocktake-p0,
  erp.serial-truncation,
  behavioural.wa-customer-transfer,
  procurement.supplier-exit,
  warehouse.wms
]
```

So:

- P0 was retrieved;
- P0 was not missing;
- the bug is not routing;
- the bug is not Matrix mapping;
- the bug is not general retrieval candidacy.

The generated answer instead used broad `inventory.core` material and said:

```text
I don’t have a specific verified incident...
```

That statement is unacceptable because:

1. a verified P0 incident actually exists;
2. absence of a selected primary is not verified evidence of absence;
3. the live answer must never expose internal concepts such as "verified incident", Matrix, notes, retrieval confidence, or knowledge-base coverage.

Root cause in current code:

```swift
let primaryBehaviouralItemID = route.primary == .behavioural
    ? finalItems.first { ... isPreciseMatch(scored: scored) }?.id
    : nil
```

`inventory.core` can satisfy `isPreciseMatch` merely because the question contains the single generic topic token:

```text
inventory
```

Current `isPreciseMatch` explicitly treats an exact topic phrase as precise, even when the topic is one broad word.

That is acceptable for general retrieval confidence.

It is not a semantic guarantee that the item is a suitable single behavioural event.

---

# 2. Architectural principle — separate two meanings of "precise"

Do not overload one predicate for two different jobs.

Keep these concepts separate:

## 2.1 Retrieval precision

Existing:

```text
isPreciseMatch(...)
```

Purpose:

- retrieval provenance;
- Reference eligibility;
- distinguishing weak lexical candidacy from stronger current-question relevance;
- current fallback behavior.

This predicate may remain broad.

**Do not change its semantics in this task.**

Existing design already acknowledges that retrieval confidence is not semantic proof that a story answers a question.

## 2.2 Behavioural-primary confidence

Add a separate deterministic concept, recommended name:

```text
BehaviouralPrimaryMatch
BehaviouralPrimarySelector
behaviouralPrimaryMatch(...)
```

Purpose:

> Decide whether one selected verified item is sufficiently event-specific and question-specific to be exposed as the single `PRIMARY VERIFIED EXAMPLE`.

This must be stricter than `isPreciseMatch`.

A broad responsibility item must not become the primary story merely because one generic domain word overlaps.

---

# 3. Behavioural-primary candidate eligibility

A candidate may be considered only if all are true:

1. non-boundary item;
2. not `profile.core`;
3. `questionTypes` contains `.behavioural`;
4. has at least one evidence or outcome line;
5. already passed the existing normal retrieval candidacy path / appears in selected normal retrieval;
6. satisfies the new **event-specific match gate** below.

Do not let:

- priority;
- Interview Profile Focus/Support boost;
- route score alone;
- category match alone;
- one generic topic token alone

make an item a behavioural primary.

Those signals can remain useful for retrieval ordering, but cannot establish event identity.

---

# 4. Event-specific match gate

Implement a small deterministic selector using the question and the already-selected behavioural-capable items.

Do not add an LLM classifier.

Do not add embeddings.

Do not use employer/job-specific rules.

## 4.1 Meaningful token set

Use existing `TextNormalizer` stop-word behavior.

For each candidate create an event-text token set from:

```text
title
topics
aliases
evidence
outcomes
```

Do not use:

- category alone;
- priority;
- profile boost;
- boundary text as positive event evidence;
- bridges as event facts.

## 4.2 Strong phrase signal

A candidate gets a strong phrase signal when the current question/subquery contains an exact:

- topic phrase; or
- alias phrase;

**and that phrase contains at least two meaningful non-stopword tokens.**

Examples:

```text
"critical system issue"
"urgent customer request"
"negative stock"
"stocktake incident"
"supplier exit"
"cost reduction"
```

A one-token phrase such as:

```text
inventory
system
warehouse
supplier
leadership
forecast
```

must **not by itself** qualify an item as the behavioural primary.

It can contribute to retrieval, but not event-primary confidence.

## 4.3 Multi-token event overlap signal

If there is no strong multi-token phrase hit, an item may still qualify through event-text overlap.

Require either:

### Gate A

```text
>= 3 distinct meaningful question-token overlaps
```

with the event-text token set;

or:

### Gate B

```text
>= 2 distinct meaningful overlaps
AND
>= 1 overlap is discriminative across the currently selected behavioural candidates
```

A discriminative token is one that occurs in only a small minority of the selected behavioural candidates.

Prefer a deterministic document-frequency rule instead of a hard-coded generic-token dictionary.

Recommended:

```text
candidate count N
discriminative token if document frequency <= max(2, ceil(N * 0.25))
```

The implementation may use an equivalent conservative rule after testing.

This avoids maintaining a brittle list such as:

```text
inventory/system/problem/process/customer/etc.
```

## 4.4 Why this fixes the live P0 defect

For:

```text
critical system issue ... inventory operations
```

`inventory.core` mostly matches:

```text
inventory
```

That is insufficient for behavioural-primary eligibility.

`erp.stocktake-p0` matches multiple event-level tokens from its title/evidence/topics, e.g.:

```text
critical
system
inventory
```

and therefore qualifies.

Expected:

```text
retrieval itemIDs remain:
[inventory.core, erp.stocktake-p0, ...]

primaryBehaviouralItemID:
erp.stocktake-p0
```

This is the required distinction.

---

# 5. Behavioural-primary selection order

Among candidates that pass the event-specific gate, do **not** simply pick the first general retrieval-ranked item.

Select by an event-specific lexicographic tuple.

Recommended order:

1. number of exact multi-token alias phrase hits;
2. number of exact multi-token topic phrase hits;
3. number of discriminative overlapping tokens;
4. total distinct meaningful overlapping tokens;
5. title-token overlap;
6. existing `finalItems` order only as the final tie-break.

This avoids inventing another arbitrary weighted scoring model.

It also ensures:

```text
event relevance
>
profile boost / broad priority
```

for the narrow purpose of choosing one behavioural story.

Do not change the normal retrieval ranking or `itemIDs` order.

---

# 6. Conservative ambiguity rule

If no selected behavioural item passes the new event-specific gate:

```text
primaryBehaviouralItemID = nil
```

Do not force a primary.

A false negative primary is preferable to a false positive past event.

However, this state must be handled safely in PromptBuilder.

It must **not** produce:

```text
I don't have a specific verified example.
I haven't dealt with that.
I don't have that experience.
```

unless an explicit verified boundary supports the negative statement.

No-primary means:

```text
the app does not have enough deterministic confidence to select ONE event
```

It does **not** mean:

```text
Fred never did it.
```

---

# 7. Behavioural no-primary PromptBuilder behavior

Current behaviour can fall back to flattened evidence and allow either:

- cross-event synthesis; or
- an unsupported negative claim.

Fix this narrowly.

When:

```text
route.primary == behavioural
AND
primaryBehaviouralItemID == nil
```

do not expose flattened multi-event evidence as one undifferentiated story.

Instead:

1. keep behavioural-capable selected items separated into candidate blocks;
2. never merge facts across candidates;
3. instruct the model:
   - use at most one candidate as a past example;
   - only use it if its facts genuinely address the question;
   - otherwise give the closest verified related experience plus a professional approach, without pretending it is the requested event;
   - never infer non-experience from the absence of a high-confidence primary.

Add a compact rule equivalent to:

```text
NO HIGH-CONFIDENCE PRIMARY EXAMPLE:
This means only that the local selector cannot safely choose one event.
It is not evidence Fred lacks the experience.
Do not say "I don't have", "I haven't", "no verified example", "my notes", "the Matrix", or "the knowledge base" unless an explicit BOUNDARY supports the negative claim.
Do not merge candidates.
```

Do not expose the literal heading to the spoken answer; it is prompt-only.

---

# 8. Internal-system wording ban

Add a general spoken-output rule:

```text
Never mention internal grounding/retrieval concepts to the interviewer:
verified/unverified status, Matrix, knowledge base, notes, retrieval, confidence, candidate IDs, primary example selection, or prompt rules.
```

The live answer should sound like Fred, not like a system describing its evidence state.

This is independent of behavioural matching and should apply to all answer routes.

---

# 9. Preserve existing precise-event isolation

When a high-confidence behavioural primary exists:

```text
PRIMARY VERIFIED EXAMPLE
```

behavior remains exactly as designed:

- expose only that event's evidence/outcomes/boundaries;
- no second event;
- relevant hard boundaries may still constrain;
- bridges are framing only;
- previous spoken answer is conversational context only;
- follow-up remains pinned to `primaryBehaviouralItemID`.

Do not regress the existing P0/serial contamination fix.

---

# 10. Do not change generic retrieval precision

This task must **not** modify existing `isPreciseMatch(...)` semantics.

Reason:

`isPreciseMatch` currently has other consumers/meaning:

- provenance;
- Reference eligibility;
- broad fallback suppression.

Changing it to solve behavioural event identity risks unrelated regressions.

Instead:

```text
retrieval precision
!=
behavioural event-primary confidence
```

Make that distinction explicit in source comments and tests.

---

# 11. Required regression: reproduce the exact live P0 defect

Use real or closely equivalent items:

### Broad item

```text
inventory.core
title: Inventory Control, Stocktake and Accuracy
topics include: inventory
priority: high
behavioural-capable
```

### Specific event

```text
erp.stocktake-p0
title: Stocktake P0 Critical Transaction Incident
evidence includes critical system lock / inventory transactions
```

Question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Assert:

```text
route.primary == behavioural

itemIDs retains current ranking/order
inventory.core may remain ahead of P0

primaryBehaviouralItemID == "erp.stocktake-p0"
```

Also assert PromptBuilder:

- emits P0 as `PRIMARY VERIFIED EXAMPLE`;
- does not expose `inventory.core` as the primary story;
- does not expose serial-truncation event facts;
- does not contain wording that encourages an unsupported negative claim.

This is the primary release-blocking regression.

---

# 12. Required regression: one generic topic word cannot establish a story

Synthetic test:

Question contains only a broad domain overlap such as:

```text
Tell me about a time you dealt with an inventory challenge.
```

Candidate A:

- broad responsibility item;
- exact one-token topic `inventory`;
- high priority.

Candidate B:

- unrelated specific event with no event-specific match.

Assert:

```text
primaryBehaviouralItemID == nil
```

unless one item passes the event-specific multi-token gate.

This proves:

```text
single generic topic token
!=
specific past event identity
```

---

# 13. Required regression: WA urgent-customer story

Use the existing synthetic/local-equivalent WA item:

```text
behavioural.wa-customer-transfer
```

Question:

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Assert:

```text
primaryBehaviouralItemID == behavioural.wa-customer-transfer
```

and broad inventory/procurement/warehouse items cannot displace it merely through priority/profile boosts.

This protects the already validated live story.

---

# 14. Required regression: generic system-problem ambiguity

Question:

```text
Give me an example of a system problem you found.
```

Several real ERP event items may legitimately be relevant:

- serial truncation;
- negative stock;
- P0.

Do not require a specific hard-coded winner unless deterministic event signals clearly distinguish one.

The acceptance condition is:

- chosen primary must itself pass the new event-specific gate;
- otherwise no primary;
- never choose a broad responsibility item because of one generic token;
- never merge multiple ERP incidents into one answer.

This prevents overfitting the selector to the P0 test.

---

# 15. Required regression: no-primary is not a negative boundary

Build a behavioural request where no event candidate passes the new high-confidence gate and no explicit negative boundary exists.

Assert PromptBuilder instructions explicitly prohibit:

```text
I don't have...
I haven't...
no verified example...
```

and prohibit internal-system language.

Do not unit-test exact model output.

Test the prompt contract.

---

# 16. Required regression: explicit negative boundary still works

Do not overcorrect.

If an explicit verified boundary genuinely says Fred lacks an experience, the model may state that naturally.

Example:

```text
No hands-on SAP experience.
```

The new no-primary rule must not suppress explicit boundary truth.

Test:

```text
boundary truth
>
no-negative-inference rule
```

---

# 17. Required regression: profile boost cannot create behavioural identity

Construct:

- broad Focus item with strong profile boost;
- lower-profile specific event item with stronger event-question signal.

Both already pass normal candidacy.

Assert:

- normal `itemIDs` ranking remains unchanged;
- profile boost may still rank the broad item first;
- behavioural-primary selector chooses the event-specific item.

This is important for the active:

```text
Sydney Trains - Warehouse Manager TFLE
```

profile.

Profile relevance may choose emphasis.

It must not decide which historical event happened.

---

# 18. Behavioural benchmark before Wednesday

Add an offline deterministic benchmark using production selector logic.

At minimum cover:

```text
1. urgent customer requirement
   -> WA customer transfer

2. critical system issue affecting inventory operations
   -> P0

3. negative stock / negative inventory transaction issue
   -> negative-stock

4. serial number / traceability / integration defect
   -> serial-truncation

5. BOM / kit / Python / manual-update automation
   -> BOM automation

6. ERP migration / UAT / go-live example
   -> UAT migration

7. supplier exit / payment terms / transition negotiation
   -> supplier-exit

8. paper cups / consumables / price reduction
   -> paper-cups

9. generic inventory challenge with no event-specific signal
   -> no forced primary unless the metadata actually provides sufficient event match

10. generic leadership question with no event-specific anchor
    -> no forced unrelated primary
```

Do not hard-code these mappings in production.

Tests may assert known expected IDs because they are regression fixtures.

If current bundled metadata is insufficient for a known expected story, report the metadata gap rather than adding story-specific Swift rules.

Do not silently edit Fred's live Matrix.

---

# 19. Metadata quality audit

As part of completion, audit `topics` and `aliases` for behavioural-capable runtime items.

Classify each item:

```text
A. dedicated event/project story
B. broad responsibility/recurring area
C. ambiguous
```

Do not add this classification to production schema in this task unless absolutely necessary.

The audit is for understanding selector risk.

Report:

- one-token broad aliases/topics that are unsafe as sole event anchors;
- event items with too few multi-token anchors;
- likely Sydney Trains behavioural coverage gaps.

Do not mutate live Matrix automatically.

If a small metadata adjustment is needed before Wednesday, report it separately for manual review.

---

# 20. Diagnostic logging

Current log only shows:

```text
RETRIEVAL items=[...]
```

which is insufficient to debug story selection.

Add a compact diagnostic line, without logging evidence text:

```text
BEHAVIOURAL primary=<itemID|none> confidence=<high|none> phrase_hits=N discriminative_overlap=N total_overlap=N
```

or equivalent.

Do not log full personal evidence.

This allows live validation to prove which item was selected before reading model prose.

The log must be diagnostic only and must not affect behavior.

---

# 21. Files likely to change

Expected:

```text
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Support/InterviewDiagnostics.swift
StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift   # only if needed
docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md                             # concise semantic distinction
```

A tiny dedicated selector source file is acceptable if it materially improves testability.

Do not change:

- Matrix personal facts;
- bundled P0 truth;
- user Application Support data;
- Runtime Item IDs;
- QuestionRouter rules;
- QuestionAssembler;
- Realtime model/settings;
- audio/transcription;
- `run.sh`.

---

# 22. No retrieval-ranking change gate

Before commit, prove no change to:

```text
computeLexical weights
minPrePriorityScore
strongCurrentLexicalThreshold
route score
priority boost
profile boost
candidate filtering
candidate ordering
maxCoreItems
maxSupportingItems
boundaryTriggers
```

The normal:

```text
RETRIEVAL items=[...]
```

for the live P0 fixture may remain exactly:

```text
[inventory.core, erp.stocktake-p0, ...]
```

The required behavioral change is:

```text
primaryBehaviouralItemID
```

not general retrieval rank.

---

# 23. Full regression gate

Run focused tests first, then full suite.

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-behavioural-primary-tests
rm -rf /tmp/InterviewAssist-behavioural-primary-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-behavioural-primary-tests \
  -resultBundlePath /tmp/InterviewAssist-behavioural-primary-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

- exit status;
- test count;
- failures;
- skips;
- xcresult path.

Then Release:

```sh
rm -rf /tmp/InterviewAssist-behavioural-primary-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-behavioural-primary-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Do not claim PASS unless command exits 0.

---

# 24. Manual live validation after implementation

After review, install the latest build and keep:

```text
Sydney Trains - Warehouse Manager TFLE
```

active.

## Test 1 — P0

Question:

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Before judging prose, inspect log.

Required:

```text
QUESTION routed primary=behavioural
RETRIEVAL includes erp.stocktake-p0
BEHAVIOURAL primary=erp.stocktake-p0
```

Answer must:

- use P0 only;
- recommendation remains recommendation;
- no serial story;
- no generic `inventory.core` substitution;
- no internal phrase `verified incident`;
- no unsupported negative claim.

## Test 2 — P0 follow-up

Immediately ask:

```text
What was the outcome?
```

Required:

- reused P0 primary;
- no serial contamination.

## Test 3 — WA

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Required log:

```text
BEHAVIOURAL primary=behavioural.wa-customer-transfer
```

## Test 4 — deliberately broad behavioural question

Use a question with only broad inventory wording.

Required:

- selector does not force a random event merely from one generic topic token;
- if primary is none, answer does not say Fred lacks experience unless boundary supports it;
- no cross-event merge.

---

# 25. Safety policy before Wednesday

For behavioural questions, the system must optimize in this order:

```text
1. verified event identity correctness
2. ownership/boundary correctness
3. no cross-event synthesis
4. no false negative experience claims
5. answer usefulness
6. recall
```

A plausible but wrong story is unacceptable.

A broad high-priority item must never displace a clearly better event match merely because:

- it has higher priority;
- it is Profile Focus;
- it contains one generic topic word.

If event identity is ambiguous, preserve ambiguity rather than invent certainty.

---

# 26. Pre-commit audit

Run:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Explicitly verify:

- no Matrix truth change;
- no P0 fact change;
- no Runtime Item ID change;
- no retrieval scoring/threshold/order change;
- no Router/Assembler change;
- no Realtime/audio change;
- no live Application Support data committed.

---

# 27. Commit and push

Use one focused commit, e.g.:

```text
Harden behavioural primary selection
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

This task is complete only if:

1. `isPreciseMatch` general retrieval semantics remain unchanged.
2. Behavioural-primary confidence is a distinct concept.
3. A one-token generic topic match cannot alone establish behavioural primary identity.
4. Behavioural-primary candidates must be behavioural-capable verified items.
5. Event-specific selection does not use profile boost/priority as eligibility.
6. Normal retrieval ranking/order remains unchanged.
7. Live P0 regression chooses `erp.stocktake-p0` even when `inventory.core` remains ranked first.
8. Live-equivalent P0 PromptBuilder input exposes P0 as the single primary example.
9. Serial-truncation facts remain excluded from P0 answer.
10. WA regression chooses `behavioural.wa-customer-transfer`.
11. Generic ambiguous behavioural questions do not force an unrelated primary.
12. No-primary never becomes an unsupported `I don't have...` claim.
13. Internal terms such as Matrix/verified/retrieval/knowledge-base are prohibited from spoken output.
14. Explicit verified negative boundaries still work.
15. Precise follow-up stays on the same primary event.
16. Sydney Trains Profile boost cannot create event identity.
17. Behavioural benchmark is documented/tested.
18. Behavioural metadata audit is reported.
19. Diagnostic log exposes selected behavioural primary without logging evidence text.
20. Full Debug suite exits 0.
21. Release build exits 0.
22. `git diff --check` passes.
23. main is pushed and clean.
24. Manual P0/WA/follow-up validation is either passed or explicitly NOT EXECUTED.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit SHA/message;
4. changed files;
5. exact root cause;
6. distinction between retrieval precision and behavioural-primary confidence;
7. exact behavioural-primary gate;
8. exact tie-break order;
9. P0 real-regression result;
10. WA regression result;
11. generic one-token regression result;
12. ambiguous system-problem regression result;
13. profile-boost regression result;
14. no-primary negative-claim regression;
15. explicit-boundary regression;
16. follow-up isolation result;
17. behavioural benchmark results;
18. behavioural metadata audit;
19. diagnostic logging added;
20. proof retrieval weights/thresholds/order unchanged;
21. proof Router/Assembler unchanged;
22. focused tests;
23. full Debug test result/count/xcresult;
24. Release build result;
25. `git diff --check`;
26. HEAD/origin-main;
27. worktree status;
28. manual live result or NOT EXECUTED;
29. residual risks before Wednesday.

Stop after this behavioural-primary hardening pass.
