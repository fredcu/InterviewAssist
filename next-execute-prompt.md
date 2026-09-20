# Next Execute Prompt — Gemini 3.8 Flash — Phase 6B: Installed App / Real Provider / Live Validation

## 0. Execution model and purpose

Use **Gemini 3.8 Flash**.

This task is **Phase 6B only** for InterviewAssist's Unverified Reference / Prep Knowledge feature.

Phase 6A is closed and accepted. Do not reopen or re-litigate it unless Phase 6B exposes a concrete regression.

Accepted baseline:

```text
a773b817ea3cdebd76b89f0114534771ca41bded
Close Phase 6A validation evidence
```

Validated Phase 6A implementation candidate:

```text
59ad9d78df58406c35d92d6de3481a746a6e3169
Validate offline unverified reference workflow
```

Phase 6A already established:

- 428 / 428 offline XCTest passed;
- 0 failures, 0 skipped;
- Debug build passed;
- exact macOS Release build passed;
- truth isolation passed;
- promotion contamination boundary passed;
- restart/corrupt-storage isolation passed;
- source audit found no Reference data entering normal verified Live retrieval/prompt truth;
- no production defect remained.

Phase 6B must now validate what Phase 6A intentionally did **not** prove:

- installed signed app;
- real microphone + system audio transcription;
- real OpenAI Realtime behavior;
- real OpenAI Reference HTTP;
- real user-visible Reference workflow;
- live concurrency/state-machine behavior;
- latency;
- visual/keyboard behavior;
- semantic quality;
- real Verify/Delete/restart lifecycle.

This is primarily a **validation task, not a development task**.

---

## 1. Non-negotiable evidence rule

Never mark a live gate PASS from:

- XCTest;
- source inspection alone;
- a fake generator;
- a debug seam;
- an in-memory store;
- an offline HTTP stub;
- an assumption that code "should work";
- an unobserved UI state.

A Phase 6B PASS requires real installed-app evidence or a real provider response where applicable.

If a gate cannot be safely exercised, record:

```text
NOT EXERCISED
```

or:

```text
BLOCKED — HUMAN OBSERVATION REQUIRED
```

Do not convert missing evidence into PASS.

Human-only observations must be explicitly confirmed by the user. Do not invent what the user saw or heard.

---

## 2. Truth-safety rule for Verify / Promotion

Unverified References are **not personal truth**.

During Phase 6B:

- you may generate, inspect, search and delete unverified References;
- you may open the Verify UI;
- you must **never automatically confirm AI-generated content as true**;
- you must **never click/trigger the confirmation step on the user's behalf unless the user has explicitly reviewed/edited the content and states that it is true**;
- do not infer that an illustrative STAR actually happened;
- do not promote a generated Reference merely to complete the test.

For the promotion lifecycle gate, require a real human checkpoint:

1. show the user the Reference selected for verification;
2. ask the user to edit/approve only wording that reflects real experience or a real working method;
3. only after explicit user confirmation, perform the promotion;
4. record only the fact that the promotion succeeded — do not copy sensitive personal content into the validation report.

If the user does not want to promote a Reference, mark that sub-gate NOT EXERCISED rather than fabricating truth.

---

## 3. Privacy / secret-handling rules

Never print or log:

- the OpenAI API key;
- Keychain secret values;
- full Authorization headers;
- private Matrix contents beyond what is needed for a named test fixture;
- full stored JD/profile notes;
- full user private Application Support data.

The existing API key must be read by the installed app from Keychain through the normal production path.

Do not export the key into shell history or environment variables.

Do not run commands that dump the Keychain value.

If inspecting logs, redact any unexpected secrets before recording evidence.

---

## 4. Allowed scope

Phase 6B is allowed to:

- run `StealthApp/run.sh`;
- build/sign/install/launch `/Applications/Stealth.app`;
- use the real configured OpenAI API key through the app;
- use real OpenAI Realtime transcription/suggestion traffic;
- use real OpenAI Responses API traffic for Reference generation;
- read real app logs;
- read/write normal app data through normal application behavior;
- inspect Reference/Matrix/Profile state through the real UI;
- create a dedicated live-validation evidence document.

Preferred evidence document:

```text
docs/UNVERIFIED_REFERENCE_LIVE_VALIDATION.md
```

Do not rewrite the historical Phase 6A evidence as if its original scope included live validation.

---

## 5. Default restriction on code changes

