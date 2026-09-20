# Next Execute Prompt — Gemini — Phase 6F.1: Phone Mode Review Fix

## 0. Execution target

Use **Gemini** for this repair pass.

This is **not** a Phone Mode redesign. The feature already exists in production code at:

```text
9d7775ad066d9ebd5bc5a571e6ed8008b91cc700
Add phone interview mic mode
```

The purpose of this pass is to fix the concrete defects found in independent review, add the missing regression evidence, and leave Standard Mode unchanged.

The prompt file itself may be a later documentation-only commit. Before editing code, record:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -4 --oneline
```

Confirm that no unexpected production changes exist after `9d7775a`. Preserve user changes. Do not overwrite an unexpected dirty worktree.

---

## 1. Read before editing

Read the current implementation first, especially:

```text
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift
StealthApp/Sources/Stealth/Interview/QuestionRouter.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
StealthApp/Sources/Stealth/Stores/TranscriptStore.swift
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
StealthApp/Sources/Stealth/StealthApp.swift
StealthApp/Sources/Stealth/Overlay/OverlayView.swift
StealthApp/Tests/StealthTests/AppCoordinatorRegressionTests.swift
StealthApp/Tests/StealthTests/QuestionAssemblerTests.swift
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
StealthApp/project.yml
README.md
docs/ARCHITECTURE.md
docs/INTERVIEW_ASSIST_DESIGN.md
```

Also inspect existing retrieval/profile/reference regression tests before changing behavior.

Do not blindly implement the example code in this prompt. Use the smallest implementation that satisfies the invariants and fits the current source.

---

## 2. Review finding to fix — P1

### Problem

Phone Mode correctly treats Mac-microphone input as mixed conversation:

```text
Interviewer question
Fred answer
Interviewer next question
```

All of those chunks are physically stored as `.you`.

The current implementation correctly sends that mixed conversation to the final Realtime answer model, but it also does this:

```text
full mixed segment
    -> QuestionRouter
    -> KnowledgeRetriever
```

That is too noisy.

Example:

```text
Phone mic line 1:
I haven't used SAP directly, but I have worked with Pronto and IFS.

Phone mic line 2:
Why are you interested in Komatsu?
```

The actual current interviewer question is the second line.

However, routing/retrieval over the whole mixed segment can be dominated by:

```text
SAP
Pronto
IFS
used
```

and therefore select ERP / boundary context instead of an open-ended role-fit path.

The final model may still infer the latest interviewer question, but by then local routing, retrieval, profile-context decisions, and previous-retrieval state may already be wrong.

This is a relevance defect. It is not a justification to add diarization or another model call.

---

## 3. Required P1 behavior

Separate these two concepts in Phone Mode:

```text
A. Mixed conversation context
   = bounded unconsumed Phone/mic conversation
   = may contain BOTH speakers
   = sent to the final answer model for conversational interpretation

B. Local routing/retrieval hint
   = a narrow latest Phone/mic chunk or equally conservative tail
   = used only for QuestionRouter / KnowledgeRetriever / local route decisions
   = NOT claimed to be verified speaker identity
```

### Required design properties

1. **Do not run QuestionRouter over the full mixed Phone segment.**
2. **Do not run KnowledgeRetriever over the full mixed Phone segment.**
3. Keep the full bounded mixed segment in the final answer request.
4. Keep exactly **one** answer-model request.
5. Do not add a speaker-classification call.
6. Do not add diarization.
7. Do not add biometric/voice identification.
8. Do not infer that the latest chunk is guaranteed to be the interviewer.
9. The final model remains responsible for identifying the most recent actual interviewer prompt from mixed context.
10. Matrix evidence and explicit boundaries remain the only authority for Fred's personal facts.

### Preferred low-risk local hint

The safest default is the **latest new microphone transcript line**.

Why:

- it sharply reduces contamination from Fred's preceding answer;
- it usually contains the newest interviewer question;
- if it is only a short follow-up fragment, existing previous-retrieval continuity can still assist;
- the final model still sees the bounded mixed conversation and can reconstruct the full prompt.

If the current code supports an equally small, deterministic latest-tail helper that is demonstrably safer, that is acceptable.

Do **not** create a heuristic that pretends to identify speakers.

---

## 4. Prompt structure after the fix

Phone Mode should make the distinction explicit.

A good conceptual shape is:

```text
PHONE LOCAL ROUTING HINT
---
<latest captured phone/mic chunk>
---

