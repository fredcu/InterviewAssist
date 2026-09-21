# Next Execute Prompt — Final P0 Truth Alignment + Precise Primary Selection

## Objective

Perform one **small final correction pass** on current InterviewAssist `main` after review of:

```text
cffeffbf539aa9fb1e53f0c4e70baceb8008713b
Isolate precise behavioural examples
```

The architecture introduced in that commit is accepted and must be preserved:

- normal retrieval keeps ordered per-item structure in `selectedItems`;
- grouped fallback still uses `exampleCandidates`;
- precise behavioural answers expose one `PRIMARY VERIFIED EXAMPLE`;
- `primaryBehaviouralItemID` persists follow-up continuity;
- PromptBuilder clause-level grounding rules remain;
- retrieval weights/thresholds/order remain unchanged.

There are only **two substantive defects** to correct:

1. the bundled P0 item still contains evidence/outcome wording stronger than the verified facts and internally inconsistent with the newly corrected boundary;
2. `primaryBehaviouralItemID` is currently chosen as the first selected non-boundary item whenever *any* selected item is precise, rather than the first selected item that is itself precise.

Do not expand scope beyond these defects and their direct tests/documentation.

---

# 1. Accepted baseline — do not redesign

Preserve all work from `cffeffbf...`, including:

```text
RetrievedKnowledge.selectedItems
RetrievedKnowledge.hardBoundaries
RetrievedKnowledge.primaryBehaviouralItemID
PreviousRetrievalContext.primaryBehaviouralItemID
PRIMARY VERIFIED EXAMPLE prompt packaging
precise behavioural follow-up isolation
GROUNDING FIDELITY clause-level rules
```

Do not remove or merge `selectedItems` into `exampleCandidates`.

Do not alter broad grouped fallback semantics.

Do not introduce another model call, post-generation verifier, embeddings, or network dependency.

---

# 2. Part A — Align the bundled P0 truth source

## 2.1 Remaining inconsistency

Current bundled item `erp.stocktake-p0` contains:

### Evidence

```text
Reconciled transactions after the fix to restore accurate opening balances.
```

### Outcome

```text
Avoided inventory count distortion while maintaining critical customer deliveries during a major system outage.
```

But the corrected boundary now says:

```text
Did not resolve the backend lock code or perform the technical fix. Recommended immediate P0 escalation; managed the operational contingency and participated in post-fix validation and reconciliation.
```

The old evidence/outcome can still push the answer model toward stronger or inferred wording such as:

```text
I restored accurate opening balances.
I worked to avoid distorting the inventory count.
To protect the business...
```

That is precisely what live validation showed.

## 2.2 Canonical verified P0 facts

Use the following conservative truth set for the bundled/default P0 item.

### Evidence 1 — incident

Keep the existing incident fact equivalent to:

```text
Encountered a critical ERP system lock immediately prior to an annual stocktake where users could not issue or close inventory transactions.
```

### Evidence 2 — escalation/decision role

Keep:

```text
Recommended immediate P0 incident escalation and supported management decision to postpone the stocktake.
```

Do not strengthen this to Fred personally declaring/escalating the incident or making the postponement decision.

### Evidence 3 — operational contingency

Keep:

```text
Established a temporary manual paper tracking process for critical urgent customer dispatches during the system lock.
```

### Evidence 4 — post-fix validation

Replace the old opening-balance claim with:

```text
After the technical fix, worked with Supply Chain, Finance, and C&I to validate affected transactions and inventory state.
```

Use first-person or third-person grammar as required by the file format/style, but preserve this ownership level.

Do **not** say:

```text
restored accurate opening balances
fixed the backend
resolved the technical issue
```

unless separately verified elsewhere.

### Outcome

Replace the current inferred `Avoided inventory count distortion...` outcome with a conservative verified outcome equivalent to:

```text
Supported delaying the stocktake by about two days so it could proceed on reliable, auditable data.
```

This is the confirmed outcome.

Do not turn it into:

```text
Fred prevented inventory distortion
Fred ensured accuracy
Fred protected the business
```

### Boundary

Keep the corrected boundary semantics from `cffeffbf...`:

