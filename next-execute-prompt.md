# Next Execute Prompt — Retriever v2 Final Micro-Hardening

## Objective

Perform one final focused hardening pass on Retriever v2, starting from:

`a7c4266daec4f38dc5b3fadf4ce2e5ed230d0cd0`
`Harden follow-up evidence continuity`

The architecture is now correct and must NOT be redesigned.

This task fixes only four remaining issues found in post-implementation review:

1. A successful profile.core-only turn can leave stale previous retrieval context alive.
2. A weak generic lexical score of 8 can incorrectly suppress broad behavioural/personal fallback.
3. Two existing regression prompts were weakened/replaced instead of preserving the original coverage.
4. PromptBuilder policy wording for hypothetical/scenario/future-role questions was changed unnecessarily and must be restored.

After this pass, Retriever v2 should be ready for live validation and then freeze.

---

# 1. Architecture to preserve

Keep the current production flow exactly:

```
Transcript
  -> QuestionAssembler
  -> QuestionRouter
  -> KnowledgeRetriever
  -> PromptBuilder
  -> ONE gpt-realtime-2.1 answer call
  -> streamed answer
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
- vector DB/search;
- external semantic search;
- competency-to-story mappings;
- new Matrix aliases;
- new personal facts;
- new boundary facts.

Do NOT modify:

- QuestionRouter.swift
- QuestionAssembler.swift
- Matrix.md
- knowledge.json
- JDProfileAnalyzer.swift
- Overlay/UI files
- RealtimeClient.swift unless absolutely unavoidable
- audio code
- signing/Keychain/TCC
- run.sh

Adaptive Overlay remains a separate later task.

---

# PART A — Fix stale previous context after profile.core-only success

## 2. Current bug

Current AppCoordinator creates pendingRetrievalContext only when:

```swift
let substantiveIDs = retrieved.itemIDs.filter {
    $0 != knowledgeRetriever.profileFallbackItemID
}

if !substantiveIDs.isEmpty {
    pendingRetrievalContext = ...
} else {
    pendingRetrievalContext = nil
}
```

This causes a stale-context leak.

Example:

```
Q1:
Tell me about a system issue you resolved.

-> committed previous context = erp.serial-truncation
```

Then:

```
Q2:
Have you used Tableau?

-> retrieval may be only profile.core
-> pendingRetrievalContext = nil
-> answer succeeds
```

Because no pending context exists, the old Q1 context remains committed.

Then:

```
Q3:
How did you use it?
```

may be classified as a generic follow-up and incorrectly reuse the old serial-truncation context.

That is wrong.

## 3. Required state semantics

Every successful .reply turn must update follow-up state.

A successful turn must result in exactly one of:

```
A. commit new previousRetrievalContext
B. explicitly clear previousRetrievalContext
```

Never leave an older context alive merely because the new retrieval was fallback-only.

Implement a pending action/state model or equivalent.

Conceptually:

```swift
enum PendingRetrievalDisposition {
    case commit(PreviousRetrievalContext)
    case clearPreviousOnSuccess
}
```

Exact type/name may differ.

Required lifecycle:

```
requestSuggestion()
    -> determine pending disposition

response.done
    -> if commit(context):
           attach completed answer text
           previousRetrievalContext = context
       if clearPreviousOnSuccess:
           previousRetrievalContext = nil
    -> clear pending disposition
