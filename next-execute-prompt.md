# Next Execute Prompt — Retriever Generalization v2

## Objective

Generalize InterviewAssist retrieval so abstract interview questions can still reach the right verified evidence without falling back to brittle keyword/alias mappings.

This task is based on the live failure observed for:

```
Tell me about a time you had to manage competing priorities.
```

The Router correctly classified the question as:

```
primary=behavioural
```

but retrieval returned only:

```
[profile.core]
```

because the current retriever requires a lexical score threshold before a knowledge item can become a candidate.

The answer model then had no verified incident to use and safely said it could not provide a detailed example without inventing specifics. That was factually safe but poor interview behavior because verified behavioural examples already exist in Matrix/knowledge.

The goal is NOT to add phrases such as `competing priorities -> stocktake P0`.

The goal is to make retrieval generalize.

Primary priorities:

1. preserve truth / boundaries;
2. avoid fabricated behavioural stories;
3. generalize beyond exact wording;
4. keep the one-model answer architecture;
5. keep latency low;
6. preserve current specific lexical retrieval when it already works.

---

## 1. Current architecture to preserve

The production reply path remains conceptually:

```
TranscriptStore
 -> QuestionAssembler
 -> QuestionRouter
 -> KnowledgeRetriever
 -> PromptBuilder
 -> ONE gpt-realtime-2.1 answer request
 -> streamed spoken answer
```

Do NOT add:

- a second LLM classifier;
- a second answer-model call;
- embeddings;
- a vector database;
- external semantic-search services;
- network retrieval;
- new Matrix facts;
- competency-to-story hard-coded mappings.

The final answer model is already capable of semantic interpretation. Retrieval should safely provide bounded verified candidate material; it does not need to make every semantic decision itself.

---

## 2. Truth / evidence contract

Preserve these rules:

```
Matrix / knowledge.json = truth
Interview Profile = relevance/emphasis
QuestionRouter = intent
KnowledgeRetriever = safe evidence candidate selection
PromptBuilder = grounded packaging
gpt-realtime-2.1 = semantic selection + spoken formulation
```

Explicit BOUNDARIES always override candidate evidence.

Absence of retrieval evidence must never be interpreted as evidence that Fred lacks experience.

Do not create new personal claims, incidents, metrics, authority, systems, certifications, achievements, or responsibilities.

Do not edit Matrix.md or knowledge.json in this task.

---

## 3. Scope

Expected implementation files:

- `StealthApp/Sources/Stealth/Knowledge/KnowledgeItem.swift`
- `StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift`
- `StealthApp/Sources/Stealth/Interview/PromptBuilder.swift`
- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift` only if required for previous-turn retrieval continuity
- focused tests for the above components

Possible test files include:

- `StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift`
- `StealthApp/Tests/StealthTests/PromptBuilderTests.swift`
- `StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift` only if previous-turn state requires it
- a new focused retrieval-context test file if cleaner

Do NOT modify:

- `QuestionRouter.swift`
- `QuestionRouterTests.swift`
- `QuestionAssembler.swift`
- `QuestionAssemblerTests.swift`
- `Matrix.md`
- `knowledge.json`
- `JDProfileAnalyzer.swift`
- Interview Profile persistence/editor code
- `RealtimeClient.swift`
- `Config.swift`
- audio capture files
- signing / Keychain / TCC / run scripts
- overlay/UI files

The adaptive overlay is a separate task and must NOT be mixed into this commit.

If implementation genuinely requires another production file, stop and explain why before widening scope.

---

# PART A — Preserve grouped evidence identity

## 4. Problem: current flattening can mix stories

`RetrievedKnowledge` currently flattens multiple selected knowledge items into common arrays:

```
evidence[]
outcomes[]
boundaries[]
bridges[]
```

For normal factual questions this can be acceptable.

For behavioural questions it is risky because facts from separate incidents can become indistinguishable to the answer model.

Example:

```
stocktake P0 evidence
negative-stock evidence
BOM automation evidence
        ↓ flattened