```text
Did not resolve the backend lock code or perform the technical fix. Recommended immediate P0 escalation; managed the operational contingency and participated in post-fix validation and reconciliation.
```

A small grammar adjustment is allowed, but ownership semantics must remain unchanged.

---

# 3. Files that must remain source-consistent

Update the repository truth sources/tests that represent this P0 story so they no longer contradict one another.

At minimum inspect/update:

```text
StealthApp/Resources/Knowledge/knowledge.json
StealthApp/Resources/Knowledge/Matrix.md
StealthApp/Tests/StealthTests/KnowledgeStoreTests.swift
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
```

Update other tests/docs only where they contain the superseded P0 wording.

Do not do broad documentation cleanup.

---

# 4. User-local Matrix must remain untouched

Do not automatically modify:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json
```

Do not add startup migration code.

Do not overwrite the current live Matrix from the bundled seed.

The current architecture intentionally loads an existing local `matrix.json` instead of re-bootstrapping it.

Completion report must explicitly say:

```text
LIVE MATRIX P0 TRUTH — MANUAL UPDATE REQUIRED
```

unless the execution environment actually inspects the current live Matrix and proves it already contains the new conservative evidence/outcome/boundary.

If it cannot be inspected:

```text
LIVE MATRIX P0 TRUTH — NOT INSPECTED
```

No automatic mutation is allowed either way.

---

# 5. Part B — Select the first item that is itself precise

## 5.1 Current defect

Current logic is equivalent to:

```swift
let hasPreciseVerifiedMatch = finalItems.contains { item in
    ...
    return isPreciseMatch(scored: scored)
}

let primaryBehaviouralItemID =
    route.primary == .behavioural && hasPreciseVerifiedMatch
    ? finalItems.first { !$0.isBoundary && $0.id != profileFallbackItemID }?.id
    : nil
```

This creates a subtle mismatch.

Example:

```text
Selected Item A
- ranks first overall
- clears normal candidate threshold
- is NOT itself a precise match