```

On error/failure/cancellation:

```
pending disposition cleared
previous successful context unchanged
```

This preserves the prior hardening rule that failed requests must not corrupt valid previous context.

## 4. What counts as clear-on-success

At minimum, a reply whose retrieval contains no substantive verified item beyond profile.core must clear previousRetrievalContext on successful completion.

Do not treat profile.core as a specific topic anchor for future pronoun/follow-up resolution.

Do not clear previous context before successful response completion.

---

# PART B — Separate weak lexical eligibility from true precise-match confidence

## 5. Current false-positive

Normal lexical candidacy was correctly restored to 8.

However an item scoring exactly 8 from one generic shared word can currently be treated as a specific precise match and prevent broad route-aware fallback.

Example:

```
Describe a situation where you had to make a difficult decision.
```

Current scoring can produce:

```
automation.replenishment-app = 8
```

because "decision" appears in:

```
Replenishment Decision-Support Application
```

and its evidence.

This does NOT mean the question is specifically about the replenishment app.

Likewise:

```
How would you describe the way you support operations?
```

can produce weak 8-point overlaps with unrelated items such as:

- automation.replenishment-app
- warehouse.wms

Those weak single-token overlaps must not suppress the broad behavioural/personalExperience fallback.

## 6. Keep normal eligibility threshold at 8

Do NOT raise minPrePriorityScore again.

Preserve:

```
normal candidacy threshold = 8
strong-current-topic threshold = 10
```

But introduce a separate notion of:

```
precise / specific lexical confidence
```

for deciding whether broad fallback should be suppressed.

The local retriever must distinguish:

```
"this item is weakly eligible"
```

from:

```
"this question specifically points to this item/domain"
```

## 7. Acceptable precise-match signals

A specific/precise match should require stronger evidence than one generic overlapping word.

Use a small deterministic confidence model based on existing lexical metadata.

A precise match may be established by one or more of:

- explicit topic phrase match;
- explicit alias phrase match;
- multiple meaningful token overlaps across title/evidence;
- a lexical score at or above the existing strong-current threshold;
- another equally conservative deterministic signal already available from scoring.

Do NOT add topic-specific hard rules.

Forbidden:

```
if question contains "difficult decision" -> broad fallback
if question contains "support operations" -> broad fallback
```

This must generalize.

## 8. Required behavioural behavior

For:

```
Describe a situation where you had to make a difficult decision.
```

the retriever must recognize that the apparent 8-point "decision" overlap is weak/generic.

Expected:

```
route = behavioural
no precise/specific lexical match
-> grouped behavioural fallback
```

The final model then chooses the best verified story from the bounded grouped candidate set.

Do NOT hardcode which story it must choose.

## 9. Required personalExperience behavior

For:

```
How would you describe the way you support operations?
```

a weak generic overlap must not arbitrarily collapse retrieval to one specific item.

Expected:

```
route = personalExperience
no precise/specific lexical match
-> bounded personalExperience grouped fallback
```

Again, no phrase-to-item mapping.

## 10. Preserve real precise matches

These must remain precise:

```
Tell me about your BOM automation.
What ERP systems have you used?
Tell me about the serial truncation issue.
What experience do you have with SAP?
Tell me about your WMS experience.
```

Do not broaden these unnecessarily.

Explicit boundaries remain highest priority.

---

# PART C — Restore the original regression prompts

## 11. Current test weakening

In the previous hardening commit, two existing test prompts were replaced:

Original behavioural regression:

```
Describe a situation where you had to make a difficult decision.
```

was changed to:

```
Tell me about a time you had to adapt to a sudden change.
```

Original personalExperience regression:

```
How would you describe the way you support operations?
```

was changed to:

```
How do you coordinate with different functions and teams?
```

This weakened coverage and violated the requirement:

```
Do not weaken existing assertions merely to make the hardening pass green.
```

## 12. Required fix

Restore BOTH original prompts into the test corpus.

You may keep the replacement prompts as additional coverage, but do not remove the originals.

The restored originals must pass for the correct architectural reason:

```
weak generic lexical overlap
-> not considered a precise/specific item match
-> route-aware grouped fallback
```

Do not change Matrix aliases or production facts to make them pass.

---

# PART D — Restore unrelated PromptBuilder policy wording

## 13. Current unnecessary prompt-policy changes

The previous hardening commit modified already-live-validated policy text unrelated to follow-up continuity.

Restore the original wording for general competency / hypothetical / scenario / future-role behavior.

Specifically restore the semantics:

```
If VERIFIED EVIDENCE establishes a broad area of responsibility,
normal professional methods inside it may be described as
"my approach", "I normally", or "I would"
— but never turn that reasoning into an invented specific past event,
incident, metric, or certification.
```

And restore:

```
For general-competency, hypothetical, scenario, or future-role questions,
professional reasoning is fully allowed even with no exact evidence match;
use future/conditional language and keep every constraint from the interviewer's premise.
```

Also restore the prior natural-language guidance where it was shortened unnecessarily:

```
Use natural, easy-to-say spoken English with short sentences,
normally targeting about 25-45 seconds
(broad introduction/background answers may target about 45-60 seconds).
```

Do not remove the NEW follow-up continuity rule.

The final Answer Policy should contain BOTH:

- the previously validated scenario/hypothetical framing;
- the new same-candidate follow-up rule.

Do not otherwise rewrite PromptBuilder policy wording.

---

# PART E — Tests

## 14. Stale-context regression

Add AppCoordinator regression coverage.

Sequence:

```
Q1:
Tell me about a system issue you identified and resolved.
-> successful answer
-> previousRetrievalContext becomes a real system item

