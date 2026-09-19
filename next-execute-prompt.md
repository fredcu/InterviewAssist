# Next Execute Prompt — Remove Legacy Domain-Word Scenario Fallback

## Objective

Perform one final Router-only cleanup starting from:

`1d977ab9cb0a8e87c21c5217eece5647327e006e`
`Clean up router intent composition`

The structural Router design is now in place. Do NOT redesign it and do NOT add more phrase coverage.

There is one remaining freeze blocker: an old scenario fallback still treats supply-chain domain nouns as scenario intent.

Current legacy logic:

```swift
// Domain-word fallback to ensure backward compatibility
if hasActionOrDecisionInquiry &&
   (
       norm.contains("supplier")
       || norm.contains("customer order")
       || norm.contains("inventory")
       || norm.contains("shortage")
       || norm.contains("delay")
       || norm.contains("due next week")
   ) {
    return true
}
```

This violates the current Router principle:

```
domain noun alone != scenario

concrete disruption/problem premise
+
action/decision inquiry
= scenario
```

Examples currently at risk:

```
How do you manage suppliers?
How do you manage inventory?
How do you manage customer orders?
How would you manage suppliers?
```

These are normal working-style / operating-method questions and must not be promoted to `.scenario` simply because they contain a supply-chain noun.

After this task passes, STOP static Router changes and proceed directly to live validation.

---

# 1. Scope

Expected production file:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`

Expected test files:

- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`
- `StealthApp/Tests/StealthTests/KnowledgeRetrieverTests.swift` only for Router -> Retriever production-path integration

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

Do NOT add:

- embeddings;
- a second LLM;
- external classification;
- competency-to-story mappings;
- domain-specific story mappings;
- new Matrix aliases;
- new personal facts.

---

# PART A — Remove the legacy domain-word scenario fallback

## 2. Required production change

Delete the entire legacy block:

```swift
// Domain-word fallback to ensure backward compatibility
if hasActionOrDecisionInquiry &&
   (
       norm.contains("supplier")
       || norm.contains("customer order")
       || norm.contains("inventory")
       || norm.contains("shortage")
       || norm.contains("delay")
       || norm.contains("due next week")
   ) {
    return true
}
```

Do NOT replace it with:

- another domain noun list;
- a supplier-specific exception;
- an inventory-specific exception;
- a customer-order-specific exception;
- a new topic whitelist.

The existing structural scenario rules are sufficient.

---

# PART B — Preserve structural scenario detection

## 3. Genuine scenarios must continue to work

The following must remain `.scenario`:

```
Suppose a supplier misses a critical delivery. What would you do?

How would you handle an inventory shortage?

Imagine customer orders are due next week and stock is delayed. What would you do?

How would you manage a supplier delay affecting a critical customer order?

How would you coordinate the response if a carrier strike delayed urgent shipments?

Two managers give you conflicting priorities. How would you handle that?
```

They should be classified through existing structural signals such as:

- explicit scenario starter;
- concrete operational disruption;
- observation/problem premise;
- conditional disruption;
- multi-party conflict;
- action/decision inquiry.

Do NOT preserve them by reintroducing a domain-word fallback.

---

# PART C — Required working-style contrast cases

## 4. Exact direct Router cases

Add tests for all of these exact prompts:

```
How do you manage suppliers?
How would you manage suppliers?
How do you manage inventory?
How would you manage inventory?
How do you manage customer orders?
How would you manage customer orders?
How do you coordinate suppliers?
How do you manage supplier relationships?
```

Expected:

```
primary == .personalExperience
```

Use:

```swift
router.classify(text)
```

Do not manually construct routes.

The reason must be structural working-style intent:

```
self-directed working-method framing
+
generic work-method action
```

not domain-topic mapping.

---

# PART D — Domain noun alone must not imply scenario

## 5. Add explicit negative assertions

For the working-style cases above, assert where useful that:

```
route.primary != .scenario
```

The core invariant is:

```
supplier
inventory
customer order
```

must not independently create scenario intent.

Likewise, do not treat the mere presence of:

```
shortage
delay
```

as a domain-word fallback.

Those terms may still legitimately participate in existing `hasOperationalDisruption` structural logic.

Do not remove them from real disruption detection.

---

# PART E — Preserve existing Router contrast semantics

## 6. Existing structural cases must remain unchanged

Keep all current tests green for:

### Working style

```
How do you manage different stakeholders?
How do you communicate with different stakeholders?
How would you manage stakeholders?
How do you manage stakeholders in a matrix environment?
What is your approach to resolving conflict between stakeholders?
```

-> `.personalExperience`

### Hypothetical

```
How would you handle conflicting priorities?
How would you manage fatigue risk in a rail environment?
How would you resolve an API authentication error?
How would you approach your first 90 days in this role?
```

-> `.hypothetical`

### Scenario

```
Two managers give you conflicting priorities. How would you handle that?
How would you handle a conflict between two urgent stakeholder requests?
How would you coordinate the response if a carrier strike delayed urgent shipments?
```

-> `.scenario`

### Behavioural

```
Tell me about a time you handled conflicting priorities.
Tell me about a time you had to manage conflict between stakeholders.
```

