# Next Execute Prompt — GPT-5.6 Sol Medium — Phase 6F: Phone Interview Mode

## 0. Objective

Use **GPT-5.6 Sol Medium**.

Implement a **minimal, low-risk Phone Interview Mode** for InterviewAssist so Fred can keep a phone interview on the **iPhone itself in speakerphone mode**, while the Mac runs InterviewAssist and listens through the **existing microphone / `You` capture path**.

Do **not** build a new audio engine.

Do **not** attempt to capture the iPhone/Continuity call directly.

Do **not** use Core Audio Process Tap.

Do **not** redesign the proven Standard interview path.

The key design decision is:

```text
Standard Mode
-------------
System Audio (ScreenCaptureKit) -> Them
Microphone (AVAudioEngine/AEC)  -> You

Phone Mode
----------
iPhone remains the phone endpoint.
iPhone speakerphone -> Mac microphone
Mac microphone -> existing micRealtime / microphone capture path
System-audio capture -> NOT started

The microphone transcript is physically captured through the existing "You"
pipeline, but semantically it is Phone/Mixed conversation context that may
contain BOTH interviewer and candidate speech.
```

The user has already live-tested the problem:

- Safari spoken audio is captured correctly by ScreenCaptureKit as `Them`;
- an iPhone cellular call answered on the Mac is not captured as `Them`;
- while InterviewAssist is already Listening, the Continuity phone call may not even surface on the Mac;
- if the call is connected first, InterviewAssist also cannot reliably obtain the mic side;
- therefore the accepted product solution is **iPhone speakerphone + Mac microphone**, not Continuity Call capture.

At the time this prompt is written, `origin/main` is:

```text
6b332bb27c49255c58074a6a104097f9c5832324
```

Before changing code, record the actual local baseline with:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
```

If the worktree has unexpected user changes, do not overwrite them. Inspect first and preserve them.

---

## 1. Read before editing

Before implementation, read the current code and architecture. At minimum inspect:

```text
README.md
CLAUDE.md
docs/ARCHITECTURE.md
docs/INTERVIEW_ASSIST_DESIGN.md
docs/INTERVIEW_PROFILE_DESIGN.md
docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md

StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
StealthApp/Sources/Stealth/Stores/TranscriptStore.swift
StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift
StealthApp/Sources/Stealth/Interview/QuestionRouter.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Overlay/OverlayView.swift
StealthApp/Sources/Stealth/Support/Config.swift
```

Also inspect the relevant regression tests before deciding exact implementation points.

Do not blindly apply this prompt as a textual patch. Adapt it to the real current code while preserving all requirements below.

---

## 2. Existing architecture that must be preserved

Current production behavior is approximately:

```text
systemAudio (ScreenCaptureKit)
  -> systemRealtime (speaker = .them, suggestion transport)
  -> TranscriptStore

mic (AVAudioEngine + AEC)
  -> micRealtime (speaker = .you, transcription)
  -> TranscriptStore

Option+Space
  -> AppCoordinator.requestSuggestion(.reply)
  -> QuestionAssembler over new Them lines
  -> QuestionRouter
  -> KnowledgeRetriever
  -> active Interview Profile snapshot
  -> PromptBuilder
  -> systemRealtime.requestSuggestion(...)
  -> SuggestionStore
  -> Overlay