Q2:
a question that intentionally produces profile.core-only retrieval
-> successful answer

Q3:
generic follow-up / pronoun question
```

Required state assertion immediately after successful Q2:

```
previousRetrievalContext == nil
```

Do not rely only on Q3 behavior; directly assert the state was cleared after Q2 success.

Also verify:

- during Q2 streaming, Q1 context remains committed until Q2 succeeds;
- if Q2 fails, Q1 context remains intact;
- if Q2 succeeds, Q1 context is cleared.

This distinguishes failure semantics from success semantics.

## 15. Weak lexical behavioural regression

Restore and test:

```
Describe a situation where you had to make a difficult decision.
```

Expected:

- Router remains behavioural;
- weak single-word lexical overlap does NOT count as precise;
- grouped behavioural fallback is returned;
- exampleCandidates non-empty;
- no bare profile.core;
- no hard-coded selected story;
- deterministic bounded candidate ordering.

## 16. Weak lexical personalExperience regression

Restore and test:

```
How would you describe the way you support operations?
```

Expected:

- route/passed route = personalExperience;
- weak generic overlap does NOT collapse to an arbitrary specific item;
- bounded personalExperience grouped fallback returned;
- no bare profile.core;
- deterministic ordering.

## 17. Preserve threshold-8 eligibility regression

Keep the existing synthetic test proving:

```
minPrePriorityScore = 8
```

still admits a legitimately eligible score-8 item.

Do NOT delete or weaken it.

The new confidence distinction must therefore be:

```
eligible != automatically precise
```

That distinction is the core of this micro-fix.

## 18. Preserve strong current-topic regression

Keep:

```
Stocktake previous context
-> "Tell me about your BOM automation."
-> BOM current topic wins
```

Keep SAP/current-boundary override tests.

## 19. Preserve grouped follow-up regressions

Keep all existing coverage for:

- grouped behavioural follow-up remains grouped;
- previous spoken answer carried;
- same-candidate continuity policy;
- boundary-only follow-up;
- precise-item follow-up;
- failed request does not commit;
- successful response promotes pending context;
- session reset clears state.

Do not weaken any existing passing assertions.

---

# PART F — Scope discipline

## 20. Production files expected

Expected changes should be limited to:

- KnowledgeRetriever.swift
- AppCoordinator.swift
- PromptBuilder.swift
- tests corresponding to those components

KnowledgeItem.swift should only change if genuinely necessary for the clear-on-success state representation.

Do NOT touch:

- Router
- Assembler
- Matrix
- knowledge.json
- Overlay/UI
- RealtimeClient unless absolutely necessary
- Info.plist
- run.sh

Info.plist cleanup is already complete. Leave it unchanged.

---

# PART G — Performance and safety

## 21. Runtime constraints

Keep retrieval:

- local;
- deterministic;
- synchronous;
- in-memory;
- no network;
- no embeddings;
- no second model;
- no disk I/O on answer path.

The new precise-confidence calculation must be based on scoring work already being done or similarly trivial local checks.

No new performance-heavy subsystem.

---

# PART H — Focused validation

## 22. Focused tests

Run:

- KnowledgeRetrieverTests
- PromptBuilderTests
- AppCoordinatorRegressionTests
- InterviewProfileRetrievalTests if touched

Then run the safe suite.

Use the existing CODE_SIGNING_ALLOWED=NO test/build workflow.

Do NOT run ./run.sh.

Do NOT install/launch the app.

Do NOT run live OpenAI calls.

Run Debug and Release builds.

---

# PART I — Pre-commit audit

## 23. Verify all of the following before commit

1. minPrePriorityScore remains 8.
2. strongCurrentLexicalThreshold remains separate.
3. weak lexical eligibility is no longer automatically treated as precise.
4. "difficult decision" original regression restored.
5. "support operations" original regression restored.
6. real precise queries remain precise.
7. grouped behavioural fallback remains data-driven.
8. no competency-to-story mapping added.
9. profile.core-only successful turn clears prior committed context.
10. profile.core-only failed turn does NOT clear prior committed context.
11. grouped follow-up behavior unchanged and still safe.
12. boundary follow-up unchanged and still safe.
13. PromptBuilder future/conditional scenario wording restored.
14. new same-candidate follow-up rule retained.
15. Router unchanged.
16. Assembler unchanged.
17. Matrix.md unchanged.
18. knowledge.json unchanged.
19. Overlay/UI unchanged.
20. Info.plist unchanged.
21. no second LLM/embeddings/vector search.
22. working tree contains no unrelated changes.

---

# PART J — Commit

## 24. Commit and push

Commit message:

```
Finalize retriever fallback confidence
```

Push to main.

Do not squash or rewrite prior commits.

---

# PART K — Completion report

## 25. Report exactly

Provide:

1. commit SHA;
2. changed files;
3. how successful profile.core-only turns clear previous context;
4. how failed profile.core-only turns preserve previous successful context;
5. exact precise-match confidence rule;
6. confirmation minPrePriorityScore remains 8;
7. confirmation strong-current threshold remains separate;
8. result for restored "difficult decision" test;
9. result for restored "support operations" test;
10. proof real precise BOM/ERP/SAP/WMS queries remain precise;
11. PromptBuilder policy wording restored;
12. same-candidate follow-up policy preserved;
13. proof no competency-to-story mapping;
14. proof Matrix/knowledge unchanged;
15. proof Router/Assembler unchanged;
16. proof UI/Overlay unchanged;
17. proof Info.plist unchanged;
18. exact tests added/changed;
19. focused test results;
20. safe-suite XCTest count/result;
21. AppCoordinatorRegressionTests count/result;
22. Debug build result;
23. Release build result;
24. HEAD/origin-main sync;
25. working-tree status;
26. any deviation from this prompt.

---

# PART L — Live validation plan (do not execute)

After code review, the user/assistant will run:

### Sequence A — abstract behavioural

```
Tell me about a time you had to manage competing priorities.
```

Expected:
- grouped behavioural candidates;
- final answer chooses one coherent verified story.

Then:

```
What was the outcome?
What did you learn from that?
```

Expected:
- same story continues.

### Sequence B — generic abstract behavioural

```
Describe a situation where you had to make a difficult decision.
```

Expected:
- broad grouped behavioural fallback;
- not arbitrarily locked to replenishment decision-support app.

### Sequence C — generic personal experience

```
How would you describe the way you support operations?
```

Expected:
- broad verified personalExperience candidate set;
- not an arbitrary one-word lexical lock.

### Sequence D — strong topic override

```
Tell me about your BOM automation.
What experience do you have with SAP?
```

Expected:
- BOM remains precise;
- SAP boundary remains precise/current;
- stale context does not leak.

Only after this micro-hardening passes review and live validation should Retriever v2 be frozen and the separate adaptive-overlay task begin.