-> `.behavioural`

### Gap bridge

```
Have you used SAP?
```

-> `.gapBridge`

Do not change Router precedence.

---

# PART F — Router -> Retriever production-path integration

## 7. Required integration tests

At minimum run these through the real production path:

```
How do you manage suppliers?
How do you manage inventory?
How do you manage customer orders?
```

Use:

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
all candidates are non-boundary .personalExperience items
ordering is deterministic
```

Do NOT manually construct `.personalExperience`.

Retriever production code must remain unchanged.

---

# PART G — Preserve Retriever behavior

## 8. Do not touch Retriever production

This task is Router-only.

Do not modify:

- lexical thresholds;
- precise-match confidence;
- grouped fallback;
- follow-up continuity;
- previous spoken answer continuity;
- boundary force-inclusion;
- profile fallback;
- candidate caps.

If a new test fails because of Retriever production behavior, STOP and report the failure rather than changing Retriever.

---

# PART H — Tests

## 9. Focused tests

Run:

- QuestionRouterTests
- KnowledgeRetrieverTests
- AppCoordinatorRegressionTests

Then run the full safe XCTest suite.

Use the current repository-standard test procedure.

Do NOT weaken or replace existing regression assertions.

Do NOT delete existing contrast tests.

---

# PART I — Builds

## 10. Build verification

Run:

```
xcodebuild build -project StealthApp/Stealth.xcodeproj -scheme Stealth -configuration Debug CODE_SIGNING_ALLOWED=NO
```

and:

```
xcodebuild build -project StealthApp/Stealth.xcodeproj -scheme Stealth -configuration Release CODE_SIGNING_ALLOWED=NO
```

Both must succeed.

Do NOT run:

- `./run.sh`
- the installed app
- live OpenAI calls

---

# PART J — Pre-commit audit

## 11. Verify all of the following

1. legacy domain-word scenario fallback removed completely;
2. no equivalent supplier/inventory/customer-order fallback added elsewhere;
3. `How do you manage suppliers?` -> personalExperience;
4. `How would you manage suppliers?` -> personalExperience;
5. `How do you manage inventory?` -> personalExperience;
6. `How would you manage inventory?` -> personalExperience;
7. `How do you manage customer orders?` -> personalExperience;
8. `How would you manage customer orders?` -> personalExperience;
9. supplier relationship / supplier coordination working-style prompts -> personalExperience;
10. explicit supplier-miss scenario remains scenario;
11. inventory-shortage scenario remains scenario;
12. delayed-customer-order scenario remains scenario;
13. carrier-strike scenario remains scenario;
14. multi-party conflict scenario remains scenario;
15. existing working-style corpus remains green;
16. contextual hypothetical corpus remains green;
17. behavioural corpus remains green;
18. gapBridge corpus remains green;
19. Router precedence unchanged;
20. Router -> Retriever tests use real `router.classify(text)`;
21. Retriever production unchanged;
22. PromptBuilder production unchanged;
23. AppCoordinator production unchanged;
24. Assembler unchanged;
25. Matrix.md unchanged;
26. knowledge.json unchanged;
27. UI/Overlay unchanged;
28. Info.plist unchanged;
29. no embeddings / second LLM / external classifier;
30. no question -> story mapping;
31. no unrelated changes.

---

# PART K — Commit

## 12. Commit and push

Commit message:

```
Remove legacy domain scenario fallback
```

Push to `main`.

Do not squash or rewrite previous commits.

---

# PART L — Completion report

## 13. Report exactly

Provide:

1. commit SHA;
2. changed files;
3. exact deleted Router block;
4. proof no equivalent domain-word fallback remains;
5. result for `How do you manage suppliers?`;
6. result for `How would you manage suppliers?`;
7. result for `How do you manage inventory?`;
8. result for `How would you manage inventory?`;
9. result for `How do you manage customer orders?`;
10. result for `How would you manage customer orders?`;
11. result for `Suppose a supplier misses a critical delivery. What would you do?`;
12. result for `How would you handle an inventory shortage?`;
13. result for delayed customer-order scenario;
14. result for carrier-strike scenario;
15. Router -> Retriever integration results;
16. proof Retriever production unchanged;
17. proof PromptBuilder/AppCoordinator production unchanged;
18. proof Matrix/knowledge unchanged;
19. proof UI/Overlay unchanged;
20. exact tests added/changed;
21. QuestionRouterTests count/result;
22. KnowledgeRetrieverTests count/result;
23. AppCoordinatorRegressionTests count/result;
24. full safe-suite XCTest count/result;
25. Debug build result;
26. Release build result;
27. HEAD/origin-main sync;
28. working-tree status;
29. deviations from this prompt.

---

# PART M — Stop condition

After this commit:

DO NOT add more speculative Router phrase coverage.

DO NOT perform another static Router redesign.

If code review passes, the next step is exactly:

```
./run.sh
-> live Router + Retriever validation
-> freeze Router + Retriever if live tests pass
-> begin the separate Adaptive Overlay UI task
```

Any later Router change must be justified by an observed live systematic failure, not by theoretical phrase enumeration.