Selected Item B
- ranks second
- IS a precise match
```

Then:

```text
hasPreciseVerifiedMatch == true
```

because B is precise, but current code sets:

```text
primaryBehaviouralItemID = A
```

That can make PromptBuilder isolate the wrong event even though retrieval contains the true precise match.

## 5.2 Required fix

For a behavioural route, choose:

> the highest-ranked selected non-boundary item that **itself satisfies the existing `isPreciseMatch(...)` predicate**.

Conceptually:

```swift
let primaryBehaviouralItemID: String?
if route.primary == .behavioural {
    primaryBehaviouralItemID = finalItems.first { item in
        guard item.id != profileFallbackItemID,
              !isBoundary(item),
              let scored = scoredItemsByID[item.id]
        else { return false }

        return isPreciseMatch(scored: scored)
    }?.id
} else {
    primaryBehaviouralItemID = nil
}
```

Exact implementation may differ, but semantics must match.

The global:

```text
hasPreciseVerifiedMatch
```

provenance behavior may remain as-is.

### Critical restriction

This is **not retrieval tuning**.

Do not change:

- `isPreciseMatch` rules;
- lexical scoring;
- route scoring;
- priority boost;
- profile boost;
- thresholds;
- filtering;
- candidate ordering;
- `maxCoreItems`;
- `maxSupportingItems`;
- boundary trigger mapping.

Only correct which already-selected item becomes the precise behavioural primary.

---

# 6. Required regression — first selected item weak, second selected item precise

Add a focused synthetic regression that proves the bug and the fix.

Construct two behavioural items under the existing scoring rules.

## Item A — higher overall rank, non-precise

Design Item A so it:

- clears `minPrePriorityScore`;
- ranks first due to normal priority/route score;
- has only a weak lexical signal;
- does **not** satisfy `isPreciseMatch`.

One valid pattern under the current scorer is:

- one overlapping title token: +6;
- the same single overlapping evidence token: +2;
- total lexical = 8;
- no topic phrase match;
- no alias phrase match;
- only one meaningful overlapping token;
- high priority so its overall rank exceeds Item B.

Do not modify scoring to construct the fixture.

## Item B — lower overall rank, precise

Design Item B so it:

- ranks second overall;
- satisfies an existing precise signal, for example an exact alias phrase (+10);
- is the actual precise behavioural match.

Assertions:

```text
itemIDs[0] == Item A
itemIDs[1] == Item B
provenance.hasPreciseVerifiedMatch == true
primaryBehaviouralItemID == Item B
```

Also assert `selectedItems` ordering stays:

```text
[A, B]
```

This proves:

- retrieval ranking did not change;
- primary-example selection became semantically correct.

---

# 7. PromptBuilder regression for the same case

Using the retrieval result or an equivalent constructed `RetrievedKnowledge`:

- PromptBuilder must expose Item B as `PRIMARY VERIFIED EXAMPLE`;
- Item A's personal-event evidence must not appear in the precise single-example answer block;
- Item B's evidence/outcomes/boundaries must appear;
- no scoring/ranking rewrite is required.

This protects the full path:

```text
ranked retrieval
→ precise-primary selection
→ PRIMARY VERIFIED EXAMPLE
```

---

# 8. Preserve the existing P0 + secondary-event isolation regression

Keep the prior regression where:

```text
P0
+
serial-truncation
```

are both selected.

It must still prove:

- P0 is the primary when P0 itself is the highest-ranked precise item;
- serial-truncation facts remain out of the P0 answer;
- `What was the outcome?` continues P0 only.

Do not weaken that test while adding the weak-first/precise-second case.

---

# 9. P0 source-truth regression

Strengthen bundled P0 source tests so the repo fails if the superseded wording reappears.

Assert `erp.stocktake-p0` does **not** contain:

```text
Reconciled transactions after the fix to restore accurate opening balances.
Avoided inventory count distortion while maintaining critical customer deliveries during a major system outage.
```

Assert it does contain semantics equivalent to:

```text
After the technical fix ... Supply Chain, Finance, and C&I ... validate affected transactions and inventory state
Supported delaying the stocktake by about two days ... reliable, auditable data
Recommended immediate P0 escalation
did not perform the technical fix
```

Use semantic substring assertions rather than requiring one giant byte-for-byte paragraph.

---

# 10. Prompt policy remains unchanged unless a test exposes a real omission

Do not add another large block of system instructions.

The current `GROUNDING FIDELITY` already includes:

- every factual clause must be supported;
- no plausible routine steps;
- no invented actor;
- no unsupported motive/causal relation;
- narrow sequence/object preservation;
- one precise event only.

This task should primarily fix:

```text
truth source
+
primary item selection
```

If PromptBuilder policy does not require a change, leave it alone.

---

# 11. No retrieval-tuning diff gate

Inspect the final diff of:

```text
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
```

The only allowed semantic change in that file is the primary-item selection described above, plus directly necessary testability/refactoring with identical behavior.

There must be no change to:

```text
computeLexical
boundaryTriggers
routeScore
priorityBoost
profileBoost
minPrePriorityScore
strongCurrentLexicalThreshold
candidate filtering
candidate sorting
fallback selection/order
```

`QuestionRouter.swift` and `QuestionAssembler.swift` must remain unchanged.

---

# 12. Focused tests

Run focused tests covering:

- bundled P0 truth;
- precise behavioural selected-item structure;
- weak-first / precise-second primary selection;
- PromptBuilder exposes the true precise primary;
- P0 + serial-truncation isolation;
- P0 precise follow-up continuity;
- WA behavioural regression;
- grouped behavioural fallback;
- grouped personal fallback;
- forecast grounding policy;
- Active Interview Profile compatibility.

Do not stop after focused tests.

---

# 13. Full Debug suite

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-final-grounding-tests
rm -rf /tmp/InterviewAssist-final-grounding-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-final-grounding-tests \
  -resultBundlePath /tmp/InterviewAssist-final-grounding-tests.xcresult \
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

# 14. Release build

Run:

```sh
rm -rf /tmp/InterviewAssist-final-grounding-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-final-grounding-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Record exact result.

---

# 15. Diff audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Verify:

- no scoring changes;
- no threshold changes;
- no candidate-order changes;
- no Router/Assembler changes;
- no user Application Support data;
- no references.json;
- no transcripts;
- no API keys;
- no xcresult/DerivedData;
- no unrelated Runtime Item/Profile changes;
- no `run.sh` changes.

---

# 16. Commit and push

Use one focused commit.

Recommended message:

```text
Align P0 truth and precise primary selection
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

# 17. Manual runtime gate

Do **not** claim final runtime PASS until the live local Matrix has been manually aligned with the corrected P0 facts.

After implementation, report exactly which local Matrix P0 entries Fred needs to update through Knowledge Manager.

Once live Matrix is aligned, re-test with Sydney Trains profile active:

### WA

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Expected:

- WA only;
- narrow sequence wording;
- no P0.

### P0

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Expected:

- P0 only;
- recommendation remains recommendation;
- no invented technical team/developers/IT;
- no claim Fred fixed backend;
- no `opening balances` claim;
- no `avoid inventory distortion` motive claim;
- no serial-truncation second story.

### P0 follow-up

```text
What was the outcome?
```

Expected:

- continues P0 only;
- about-two-day delay / reliable auditable data if present in live Matrix;
- no second event.

### Forecast

```text
Tell me about your role in the forecast review process.
```

Expected:

- ownership boundary preserved;
- no invented routine preparation/communication process.

If manual runtime validation cannot be performed:

```text
MANUAL RUNTIME GATE — NOT EXECUTED
```

---

# Acceptance Criteria

This pass is complete only if all applicable criteria are true:

1. The old P0 `restore accurate opening balances` claim is removed from bundled runtime truth.
2. The old P0 `Avoided inventory count distortion...` outcome is removed.
3. Bundled P0 post-fix evidence reflects validation with Supply Chain, Finance, and C&I.
4. Bundled P0 outcome reflects the approximately two-day stocktake delay and reliable/auditable data.
5. P0 boundary still states Fred did not perform the technical fix.
6. P0 escalation ownership remains recommendation-level.
7. User-local Matrix is not automatically rewritten.
8. `selectedItems` ordering is unchanged.
9. Candidate ranking is unchanged.
10. A weak first-ranked selected item cannot become `primaryBehaviouralItemID` merely because a later item is precise.
11. The highest-ranked item that itself satisfies existing `isPreciseMatch` becomes the behavioural primary.
12. PromptBuilder exposes that true precise item as `PRIMARY VERIFIED EXAMPLE`.
13. Secondary selected event facts remain excluded from the single-example answer.
14. P0 follow-up remains on P0.
15. Grouped fallback semantics remain unchanged.
16. No lexical/route/priority/profile scoring changes.
17. No threshold/filter/order changes.
18. QuestionRouter unchanged.
19. QuestionAssembler unchanged.
20. Existing Grounding Fidelity policy remains intact.
21. focused tests pass.
22. full Debug suite exits 0.
23. Release build exits 0.
24. `git diff --check` passes.
25. main is pushed.
26. HEAD == origin/main.
27. working tree is clean.
28. Live Matrix status is explicitly reported.
29. Manual runtime gate is either passed after live Matrix correction or explicitly NOT EXECUTED.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit SHA/message;
4. changed files;
5. old P0 evidence/outcome removed;
6. new P0 evidence/outcome;
7. P0 boundary status;
8. live Matrix status;
9. exact local P0 entries requiring manual update, if any;
10. primary-selection bug root cause;
11. exact primary-selection fix;
12. weak-first/precise-second test design/result;
13. confirmation selectedItems ranking/order unchanged;
14. P0 + serial isolation result;
15. precise follow-up result;
16. WA regression result;
17. grouped fallback regression result;
18. forecast policy regression result;
19. confirmation scoring/thresholds/order unchanged;
20. confirmation Router/Assembler unchanged;
21. focused test result;
22. full Debug result/test count/xcresult;
23. Release build result;
24. `git diff --check`;
25. HEAD/origin-main;
26. worktree status;
27. manual runtime status;
28. residual risks.

Stop after this final correction. Do not begin another retrieval or prompt-policy redesign.