```

Important existing product rules:

- Matrix = verified personal truth.
- Interview Profile = relevance / emphasis only.
- JD = role-side source material only.
- Answer Policy / Matrix boundaries always win.
- Full JD is not injected on `Option+Space`.
- Active Profile switching is in-memory and must affect the very next answer request.
- Unverified References are preparation material only until explicit verification/promotion.
- Manual `Option+Space` remains the authoritative answer trigger.
- Standard Mode must remain fully regression-compatible.

Do not weaken any of these rules.

---

## 3. Required new mode state

Add a small runtime mode abstraction, preferably equivalent to:

```swift
enum InterviewAudioMode {
    case standard
    case phone
}
```

Exact naming/location may differ if the current code suggests a better fit.

Requirements:

- default = `.standard`;
- mode is user-selectable from the overlay or another immediately accessible existing control surface;
- switching mode must not require app restart;
- switching mode while not listening must be safe;
- if switching while listening is straightforward and safe, support it cleanly;
- if a live audio-mode switch creates avoidable lifecycle risk, it is acceptable to require Stop -> switch -> Start, but the UI must make that clear;
- do not introduce a large settings subsystem for this feature.

Persistence is optional. Prefer low risk. If adding a UserDefaults value is trivial and safe, it may persist; otherwise defaulting to Standard each launch is acceptable.

---

## 4. UI requirement

Add a compact selector near the existing listening controls, e.g.:

```text
Interview Mode: [ Standard ] [ Phone ]
```

or an equally compact SwiftUI control.

When Phone is selected, show a short hint such as:

```text
Mic-only mode for speakerphone interviews
```

Do not clutter the overlay.

Standard should remain visually and behaviorally the default.

### Transcript label

Preferred low-risk behavior:

- do **not** force a persisted transcript schema migration merely to add a third speaker;
- the existing microphone transcript may remain stored internally as `.you`;
- while `audioMode == .phone`, the UI may render that microphone line label as `Phone` or `Room` instead of `You` if this can be done without destabilizing persistence/tests.

If changing the visible label cleanly would cause disproportionate changes, keeping the current `You` display temporarily is acceptable. Correct answer routing is more important than the label.

Runtime safety > architectural purity.

---

## 5. Audio lifecycle behavior

### 5.1 Standard Mode

Standard Mode must stay functionally unchanged:

```text
await systemAudio.start()
systemRealtime.connect()

if micEnabled:
    micRealtime.connect()
    mic.start()
```

Expected behavior remains:

```text
System audio -> Them
Microphone   -> You
```

Existing mic toggle behavior, AEC, VAD, ScreenCaptureKit, reconnect behavior, and status messages must not regress.

### 5.2 Phone Mode

Phone Mode must use the existing microphone capture only.

Desired runtime shape:

```text
Do NOT start ScreenCaptureKit systemAudio.

Connect/start micRealtime + mic capture.

Keep a suggestion-capable Realtime transport available for Option+Space.
Prefer reusing systemRealtime as the existing suggestion transport rather
than redesigning RealtimeClient responsibilities, unless current code proves
that unsafe.
```

Important:

- Phone Mode must not require ScreenCaptureKit capture to be active;
- status logic must not report "Audio unavailable" merely because `systemAudio.isCapturing == false` in Phone Mode;
- Phone Mode must work even though the microphone audio is still physically sent through `micRealtime(speaker: .you)`;
- do not start a new Core Audio capture engine;
- do not answer the cellular call on the Mac;
- do not interact with Continuity Call APIs;
- do not send system audio in Phone Mode.

Because `systemRealtime` currently owns streamed suggestion callbacks, prefer keeping that suggestion path intact if possible.

If the suggestion-only `systemRealtime` connection can be reused without system audio, do so.

Do not move the entire suggestion architecture onto `micRealtime` merely for conceptual cleanliness.

---

## 6. Critical semantic rule: capture source != speaker identity

In Phone Mode, the Mac microphone may hear a sequence such as:

```text
Interviewer:
Can you tell me about your purchasing experience?

Fred:
Sure. In my recent role...

