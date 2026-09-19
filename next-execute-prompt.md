# Next Execute Prompt — Final Router Generalization Follow-up

## Objective

Apply one small, focused follow-up to the current QuestionRouter hardening.

This task exists because post-implementation review of commit `57c59c8a3b2b9bf042aec0934bf4f55066851ff8` found two remaining generalization weaknesses:

1. routing phrases and normalized interviewer text are not always in the same normalization space, especially for contractions such as:
   - let's
   - you're
   - you'd
   - you'll
   - you've
2. scenario/future-role detection still relies too heavily on enumerated phrases/domain nouns for some natural unseen interviewer wording.

Do NOT redesign the router again. Do NOT widen scope.

Priority:
correctness > generalization > regression safety > minimal runtime overhead > minimal diff

Base state:
- repository: `fredcu/InterviewAssist`
- expected starting HEAD: `57c59c8a3b2b9bf042aec0934bf4f55066851ff8`
- current test count: 180 XCTest methods total = 175 safe/no-Keychain + 5 AppCoordinatorRegressionTests
- existing 83-case paraphrase corpus already passes
- existing live Profile / SAP-boundary / one-model architecture must remain untouched

---

## 1. Scope

Modify ONLY:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`
- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`

Do not modify any other file.

If you believe another production file must change, STOP and report why rather than widening scope.

Protected areas include, but are not limited to:
- TextNormalizer.swift
- KnowledgeRetriever.swift
- PromptBuilder.swift
- QuestionAssembler.swift
- RealtimeClient.swift
- Config.swift
- Interview Profile files
- Matrix files
- audio/VAD code
- run.sh
- signing/TCC/Keychain files

---

## 2. Fix contraction / normalization mismatch

Current routing first calls `TextNormalizer.normalize(questionText)`.

That normalization removes punctuation/apostrophes.

Therefore:
- `let's say` becomes approximately `let s say`
- `you're given` becomes approximately `you re given`
- `you'd` becomes approximately `you d`

But some production signal lists still contain raw contracted phrases such as:
- `"let's say"`
- `"you're given"`

Those rules are not actually matching the normalized representation and may only appear to work because another fallback signal happens to rescue the test.

Fix this systematically.

Preferred approach:
- keep the shared `TextNormalizer.swift` untouched;
- add a very small QuestionRouter-local normalization/canonicalization helper;
- use the SAME routing normalization for both interviewer input and routing phrase literals.

The helper may expand common interviewer-facing contractions before calling `TextNormalizer.normalize`.

At minimum handle relevant forms robustly, including straight and curly apostrophes where practical:
- let's -> let us
- you're -> you are
- you'd -> you would
- you'll -> you will
- you've -> you have
- can't -> cannot
- couldn't -> could not
- wouldn't -> would not
- shouldn't -> should not
- won't -> will not

Do not build a general English NLP engine.
Only add the small set needed for robust interview routing.

Important:
- phrase literals passed to `containsPhrase` must go through the same routing normalization;
- do not compare raw punctuation-bearing phrases against already-normalized interviewer text;
- preserve `s&op` handling.

Do not add a runtime dictionary lookup over the regression corpus.

---

## 3. Harden generic future-role detection

The following natural question should route as hypothetical even though it was not part of the original 83-case corpus:

```
If you join us, what are the first things you'd want to understand?
```

Expected:
- primary = `.hypothetical`
- not `.factualBackground`

The logic should generalize because it combines:
- role-entry context;
- prospective/modal intent;
- future action/outcome concept.

Extend future-action concepts conservatively to cover ideas such as:
- learn
- understand
- identify
- decide
- familiarise / familiarize
- evaluate
- map
- get to know

Do NOT let these words alone trigger hypothetical.

Examples:
- `What do you understand about inventory accuracy?`
  must NOT become hypothetical merely because it contains `understand`.
- `How did you decide what to expedite?`
  must NOT become hypothetical if it is clearly asking about a past event.
- `What would you want to understand first if you joined us?`
  SHOULD be hypothetical.

Require composition with future modal / role-entry / future-time context.

---

## 4. Harden generic scenario detection

The following unseen natural interviewer wording should route as scenario:

```
You're faced with two urgent requests from different managers. How do you choose which to tackle first?
```

Also:

```
Let's say your manager changes your priorities at the last minute. How do you choose what to do first?
```

Expected:
- primary = `.scenario`

Do NOT solve this by adding these full sentences.

Improve scenario composition so it recognizes:

### Generic premise / disruption cues
Examples of concepts:
- you are faced with
- you encounter
- you receive
- someone changes
- something changes unexpectedly
- competing/conflicting requests
- urgent requests
- last-minute change
- unexpected problem
- conditional/imagined setup

### Generic decision/action inquiry
Examples of concepts:
- how do/would you choose
- how do/would you decide
- how do/would you prioritise / prioritize
- which would you tackle/address first
- what is your first step
- what do/would you do first
- how do/would you respond/handle/manage

Use compositional signals, not domain-specific nouns.

A scenario must still have BOTH:
- an imagined/conditional/problem premise; and
- a response/decision/action inquiry.

Do not turn every `if` sentence into scenario.

---

## 5. Protect future-role questions from scenario overreach

Scenario still has precedence over hypothetical, so avoid incorrectly treating role-entry projections as incidents.

These must remain hypothetical:

```
If you joined us tomorrow, what would you learn first?
If you joined this team, how would you decide your first priorities?
When you start in this role, what would you want to understand first?
If selected, what would you focus on in your first month?
```

