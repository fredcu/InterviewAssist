# Next Execute Prompt — Router Structural Cleanup and Freeze Candidate

## Objective

Perform one final structural Router cleanup starting from:

`9b8f33fde5e3590239999fae4dea3e8509c17b70`
`Finalize working-style router coverage`

Do NOT add more phrase-by-phrase coverage.

The goal is to remove the remaining brittle topic/actor shortcuts and replace them with small compositional intent rules.

This task fixes three issues:

1. `two/different managers/stakeholders` are currently treated as operational disruption by themselves, which wrongly turns normal working-style questions into scenarios.
2. The literal `risk` exclusion inside working-style routing is topic-specific and should be replaced with a structural contextual-setting rule.
3. `resolve/resolving/resolution` were unnecessarily added to the generic work-method vocabulary and should be removed.

After this pass, STOP static Router expansion. The next step is live validation.

---

# 1. Architectural principle

The Router may use deterministic phrase/token rules to identify INTENT STRUCTURE.

It must not hard-code:

```
question phrase -> Matrix item
question phrase -> STAR story
competency phrase -> specific evidence
```

Good Router logic describes structures such as:

```
past-event framing
concrete disruption premise
future-role/contextual hypothetical framing
self-directed habitual working method
explicit experience inquiry
explicit verified-gap trigger
```

Avoid accumulating rules such as:

```
"different stakeholders" -> scenario
"risk" -> not working style
"conflict" -> scenario
```

Topic words must not independently determine intent unless they are genuine explicit boundary triggers already covered by gapBridge logic.

---

# PART A — Scope

## 2. Expected production file

Only:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`

Expected tests:

- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`
- `StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift` only for real Router -> Retriever integration
- `StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift` only if an existing test fixture must be updated to preserve the same state-machine invariant after the Router semantics change; do not change production AppCoordinator code

Do NOT modify production code in:

- `KnowledgeRetriever.swift`
- `KnowledgeItem.swift`
- `PromptBuilder.swift`
- `AppCoordinator.swift`
- `QuestionAssembler.swift`
- `Matrix.md`
- `knowledge.json`
- Interview Profile code
- Overlay/UI
- RealtimeClient
- Info.plist
- run.sh
- audio/signing/Keychain/TCC

Do NOT add embeddings, external classifiers, a second LLM, or topic-to-story mappings.

---

# PART B — Multi-party actor cues are NOT disruption by themselves

## 3. Current problem

`hasOperationalDisruption` currently treats these as direct disruption cues:

```
two managers
two stakeholders
different managers
different stakeholders
```

That is too broad.

These are normal working-style questions:

```
How do you manage different stakeholders?
How do you communicate with different stakeholders?
How do you work with two managers?
How would you coordinate with two stakeholders?
```

The mere existence of multiple/different people does not create an incident or scenario.

## 4. Required structural replacement

Remove the four actor phrases above from the direct `hasOperationalDisruption` phrase list.

If they are needed to preserve genuine scenario recognition, model them as a separate neutral multi-party cue, conceptually:

```
hasMultiPartyActorCue
```

A multi-party cue must become disruption only when COMBINED with a genuine conflict/pressure signal.

For example:

```
multi-party actor
+
conflicting/competing priorities
-> disruption
```

But:

```
multi-party actor only
-> NOT disruption
```

Do not create a new giant actor/topic vocabulary.

Reuse only the small existing actor concepts if needed.

---

# PART C — Preserve genuine multi-party scenarios compositionally

## 5. Required scenario behavior

These must remain scenarios:

```
Two managers give you conflicting priorities. How would you handle that?
Suppose two managers gave you conflicting priorities. How would you handle it?
How would you handle a conflict between two urgent stakeholder requests?
Different stakeholders give you competing requests just before a deadline. What do you do?
```

The reason must be a real disruption structure such as:

```
explicit scenario starter
OR
conflicting/competing/urgent request pressure
OR
multi-party actor + conflicting/competing priorities
OR
deadline/operational disruption premise
```

Do NOT restore actor phrases as standalone disruption shortcuts.

