# Next Execute Prompt — Interview Pack Phase 3.1: Focused Live Runtime Hardening

Baseline: `1989294bfb49625136d64992b0d50c2a1ffb5766` on `main`.

Phase 3 live routing is accepted in principle. This pass is intentionally narrow: fix only the remaining runtime safety/correctness issues that matter in the real interview workflow.

The intended live workflow is:

```text
before interview
-> select/activate one interview pack
-> start listening
-> keep that same pack for the whole interview
-> stop interview
```

Do not add deactivate/reactivate observers, store revisions, mid-stream pack-switch machinery, or other lifecycle complexity for workflows we do not use.

Read first:
- `docs/INTERVIEW_PACK_DESIGN.md`
- `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`
- `docs/ARCHITECTURE.md`
- `InterviewPackAnswerContext.swift`
- `AppCoordinator.swift`
- `PromptBuilder.swift`
- `KnowledgeRetriever.swift`
- Phase 3 tests

Work directly on `main`. Do not create a branch.

Do not start Phase 4 UI.

---

## 1. Preserve accepted Phase 3 behavior

Keep all of these:

- Pack-first live Reply path;
- current-parent follow-up -> Questions -> Broad Questions -> PACK_MISS;
- Q/B-only pack family state;
- prepared pack hit bypasses normal Matrix story competition and Profile Focus/Support;
- boundary-only Matrix guard on pack hits;
- transactional pack family commit on successful `response.done`;
- realtime error discards the pending family transition;
- PACK_MISS verified Matrix fallback;
- AI REFERENCE — UNVERIFIED only for uncovered personal-history questions with no usable verified example;
- AI Reference badge in overlay, but not inside copied answer text;
- Unverified Reference store remains outside live retrieval;
- no direct STAR search;
- no PACK_BROAD candidate mode;
- no Active Interview management UI yet.

Do not redesign the architecture.

---

## 2. Explicit verified boundary must suppress fictional past-story fallback

Current risk:

`InterviewPackMissFallback.decide` primarily considers route + usable verified example. A personal-history Pack miss in a confirmed no-direct-experience area can therefore enter `aiReferenceUnverified`.

That must not happen.

Use the existing truth signals:

- `retrieved.provenance.hasExplicitBoundaryTrigger`;
- primary/secondary `.gapBridge` route semantics;
- existing VERIFIED Matrix boundary/bridge content.

Required rule:

```text
PACK_MISS
+ past personal/behavioural question
+ explicit verified boundary trigger OR gapBridge
=> boundary-safe verified/bridge answer
=> source = matrixFallback
=> NO fictional past-event AI reference
```

Examples:

- “Tell me about a time you led an SAP implementation.”
- “Give me an example of a formal RFP/tender you led.”
- any question whose VERIFIED Matrix explicitly says Fred must not claim that experience.

The fallback answer should still be useful:

- state the verified limitation accurately;
- bridge to adjacent real experience;
- explain transferable approach where appropriate.

But do not fabricate a first-person past event that conflicts with the verified boundary.

Implementation constraints:

- extend `InterviewPackMissFallback.decide` or its caller;
- reuse existing provenance/route signals;
- do not add a new classifier;
- do not weaken existing boundary triggers.

Required tests:

1. Pack miss + behavioural/personal + explicit SAP boundary -> `.matrixFallback`, no AI Reference badge.
2. Pack miss + formal tender/RFP boundary -> `.matrixFallback`.
3. Pack miss + `.gapBridge` -> no fictional past-story mode.
4. ordinary uncovered behavioural with no boundary -> still `.aiReferenceUnverified`.
5. scenario/general miss -> remains professional/matrix fallback.

---

## 3. Remove rolling recent transcript from standard Pack prompts

Current code can append normal `RECENT CONVERSATION CONTEXT` to a prepared Pack hit.

For standard interview mode, remove that rolling context from the Pack-specific prompt.

A prepared Pack request should contain only the information needed for the selected prepared block:

- current interviewer turn;
- selected prepared answer OR exact prepared follow-up;
- parent answer/follow-ups only when required for contextual continuity;
- exact linked Primary-evidence STAR when present;
- pack Do Not Overclaim boundaries;
- triggered VERIFIED hard boundaries;
- timing/presentation guidance.

Do not include the standard rolling recent transcript.

Reason:

The selected Q/B family already provides the conversation state. Rolling transcript can reintroduce unrelated prior Matrix answers or other spoken content and weaken grounding.

Required tests:

1. standard Pack exact request contains no `RECENT CONVERSATION CONTEXT`;
2. standard Pack follow-up request contains no rolling context;
3. place a sentinel in prior transcript/context and prove it does not enter the Pack request;
4. current interviewer turn remains present.

---

## 4. Remove rolling recent transcript from standard AI Reference prompts

The AI Reference prompt should be narrower still.

For standard interview mode, an `AI REFERENCE — UNVERIFIED` request may contain only:

- current interviewer turn;
- target company/role if useful;
- applicable pack boundaries;
- applicable VERIFIED hard boundaries.

Do not include the standard rolling recent transcript.

The generated sample must not inherit prior prepared/Matrix answers as pseudo-evidence.

Required tests:

1. standard AI-reference request contains no `RECENT CONVERSATION CONTEXT`;
2. a sentinel in prior transcript/context does not enter the request;
3. current turn remains present;
4. target role and boundaries remain present where expected.