RECENT PHONE / MIXED CONVERSATION
---
<bounded unconsumed mixed conversation>
---
```

Exact labels may differ.

The Phone-only system instruction must say, in substance:

```text
- The routing hint is only a local relevance hint from the latest captured mic chunk.
- It is not a guaranteed speaker label and is not verified personal evidence.
- Use the RECENT PHONE / MIXED CONVERSATION to identify the most recent interviewer question/request.
- Answer that interviewer prompt.
- VERIFIED EVIDENCE and BOUNDARIES remain authoritative for Fred's personal facts.
- ACTIVE INTERVIEW ROLE is relevance/emphasis only.
```

Do not weaken the existing Answer Policy.

Do not change Standard-mode prompt bytes/semantics unless a test proves an unavoidable compatibility need.

---

## 5. Local state after the fix

For Phone Reply, distinguish variables conceptually, for example:

```text
phoneMixedConversation
phoneRoutingHint
route
retrieved
```

The exact names are up to the implementation.

Use the narrow routing hint for:

- `QuestionRouter.classify(...)`;
- `KnowledgeRetriever.retrieve(...)`;
- route-dependent Active Profile prompt decisions;
- the new successful `PreviousRetrievalContext.questionText` for this Phone turn, unless current continuity logic requires another equally safe representation.

Use the mixed conversation for:

- final model conversational context;
- identifying the actual latest interviewer prompt.

Do not store the whole mixed conversation as verified evidence.

The Phone consumed marker remains tied to the latest new mic line and must still commit **only after successful suggestion completion**.

Failed/incomplete/cancelled requests must leave the Phone turn retryable.

---

## 6. Required regression for the contamination bug

Add a direct test reproducing the reviewed failure.

Example transcript:

```text
Phone:
I haven't used SAP directly, but I have worked with Pronto and IFS.

Phone:
Why are you interested in Komatsu?
```

Expected:

- Phone Reply is accepted without any `.them` line;
- local routing input is the latest prompt/hint, not the complete mixed segment;
- route reflects the latest question (expected open-ended/role-fit behavior according to the current router);
- the final request still contains BOTH lines in the Phone mixed conversation section;
- the mixed SAP/Pronto/IFS text does not force the local retrieval path to become an ERP/SAP request merely because it occurred in Fred's preceding speech;
- Active Interview Profile behavior follows the latest question's route;
- no transcript text is promoted to verified evidence.

If asserting an exact item list is brittle, assert the deterministic properties that establish the fix: routing question text, route, prompt sections, and absence of inappropriate boundary/retrieval contamination where stable.

Also add a second case proving the narrow hint still retrieves correctly when the new interviewer question actually is a systems question, e.g.:

```text
Phone:
...previous unrelated candidate answer...