Also preserve the established contrast:

```
How would you handle conflicting priorities?
-> hypothetical
```

It should NOT become scenario merely because the words `conflicting priorities` appear without a concrete incident/multi-party premise.

---

# PART D — Normal multi-party working style must route personalExperience

## 6. Required direct Router cases

These exact prompts must classify:

```
How do you manage different stakeholders?
How do you communicate with different stakeholders?
How do you work with two managers?
How would you coordinate with two stakeholders?
How do you manage two stakeholders with different expectations?
```

Expected:

```
primary == .personalExperience
```

These questions ask about normal working method, not a specific disruption.

Use real:

```swift
router.classify(text)
```

No manual route construction.

---

# PART E — Replace literal "risk" exclusion with structural contextual hypothetical framing

## 7. Current anti-pattern

The current working-style signal contains:

```swift
containsWord("risk")
```

as a direct exclusion.

That is topic-specific and violates the structural design goal.

It also means the Router is treating the word `risk` itself as an intent signal.

Remove this literal `risk` exclusion.

Do NOT replace it with another topic word such as:

```
hazard
safety
fatigue
compliance
WHS
```

## 8. Preserve the rail-fatigue question safely using STRUCTURE

The existing question:

```
How would you manage fatigue risk in a rail environment?
```

should remain a general future/conditional approach question rather than being treated as a claim of specific prior rail experience.

Use a generic contextual-setting structure, not the word `risk`.

Preferred concept:

```
How would you ...
+
explicit contextual setting such as "in a/an/the ... environment/setting/context"
-> hypothetical/contextual approach
```

Implement this as a compact compositional helper if needed, for example conceptually:

```
hasHowWouldContextualSetting
```

It should be based on grammar/context framing, not domain nouns.

Examples that should be treated as contextual hypothetical questions:

```
How would you manage fatigue risk in a rail environment?
How would you coordinate teams in a distributed environment?
How would you organise priorities in a new operational setting?
```

Expected primary:

```
.hypothetical
```

Do not hard-code `rail`, `fatigue`, `risk`, or `distributed`.

## 9. Preserve habitual present-tense working style

The structural contextual hypothetical rule must not swallow normal present-tense method questions.

For example:

```
How do you manage stakeholders in a matrix environment?
How do you coordinate teams in different regions?
```

Expected:

```
.personalExperience
```

The key distinction is the future/conditional `How would you...` contextual-setting framing, not the domain topic.

---

# PART F — Remove unnecessary resolve vocabulary

## 10. Current issue

The prior commit added:

```
resolve
resolves
resolving
resolution
```

to `workMethodWords`.

This is broader than necessary and can turn technical problem-resolution questions into generic personal working-style questions.

Remove those four words from `workMethodWords`.

The existing positive case:

```
What is your approach to resolving conflict between stakeholders?
```

must still classify `.personalExperience`.

It should pass because of the existing self-directed `your approach to` structure, not because `resolving` is globally treated as a generic work-method verb.

Add an adversarial case such as:

```
How would you resolve an API authentication error?
```

This must NOT become `.personalExperience` solely because of `resolve`.

Preserve the appropriate current factual/hypothetical classification.

---

# PART G — Preserve existing working-style coverage

## 11. All prior cases must remain green

Keep these existing cases:

```
How do you normally work across different teams?
How do you manage stakeholders?
How do you organise your work when several areas need attention?
How would you describe the way you support operations?
How do you coordinate with different functions and teams?
How do you organize your workload?
How do you prioritize competing tasks?
How do you prioritise competing tasks?
What's your approach to working with different teams?
How would you describe your working style?
How would you manage stakeholders?
How would you coordinate with different teams?
How would you organise your workload?
How would you communicate with different functions?
How would you prioritise competing tasks?
```

Expected:

```
.personalExperience
```

unless an explicit contextual setting / disruption / role-entry premise changes the intent.

Do not replace or remove these tests.

---

# PART H — Preserve precedence

## 12. Precedence remains exactly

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

Do not reorder it.

Required guards:

### Scenario

