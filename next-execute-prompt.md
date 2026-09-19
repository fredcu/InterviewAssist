# Next Execute Prompt — Router Working-Style Integration Hardening

## Objective

Perform a focused Router integration hardening pass starting from:

`caa347bc03908c27837075043f154daca25a123f`
`Finalize retriever fallback confidence`

Retriever v2 itself is now functionally hardened. The remaining issue is at the Router → Retriever integration boundary:

generic working-style / operating-method questions that should reach the `.personalExperience` grouped fallback are not reliably classified as `.personalExperience` by the real QuestionRouter.

Existing Retriever tests partially hid this because they manually constructed:

```swift
QuestionRoute(primary: .personalExperience)
```

instead of exercising the real production path:

```swift
router.classify(text)
    -> retriever.retrieve(...)
```

This task fixes that integration gap without redesigning either Router or Retriever.

After this pass, Router + Retriever v2 should be ready for live validation and freeze.

---

# 1. Fixed architecture

Preserve the production flow:

```
Transcript
  -> QuestionAssembler
  -> QuestionRouter
  -> KnowledgeRetriever
  -> PromptBuilder
  -> ONE gpt-realtime-2.1 answer call
```

Ownership remains:

```
Matrix / knowledge.json = verified truth
Interview Profile        = relevance / emphasis
QuestionRouter           = intent
KnowledgeRetriever       = safe evidence candidate selection
PromptBuilder            = grounded packaging
gpt-realtime-2.1         = semantic selection + spoken formulation
```

Do NOT add:

- a second LLM call;
- embeddings;
- vector search;
- external semantic classification;
- competency-to-story mappings;
- topic-specific story rules;
- new Matrix aliases;
- new personal facts.

---

# PART A — Scope

## 2. Expected production files

Expected production change:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`

Expected tests:

- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`
- `StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift`
- optionally a new small Router→Retriever integration test file if that is cleaner

Do NOT modify production code in:

- `KnowledgeRetriever.swift`
- `KnowledgeItem.swift`
- `PromptBuilder.swift`
- `AppCoordinator.swift`
- `QuestionAssembler.swift`
- `Matrix.md`
- `knowledge.json`
- `JDProfileAnalyzer.swift`
- Interview Profile code
- Overlay/UI files
- RealtimeClient.swift
- audio code
- Info.plist
- run.sh
- signing / Keychain / TCC

Retriever v2 production code is frozen for this task.

If a production Retriever change appears necessary, STOP and report why instead of widening scope.

---

# PART B — The real integration failure

## 3. Current problem

These questions express Fred's normal working style / operating method:

```
How do you normally work across different teams?
How do you manage stakeholders?
How do you organise your work when several areas need attention?
How would you describe the way you support operations?
How do you coordinate with different functions and teams?
```

They should be routed as:

```
primary = personalExperience
```

because they ask how Fred personally works in practice.

That matters because Retriever v2 has a route-aware grouped fallback:

```
route.primary == .personalExperience
AND no precise lexical match
-> bounded grouped verified responsibility candidates
```

If Router instead emits `.factualBackground`, the production app cannot reach that fallback.

Tests must therefore validate the real chain:

```
router.classify(text)
-> retriever.retrieve(question:route:)
```

Do not continue using a manually constructed route for these regression cases.

---

# PART C — Add a compositional working-style signal

## 4. Design requirement

Extend QuestionRouter with a small, generic, compositional signal for working-style / operating-method personal-experience questions.

Do NOT solve this with a giant phrase whitelist.

Do NOT add topic nouns such as:

```
stakeholders
operations
teams
priorities
reporting
warehouse
procurement
```

as direct route mappings.

The signal should describe the grammar/intent of the question, not the domain.

Preferred conceptual form:

```
self-directed question
+
habitual / operating-method framing
+
work-method verb or "approach/way/style" framing
```

Examples of useful structural cues:

- `how do you ...`
- `how do you normally ...`
- `how do you usually ...`
- `how do you typically ...`
- `how would you describe the way you ...`
- `what is your approach to ...`
- `what's your approach to ...`
- `how would you describe your approach/style ...`

Use a small reusable set of generic work-method verbs if needed, such as concepts equivalent to:

- work
- manage
- organise / organize
- prioritise / prioritize
- coordinate
- communicate
- support
- collaborate
- engage
- balance
- plan

Do not grow this into a competency taxonomy.

The goal is not to classify every conceivable question. The goal is to capture generic "how do YOU normally work?" questions.

---

# PART D — Preserve Router precedence

## 5. Existing precedence must remain

Keep:

```
scenario
  >
behavioural
  >
gapBridge
  >
hypothetical
  >
personalExperience
  >
openEnded
  >
factualBackground
```

Do not reorder precedence.