Phone:
What ERP systems have you used? What about SAP?
```

Expected:

- local hint/route is based on the latest systems question;
- ERP/SAP verified evidence/boundary retrieval still works;
- mixed conversation remains present for the final model.

---

## 7. P2 — menu-bar microphone state

The overlay already prevents muting the microphone in Phone Mode.

The menu-bar UI currently still derives its label from persisted `micEnabled`, so Phone Mode can misleadingly display:

```text
Unmute Mic (You)
```

even though Phone Mode has already forced the microphone capture path on.

Fix the menu-bar presentation.

Required behavior:

### Standard Mode

Keep existing behavior:

```text
Mute Mic (You)
or
Unmute Mic (You)
```

and allow the toggle normally.

### Phone Mode

Display a clear disabled state such as:

```text
Microphone Required (Phone)
```

or equivalent.

Do not mutate the persisted Standard-mode `micEnabled` preference merely to make the label look correct.

Returning to Standard Mode must restore the user's normal Standard mic preference.

---

## 8. Missing lifecycle regression

The existing Phone test currently proves mode flags, but does not adequately prove the actual startup routing contract.

Add a focused test/seam proving that the production startup decision used by `AppCoordinator.start()` is:

### Standard

```text
systemAudio start     = yes
systemRealtime        = yes
mic path              = only if micEnabled
```

### Phone

```text
systemAudio start     = NO
systemRealtime        = yes, suggestion transport only
micRealtime           = yes
mic capture           = yes
```

Phone must be able to reach its intended listening state without `systemAudio.isCapturing`.

### Implementation constraint

Do not introduce a large protocol/dependency architecture solely for this test.

Acceptable low-risk approaches include:

- a tiny startup-plan value that is **actually consumed by `start()`** and directly unit tested;
- a minimal existing-style DEBUG spy seam around startup decisions;
- another equally small deterministic seam.

Do not touch `AudioCaptureManager` or `MicCaptureManager` internals unless the current source proves it is unavoidable.

Do not open a real OpenAI socket merely for this unit test.

---

## 9. Standard Mode must remain frozen

Do not change Standard behavior.

Required regressions remain:

```text
ScreenCaptureKit -> Them
optional mic     -> You
QuestionAssembler uses Them turn
QuestionRouter uses interviewer turn
KnowledgeRetriever uses interviewer turn
Option+Space consumes only on success
failed request is retryable
active profile hot-switches on next request
Reference generation remains Standard-only as currently implemented
```

Do not broaden this repair into general cleanup.

---

## 10. Truth and profile invariants

All existing truth rules remain mandatory:

```text
Matrix verified facts / boundaries
    > Active Interview Profile relevance/emphasis
    > live Phone mixed transcript
```

Phone transcript must never:

- become Matrix truth;
- become KnowledgeStore truth;
- override an explicit boundary;
- become a profile fact;
- automatically become an Unverified Reference input if Phone Reference generation is currently disabled;
- turn a JD requirement into Fred's experience.

Keep Phone automatic Reference generation disabled unless there is a compelling reason to change it. This repair does not require enabling it.

Profile hot-switching must still affect the very next Phone Reply without:

- restart;
- Realtime reconnect solely for profile change;
- Matrix regeneration;
- disk read on the hot path.

---

## 11. Do not modify these areas

Do not:

- add Core Audio Process Tap;
- use Continuity Call APIs;
- answer the iPhone call on the Mac;
- redesign `RealtimeClient`;
- move suggestions to `micRealtime`;
- implement diarization;
- implement voice recognition;
- add another LLM call;
- change model names;
- change transcription model;
- change VAD thresholds;
- change Matrix facts;
- change bundled `knowledge.json`;
- change Interview Profile persisted schema;
- change Reference promotion architecture;
- change signing identity/bundle ID;
- refactor unrelated UI;
- rewrite historical validation documents.

Leave the existing `project.yml` changes from the Phone implementation alone unless an actual build/test defect requires a focused correction.

---

## 12. Focused tests required

At minimum, ensure coverage for:

1. **Phone mixed contamination regression**
   - prior candidate SAP/ERP speech;
   - new open-ended Komatsu question;
   - route/retrieval driven by latest hint;
   - full mixed context still sent.

2. **Phone positive systems regression**
   - prior unrelated speech;
   - new ERP/SAP question;
   - ERP/SAP routing/retrieval still works.

3. **Phone truth isolation**
   - mixed transcript claims direct SAP use;
   - verified boundary still appears and remains authoritative.

4. **Phone consumed marker**
   - no consume before success;
   - failure leaves retryable;
   - success commits latest Phone marker;
   - immediate repeat with no new mic line is blocked.

5. **Phone active profile hot switch**
   - next request uses new profile immediately.

6. **Phone startup routing**
   - ScreenCaptureKit system audio is not started/required;
   - mic path required;
   - suggestion transport retained.

7. **Phone menu mic state**
   - if practical as pure/state/UI test;
   - at minimum make the code path deterministic and reviewable.

8. **Standard regression**
   - existing Standard tests remain unchanged and green.

9. **Unverified Reference isolation**
   - existing Reference regression suites stay green.

Do not delete or weaken existing tests to make this pass.

---

## 13. Full automated gate

Run from `StealthApp`:

```sh
xcodegen generate
```

Then remove/reuse result bundle safely and run the full suite:

```sh
rm -rf /tmp/InterviewAssist-phone-mode-fix-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phone-mode-fix-debug \
  -resultBundlePath /tmp/InterviewAssist-phone-mode-fix-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