```
Two managers give you conflicting priorities. How would you handle that?
How would you handle a conflict between two urgent stakeholder requests?
How would you coordinate the response if a carrier strike delayed urgent shipments?
```

-> `.scenario`

### Behavioural

```
Tell me about a time you had to manage conflict between stakeholders.
Tell me about a time you handled conflicting priorities.
```

-> `.behavioural`

### GapBridge

```
Have you used SAP?
```

-> `.gapBridge`

### Hypothetical

```
How would you handle conflicting priorities?
How would you approach your first 90 days in this role?
How would you manage fatigue risk in a rail environment?
```

-> `.hypothetical`

### PersonalExperience

```
How do you manage different stakeholders?
How would you manage stakeholders?
What ERP systems have you used?
```

-> `.personalExperience`

---

# PART I — Router -> Retriever production-path tests

## 13. Real integration cases

At minimum exercise these through:

```swift
let route = router.classify(text)
let retrieved = retriever.retrieve(
    question: question,
    route: route
)
```

Cases:

```
How do you manage different stakeholders?
How do you communicate with different stakeholders?
How would you manage stakeholders?
```

Expected:

```
route.primary == .personalExperience
retrieved.exampleCandidates.isEmpty == false
retrieved.itemIDs does not contain only profile.core
retrieved.exampleCandidates.count <= 6
all candidates are non-boundary .personalExperience items
ordering deterministic
```

Do NOT manually construct routes.

Retriever production code must remain unchanged.

---

# PART J — Unknown contextual-domain safety test

## 14. Preserve safe handling of rail-fatigue approach

For:

```
How would you manage fatigue risk in a rail environment?
```

Expected Router:

```
primary == .hypothetical
```

With no active Interview Profile context in the existing unit test, Retriever should continue to produce a safe compact verified fallback rather than fabricate rail-specific experience.

Preserve the semantic safety invariant:

- no invented rail-specific item;
- no claim of verified rail-fatigue experience;
- non-empty verified grounding;
- future/conditional answer path.

If an existing test name says "Scenario" but the expected route is now explicitly `.hypothetical`, rename the TEST NAME/comment for accuracy, but do not weaken the assertions.

Do not modify Retriever production logic.

---

# PART K — AppCoordinator regression fixture

## 15. Preserve stale-context state-machine coverage

The existing AppCoordinator regression uses:

```
How would you manage fatigue risk in a rail environment?
```

as a profile-core-only successful turn.

If the new structural hypothetical route with no active profile still returns only `profile.core`, keep the fixture unchanged.

If test setup causes a different safe retrieval shape, replace ONLY the fixture question with another deterministic profile-core-only unknown factual question while preserving exactly the same state-machine assertions:

```
previous context remains during streaming
failed Q2 preserves previous context
successful fallback-only Q2 clears previous context
Q3 cannot resurrect stale Q1 context
```

Do not weaken those assertions.

Do not modify AppCoordinator production code.

---

# PART L — Adversarial Router tests

## 16. Required contrast set

Add direct Router tests for all of these contrasts:

```
How do you manage different stakeholders?
-> personalExperience

How do you communicate with different stakeholders?
-> personalExperience

Two managers give you conflicting priorities. How would you handle that?
-> scenario

How would you handle conflicting priorities?
-> hypothetical

How would you manage fatigue risk in a rail environment?
-> hypothetical

How do you manage stakeholders in a matrix environment?
-> personalExperience

What is your approach to resolving conflict between stakeholders?
-> personalExperience

How would you resolve an API authentication error?
-> must not be personalExperience
```

Also retain existing factual/adversarial cases.

---

# PART M — Implementation discipline

## 17. Keep this structural and small

Preferred shape:

1. separate neutral multi-party actor cues from disruption;
2. combine multi-party cues with actual conflict/pressure to create disruption;
3. remove literal `risk` exclusion;
4. add one compact modal contextual-setting helper for `How would you ... in a/an/the ... environment/setting/context`;
5. remove `resolve*` from workMethodWords;
6. add contrast tests.

Do not add more competency/topic words.