This is important because the new working-style signal may also be present in questions that are more specifically scenario/hypothetical.

Examples:

```
How would you handle a supplier delay?
```

Expected:

```
scenario
```

not personalExperience.

```
How would you approach your first 90 days in this role?
```

Expected:

```
hypothetical
```

not personalExperience.

```
Tell me about a time you had to manage competing priorities.
```

Expected:

```
behavioural
```

not personalExperience.

```
Have you used SAP?
```

Expected:

```
gapBridge
```

not personalExperience.

It is acceptable for the new personalExperience signal to be present as a secondary match when a higher-precedence intent clearly applies, but primary must remain correct.

---

# PART E — Avoid over-routing factual questions

## 6. Negative boundary

Do not convert generic factual/knowledge questions into personalExperience merely because they start with "how".

Examples that should NOT become personalExperience solely because of the new rule:

```
What is forecast accuracy?
What does ATP mean?
How is inventory turnover calculated?
What is an ERP system?
```

The new signal must remain self-directed and work-method oriented.

Likewise, do not make every `how do you` question automatically personalExperience if it is clearly:

- scenario;
- hypothetical;
- gapBridge;
- behavioural;
- a technical/factual calculation question.

Use the existing compositional signal framework rather than raw substring fallbacks.

---

# PART F — Exact Router regression cases

## 7. Required positive Router tests

Add direct `QuestionRouter.classify` tests for all of these exact prompts:

```
How do you normally work across different teams?
How do you manage stakeholders?
How do you organise your work when several areas need attention?
How would you describe the way you support operations?
How do you coordinate with different functions and teams?
```

Expected for each:

```
primary == .personalExperience
```

Also add spelling/wording variants where valuable:

```
How do you organize your workload?
How do you prioritize competing tasks?
How do you prioritise competing tasks?
What's your approach to working with different teams?
How would you describe your working style?
```

Do not use company-specific wording.

---

# PART G — Required precedence regression cases

## 8. Higher-precedence intents must remain primary

Add/retain tests proving:

### Scenario

```
How would you handle a supplier delay affecting a critical customer order?
```

Expected:

```
primary == .scenario
```

### Hypothetical / future-role

```
How would you approach your first 90 days in this role?
```

Expected:

```
primary == .hypothetical
```

### Behavioural

```
Tell me about a time you had to manage competing priorities.
```

Expected:

```
primary == .behavioural
```

### Gap bridge

```
Have you used SAP?
```

Expected:

```
primary == .gapBridge
```

### Existing direct experience

```
What ERP systems have you used?
```

Expected:

```
primary == .personalExperience
```

Do not weaken any existing Router corpus cases.

---

# PART H — Real Router → Retriever integration tests

## 9. Replace forced-route coverage with production-path coverage

For the working-style regression cases, tests must use:

```swift
let route = router.classify(text)
let retrieved = retriever.retrieve(
    question: question(text),
    route: route
)
```

Do NOT use:

```swift
QuestionRoute(primary: .personalExperience)
```

for these exact integration tests.

At minimum test the full production path for:

```
How do you manage stakeholders?
How would you describe the way you support operations?
How do you normally work across different teams?
```

Expected:

```
route.primary == .personalExperience
retrieved.exampleCandidates is not empty
retrieved.itemIDs does not contain only profile.core
candidate count <= 6
all grouped candidates are non-boundary items
all grouped candidates support .personalExperience
ordering is deterministic
```

This is the critical acceptance criterion.

---

# PART I — Preserve Retriever v2 precise-vs-broad behavior

## 10. Do not regress weak lexical handling

The following must still use grouped personalExperience fallback through the real Router path:

```
How would you describe the way you support operations?
```

Even though weak lexical scoring can produce score-8 items such as:

- automation.replenishment-app
- warehouse.wms

those weak overlaps must NOT collapse retrieval to one arbitrary precise item.

The already-implemented Retriever confidence logic must remain untouched and must now be exercised through the real Router.

## 11. Preserve precise questions

These must remain specific/precise:

```
Tell me about your BOM automation.
What ERP systems have you used?
Tell me about the serial truncation issue.
What experience do you have with SAP?
Tell me about your WMS experience.
```

Do not broaden these because of the new working-style Router signal.

---

# PART J — Router implementation quality

## 12. Keep the signal compositional

Prefer adding one clear computed property inside `QuestionIntentSignals`, conceptually similar to:

```swift
var isWorkingStylePersonalExperience: Bool
```

and then folding it into:

```swift
isPersonalExperience
```

Do not scatter new checks across multiple unrelated Router branches.

Use existing helpers such as:

- `containsPhrase`
- `containsWord`
- `containsAnyPhrase`
- `containsAnyWord`
- canonicalization / contraction normalization