one VERIFIED EVIDENCE list
```

The model must never be encouraged to combine actions from incident A with results from incident B into a single fabricated past event.

## 5. Add grouped verified candidate structure

Introduce a small immutable/sendable structure conceptually equivalent to:

```swift
public struct RetrievedExampleCandidate: Equatable, Sendable {
    public let itemID: String
    public let title: String
    public let category: String
    public let evidence: [String]
    public let outcomes: [String]
    public let boundaries: [String]
    public let bridges: [String]
}
```

Naming may differ if a better existing convention exists.

Extend `RetrievedKnowledge` with a bounded grouped-candidate field, for example:

```swift
public let exampleCandidates: [RetrievedExampleCandidate]
```

Requirements:

- default/empty retrieval contains `[]`;
- existing callers should require minimal changes;
- ordinary specific retrieval may still use the existing flattened arrays;
- grouped candidates are specifically available when multiple verified examples/responsibility candidates are intentionally presented for semantic selection;
- do not duplicate unlimited data into prompts.

Do not remove existing fields unless a very small compatible refactor clearly improves safety and all tests/callers are updated.

---

# PART B — Behavioural generalization

## 6. Preserve specific lexical retrieval

If a behavioural question has a genuine strong lexical match, keep current precise behavior.

Example:

```
Tell me about a system issue you identified and resolved.
```

Current retrieval can already find items such as:

- `erp.serial-truncation`
- `erp.negative-stock`

Do NOT broaden every behavioural question to the whole behavioural pool.

Specific match remains preferable.

## 7. Abstract behavioural no-match fallback

When ALL of the following are true:

```
route.primary == .behavioural
normal non-boundary lexical candidates are empty
no explicit boundary trigger provides the substantive answer
```

do NOT return only `profile.core`.

Instead construct a bounded, data-driven pool from verified knowledge items whose:

```
questionTypes.contains(.behavioural)
```

and that are not boundary items and are not `profile.core`.

No knowledge-item IDs may be hard-coded as the behavioural fallback set.

No competency phrases may map directly to specific stories.

Forbidden examples:

```
"competing priorities" -> erp.stocktake-p0
"pressure" -> erp.stocktake-p0
"problem solving" -> erp.negative-stock
"stakeholder conflict" -> planning.forecast-core
```

The pool must be selected from metadata already present in the store.

## 8. Behavioural candidate ranking

Use deterministic existing metadata only.

Recommended ranking:

1. Active Interview Profile Focus boost;
2. Active Interview Profile Support boost;
3. knowledge item `priority`;
4. stable `item.id` tie-break.

Profile relevance affects ordering only.

Profile Focus/Support must never admit a non-behavioural item into the behavioural fallback pool.

Use a bounded maximum. Start with:

```
maxBehaviouralFallbackItems = 8
```

If tests demonstrate a smaller deterministic cap preserves adequate diversity, explain the choice.

The purpose is not for the local retriever to choose the final story.

The purpose is to provide a safe candidate set from which the ONE answer model can semantically choose the best verified example.

## 9. Behavioural prompt contract

When grouped behavioural candidates are present, PromptBuilder must clearly preserve item boundaries.

Add a section conceptually like:

```
VERIFIED EXAMPLE CANDIDATES

[CANDIDATE 1]
ID: ...
TITLE: ...
EVIDENCE:
- ...
OUTCOMES:
- ...
BOUNDARIES:
- ...

[CANDIDATE 2]
...
```

Do not expose internal scoring.

Add one compact generic Answer Policy rule with these semantics:

```
For a behavioural question, when multiple verified example candidates are provided,
choose the single candidate that best matches the competency being asked about.
Do not combine unrelated facts from different candidates into one past event.
If none genuinely supports the requested experience, do not invent one.
```

Do NOT add topic-specific rules for priorities, stakeholder conflict, WHS, pressure, negotiation, etc.

Keep the Answer Policy compact.

---

# PART C — Abstract personal-experience generalization

## 10. Problem

Personal-experience questions can also be semantically broad and contain no domain word that overlaps Matrix metadata.

Examples:

```
How do you normally work across different teams?
How do you manage stakeholders?
How do you organise your work when several areas need attention?
How would you describe the way you support operations?
```

If such a question is classified as `.personalExperience` but lexical retrieval is empty, returning only `profile.core` may be too weak.

## 11. Personal-experience fallback

For:

```
route.primary == .personalExperience
AND normal lexical candidates are empty
AND no explicit boundary trigger controls the answer
```

provide a small bounded pool of verified responsibility/experience candidates drawn from items whose `questionTypes` contains `.personalExperience`.

This must also be data-driven.

Do not map abstract phrases to item IDs.

Rank using the same general principles:

1. Profile Focus;
2. Profile Support;
3. priority;
4. stable ID.

Use a lower cap than behavioural if appropriate, for example 4–6.

Important distinction:

- behavioural: choose ONE coherent past incident/example;
- abstract personalExperience: the answer model may synthesize compatible verified responsibilities across multiple items, but must not merge them into a fake single incident.

Prompt wording must make that distinction explicit.

---

# PART D — Follow-up continuity

## 12. Problem

A follow-up may not contain any retrievable domain terms.

Example:

```
Q1: Tell me about a system problem you identified.
   -> retrieved erp.serial-truncation