A role-entry premise is NOT an operational scenario merely because it begins with `if`.

If useful, introduce a small shared internal signal for role-entry/future-tenure context so scenario logic can explicitly exclude it.

Do not change QuestionType or downstream API.

---

## 6. Preserve boundary precedence

Do not regress explicit boundaries.

These must still work:

```
What experience do you have with SAP?
-> gapBridge + personalExperience

How would you get up to speed with SAP?
-> gapBridge primary, hypothetical secondary

The role uses SAP. How comfortable would you be learning it?
-> gapBridge primary

Have you configured a WMS?
-> gapBridge

Have you worked with WMS?
-> personalExperience, NOT gapBridge
```

No change to Matrix truth or answer policy is allowed.

---

## 7. Add a small OUT-OF-CORPUS regression extension

Keep the existing 83-case corpus unchanged unless a current expected result is demonstrably wrong.

Add approximately 12–20 NEW cases specifically targeting the review findings.

The new cases must include at least:

### Contraction / normalization
- `Let's say priorities change unexpectedly. How would you respond?` -> scenario
- `You’re faced with two urgent requests. How do you choose which to tackle first?` -> scenario
- `If you join us, what are the first things you'd want to understand?` -> hypothetical
- curly-apostrophe variants for at least one `you’re` / `you’d` case

### Future-role
- `If you joined us tomorrow, what would you learn first?` -> hypothetical
- `When you start in this role, what would you want to understand first?` -> hypothetical
- `What would you want to map out during your first few weeks?` -> hypothetical
- `How would you decide where to make an early impact here?` -> hypothetical

### Scenario
- `You're faced with two urgent requests from different managers. How do you choose which to tackle first?` -> scenario
- `Let's say your manager changes your priorities at the last minute. How do you choose what to do first?` -> scenario
- `You receive two conflicting urgent requests. Which would you tackle first and why?` -> scenario
- `An unexpected issue appears just before a deadline. What is your first step?` -> scenario

### Negative / contrast
- `What do you understand about inventory accuracy?` -> NOT hypothetical
- `Would you tell me what you understand about WMS?` -> NOT hypothetical solely due to polite modal
- `How did you decide what to expedite in your previous role?` -> NOT hypothetical
- `If you joined us, what ERP experience would you bring?` -> hypothetical primary + personalExperience secondary if current semantics support it

These are tests, not production lookup data.

Do NOT copy the new test sentences verbatim into production rule arrays.

---

## 8. Self-audit existing production signal arrays

Before finishing, inspect the Router for all apostrophe-bearing phrase literals or contractions.

Confirm that every phrase literal is interpreted in the same normalized/canonical space as interviewer input.

Specifically search for:
- apostrophes
- curly apostrophes
- `'re`
- `'d`
- `'ll`
- `'ve`
- `let's`

Do not leave silent dead rules.

Also inspect whether `containsPhrase` currently does:
- normalized-question vs raw-phrase comparison.

If so, fix that centrally rather than patching each string manually.

---

## 9. Runtime requirements

Must remain:
- synchronous
- local
- deterministic
- no LLM call
- no network
- no embedding
- no disk I/O
- no runtime corpus lookup

No wall-clock microbenchmark test is required.

Keep regexes precompiled where relevant and avoid pathological patterns.

The extra normalization/string work must remain negligible relative to the existing live path.

---

## 10. Test and build

Run focused QuestionRouter tests first.

Then run the safe suite:

```bash
cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test
```

Then run Debug and Release builds with:

```
CODE_SIGNING_ALLOWED=NO
```

Do NOT:
- run `./run.sh`
- launch/install Stealth.app
- run live OpenAI tests
- modify Keychain/TCC
- run AppCoordinatorRegressionTests in this task unless explicitly required by an actual compile/test dependency

---

## 11. Diff review before commit

Before committing, verify:

1. only QuestionRouter.swift and QuestionRouterTests.swift changed;
2. production phrase matching uses consistent normalization;
3. straight/curly contraction variants do not depend on accidental fallbacks;
4. the two concrete review failures now route correctly:
   - `If you join us, what are the first things you'd want to understand?` -> hypothetical
   - `You're faced with two urgent requests from different managers. How do you choose which to tackle first?` -> scenario
5. `Let's say your manager changes your priorities at the last minute. How do you choose what to do first?` -> scenario;
6. role-entry `if you joined...` questions remain hypothetical, not scenario;
7. SAP/WMS boundaries still pass;
8. original 83-case corpus remains green;
9. no test corpus was copied into production;
10. no new model/network/disk dependency exists.

---

## 12. Commit

Commit message:

```
Fix router normalization and scenario generalization
```

Push to `main`.

---

## 13. Completion report

Report:

1. commit SHA;
2. changed files;
3. exact routing-normalization/canonicalization design;
4. how contraction handling works for straight and curly apostrophes;
5. how scenario detection was generalized without domain whitelisting;
6. how future-role detection was expanded without over-triggering;
7. exact result for the three review questions;
8. number of newly added regression cases and new total corpus size;
9. focused QuestionRouter test result;
10. safe-suite result and total XCTest method count;
11. Debug build result;
12. Release build result;
13. confirmation original 83-case corpus still passes;
14. confirmation SAP/WMS boundary tests still pass;
15. runtime dependency status;
16. protected-file status;
17. HEAD/origin-main sync;
18. any deviation from this prompt.

Do not make unrelated changes.
