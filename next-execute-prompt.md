# Next Execute Prompt — Router Final Micro-Fix

## Objective

Perform one final Router-only micro-fix starting from:

`42d3aa2e695381f0a133f4002a315256e02a0880`
`Harden working-style route classification`

The Router → Retriever integration is now correct. Do NOT redesign it.

Fix only these two remaining Router issues:

1. `"conflict between"` is currently too broad as an operational-disruption trigger and can over-route normal working-style questions to `.scenario`.
2. Generic `"How would you <work-method verb> ...?"` working-style questions are still under-classified because the working-style signal mainly covers `how do you` and descriptive variants.

After this pass, stop static Router expansion and move to live validation.

---

## 1. Scope

Expected production file:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`

Expected tests:

- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`
- `StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift` only for production-path Router → Retriever integration regression

Do NOT modify production code in:

- `KnowledgeRetriever.swift`
- `KnowledgeItem.swift`
- `PromptBuilder.swift`
- `AppCoordinator.swift`
- `QuestionAssembler.swift`
- `Matrix.md`
- `knowledge.json`
- Interview Profile code
- Overlay/UI files
- RealtimeClient.swift
- Info.plist
- run.sh
- signing / Keychain / audio code

Do NOT add embeddings, external classification, a second LLM, or topic-to-story mappings.

---

# PART A — Remove over-broad "conflict between" disruption trigger

## 2. Current issue

The previous Router hardening added:

```swift
"conflict between"
```

to `hasOperationalDisruption`.

That phrase is too broad.

Example:

```
How do you manage conflict between team members?
```

This is a normal working-style / management-method question, not a concrete operational incident scenario.

Likewise:

```
What is your approach to resolving conflict between stakeholders?
```

should not be excluded from working-style routing merely because the phrase contains `conflict between`.

## 3. Required fix

Remove the generic `"conflict between"` phrase from `hasOperationalDisruption`.

Keep the more specific useful disruption cues already added:

```
urgent stakeholder request
urgent stakeholder requests
```

Do not replace `conflict between` with another equally broad conflict word.

The original precedence test must still pass:

```
How would you handle a conflict between two urgent stakeholder requests?
→ primary == .scenario
```

because the concrete `urgent stakeholder requests` premise plus action inquiry is sufficient.

---

# PART B — Support generic "How would you <work method> ...?"

## 4. Current gap

The working-style signal currently handles forms such as:

```
How do you manage stakeholders?
How do you coordinate with different functions?
How would you describe the way you support operations?
What's your approach to working with different teams?
```

But common interview variants can still miss:

```
How would you manage stakeholders?
How would you coordinate with different teams?
How would you organise your workload?
How would you organize your workload?
How would you communicate with different functions?
How would you prioritise competing tasks?
How would you prioritize competing tasks?
```

These are generic personal working-method questions when no concrete disruption, role-entry premise, or future time horizon is present.

## 5. Required implementation

Extend the existing compositional `isWorkingStylePersonalExperience` signal to recognize:

```
how would you + existing generic work-method action
```

Do not create a new topic whitelist.

Reuse the existing `workMethodWords` and existing exclusions.

Conceptually, the working-style self-directed framing should include both:

```
how do you ...
how would you ...
```

while still requiring a generic work-method action/style signal.

Do not make every `how would you` question personalExperience.

The existing higher-precedence and exclusion logic must continue to protect:

- concrete scenario premises;
- operational disruptions;
- role-entry questions;
- future tenure/time-horizon questions;
- gapBridge questions;
- behavioural questions.

---

# PART C — Required positive regression cases

## 6. Add direct Router tests

These exact prompts must classify:

```
How would you manage stakeholders?
How would you coordinate with different teams?
How would you organise your workload?
How would you organize your workload?
How would you communicate with different functions?
How would you prioritise competing tasks?
How would you prioritize competing tasks?
How do you manage conflict between team members?
What is your approach to resolving conflict between stakeholders?
```

Expected:

```
primary == .personalExperience
```

For each, use the real:

```swift
router.classify(text)
```

Do not manually construct routes.

---

# PART D — Required precedence / overreach guards

## 7. Scenario must still win

These exact prompts must remain `.scenario`:

```
How would you handle a conflict between two urgent stakeholder requests?
How would you manage a supplier delay affecting a critical customer order?
How would you coordinate the response if a carrier strike delayed urgent shipments?
```

Expected:

```
primary == .scenario
```

The fix must NOT weaken genuine scenario detection.

## 8. Hypothetical must still win

```
How would you approach your first 90 days in this role?
How would you organise your priorities in your first three months?
```

Expected:

```
primary == .hypothetical
```

## 9. Behavioural must still win

```
Tell me about a time you had to manage conflict between stakeholders.
Tell me about a time you had to prioritise competing requests.
```

Expected:

```
primary == .behavioural
```

## 10. GapBridge must still win

```
Have you used SAP?
How would you manage SAP if you have not used it directly?
```

For the first prompt, expected primary remains `.gapBridge`.