Q2: What was the outcome?
Q3: What did you learn from that?
Q4: What was your role specifically?
```

The current question alone may have near-zero lexical overlap with the original evidence.

Recent conversation text reaches PromptBuilder, but KnowledgeRetriever has already selected evidence before the answer model sees that context.

## 13. Maintain previous retrieval context

Add minimal in-memory state in the reply pipeline so the next retrieval can know the previous successful reply's verified item IDs.

Preferred behavior:

```
previousRetrievedItemIDs
previousRoute
previousQuestion
```

Only retain what is necessary.

Do NOT persist this to disk.

Reset it on:

- new listening session;
- stop/clear session as appropriate;
- any existing session reset path;
- profile/session reset if required for correctness.

Do not use previous context as truth by itself: IDs must resolve against the current KnowledgeStore.

## 14. Follow-up continuation policy

Previous-turn evidence is a fallback/augmentation mechanism, not a replacement for current-question retrieval.

Priority:

```
explicit current boundary trigger
        >
strong current lexical retrieval
        >
follow-up continuity
        >
route-aware broad fallback
        >
profile.core
```

A strong new topic must override stale prior context.

Example:

```
Q1: Tell me about the serial-number defect.
Q2: What was the outcome?
    -> continue serial-truncation

Q3: What experience do you have with SAP?
    -> SAP current boundary/system retrieval wins
       previous serial story must not contaminate the answer
```

## 15. Detect follow-up generically

Do NOT create a large topic-specific phrase table.

It is acceptable to use a small generic follow-up detector based on structural signals such as:

- very short current turn;
- pronouns/references such as `that / this / it`;
- generic continuation requests;
- generic outcome/result/learning/role clarification wording;
- absence of a strong independent lexical/boundary match.

Keep this detector generic and small.

Do not add another LLM reformulation call.

Do not add embeddings.

If a simpler approach based on "weak current retrieval + prior verified items + current route" is robust enough, prefer it.

## 16. Avoid stale-context leakage

Add tests proving previous context is NOT reused when:

- the new question has an explicit boundary trigger;
- the new question has a strong unrelated lexical match;
- a new session begins;
- previous IDs no longer exist;
- the current question clearly starts a new topic.

---

# PART E — Multi-part question coverage

## 17. Problem

QuestionAssembler now correctly preserves long interviewer turns.

A long turn may contain multiple linked subquestions:

```
Walk me through your ERP background,
what your role was in UAT,
how you worked with the warehouse team during implementation,
and what happened after go-live.
```

One whole-question lexical score may over-favor one topic and fail to cover another.

## 18. Local deterministic subquery coverage

Without another model call, derive a small set of local subqueries from the assembled interviewer turn.

Keep it simple and deterministic.

Preferred sources:

- sentence boundaries;
- obvious question/clause boundaries;
- line/chunk boundaries already present if available without redesigning QuestionAssembler.

Do not introduce a large linguistic parser.

Run the existing lexical scorer against:

1. the whole current question;
2. each bounded subquery.

Merge candidate results by item ID.

Use the highest relevance seen for each item.

Then apply the normal bounded selection / category diversity behavior.

The entire operation must remain local, synchronous, deterministic, and low-latency.

## 19. Multi-part safety

Explicit boundaries discovered in ANY subquery must still be force-included.

Example:

```
Tell me about your ERP experience,
your role in UAT,
and whether you have used SAP.
```

must retrieve the relevant ERP/UAT evidence AND the SAP boundary.

No subquery splitting may weaken boundary detection.

---

# PART F — Retrieval decision order

## 20. Required conceptual order

Refactor only as much as necessary, but resulting behavior should follow this conceptual order:

```
1. Normalize current question / subqueries
2. Detect explicit boundary triggers
3. Score specific current lexical candidates
4. If strong current candidates exist:
      use precise retrieval
      optionally merge per-clause coverage
5. Else if generic follow-up and prior verified context is safe:
      use previous verified item context
6. Else if route == behavioural:
      use bounded grouped behavioural candidates
7. Else if route == personalExperience:
      use bounded grouped personal-experience candidates
