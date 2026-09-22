# Next Execute Prompt — Interview Pack Phase 3.1: Live Runtime Safety Hardening

Baseline: `3bbcc487aae4411c35b99e30e253fe574c27b3d9` on `main`.

Phase 3 implementation at `2cd504a5a55e9b84f0a8361a4fbf38d4cd2c27f4` is structurally strong and passed its reported local gates, but independent review found four correctness/safety gaps that must be closed before Phase 4 Active Interview UI.

Read first:
- `docs/INTERVIEW_PACK_DESIGN.md`
- `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`
- `docs/ARCHITECTURE.md`
- `InterviewPackAnswerContext.swift`
- `InterviewPackStore.swift`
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
- transactional pack state commit on successful `response.done`;
- PACK_MISS verified Matrix fallback;
- AI REFERENCE — UNVERIFIED only for uncovered personal-history questions with no usable verified example;
- AI Reference badge in overlay, but not inside copied answer text;
- Unverified Reference store remains outside live retrieval;
- no direct STAR search;
- no PACK_BROAD candidate mode;
- no Active Interview management UI yet.

Do not redesign the architecture.

---

## 2. Fix active-pack deactivate/reactivate state leakage

Current defect:

`AppCoordinator` resets pack state when a **different active non-nil key** is observed during a later Reply request.

However:

```text
Pack A active
-> Q06 commits
-> deactivate Pack A
-> optionally run legacy/Matrix turns
-> reactivate the same Pack A
-> next Reply
```

can retain the old `packStateKey` / Q06 family because no non-nil key change was observed.

This violates the state boundary: deactivation and reactivation must start a fresh Pack conversation.

Required:

- activation, deactivation, deletion of the active pack, and active-pack source replacement must invalidate committed and pending pack state;
- deactivate -> reactivate same pack before another Reply must still reset;
- source-fingerprint change for the active pack must reset;
- failed/successful streaming semantics remain transactional;
- no old Q/B parent may resurrect after any active-pack lifecycle break.

Preferred approach:
- observe `InterviewPackStore` published active selection / pack collection changes in AppCoordinator, or introduce an explicit monotonic store revision that AppCoordinator observes;
- do not rely only on comparing the current non-nil key inside `requestSuggestion`.

Tests:

1. Pack A Q06 committed -> deactivate -> reactivate same Pack A -> `Why?` must not resolve to Q06.
2. Pack A Q06 committed -> deactivate -> one Matrix Reply -> reactivate same Pack A -> no old family.
3. active pack replaced in-place with a changed source fingerprint -> family resets before next Reply.
4. active pack changes while a Reply is streaming -> old proposed family must not be committed into the new active-pack context.
5. normal same-pack successful follow-up continuity remains intact.

---

## 3. Explicit verified boundary must suppress fictional past-story fallback

Current risk:

`InterviewPackMissFallback.decide` considers route + usable verified example, but does not consult:

- `retrieved.provenance.hasExplicitBoundaryTrigger`;
- `.gapBridge` route / secondary gapBridge.

This means a personal-history Pack miss in a confirmed no-direct-experience area can enter `aiReferenceUnverified`.

That is not acceptable.

Rule:

```text
PACK_MISS
+ personal-history wording
+ explicit verified boundary trigger or gapBridge
=> boundary-safe verified/bridge answer
=> source = matrixFallback
=> NO fictional past-event AI reference
```

Examples:
- “Tell me about a time you led an SAP implementation.”
- “Give me an example of a formal RFP/tender you led.”
- any other question whose VERIFIED Matrix explicitly says not to claim that past experience.

The answer can still be useful:
- state the verified limitation accurately;
- bridge to adjacent real experience;
- explain approach/transferability where appropriate.

But it must not create a fictional first-person past event that directly conflicts with a confirmed boundary.

Implementation:
- extend `InterviewPackMissFallback.decide` or the caller with boundary/gap awareness;
- reuse existing `RetrievalProvenance.hasExplicitBoundaryTrigger` and `QuestionRoute` gap semantics;
- do not add another classifier;
- do not weaken boundary triggers.

Tests:
- Pack miss + behavioural/personal + explicit SAP boundary -> `.matrixFallback`, no AI Reference badge.
- Pack miss + formal tender/RFP boundary -> `.matrixFallback`.
- ordinary uncovered behavioural with no boundary -> still `.aiReferenceUnverified`.
- scenario/general miss -> remains professional/matrix fallback.

---

## 4. Remove rolling recent transcript from standard Pack/AI-reference prompts

Current mismatch:

- `buildPackRequest` accepts/appends `recentContext`;
- `buildAIReferenceRequest` also accepts/appends `recentContext`;
- the AI-reference code comment says its source is “turn, role, and boundaries only”.