For the second prompt, preserve current documented Router precedence/semantics; do not force a new expectation merely for this task. Add it only if the current Router has a stable existing expectation.

---

# PART E — Factual/adversarial guards

## 11. Do not over-route technical/factual questions

These must NOT become `.personalExperience` solely due to the new `how would you` support:

```
How would inventory turnover be calculated?
How would forecast accuracy be measured?
How would an ERP system normally process a purchase order?
What does WMS stand for?
```

Preserve the appropriate current factual route.

The new signal must remain:

```
self-directed
+
work-method framing
+
generic work-method action
```

not merely:

```
"how would you"
```

---

# PART F — Router → Retriever integration

## 12. Production-path integration tests

At minimum, exercise:

```
How would you manage stakeholders?
How do you manage conflict between team members?
```

through:

```swift
let route = router.classify(text)
let retrieved = retriever.retrieve(
    question: question,
    route: route
)
```

Expected:

```
route.primary == .personalExperience
retrieved.exampleCandidates.isEmpty == false
retrieved.itemIDs does not contain only profile.core
retrieved.exampleCandidates.count <= 6
all candidates are non-boundary personalExperience items
ordering deterministic
```

Do NOT manually construct `.personalExperience`.

Retriever production code must remain unchanged.

---

# PART G — Preserve prior working-style coverage

## 13. Existing positive cases must remain green

Keep all prior working-style cases passing, including:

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
```

Do not weaken or replace these tests.

---

# PART H — Implementation discipline

## 14. Keep the change minimal

Preferred implementation:

1. remove `"conflict between"` from `hasOperationalDisruption`;
2. extend the existing working-style framing to include generic `how would you` while still requiring `hasWorkMethodAction`;
3. add focused regression tests.

Do not add a second working-style classifier.
Do not duplicate the work-method vocabulary.
Do not grow the signal into a large competency taxonomy.
Do not change Router precedence.

If a cleaner tiny refactor reduces duplication, keep it local to `QuestionIntentSignals`.

---

# PART I — Test/build procedure

## 15. Focused tests

Run:

- QuestionRouterTests
- KnowledgeRetrieverTests

Then run the safe suite.

Run AppCoordinatorRegressionTests independently using the existing test procedure even though AppCoordinator production code must be unchanged.

Run Debug and Release builds with:

```
CODE_SIGNING_ALLOWED=NO
```

Do NOT run:

- `./run.sh`
- installed app
- live OpenAI calls

---

# PART J — Pre-commit audit

## 16. Verify all of the following

1. `"conflict between"` removed from generic operational-disruption cues.
2. specific urgent-stakeholder scenario remains scenario.
3. generic `How would you <work method>` working-style variants become personalExperience.
4. generic conflict-management working-style question becomes personalExperience.
5. factual `how would...` questions do not over-route.
6. scenario precedence unchanged.
7. behavioural precedence unchanged.
8. hypothetical precedence unchanged.
9. gapBridge precedence unchanged.
10. prior 10 working-style cases remain green.
11. Router→Retriever integration uses `router.classify(text)`.
12. Retriever production unchanged.
13. PromptBuilder production unchanged.
14. AppCoordinator production unchanged.
15. Assembler unchanged.
16. Matrix.md unchanged.
17. knowledge.json unchanged.
18. Overlay/UI unchanged.
19. Info.plist unchanged.
20. no embeddings / second LLM / external classifier.
21. no unrelated changes.

---

# PART K — Commit

## 17. Commit and push

Commit message:

```
Finalize working-style router coverage
```

Push to `main`.

Do not squash or rewrite prior commits.

---

# PART L — Completion report

## 18. Report exactly

Provide:

1. commit SHA;
2. changed files;
3. exact Router code change;
4. confirmation `"conflict between"` was removed from generic disruption matching;
5. confirmation urgent-stakeholder scenario still routes scenario;
6. exact `How would you...` working-style prompts tested;
7. exact conflict-management working-style prompts tested;
8. exact factual/adversarial prompts tested;
9. result for `How would you manage stakeholders?`;
10. result for `How do you manage conflict between team members?`;
11. result for `How would you handle a conflict between two urgent stakeholder requests?`;
12. Router→Retriever integration results;
13. proof Retriever production unchanged;
14. proof PromptBuilder/AppCoordinator production unchanged;
15. proof Matrix/knowledge unchanged;
16. proof UI/Overlay unchanged;
17. focused test results;
18. QuestionRouterTests count/result;
19. KnowledgeRetrieverTests count/result;
20. safe-suite XCTest count/result;
21. AppCoordinatorRegressionTests result;
22. Debug build result;
23. Release build result;
24. HEAD/origin-main sync;
25. working-tree status;
26. deviations from this prompt.

---

# PART M — Stop condition

After this commit:

- do NOT add more theoretical Router phrase coverage;
- do NOT continue static classification expansion unless live testing reveals a real systematic failure;
- proceed to live validation of Router + Retriever v2;
- only after live validation passes should the separate adaptive-overlay UI task begin.