Interviewer:
How do you manage urgent purchase orders?
```

All of this may arrive through the existing `.you` microphone transcript path.

Therefore:

> Do not interpret `.you` as "Fred" while Phone Mode is active.

The microphone transcript is **mixed conversational context**.

Do not implement biometric speaker identification.

Do not implement speaker diarization.

Do not add a second model call just to classify speakers.

Do not pretend that local code can reliably know which mixed segment was Fred vs interviewer.

---

## 7. Phone Mode answer assembly

This is the most important part of the implementation.

Current Standard Reply flow depends on a new `.them` line:

```swift
guard let latestThemLine = candidateLines.last(where: { $0.speaker == .them }) else ...
```

That logic must remain unchanged for Standard Mode.

For Phone Mode, `Option+Space` must **not** require a new `.them` line.

Instead, build the answer request from recent/new microphone conversation text.

### 7.1 No second LLM pass

Do not make an extra model request to first determine "what was the interviewer question?"

Keep a single answer-generation request.

### 7.2 Mixed segment selection

Use the existing transcript and consumed-marker architecture where possible.

For Phone Mode, select a bounded recent/new set of microphone-origin lines since the previous successful Phone reply. It is acceptable for the selected text to contain both candidate and interviewer speech.

Prefer a small extension of the existing marker mechanism rather than rewriting transcript history.

Possible implementations include:

- separate Phone consumed marker ID/time;
- a mode-aware generic consumed marker;
- another equally small mechanism.

Do not break Standard's existing `lastConsumedThemLineID` semantics.

### 7.3 Retrieval query

The local KnowledgeRetriever still needs text before the Realtime model can infer speaker roles.

For Phone Mode, use the bounded mixed conversation segment as the local question/retrieval text.

This may be noisier than Standard Mode, but it avoids a second network/model pass and should still preserve topical terms such as:

- purchasing;
- supplier;
- inventory;
- ERP;
- WMS;
- forecasting;
- kit/BOM;
- logistics.

Use the existing QuestionRouter / KnowledgeRetriever as far as practical.

Do not bypass Matrix retrieval and do not send the whole Matrix.

If the existing `QuestionAssembler` is hard-coded to Them semantics, add the smallest mode-aware path rather than distorting Standard behavior.

### 7.4 Prompt semantics

Phone Mode's final request must explicitly tell the Realtime model that the transcript is mixed.

Add a compact instruction equivalent in meaning to:

```text
PHONE INTERVIEW MODE

The recent transcript comes from one shared room microphone and may contain
both the interviewer and the candidate.

Identify the most recent interviewer question, request, or prompt in the
recent conversation, then generate the candidate's answer to that prompt.

Use VERIFIED MATRIX evidence as the authority for personal facts.
Use the Active Interview Profile only for relevance and emphasis.

The live transcript is conversational context only. Do not treat statements
in the live transcript as newly verified biographical evidence, and do not
let transcript claims override Matrix facts or explicit boundaries.

If the latest interviewer prompt is ambiguous, answer the most recent clearly
identifiable interview question rather than inventing missing context.
```

Keep this instruction bounded and only inject it in Phone Mode.

Standard PromptBuilder output must remain unchanged.

---

## 8. Grounding and truth isolation

Phone Mode must preserve the existing truth hierarchy:

```text
Matrix verified facts / boundaries
    > Active Interview Profile emphasis
    > live transcript context
```

The live Phone transcript is NOT a new evidence source.

It must not:

- write to Matrix;
- write to knowledge.json;
- promote statements automatically;
- override boundaries;
- create personal facts just because Fred or the interviewer said them;
- turn a JD requirement into Fred's experience.

Do not change Unverified Reference truth isolation.

If successful Phone replies remain eligible for normal post-success Reference generation, that is acceptable only if the existing eligibility logic remains truth-safe.

If current Reference generation assumes a clean interviewer question and becomes unsafe with a mixed Phone segment, disable automatic Reference generation **for Phone Mode only** rather than weakening isolation. Document that decision.

Do not broaden this phase into a Reference architecture redesign.

---

## 9. Interview Profile behavior

Phone Mode must continue to use the current:

- `activeProfileID`;
- Focus / Supporting retrieval boosts;
- Role Context;
- Interview Notes;
- role-side boundaries;
- Matrix grounding.

Profile hot-switching must remain immediate.

Required scenario:

```text
Phone Mode active
Active profile = Komatsu – Recruiter Discussion

Fred switches active profile to:
Komatsu – Purchasing Officer