Do not reintroduce raw substring bugs.

All phrase matching must preserve token/phrase boundaries.

---

# PART K — Adversarial Router cases

## 13. Add a small adversarial set

Add tests to prevent overreach.

Examples:

```
How is inventory turnover calculated?
What is forecast accuracy?
What does ERP stand for?
How many warehouses did you support?
Why do companies use WMS?
```

These should not become personalExperience solely because of the new working-style signal.

Use the appropriate existing route expectation for each based on current Router semantics; if current semantics classify one as factualBackground, preserve that.

Also include:

```
How would you handle a conflict between two urgent stakeholder requests?
```

Expected:

```
scenario
```

because the concrete conflict/urgent-request premise outranks personal working style.

---

# PART L — Tests and build

## 14. Focused test procedure

Run focused tests for:

- QuestionRouterTests
- KnowledgeRetrieverTests

If a separate integration test file is added, run it too.

Then run the existing safe suite.

Preserve the existing independent AppCoordinatorRegressionTests procedure even though AppCoordinator production code must remain untouched.

Use CODE_SIGNING_ALLOWED=NO.

Do NOT run:

- `./run.sh`
- installed app
- live OpenAI requests

Run both Debug and Release builds.

---

# PART M — Pre-commit audit

## 15. Verify before commit

Confirm all of the following:

1. Router precedence unchanged.
2. Router canonicalization unchanged unless a tiny necessary fix is directly related.
3. Working-style personalExperience signal is compositional, not a topic whitelist.
4. No competency-to-story mapping added.
5. Exact working-style prompts classify as personalExperience.
6. Scenario prompt remains scenario.
7. Future-role prompt remains hypothetical.
8. Behavioural prompt remains behavioural.
9. SAP remains gapBridge.
10. Existing ERP experience remains personalExperience.
11. Factual technical questions are not over-routed.
12. Router→Retriever tests use real `router.classify`.
13. "support operations" reaches grouped personalExperience fallback through the real route.
14. "manage stakeholders" reaches grouped personalExperience fallback through the real route.
15. Retriever production code unchanged.
16. PromptBuilder production code unchanged.
17. AppCoordinator production code unchanged.
18. QuestionAssembler unchanged.
19. Matrix.md unchanged.
20. knowledge.json unchanged.
21. Overlay/UI unchanged.
22. Info.plist unchanged.
23. no embeddings / second LLM / external classifier.
24. working tree contains no unrelated changes.

---

# PART N — Commit

## 16. Commit and push

Commit message:

```
Harden working-style route classification
```

Push to `main`.

Do not rewrite/squash prior commits.

---

# PART O — Completion report

## 17. Report exactly

Provide:

1. commit SHA;
2. changed files;
3. exact new Router signal logic;
4. why it is compositional rather than phrase/topic hard-coding;
5. exact positive working-style prompts tested;
6. exact precedence regression prompts tested;
7. exact adversarial/factual prompts tested;
8. result for `How do you manage stakeholders?`;
9. result for `How would you describe the way you support operations?`;
10. result for `How do you normally work across different teams?`;
11. proof those tests used `router.classify(text)` before Retriever;
12. proof grouped personalExperience fallback was reached;
13. proof scenario/hypothetical/behavioural/gapBridge precedence unchanged;
14. proof Retriever production code unchanged;
15. proof PromptBuilder/AppCoordinator production unchanged;
16. proof Matrix/knowledge unchanged;
17. proof UI/Overlay unchanged;
18. focused test results;
19. Router test count/result;
20. KnowledgeRetriever test count/result;
21. safe-suite XCTest count/result;
22. AppCoordinatorRegressionTests result;
23. Debug build result;
24. Release build result;
25. HEAD/origin-main sync;
26. working-tree status;
27. deviations from this prompt.

---

# PART P — Live validation plan (do not execute)

After code review, the user/assistant will run these live questions:

### A. Working style

```
How do you manage stakeholders?
```

Expected:
- route personalExperience;
- grouped verified responsibility candidates;
- natural synthesis without inventing a single incident.

### B. Operating support

```
How would you describe the way you support operations?
```

Expected:
- route personalExperience;
- no arbitrary lock to one weak lexical item;
- grouped verified responsibilities.

### C. Cross-functional working style

```
How do you normally work across different teams?
```

Expected:
- route personalExperience;
- grounded, role-relevant synthesis.

### D. Precedence guard

```
How would you handle a supplier delay affecting a critical customer order?
```

Expected:
- scenario, not personalExperience.

### E. Future-role guard

```
How would you approach your first 90 days in this role?
```

Expected:
- hypothetical, not personalExperience.

Only after this Router integration hardening passes code review and live validation should Router + Retriever v2 be frozen and the separate adaptive-overlay UI task begin.