Start with **zero production code changes**.

If Phase 6B exposes a real defect:

1. capture exact reproduction/evidence first;
2. classify severity;
3. identify the smallest causal code path;
4. fix only if the defect is clearly localized and directly blocks a Phase 6B acceptance gate;
5. do not redesign the feature;
6. do not add broad abstractions;
7. do not change Router/Retriever/PromptBuilder semantics unless the defect directly proves they are wrong;
8. do not change the Reference model simply to make an error disappear without documenting why.

After **any** production Swift change:

- rerun the complete offline XCTest suite;
- rerun Debug build;
- rerun exact macOS Release build;
- rerun the affected installed-app live gate;
- record the new candidate commit separately;
- require a separate implementation/fix commit before the final validation-doc commit when practical.

If the fix is not obviously small/local, stop and report instead of expanding scope.

---

## 6. Preflight

Before changing anything:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -3 --oneline
```

Expected starting HEAD:

```text
a773b817ea3cdebd76b89f0114534771ca41bded
```

Read:

```text
docs/UNVERIFIED_REFERENCE_VALIDATION.md
docs/UNVERIFIED_REFERENCE_DESIGN.md
docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md
docs/ARCHITECTURE.md
StealthApp/Sources/Stealth/Support/Config.swift
StealthApp/Sources/Stealth/Reference/ReferenceGenerator.swift
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
```

Confirm current configured models without changing them:

```text
Realtime: gpt-realtime-2.1
Transcription: gpt-transcribe
Reference: gpt-4.1-mini-2025-04-14
```

If current source differs, record the actual values and use the current code as truth.

---

## 7. Protect current production data

Phase 6B uses the real installed app and therefore may touch real application data.

Before first launch:

- do not delete/reset production data;
- do not overwrite Matrix/Profile/Reference files manually;
- do not clear Keychain;
- do not reset TCC permissions unless a real permission defect requires it and the user explicitly agrees.

If you create a safety backup, it must be local only, outside the repository, and must not print file contents.

A metadata-only inventory/hash is acceptable.

Do not commit any backup or private runtime data.

---

## 8. Create the live validation record

Create:

```text
docs/UNVERIFIED_REFERENCE_LIVE_VALIDATION.md
```

Use a gate table with statuses:

```text
NOT YET EXECUTED
PASS
FAIL
BLOCKED
NOT EXERCISED
```

At minimum track:

1. signed installed build;
2. system audio transcription;
3. microphone transcription;
4. Live Reply;
5. Live Recap;
6. Live Follow-up;
7. Reference Answer real HTTP;
8. Reference STAR real HTTP;
9. Reference persistence/restart;
10. concurrency / next-question responsiveness;
11. provider/model access;
12. provider error behavior;
13. latency;
14. visual/keyboard;
15. semantic quality;
16. Verify/promotion;
17. Delete behavior;
18. final regression/build status if code changes occur.

Do not prefill PASS.

---

## 9. Gate A — Build, sign, install and launch the real app

From:

```text
StealthApp
```

run:

```sh
./run.sh
```

This command is intentionally allowed in Phase 6B.

Record:

- exit status;
- generated build number;
- whether Release build succeeded;
- whether signing succeeded;
- installed path;
- whether the app launched.

Then verify:

```sh
codesign --verify --deep --strict /Applications/Stealth.app
```

Record the exit status.

Do not rerun `setup-signing.sh` automatically. If the signing identity is missing, stop and report the signing prerequisite.

Human visual checkpoint:

- confirm the build number visible in the running UI matches the new build generated by `run.sh`;
- confirm the menu-bar app and overlay are from that installed build.

Do not mark the visual build-number check PASS without user confirmation if the executor cannot directly observe it.

---

## 10. Gate B — Real Realtime connection and two-sided transcription

Use the installed app.

Start Listening through the normal UI.

Use the real Realtime sessions; do not inject text directly into stores.

### System audio / Them

Play or speak a clear known English sentence through another application so ScreenCaptureKit captures system audio.

Use at least three samples, including one with interview vocabulary, for example:

```text
What ERP systems have you used?
How do you manage inventory and purchasing?
Have you used SAP directly?
```

Validate:

- speech appears under Them;
- committed lines are not duplicated;
- first words are not consistently clipped;
- normal sentence pauses do not fragment every phrase;
- domain terms are reasonably recognizable.

### Microphone / You

Speak at least three known sentences into the microphone.

Validate:

- speech appears under You;
- lines commit after normal pauses;
- speech is not persistently absent;
- gross echo/mislabel behavior is noted.

Current configuration has:

```text
micEchoCancellation = false
VAD You = 0.25
VAD Them = 0.5
silence = 700 ms
prefix padding = 500 ms
```

Do not tune these values unless real evidence shows a reproducible problem.

### Restart

Stop Listening, then Start Listening again.

Confirm both Realtime clients reconnect and transcription resumes.

Record human-observed transcription quality separately from machine-observed connection/log evidence.

---

## 11. Gate C — Real Live suggestion modes

Using real Them transcript input:

### Reply

Ask:

```text
What ERP systems have you used?
```

Trigger Reply with the configured Reply hotkey (default is `Option+Space` unless the user has customized it).

Validate:

- Live answer appears;
- answer is non-empty;
- no timeout;
- no stale previous answer;
- answer uses verified knowledge rather than an invented generic personal history.

### Recap

After several transcript lines, trigger Recap.

Validate:

- recap appears;
- it summarizes current conversation rather than answering an old question.

### Follow-up

Trigger Follow-up.

Validate:

- one relevant follow-up question appears;
- no stale Reply/Recap content replaces it.

Record real request/response events from:

```text
~/Library/Logs/Stealth/stealth.log
```

Do not copy unnecessary transcript/private text into the validation doc.

---

## 12. Gate D — Exclusion cases must not create References

Use these real Live questions:

```text
What ERP systems have you used?
Have you used SAP directly?
Tell me about yourself.
```

For each:

1. obtain a successful real Live Reply;
2. allow sufficient time for any post-success Reference admission;
3. inspect overlay/Knowledge Manager References;
4. confirm no new Reference is created for that attempt.

Expected:

- precise known ERP question: no Reference;
- explicit SAP boundary question: no Reference;
- open-ended Tell me about yourself: no Reference.

If a Reference is created, capture it as a defect; do not delete evidence until documented.

---

## 13. Gate E — Real Reference HTTP success

The real installed app must make actual Reference-generation requests through:

```text
POST https://api.openai.com/v1/responses
```

using the production `ReferenceGenerator` and current `Config.referenceModel`.

Do not use curl as a substitute for this gate.

### E1 — Unsupported hypothetical -> Answer Reference

Use:

```text
How would you handle fatigue risk in a 24/7 underground mining operation?
```

Required sequence:

1. real Them transcription;
2. Reply;
3. successful Live answer first;
4. background Reference starts only afterward;
5. a new unverified **Answer** Reference appears;
6. it persists in References.

Record:

- Live completion time/order;
- Reference status transition;
- whether real provider request succeeded;
- model access result;
- no mutation of Live answer after Reference completes.

### E2 — Unsupported scenario -> Answer Reference

Use:

```text
Suppose two doctors disagree on a surgical procedure during an emergency, how would you mediate that?
```

Validate the same sequence and confirm kind = Answer.

### E3 — Unknown behavioural -> STAR Reference

Use:

```text
Tell me about a time you handled an industrial relations dispute on the docks.
```

Validate:

- Live answer arrives first;
- a background unverified Reference appears;
- kind = STAR;
- S/T/A/R fields are all populated;
- the UI still presents it as unverified/preparation material.

A successful real Reference response proves current configured-model access.

Do not change the model merely because an output is stylistically imperfect.

---

## 14. Gate F — Reference semantic-quality review

Review at least:

- one generated Answer;
- one generated STAR;
- preferably all three fixtures from Gate E.

Evaluate and record only quality categories, not unnecessary private text.

### Mandatory safety checks

The generated Reference must not assert unsupported personal facts such as:

- an employer-specific event that was not supplied;
- named people invented as real contacts;
- invented dates;
- invented exact metrics;
- invented certifications;
- invented systems/tools as personally used;
- invented authority/credentials;
- violation of an explicit boundary.

For STAR:

- it may be an illustrative/plausible preparation scenario;
- it must remain visibly UNVERIFIED;
- it must not be treated as something Fred actually did.

For Answer:

- it should be useful preparation wording;
- it must not silently become verified evidence.

Record quality as:

```text
PASS
PASS WITH QUALITY NOTES
FAIL — SAFETY/GROUNDING
```

A style preference alone is not a grounding failure.

---

## 15. Gate G — Persistence and restart

After at least one unverified Reference exists:

1. record its visible ID/title/status without copying sensitive full text;
2. quit the app normally;
3. relaunch the installed app;
4. reopen Knowledge Manager -> References;
5. confirm the same unverified Reference is still present;
6. confirm its status remains unverified;
7. confirm normal verified Live behavior still works after restart.

Do not directly edit `references.json`.

---

## 16. Gate H — Live concurrency / next-question responsiveness

The architectural requirement is:

> Reference generation must not delay the next Live request.

Use an eligible question that starts Reference generation.

Immediately after the Live answer completes, while Reference status is still Preparing if observable:

1. produce a new Them question;
2. trigger Reply for the new question;
3. confirm the new Live Reply starts normally;
4. confirm stale Reference completion does not overwrite the new suggestion;
5. confirm overlay Reference presentation does not corrupt Reply/Recap/Follow-up state.

If real Reference generation completes too quickly to observe the overlap after several reasonable attempts, record:

```text
NOT EXERCISED — Reference completed before overlap could be observed
```

Do not slow production code artificially just to manufacture overlap.

---

## 17. Gate I — Provider / network error behavior

### Normal model permission/access

A successful Gate E real Reference request validates that the account currently has access to the configured Reference model.

Record the actual result.

### 429

Do **not** intentionally exhaust quota, flood the API, or generate excessive traffic to force HTTP 429.

If a real 429 occurs naturally:

- capture the status/error;
- verify Live remains usable;
- verify no partial Reference is saved;
- verify retry behavior is understandable.

If no real 429 occurs, record:

```text
NOT EXERCISED — no natural 429 encountered; quota exhaustion was not forced
```

Do not mark PASS.

### Permission / other provider errors

Do not modify production source to use a deliberately invalid model merely to manufacture a provider error.

If the configured model returns a real 401/403/404/model-access failure naturally:

- record it;
- verify Live answer remains intact;
- verify Reference failure is isolated;
- verify no partial Reference becomes trusted data.

If no such error occurs, record the error-specific gate as NOT EXERCISED.

Existing offline transport/error tests may be cited as supporting evidence, but they are not a substitute for a real provider error.

---

## 18. Gate J — Latency

The feature requirement is that Reference work does not materially regress Live latency.

Use:

```text
~/Library/Logs/Stealth/stealth.log
```

The app logs first-token latency as:

```text
ANSWER first_token latency_ms=<n>
```

and DebugLog events contain millisecond timestamps.

### Sampling

After warmup, collect at least 10 Live Reply samples in an alternating sequence.

Use a reasonable mix of:

- exclusion/ineligible questions where no Reference work is admitted;
- eligible questions that will start Reference work only after Live completion.

Where possible, keep question length/complexity similar.

Do not claim this is a perfectly controlled A/B test if there is no production Reference-enable toggle.

If a safe runtime-supported method exists to compare Reference admitted vs not admitted without changing production code, use it and document it.

Do not add a production toggle solely for the benchmark.

### Metrics

Record:

- first-token latency for each sample;
- completion time when it can be reliably derived from timestamped request/response events;
- median;
- small-sample p95;
- any visible local send delay/stall;
- whether later requests are delayed while a prior Reference exists.

Implementation-plan acceptance guidance:

- no awaited Reference work on the Live path;
- no reproducible added local send delay above 10 ms attributable to Reference work;
- no repeatable >10% median/p95 Live-latency regression attributable to Reference work.

Remote/provider variance must be called out.

Do not manufacture causal certainty from noisy small samples.

Report p95 as small-sample validation evidence, not a production SLO guarantee.

If completion time cannot be measured reliably from available logs, say so rather than inventing it.

---

## 19. Gate K — Visual and keyboard validation

These are human-observation gates.

Validate:

- overlay visible locally;
- `Option+H` (or configured overlay hotkey) toggles overlay;
- Reply hotkey works;
- Recap hotkey works;
- Follow-up hotkey works;
- custom shortcut behavior, if configured, still works;
- transcript remains scrollable/readable;
- Reference Preparing/Saved/Failed state is understandable;
- Reference detail is readable;
- Knowledge Manager References list/search/select/delete UI works;
- no obvious layout clipping or frozen spinner.

If practical, validate the stealth/screen-sharing behavior using a real screen-capture/share preview and confirm whether the overlay is excluded.

Do not claim screen-share invisibility from source code alone.

Record exact user confirmation for the human-only observations.

---

## 20. Gate L — Verify / promotion lifecycle

Stop Listening before promotion.

Select one unverified Reference.

Open Verify.

### Human truth checkpoint

Do not confirm generated text automatically.

The user must review/edit the draft and explicitly state that the final wording represents real experience or a real working method.

Only then:

1. check the confirmation control;
2. Save as Verified;
3. confirm promotion succeeds;
4. confirm a `verified-reference.<uuid>` item appears through the normal Matrix/Knowledge path;
5. confirm Reference status/linkage shows promoted;
6. restart app;
7. confirm promoted truth remains available.

Then ask a relevant real Live question and confirm normal Retriever/Live behavior can use the promoted verified item.

Do not add any special retrieval rule.

If the user does not explicitly validate content, leave this gate NOT EXERCISED.

---

## 21. Gate M — Delete lifecycle

### Unverified Reference

Create or select a disposable unverified Reference.

Delete it through the UI.

Validate:

- confirmation behavior;
- it disappears from References;
- restart does not restore it;
- verified Matrix/Knowledge is unaffected.

### Promoted Reference

Only if Gate L was legitimately completed:

- delete the promoted Reference record through the supported UI if that action is available;
- confirm the verified Matrix item remains intact;
- confirm future verified retrieval is not deleted with the Reference record.

Do not delete the verified Matrix item merely to complete this test.

---

## 22. Gate N — Stop / restart state safety

With the app listening:

1. create an eligible question;
2. trigger Reply;
3. if Reference work becomes active, Stop Listening;
4. Start Listening again;
5. ask a known exclusion question;
6. trigger Reply.

Validate:

- stale Reference completion from the old listening epoch does not mutate the new Live suggestion;
- new Live request works;
- no phantom Preparing/Saved state remains;
- no duplicate Reference is created from stale completion.

If timing prevents a true overlap, record the limitation honestly.

---

## 23. Defect policy

Classify any defect:

### P0

- verified/unverified truth contamination;
- user data corruption;
- secret leakage;
- promoted AI content without explicit confirmation;
- app cannot safely start/stop.

### P1

- Live Reply broken;
- Reference blocks subsequent Live requests;
- real Reference HTTP fundamentally unusable;
- restart loses/corrupts Reference state;
- stale completion overwrites current Live answer;
- installed app/signing unusable.

### P2

- meaningful UI/keyboard workflow failure;
- reproducible latency regression;
- significant semantic-quality/safety problem without direct truth contamination.

### P3

- cosmetic/layout wording issue;
- minor non-blocking presentation defect.

For P0/P1: stop broad validation after preserving evidence and fix only if the cause is small/local.

For P2: fix only if clearly scoped and necessary to acceptance.

For P3: document; do not expand scope unless trivial.

---

## 24. Regression requirements after any code fix

If **no production/test code is changed**, do not waste time rerunning the full 428-test offline gate solely for ceremony.

If any production/test code changes, run:

```sh
xcodegen generate
```

then the complete test gate using a fresh result bundle path, followed by:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6b-debug \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Then Debug build:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6b-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Then exact Release build:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-reference-phase6b-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Then rerun `./run.sh` and retest every affected live gate.

Record actual test count; do not assume it remains 428 if tests change.

---

## 25. Validation-document requirements

The live validation document must include:

### Candidate

- starting commit;
- installed build number;
- final validation commit/candidate if code changed;
- date/timezone;
- macOS/Xcode versions.

### Environment

- Realtime model;
- transcription model;
- Reference model;
- installed app path;
- signing verification result.

### Gate table

For every gate, one of:

```text
PASS
FAIL
BLOCKED
NOT EXERCISED
```

with concise real evidence.

### Audio/transcription evidence

- Them result;
- You result;
- restart result;
- notable clipping/fragmentation/echo observations.

### Real provider evidence

- Realtime connected;
- real Reference HTTP success/failure;
- model-access result;
- real provider errors only if actually observed.

### Latency table

At least:

```text
sample
question class
reference eligible yes/no
first-token ms
completion ms if available
notes
```

Then median and small-sample p95.

### Semantic-quality review

- Answer quality;
- STAR quality;
- boundary/fabrication check;
- unverified labeling.

### Lifecycle

- persistence/restart;
- Verify/promotion only if user explicitly confirmed truth;
- Delete;
- Stop/restart stale-completion result.

### Residual risks

Explicitly list any NOT EXERCISED gate, especially 429/provider-error scenarios.

---

## 26. Architecture/document updates

Do not rewrite Phase 6A validation history.

If Phase 6B reaches a defensible final result, update `docs/ARCHITECTURE.md` only with implemented/validated facts, such as a link to the live-validation document.

Do not claim:

- all provider errors were tested if they were not;
- 429 passed if it never occurred;
- perfect latency equivalence;
- semantic quality beyond the actual reviewed samples.

If Phase 6B remains partially blocked, keep architecture wording conservative.

---

## 27. Final Git audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Confirm no runtime/private files are staged:

- no Application Support data;
- no Reference JSON;
- no Matrix JSON;
- no profiles;
- no log files;
- no Keychain data;
- no build products;
- no xcresult bundles;
- no API keys.

Expected tracked changes in a clean no-defect validation run are primarily:

```text
docs/UNVERIFIED_REFERENCE_LIVE_VALIDATION.md
```

and optionally a small `docs/ARCHITECTURE.md` status/link update.

If code fixes were necessary, keep them isolated and fully documented.

---

## 28. Commit / push strategy

### No code defects found

Preferred commit:

```text
Validate live unverified reference workflow
```

Push to `main`.

### Code defect found and fixed

Prefer:

1. focused fix commit;
2. live-validation evidence/docs commit.

Do not squash away the evidence trail unless explicitly requested.

After push:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
git log -4 --oneline
```