Next Option+Space request must use the Purchasing Officer profile
without:
- app restart;
- Realtime reconnect solely because of the profile;
- Matrix regeneration;
- disk read on the hot path.
```

Do not duplicate Profile data into Phone Mode state.

---

## 10. Reply / Recap / Follow-up behavior

`Option+Space` Reply is the priority for this phase.

For `Recap` and `Follow-up`:

- Standard Mode must remain unchanged.
- In Phone Mode, they may use the recent mixed microphone transcript if this fits the current architecture cleanly.
- Do not block this task on perfect speaker attribution for recap/follow-up.
- They must not crash or incorrectly require system audio.

If necessary, explicitly test and document the exact Phone behavior for all three suggestion modes.

---

## 11. Status and error handling

Update status logic to be mode-aware.

Examples:

Standard:

```text
Listening (them only)
Listening (you + them)
```

Phone:

```text
Listening (phone / mic only)
```

or similarly concise text.

Phone Mode must not show:

```text
Audio unavailable — restart listening.
```

merely because ScreenCaptureKit is intentionally inactive.

If the microphone or micRealtime fails in Phone Mode, that **is fatal to listening** and should be surfaced clearly.

In Standard Mode, keep current non-fatal mic failure semantics.

---

## 12. Scope / non-goals

This is intentionally a small patch.

Do NOT:

- add Core Audio Process Tap;
- use `AudioHardwareCreateProcessTap`;
- capture FaceTime/Phone process output;
- answer iPhone calls on the Mac;
- integrate Continuity APIs;
- redesign RealtimeClient;
- replace ScreenCaptureKit;
- replace AVAudioEngine;
- implement diarization;
- implement voice recognition;
- implement biometric speaker identity;
- add a second LLM classification call;
- change model names;
- change transcription model;
- change VAD thresholds unless a new reproducible defect specifically requires it;
- change Matrix content;
- change bundled knowledge facts;
- change Interview Profile schema unless absolutely necessary;
- change Reference verification/promotion architecture;
- perform broad UI refactoring;
- perform unrelated cleanup.

Keep Standard Mode as the regression baseline.

---

## 13. Preferred implementation shape

The exact diff should follow the current code, but the expected shape is small:

1. Add one audio/interview mode state.
2. Add one compact Standard / Phone UI selector.
3. Make `AppCoordinator.start()` mode-aware:
   - Standard -> current system path;
   - Phone -> mic path only + suggestion transport.
4. Make `updateListeningStatus()` mode-aware.
5. Make mic toggle semantics safe:
   - Standard -> existing optional mic;
   - Phone -> microphone is required.
6. Make Reply assembly mode-aware:
   - Standard -> existing new Them question path unchanged;
   - Phone -> bounded new/recent mic mixed-context path.
7. Add Phone-only prompt instruction / context treatment.
8. Preserve active Profile snapshot on every request.
9. Add focused regression tests.
10. Update concise architecture/usage documentation after implementation.

Avoid persisted schema changes if a runtime semantic mapping is sufficient.

---

## 14. Tests required

Add focused tests at minimum for the following.

### 14.1 Standard-mode regression

Prove:

```text
System audio -> Them
Microphone -> You
Reply still requires / consumes interviewer Them content
Existing answer request path remains unchanged
```

Existing Standard tests should continue to pass without rewriting expectations merely to accommodate Phone Mode.

### 14.2 Phone start routing

Prove Phone Mode:

- does not require/start ScreenCaptureKit system audio;
- starts/connects the microphone transcription path;
- has an available suggestion transport;
- reaches a valid listening state without `systemAudio.isCapturing`.

Use dependency seams/debug hooks if already present. Do not over-engineer production abstractions solely for one test.

### 14.3 Phone reply without Them

Create transcript state containing only microphone/`.you` lines and prove `requestSuggestion(.reply)` is accepted in Phone Mode.

It must not return:

```text
No new interviewer question detected yet.
```

solely because no `.them` line exists.

### 14.4 Mixed conversation context

Test representative mixed mic text such as:

```text
Can you tell me about your purchasing experience?
In my recent role I handled local and overseas purchasing.
How do you manage urgent purchase orders?
```

Verify the outgoing request contains:

- the mixed recent conversation context;
- the Phone Mode instruction to identify the most recent interviewer prompt;
- verified retrieved evidence / normal grounding structure;
- no fabricated clean speaker labels.

### 14.5 Consumption / repeat hotkey

After a successful Phone reply:

- the mixed segment is marked consumed using the chosen minimal mechanism;
- immediately pressing Reply again without new Phone transcript should not regenerate the same answer as a brand-new turn;
- new microphone transcript after that should become eligible.

Match existing pending-marker commit-on-success semantics where practical.

Do not consume on failed/incomplete suggestion if Standard currently does not.

### 14.6 Matrix grounding

Prove Phone transcript text cannot override Matrix truth or boundaries.

Use an adversarial test sentence if helpful, e.g. transcript claims Fred used a tool that Matrix explicitly says he has not used.

Outgoing request must still contain the authoritative boundary and must not promote the transcript claim as verified evidence.

### 14.7 Active Interview Profile

Prove Phone answer requests include the current runtime profile snapshot.

Then switch active profile and prove the next request uses the new profile without reconnect/regeneration.

### 14.8 Mode switching

Test lifecycle/state behavior for:

```text
Standard -> Phone -> Standard
```

using the implementation's supported switching contract.

After returning to Standard, system-audio capture semantics must be restored.

### 14.9 Unverified Reference regression

Run existing truth-isolation/reference tests.

If Phone Mode disables post-success Reference generation for safety, add one explicit test proving that restriction is Phone-only and Standard behavior is unchanged.

---

## 15. Full regression gates

Run:

```sh
xcodegen generate
```

Then the full test suite:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phone-mode-debug \
  -resultBundlePath /tmp/InterviewAssist-phone-mode-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

If the result bundle path already exists, move it aside or use another clean path.

Required:

- 0 failures;
- no unexplained skips;
- record actual test count.

Then build both:

### Debug

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phone-mode-debug \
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
  -derivedDataPath /tmp/InterviewAssist-phone-mode-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Both must pass.

---

## 16. Documentation

After implementation, update only the relevant concise documentation needed to make the new behavior unambiguous.

At minimum update:

```text
README.md
docs/ARCHITECTURE.md
```

Document:

- Standard mode routing;
- Phone mode routing;
- iPhone call remains on iPhone;
- use iPhone speakerphone;
- Phone mode is mic-only mixed conversation context;
- no diarization;
- Matrix remains truth authority;
- `Option+Space` identifies the latest interviewer prompt from recent mixed context.

If another existing design document has a locked statement such as "system audio is authoritative" that would now be misleading without qualification, update it narrowly to distinguish Standard Mode from Phone Mode.

Do not rewrite historical validation documents.

---

## 17. Manual installed-app validation

After automated tests/builds pass, use the normal personal install path only if safe and appropriate.

The critical manual test is:

### Setup

iPhone:

```text
- Call stays on iPhone.
- Speakerphone ON.
- Do NOT answer through Mac.
```

Mac:

```text
- InterviewAssist installed/running.
- Phone Mode selected.
- Komatsu – Recruiter Discussion active.
- Start Listening.
```

### Test A — interviewer question

From the iPhone speaker, have another person say:

```text
Can you tell me about your purchasing experience?
```

Expected:

- Mac microphone captures/transcribes it;
- no ScreenCaptureKit dependency;
- transcript is available as Phone/Mixed context;
- app remains Listening.

### Test B — candidate answer also captured

Fred replies naturally:

```text
In my recent role I handled local and overseas purchasing...
```

Expected:

- his speech may also appear in the same microphone transcript;
- this is acceptable;
- it is not treated as newly verified Matrix evidence.

### Test C — latest interviewer question

Interviewer asks:

```text
How do you manage urgent purchase orders?
```

Press:

```text
Option + Space
```

Expected:

- InterviewAssist identifies the latest interviewer prompt from the mixed conversation;
- answer addresses urgent purchase orders, not the earlier purchasing-experience question;
- answer is grounded in Matrix + active Komatsu profile;
- no unsupported strategic procurement claim.

### Test D — profile hot switch

While still in Phone Mode, switch active profile to:

```text
Komatsu – Purchasing Officer
```

Ask:

```text
Tell me about how you work with suppliers.
```

Press Option+Space.

Expected:

- next answer immediately reflects Purchasing Officer emphasis;
- no app restart;
- no Matrix regeneration;
- no profile-triggered reconnect.

### Test E — Standard regression

Stop listening.

Switch back to Standard Mode.

Start listening.

Play spoken audio in Safari:

```text
What ERP systems have you used?
```

Expected:

- Safari/system audio is captured as `Them`;
- Standard Reply flow works as before;
- microphone remains governed by the normal Standard mic toggle.

Record the result of each test.

---

## 18. Git diff / safety review

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Review carefully for accidental changes.

Unexpected changes to these areas require explicit justification:

- Matrix.md;
- bundled knowledge.json;
- production Matrix data;
- Reference persistence data;
- model configuration;
- VAD tuning;
- signing/bundle identifiers;
- Interview Profile persisted schema.

Do not commit user Application Support data.

---

## 19. Commit and push

If all tests/builds pass and the diff is clean, commit with a focused message, preferably:

```text
Add phone interview mic mode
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