### Phone mode exception

Phone mode may keep its bounded mixed-conversation input because the shared microphone needs context to identify the latest interviewer prompt.

Keep that behavior, but ensure the prompt/instructions describe it as conversational routing context only, never personal evidence.

Add a regression that phone-mode mixed context still works after the standard-mode cleanup.

---

## 5. Resolve linked Primary-evidence STAR by exact ID, never prefix

Current code uses prefix logic equivalent to:

```swift
block.primaryEvidence?.hasPrefix(story.id)
```

That is ambiguous:

```text
STAR 1
STAR 10
```

`Primary evidence: STAR 10` can accidentally resolve `STAR 1`.

Required:

- normative authoring uses exactly one story ID in `Primary evidence`;
- normalize case/whitespace;
- resolve by exact story ID equality only;
- `STAR 1` must never match `STAR 10`;
- `Reserve STAR` exact match must work;
- non-story values such as `Knowledge` or `Opening - no STAR required` -> no linked story;
- nonexistent/malformed story IDs -> no linked story;
- do not fall back to prefix matching.

Required tests:

1. STAR 1 and STAR 10 both exist; Q points to STAR 10 -> STAR 10 only.
2. Q points to STAR 1 -> STAR 1 only.
3. Reserve STAR exact link -> correct.
4. `Primary evidence: Knowledge` -> nil.
5. unknown story ID -> nil.

---

## 6. Re-check Pack-hit isolation

Preserve and re-run regressions proving a prepared Pack hit does not regain old retrieval contamination.

Required:

- SAP Pack Q receives the no-direct-SAP hard boundary;
- technical-ownership follow-up receives the ownership boundary;
- no ordinary Matrix story/evidence is attached;
- no Interview Profile Focus/Support content is attached;
- no previous Matrix spoken answer appears;
- no ReferenceStore content appears;
- linked STAR is only the exact Primary evidence story.

Do not broaden `boundaryGuard(for:)` into normal evidence retrieval.

---

## 7. Preserve transactional family semantics — no new lifecycle machinery

Keep the existing transaction behavior:

- proposed Q/B family advances only on successful `response.done`;
- realtime error discards pending family;
- Pack hit clears previous Matrix context only on success;
- AI-reference clears previous Matrix context only on success;
- Matrix fallback preserves its existing previous-context rules;
- Recap / Follow-up hotkey modes do not mutate Pack family;
- `stop()` / a new interview session clears conversational state as already designed.

Do NOT add tests or code for:

- deactivate -> reactivate same pack during one interview;
- active-pack switching while an answer is streaming;
- Combine observers solely for pack activation lifecycle;
- monotonic InterviewPackStore revisions;
- hot-swapping interview packs during a live session.

These are outside the intended product workflow.

---

## 8. No Phase 4 UI work

Do not implement:

- Active Interview import/upload window;
- menu replacement of Interview Profiles;
- recent-pack menu;
- pack editor;
- history provenance UI.

Those belong to the next phase after this pass is accepted.

---

## 9. Documentation

Update `docs/ARCHITECTURE.md` only if needed to reflect behavior that actually changes in this pass.

Do not add lifecycle machinery back into the target docs.

---

## 10. Gates

Before editing:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Expected starting HEAD:

```text
1989294bfb49625136d64992b0d50c2a1ffb5766
```

If origin/main intentionally advanced, inspect and use the latest clean main. Never reset newer work.

Run focused:

- Interview Pack parser/retriever/store/state tests;
- InterviewPackAnswerPathTests;
- InterviewPackCoordinatorTests;
- AppCoordinatorRegressionTests;
- PromptBuilderTests;
- KnowledgeRetrieverTests;
- ReferenceEligibilityTests;
- ReferenceCoordinatorRegressionTests;
- UnverifiedReferenceIsolationTests.

Then:

```sh
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-pack-phase3-1-tests /tmp/InterviewAssist-pack-phase3-1-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-phase3-1-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-phase3-1-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required: exit 0 and 0 failures.

Then:

```sh
rm -rf /tmp/InterviewAssist-pack-phase3-1-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-phase3-1-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage build stamps, result bundles, DerivedData or local artifacts.

---

## 11. Commit/push

Work directly on `main`.
Do not create a branch.

Only commit/push after all gates pass.

Suggested commit:

```text
Harden Interview Pack boundary and prompt isolation
```

Push `origin/main`.

Stop after Phase 3.1. Do not start Phase 4 UI.

---

## 12. Final report

Report:

1. starting/final SHA;
2. changed files;
3. explicit-boundary AI-reference suppression rule;
4. SAP/tender/gapBridge regression results;
5. standard Pack prompt recent-context isolation;
6. standard AI-reference prompt recent-context isolation;
7. phone-mode mixed-context result;
8. exact Primary-evidence STAR resolution;
9. Pack-hit Matrix/Profile/Reference isolation regressions;
10. transactional family-state regression result;
11. focused test count/result;
12. full Debug total/failures;
13. Release result;
14. `git diff --check`;
15. confirmation no branch;
16. confirmation no deactivate/reactivate or mid-stream pack-switch machinery was added;
17. confirmation Phase 4 UI was not started.

Stop after the report.