Do not add more story phrases.

Do not grow `hasOperationalDisruption` with a new long list.

Do not introduce a general NLP/parser subsystem.

---

# PART N — Focused tests and build

## 18. Run focused tests

Run:

- QuestionRouterTests
- KnowledgeRetrieverTests
- AppCoordinatorRegressionTests if touched or affected

Then run the safe suite.

Run Debug and Release builds with:

```
CODE_SIGNING_ALLOWED=NO
```

Do NOT run:

- `./run.sh`
- installed app
- live OpenAI requests

---

# PART O — Pre-commit audit

## 19. Verify all of the following

1. `two managers` is not a direct disruption cue by itself.
2. `two stakeholders` is not a direct disruption cue by itself.
3. `different managers` is not a direct disruption cue by itself.
4. `different stakeholders` is not a direct disruption cue by itself.
5. genuine multi-party conflict scenario still routes scenario.
6. `How do you manage different stakeholders?` routes personalExperience.
7. `How do you communicate with different stakeholders?` routes personalExperience.
8. `How would you handle conflicting priorities?` remains hypothetical.
9. literal `risk` working-style exclusion removed.
10. rail-fatigue contextual question routes hypothetical structurally.
11. no rail/fatigue/risk topic hard-code added elsewhere.
12. `resolve/resolving/resolution` removed from workMethodWords.
13. approach-to-resolving-conflict still routes personalExperience.
14. technical API resolve question does not route personalExperience.
15. prior working-style corpus remains green.
16. Router precedence unchanged.
17. Router->Retriever integration uses real router.classify.
18. Retriever production unchanged.
19. PromptBuilder production unchanged.
20. AppCoordinator production unchanged.
21. Assembler unchanged.
22. Matrix.md unchanged.
23. knowledge.json unchanged.
24. UI/Overlay unchanged.
25. Info.plist unchanged.
26. no embeddings / second LLM / external classifier.
27. no question->story mapping.
28. no unrelated changes.

---

# PART P — Commit

## 20. Commit and push

Commit message:

```
Clean up router intent composition
```

Push to `main`.

Do not squash or rewrite prior commits.

---

# PART Q — Completion report

## 21. Report exactly

Provide:

1. commit SHA;
2. changed files;
3. exact multi-party actor/disruption composition rule;
4. proof actor plurality no longer independently implies scenario;
5. exact contextual-setting hypothetical rule;
6. proof literal `risk` exclusion removed;
7. proof no replacement rail/fatigue/risk topic hard-code;
8. proof `resolve*` removed from workMethodWords;
9. result for `How do you manage different stakeholders?`;
10. result for `How do you communicate with different stakeholders?`;
11. result for `Two managers give you conflicting priorities. How would you handle that?`;
12. result for `How would you handle conflicting priorities?`;
13. result for `How would you manage fatigue risk in a rail environment?`;
14. result for `How do you manage stakeholders in a matrix environment?`;
15. result for `What is your approach to resolving conflict between stakeholders?`;
16. result for `How would you resolve an API authentication error?`;
17. Router->Retriever integration results;
18. proof Retriever production unchanged;
19. proof PromptBuilder/AppCoordinator production unchanged;
20. proof Matrix/knowledge unchanged;
21. proof UI/Overlay unchanged;
22. exact tests added/changed;
23. focused test results;
24. QuestionRouterTests count/result;
25. KnowledgeRetrieverTests count/result;
26. AppCoordinatorRegressionTests result;
27. safe-suite XCTest count/result;
28. Debug build result;
29. Release build result;
30. HEAD/origin-main sync;
31. working-tree status;
32. deviations.

---

# PART R — STOP CONDITION

After this commit:

DO NOT continue adding theoretical Router phrase coverage.

DO NOT add more static synonyms unless live testing demonstrates a systematic failure.

The next step is:

```
./run.sh
-> live Router + Retriever validation
-> freeze Router/Retriever if live tests pass
-> then begin the separate adaptive-overlay UI task
```

Any future Router change must be justified by an observed live systematic failure, not by speculative phrase enumeration.