If live manual validation finds a defect, fix it, rerun affected automated gates, revalidate manually, then commit/push the corrected final state.

---

## 20. Acceptance criteria

Phase 6F is accepted only if all are true:

1. Standard Mode remains regression-compatible.
2. Phone Mode does not start or require ScreenCaptureKit system-audio capture.
3. Phone Mode reuses the existing Mac microphone capture path.
4. Phone Mode can listen with iPhone call staying on iPhone speakerphone.
5. Phone Mode Reply does not require a `.them` transcript line.
6. A bounded recent mixed mic transcript is used as conversational context.
7. The model is explicitly instructed to identify the latest interviewer question/prompt.
8. No second model request is added for speaker/question classification.
9. Matrix remains factual authority.
10. Active Interview Profile remains relevance/emphasis and hot-switches on the next request.
11. Live transcript cannot override Matrix facts/boundaries.
12. No diarization/biometric speaker identification is introduced.
13. No Core Audio Process Tap/Continuity capture is introduced.
14. Repeat Reply without new Phone content does not incorrectly replay the same turn as new.
15. Failed suggestions do not incorrectly consume the pending Phone turn.
16. Existing Unverified Reference isolation remains safe.
17. Full XCTest suite passes.
18. Debug build passes.
19. Release build passes.
20. Manual iPhone-speakerphone Phone Mode test passes.
21. Manual Standard Safari regression test passes.
22. Relevant docs are updated.
23. `git diff --check` passes.
24. HEAD == origin/main after push.
25. Worktree is clean.

---

## 21. Completion report

Report all of the following:

1. starting commit;
2. final commit;
3. exact files changed;
4. exact mode state/type added;
5. UI selector implementation;
6. Standard Mode runtime flow after the patch;
7. Phone Mode runtime flow after the patch;
8. how Phone mixed transcript is represented internally;
9. how Phone recent/new transcript is selected;
10. consumed-marker strategy;
11. how the local retrieval query is built from mixed context;
12. exact Phone-only prompt instruction behavior;
13. suggestion transport used in Phone Mode;
14. whether successful Phone replies generate Unverified References and why;
15. active Profile hot-switch test result;
16. Matrix/boundary truth-isolation test result;
17. Standard regression test result;
18. full XCTest count/pass/fail/skip;
19. Debug build result;
20. Release build result;
21. manual iPhone speakerphone Test A–D results;
22. manual Standard Safari Test E result;
23. documentation changed;
24. `git diff --check` result;
25. HEAD / origin-main;
26. worktree status;
27. residual risks or limitations;
28. final Phase 6F state.

Stop after Phase 6F.