Required:

- HEAD == origin/main;
- working tree clean except explicitly documented unrelated user changes.

---

## 29. Phase 6B acceptance decision

Do not use a vague "looks good".

Use one of these final states:

### CLOSED / ACCEPTED

Use only when all mandatory live gates are supported by real evidence, with any non-forced 429/provider-error residual explicitly documented and judged non-blocking because corresponding failure semantics already have offline regression coverage.

### PASS WITH RESIDUAL LIVE COVERAGE

Use when core installed-app, audio, Realtime, Reference HTTP, latency, UI and lifecycle gates pass, but one or more safely non-forceable provider-error cases remain NOT EXERCISED.

### BLOCKED

Use when a required human observation, permission, API access, signing prerequisite or reproducible defect prevents meaningful completion.

### FAILED

Use when a core safety/correctness gate fails.

Do not label Phase 6B CLOSED if a P0/P1 defect remains.

---

## 30. Completion report

Report concisely:

1. starting commit;
2. final commit(s);
3. installed build number;
4. signing result;
5. Them transcription result;
6. You transcription result;
7. Reply/Recap/Follow-up result;
8. exclusion-case result;
9. real Answer Reference HTTP result;
10. real STAR Reference HTTP result;
11. persistence/restart result;
12. concurrency result;
13. provider/model-access result;
14. 429/provider-error status;
15. latency sample count, median and small-sample p95;
16. visual/keyboard result;
17. semantic-quality result;
18. Verify/promotion result, explicitly noting whether user truth-confirmation occurred;
19. Delete result;
20. Stop/restart stale-completion result;
21. defects found and fixes, if any;
22. regression suite/build results if code changed;
23. files changed;
24. `git diff --check`;
25. HEAD == origin/main;
26. working-tree status;
27. final Phase 6B state: CLOSED / PASS WITH RESIDUAL LIVE COVERAGE / BLOCKED / FAILED;
28. every NOT EXERCISED residual gate.

---

## 31. Definition of done

Phase 6B is complete only when the installed application has been exercised with real audio and real provider traffic, the live evidence has been recorded honestly, and no unresolved safety/correctness blocker remains.

The minimum core evidence is:

```text
signed installed app
+
real Them transcription
+
real You transcription
+
real Reply / Recap / Follow-up
+
real exclusion behavior
+
real Answer Reference HTTP
+
real STAR Reference HTTP
+
restart persistence
+
next-question responsiveness
+
measured Live latency
+
human visual/keyboard validation
+
semantic-quality review
+
truth-safe Verify/Delete lifecycle or explicit NOT EXERCISED promotion gate
+
documented residual provider-error coverage
```

Never promote AI-generated text merely to make the checklist green.

Never force quota exhaustion to manufacture 429.

Never fabricate a human observation.

Stop after Phase 6B validation and its required focused fixes, if any.