- exact exit status;
- exact test count;
- failures;
- skips;
- result bundle path.

Do not claim PASS unless the command exits 0.

Then build:

### Debug

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phone-mode-fix-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

### Release

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-phone-mode-fix-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Both must exit 0.

---

## 14. Manual/live gate

Do **not** invent manual results.

This Gemini repair pass may stop after automated tests/builds and source review.

Unless Fred explicitly performs/provides them during this run, report these as:

```text
NOT EXECUTED
```

- installed signed app test;
- real iPhone speakerphone call;
- live Phone transcription;
- live Phone Option+Space answer;
- Safari Standard regression;
- Teams Standard regression.

Do not launch a real interview call automatically.

---

## 15. Documentation

Update documentation only if the P1 distinction is not already clear.

The docs should accurately state:

```text
Phone Mode:
- Mac mic captures mixed room conversation.
- A narrow latest mic chunk is used only as a local routing/retrieval hint.
- The bounded mixed conversation is sent to the final model.
- The model identifies the actual latest interviewer prompt.
- No speaker identity is inferred.
- Matrix/boundaries remain truth authority.
```

Keep documentation changes minimal.

---

## 16. Pre-commit audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Specifically inspect for accidental changes to:

```text
Matrix.md
knowledge.json
Config model settings
VAD settings
AudioCaptureManager.swift
MicCaptureManager.swift
RealtimeClient architecture
Reference persistence
Interview Profile persistence/schema
bundle identifier/signing
```

Any such change requires a concrete defect-based justification. Prefer none.

---

## 17. Commit / push

If the focused regression tests, full XCTest suite, Debug build, Release build, and diff audit all pass:

```text
preferred commit message:
Fix phone mode routing context
```

Push to `main`.

Then verify:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
git log -4 --oneline
```

Required:

- HEAD == origin/main;
- clean worktree.

---

## 18. Acceptance criteria

This repair is accepted only if all are true:

1. Phone Mode no longer routes/retrieves from the entire mixed conversation.
2. Phone Mode has a narrow deterministic local routing/retrieval hint.
3. Full bounded mixed conversation is still supplied to the answer model.
4. Final model remains responsible for identifying the actual latest interviewer prompt.
5. No extra LLM call exists.
6. No diarization/speaker identification exists.
7. Previous Fred speech cannot dominate a new unrelated interviewer question's local route/retrieval.
8. A real new ERP/SAP question still retrieves the correct verified systems evidence/boundaries.
9. Matrix/boundary truth isolation remains intact.
10. Phone consumed marker semantics remain success-only.
11. Phone menu-bar mic state is no longer misleading.
12. Phone startup does not start/require ScreenCaptureKit.
13. Phone startup requires the existing mic path.
14. `systemRealtime` remains the suggestion transport.
15. Standard Mode behavior remains regression-compatible.
16. Active Interview Profile hot-switch still applies on the next request.
17. Phone automatic Reference generation remains safely isolated/disabled as currently intended.
18. Full XCTest suite exits 0.
19. Debug build exits 0.
20. Release build exits 0.
21. `git diff --check` passes.
22. HEAD == origin/main after push.
23. Worktree is clean.
24. Live/manual gates are reported accurately and never fabricated.

---

## 19. Completion report

Report:

1. starting production commit;
2. execution HEAD before edits;
3. final commit;
4. exact files changed;
5. exact P1 root cause;
6. exact routing-hint implementation;
7. exact mixed-context implementation;
8. which text enters QuestionRouter;
9. which text enters KnowledgeRetriever;
10. which text enters PromptBuilder/final Realtime request;
11. what is stored in PreviousRetrievalContext for Phone;
12. consumed-marker behavior;
13. menu-bar mic-state fix;
14. Phone startup test/seam design;
15. contamination regression result;
16. positive ERP/SAP Phone regression result;
17. Matrix/boundary isolation result;
18. active-profile hot-switch result;
19. Standard regression result;
20. Reference isolation result;
21. full XCTest command + count + pass/fail/skip;
22. xcresult path;
23. Debug build result;
24. Release build result;
25. docs changed;
26. `git diff --check` result;
27. manual/live gates still NOT EXECUTED;
28. HEAD / origin-main;
29. worktree status;
30. residual risks.

Stop after this repair pass.