For standard interview mode, the rolling transcript is unnecessary on a prepared Pack hit and is undesirable in the fictional-reference generator because it can reintroduce unrelated prior speech / provenance.

Required standard-mode contract:

### Prepared Pack hit
Input may contain:
- current interviewer turn;
- selected prepared answer / exact follow-up;
- parent follow-ups only when contextual continuation needs them;
- exact Primary-evidence STAR only;
- pack boundaries;
- triggered VERIFIED hard boundaries;
- timing/presentation guidance.

Do not append normal rolling `RECENT CONVERSATION CONTEXT`.

### AI REFERENCE — UNVERIFIED
Input may contain:
- current interviewer turn;
- target company/role if needed;
- applicable pack + VERIFIED boundaries.

Do not append standard rolling recent transcript.

### Phone mode
Phone mode may keep the bounded mixed conversation needed to identify the current interviewer prompt, but the prompt must label it clearly as conversational context only, never personal evidence.

Tests:
- standard pack hit request contains no `RECENT CONVERSATION CONTEXT`;
- standard AI-reference request contains no `RECENT CONVERSATION CONTEXT`;
- a sentinel placed in prior transcript does not appear in either standard request;
- phone-mode mixed-conversation behavior remains unchanged and explicitly non-evidentiary.

Do not remove current-turn text.

---

## 5. Resolve linked Primary-evidence STAR by exact ID, never prefix

Current code:

```swift
pack.starStories.first { block.primaryEvidence?.hasPrefix($0.id) == true }
```

is prefix-ambiguous.

For example, if both `STAR 1` and `STAR 10` exist, `Primary evidence: STAR 10` can resolve to `STAR 1` depending on array order.

Required:

- normative authoring uses exactly one story ID in `Primary evidence`;
- resolve case-insensitively after whitespace normalization by exact story ID;
- `STAR 1` must not match `STAR 10`;
- `Knowledge`, `Opening - no STAR required`, etc. resolve to no linked story;
- do not fall back to a prefix guess.

Tests:
- STAR 1 and STAR 10 both present; Q points to STAR 10 -> links STAR 10 only.
- Q points to STAR 1 -> links STAR 1 only.
- Reserve STAR exact link works.
- non-story Primary evidence -> nil.
- malformed/nonexistent story ID -> nil (parser warning/error only if current design already requires it; do not invent a fatal rule in this pass unless documented).

---

## 6. Re-check pack-hit boundary isolation

Keep `KnowledgeRetriever.boundaryGuard(for:)` boundary-only.

Regression tests must still prove:
- SAP Pack Q gets no-direct-SAP hard boundary;
- technical-ownership follow-up gets ownership boundary;
- no ordinary Matrix evidence/story is attached on a Pack hit;
- no Interview Profile Focus/Support content appears;
- no previous Matrix spoken answer appears;
- no ReferenceStore content appears.

---

## 7. Re-check transactional state

After the lifecycle reset fix, preserve:

- proposed Q/B family advances only on successful `response.done`;
- realtime error discards pending family;
- Pack hit clears previous Matrix context only on success;
- AI-reference clears previous Matrix context only on success;
- Matrix fallback maintains existing previous-context semantics;
- Recap / Follow-up hotkey modes do not mutate Pack family.

Add a regression for active-pack lifecycle change during an in-flight reply.

---

## 8. No UI work

Do not implement:
- Active Interview import window;
- menu replacement of Interview Profiles;
- pack editor;
- recent-pack menu;
- history provenance UI.

Those belong to Phase 4+.

---

## 9. Documentation

Update `docs/ARCHITECTURE.md` only if needed to describe the hardened behavior that actually exists.

Do not rewrite target design except for a concrete contradiction; the design authority was already clarified before this pass.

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
`3bbcc487aae4411c35b99e30e253fe574c27b3d9`

If origin/main advanced intentionally, inspect and use the latest clean main. Never reset newer work.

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
Harden Interview Pack live routing state and fallback
```

Push origin/main.

Stop after Phase 3.1. Do not start Phase 4 UI.

---

## 12. Final report

Report:

1. starting/final SHA;
2. changed files;
3. active-pack lifecycle reset mechanism;
4. deactivate/reactivate-same-pack regression result;
5. in-flight active-pack switch result;
6. explicit-boundary AI-reference suppression rule;
7. SAP/tender boundary regressions;
8. standard pack prompt recent-context isolation;
9. standard AI-reference recent-context isolation;
10. phone-mode context result;
11. exact Primary-evidence STAR resolution;
12. pack-hit Matrix/Profile/Reference isolation regressions;
13. focused test count/result;
14. full Debug total/failures;
15. Release result;
16. git diff --check;
17. confirmation no branch;
18. confirmation Phase 4 UI was not started.

Stop after the report.