8. Else preserve existing openEnded / scenario / hypothetical Profile fallback behavior
9. Else profile.core fallback
```

Current scenario/hypothetical behavior that has already passed live validation must not regress.

Current SAP/boundary behavior that has already passed live validation must not regress.

---

# PART G — Interview Profile behavior

## 21. Profile remains relevance only

Preserve:

```
Matrix = truth
Profile = emphasis
```

For broad candidate fallback, Profile Focus/Support may sort relevant candidate items.

Profile must never:

- create evidence;
- turn a job requirement into Fred's experience;
- bypass boundary items;
- inject non-route-compatible items into candidate pools;
- override a strong current lexical match.

Komatsu Profile data such as `Knowledge of SAP` remains job-side context only.

---

# PART H — Prompt size / latency

## 22. Keep grouped candidates bounded

The behavioural fallback may expose multiple stories, but prompt growth must be controlled.

Do not blindly dump all evidence from all items.

For grouped candidates, use compact per-candidate limits if needed, but retain enough information for the final model to distinguish incidents and avoid fabrication.

Suggested target:

- maximum 8 behavioural candidates;
- each candidate retains title + key evidence + outcome + boundaries;
- total prompt should remain practical for realtime use.

Do not truncate a candidate in a way that separates a metric/result from its story identity.

## 23. Existing flattened caps

Review the interaction with:

- `PromptBuilder.maxEvidenceLines`
- `maxOutcomeLines`
- `maxBridgeLines`

Grouped candidate sections should not accidentally be flattened through those global caps.

Existing ordinary prompt sections should remain compatible.

---

# PART I — Tests

## 24. Behavioural generalization tests

Add focused tests for at least:

### A. Exact live-failure sentence

```
Tell me about a time you had to manage competing priorities.
```

Expected:

- Router remains behavioural (Router itself is not modified);
- Retriever must NOT return only `profile.core`;
- grouped behavioural candidates are non-empty;
- every candidate maps to a real non-boundary KnowledgeItem whose questionTypes contains `.behavioural`;
- no hard-coded assertion that stocktake P0 must be the selected final answer;
- no competency alias needs to be added to knowledge.json.

### B. Paraphrases

Use several abstract behavioural prompts with little/no domain overlap, for example:

```
Describe a situation where you had to make a difficult decision.
Give me an example of when you worked under pressure.
Tell me about a time things did not go to plan.
Recall an occasion when you had to balance different demands.
```

Expected:

- safe behavioural candidate pool, not bare profile.core;
- bounded count;
- deterministic order.

### C. Specific behavioural still stays precise

```
Tell me about a system issue you identified and resolved.
```

Expected:

- existing precise system defect retrieval remains;
- broad fallback does not flood the prompt unnecessarily.

## 25. Grouping tests

Prove:

- candidate item boundaries are preserved;
- evidence from candidate A is not serialized under candidate B;
- PromptBuilder labels grouped candidates clearly;
- grouped candidates do not become one undifferentiated evidence list in the behavioural fallback path;
- prompt policy explicitly prohibits combining separate candidates into one event.

## 26. Abstract personal-experience tests

Use prompts such as:

```
How do you work across different teams?
How do you normally support operational stakeholders?
```

Expected:

- more useful than bare profile.core when no strong lexical match;
- all candidates are valid personalExperience items;
- bounded and deterministic;
- no invented negative claims.

## 27. Follow-up tests

At minimum:

```
Q1: Tell me about a system issue you identified and resolved.
Q2: What was the outcome?
```

Expected:

- Q2 can reuse the verified context from Q1.

Also:

```
Q1: Tell me about a system issue.
Q2: What experience do you have with SAP?
```

Expected:

- current SAP boundary/system match wins;
- previous issue context does not contaminate Q2.

Also test:

```
Q1 -> stop/start session -> Q2 generic follow-up
```

Expected:

- previous context was reset.

## 28. Multi-part tests

Use:

```
Tell me about your ERP experience, your role in UAT, and what you did after go-live.
```

Expected:

- coverage includes the appropriate ERP/UAT knowledge rather than only one fragment.

Use:

```
Tell me about your ERP experience, your role in UAT, and whether you have used SAP.
```

Expected:

- SAP hard boundary still appears.

## 29. Existing regression tests

Preserve at minimum:

- WMS-only retrieval guard;
- ERP + WMS retrieval;
- SAP explicit boundary;
- production scheduling boundary;
- tender/RFP boundary;
- supplier delay scenario;
- route-match-alone does not admit unrelated items;
- unrelated same-questionType lexical separation;
- Profile Focus/Support does not make irrelevant items eligible;
- scenario/hypothetical fallback behavior;
- PromptBuilder generic-policy compactness.

Do not weaken old assertions merely to make new tests pass.

---

# PART J — Diagnostics

## 30. Keep existing diagnostics useful

Current logs include:

```
RETRIEVAL items=[...] evidence=... boundaries=... duration_ms=...
```

Preserve them.

If a tiny diagnostic extension is useful, add only low-volume metadata such as:

```
retrieval_mode=precise
retrieval_mode=behaviouralCandidates
retrieval_mode=followUp
retrieval_mode=personalCandidates
```

or candidate count.

Do not log full sensitive evidence or full prompt text.

Do not add high-frequency logging.

Diagnostics must not affect behavior.

---

# PART K — Performance

## 31. Runtime constraints

Retriever v2 must remain:

- synchronous;
- local;
- deterministic;
- in-memory;
- no network;
- no disk I/O on request path;
- no embeddings;
- no extra LLM call;
- no background task required for answer generation.

Target retrieval latency remains negligible relative to answer-model TTFT.

The Matrix is small; bounded rescoring/subquery passes are acceptable.

Avoid premature indexing complexity.

---

# PART L — Implementation quality

## 32. Avoid hidden hard coding

Before completing, search the diff for evidence of any of these anti-patterns:

```
if question contains "competing priorities" { choose stocktake }
switch competency { ... story IDs ... }
behaviouralFallbackIDs = ["erp.stocktake-p0", ...]
new aliases added only to make tests pass
```

None are allowed.

Tests may reference known IDs to verify truth boundaries, but production selection logic must remain data-driven.

## 33. Stable deterministic ordering

Any candidate pool must have a deterministic final order.

No Set/dictionary iteration order may affect runtime output.

Tie-break explicitly with stable metadata such as `item.id`.

---

# PART M — Build and validation

## 34. Focused tests first

Run focused tests for:

- KnowledgeRetriever;
- PromptBuilder;
- any new retrieval context/coordinator state helper.

Then run the safe test suite.

Use:

```bash
cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test
```

If AppCoordinatorRegressionTests are changed or required for the follow-up-state implementation, run them separately and report their exact result; do not silently exclude relevant tests.

Then run Debug and Release builds with:

```
CODE_SIGNING_ALLOWED=NO
```

Do NOT run `./run.sh`.

Do NOT install/launch the app.

Do NOT run live OpenAI tests.

The user/assistant will perform live validation after code review.

---

# PART N — Diff review

## 35. Verify before commit

Confirm all of the following:

1. QuestionRouter untouched.
2. QuestionAssembler untouched.
3. Matrix.md untouched.
4. knowledge.json untouched.
5. no embeddings/vector DB added.
6. no second LLM/model call added.
7. behavioural abstract no-match no longer returns only profile.core.
8. specific lexical behavioural retrieval remains precise.
9. grouped candidate story identity is preserved.
10. no cross-story flattening in grouped fallback prompt.
11. abstract personalExperience fallback is bounded and data-driven.
12. follow-up can reuse previous verified evidence.
13. strong current question overrides stale prior context.
14. session reset clears prior retrieval continuity.
15. multi-part retrieval covers multiple clauses.
16. boundary detection remains highest priority.
17. Profile boosts only rank already eligible route-compatible candidates.
18. scenario/hypothetical live-validated behavior remains unchanged.
19. prompt growth is bounded.
20. retrieval remains local/deterministic/fast.
21. Overlay/UI files are untouched.

---

# PART O — Commit

Commit message:

```
Generalize verified evidence retrieval
```

Push to `main`.

---

# PART P — Completion report

Report:

1. commit SHA;
2. changed files;
3. exact `RetrievedKnowledge` / grouped-candidate data-model changes;
4. behavioural fallback algorithm;
5. behavioural fallback cap and why;
6. personalExperience fallback algorithm and cap;
7. follow-up continuity state and reset behavior;
8. stale-context override rules;
9. multi-part/subquery algorithm;
10. explicit-boundary precedence behavior;
11. Profile Focus/Support role after the change;
12. proof no competency-to-story production mapping was added;
13. proof Matrix.md and knowledge.json were unchanged;
14. exact test cases added;
15. focused test results;
16. safe-suite result and XCTest count;
17. AppCoordinatorRegressionTests result if applicable;
18. Debug build result;
19. Release build result;
20. retrieval latency from unit/perf diagnostics if measured;
21. protected-file status;
22. HEAD/origin-main sync;
23. any deviation from this prompt.

Do not make unrelated changes.

---

## After implementation — live validation plan (do not execute)

The next live test will repeat:

```
Tell me about a time you had to manage competing priorities.
```

Success criteria:

- route remains `behavioural`;
- retrieval is no longer only `profile.core`;
- final answer selects one coherent verified example;
- no invented incident;
- no facts mixed across separate examples;
- spoken answer is natural and interview-ready.

Then test:

```
What was the outcome?
```

to validate previous-turn evidence continuity.

Only after Retriever v2 passes review and live validation should the separate adaptive-overlay task begin.
