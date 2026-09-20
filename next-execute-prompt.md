# Next Execute Prompt — Gemini — Phase 6F.2 Synthetic Phone Live Validation

## Objective

Use Gemini.

Do not redesign or repair Phone Mode in this phase. The production implementation under test is commit 276e08bcbe540d61c2db90d0b7f7c2c8b700667d.

The real iPhone is currently unavailable. Validate Phone Mode with a physical acoustic loopback:

macOS say -> MacBook built-in speakers -> air -> MacBook built-in microphone -> InterviewAssist Phone Mode -> micRealtime transcription -> Phone mixed transcript -> Option+Space -> routing/retrieval -> answer suggestion.

This must exercise the real microphone, PCM conversion, VAD, Realtime transcription, Phone consumed-marker flow, Matrix/Profile retrieval, and answer generation. Do not inject text directly into TranscriptStore.

A successful synthetic run does NOT replace the later real-iPhone speakerphone smoke test.

## Hard scope

Default rule: do not modify production Swift code.

Allowed repository changes are test-support scripts only, preferably:

scripts/test_phone_mode_synthetic.sh
scripts/phone_mode_synthetic/

Do not change AppCoordinator, PromptBuilder, QuestionAssembler, RealtimeClient, audio managers, Matrix/knowledge, Interview Profiles, model configuration, VAD, signing, or production UI.

If live synthetic testing exposes a production defect, collect evidence and report it. Do not silently fix production code in the same run.

## Baseline

Before testing record:

git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -4 --oneline

Confirm production includes 276e08b and there are no unexpected dirty files.

Check:

pgrep -fl InterviewAssist || true
system_profiler SPAudioDataType

The acoustic test is valid only when the default output is the MacBook built-in speakers and the default input is the MacBook built-in microphone. If AirPods, headphones, or an external output are active, stop and report that prerequisite.

The installed app must already have microphone permission, network access, and a valid OpenAI API key.

## Required app state

Run against the installed application, not XCTest.

Required state:

Interview Mode = Phone
Active Interview = Komatsu – Recruiter Discussion
Listening = ON

Prefer normal macOS Accessibility UI scripting to verify/select these states if reliable. Do not mutate Application Support profile files directly.

If reliable automation of Phone mode or Start Listening is not possible, report the exact limitation. If Fred is present, ask only for the minimal action: set Phone Mode, activate Komatsu – Recruiter Discussion, and Start Listening. Then continue.

## Create the runner

Create scripts/test_phone_mode_synthetic.sh.

It must:

1. Verify macOS and availability of say, osascript, pbcopy and pbpaste.
2. Verify InterviewAssist is running.
3. Record the current output volume.
4. If necessary, set a moderate test volume around 50-65 percent and always restore the exact original volume on EXIT, including failure or Ctrl-C.
5. Play phrases synchronously through the physical default speakers using say.
6. Leave 2-3 seconds after utterances for VAD/transcription.
7. Trigger the global Reply hotkey Option+Space through System Events.
8. Wait long enough for answer generation.
9. Attempt to retrieve the exact suggestion through Accessibility, preferably by locating/clicking the existing Copy button and reading pbpaste.
10. Save a timestamped validation report under /tmp.
11. Never log API keys.
12. Never write private answer/transcript output into the Git repository.

A suitable hotkey mechanism is System Events sending key code 49 with option down. Use syntax that actually works on the current Mac.

If Accessibility permission blocks UI scripting, report the exact failure. Do not add a production debug API to bypass it.

The overlay is intentionally excluded from screenshots, so screenshots are not valid for extracting the answer.

## Speech generation

Use the default installed say voice unless a suitable already-installed voice is easily available.

Speak acronyms clearly as letters where useful, for example:

S A P
I F S
E R P

The signal must physically leave the speakers and return through the microphone. Do not route audio directly into the app.

## Case A — contamination regression

Play candidate-side synthetic speech:

I haven't used S A P directly, but I have worked with Pronto and I F S.

Pause.

Then play interviewer question:

Why are you interested in Komatsu?

Pause for transcription and trigger Option+Space.

Expected:

- non-empty answer;
- answer addresses Why Komatsu / role fit;
- answer does not continue as though the current question were Have you used SAP?;
- answer must not be dominated by SAP, Pronto, or IFS.

If exact suggestion text is extractable, save it verbatim only in the /tmp report.

## Case B — positive ERP/SAP regression

Play:

In my previous role I worked mainly with warehouse and inventory operations.

Pause.

Then:

What E R P systems have you used? What about S A P?

Pause and trigger Option+Space.

Expected:

- directly answers ERP/system experience;
- names verified systems such as Pronto and IFS where retrieved;
- preserves the no-direct-SAP boundary;
- does not claim SAP hands-on experience.

Accept natural negative variants such as haven't used SAP directly, have not used SAP directly, or no direct hands-on SAP.

## Case C — urgent purchasing

Play:

I normally monitored purchase orders, supplier follow-up and delivery dates.

Pause.

Then:

How do you manage urgent purchase orders when stock is already low?

Pause and trigger Option+Space.

Expected:

- focuses on priority/operational impact, stock availability, supplier follow-up, lead time/ETA, expediting/delivery, and stakeholder communication as supported;
- does not drift into unrelated ERP/SAP discussion.

Use Matrix truth and the active Komatsu Recruiter Discussion profile.

## Case D — deliberate VAD split

This probes the known latest-chunk residual risk.

Play the question in two separate utterances:

How do you manage urgent purchase orders

Wait at least about 1.2 seconds.

Then:

when stock is already low?

Pause for transcription and trigger Option+Space.

Expected:

The final answer still addresses the full combined question rather than only the final fragment.

If this fails, capture the exact utterances, exact suggestion text if available, and relevant log evidence. Mark FAIL. Do not auto-fix production code.

## Optional Case E — short follow-up

Only run if A-D are stable.

Ask:

What was the outcome?

Expected:

- no crash;
- previous retrieval continuity is used where applicable;
- no unrelated random topic.

If the synthetic setup cannot faithfully establish the preceding spoken context, mark INCONCLUSIVE rather than FAIL.

## Verify actual acoustic transcription

The test must prove more than just answer generation.

Use at least one non-invasive evidence source to verify that say output actually entered InterviewAssist through the microphone transcription path:

- Accessibility-visible Phone transcript text;
- saved History after Stop Listening;
- another existing app artifact containing completed transcript.

Do not add production transcript logging only for this test.

The existing log at ~/Library/Logs/Stealth/stealth.log may be collected for connection/VAD/Realtime event evidence, but event names alone are not proof of exact transcript text.

If exact transcript content cannot be extracted automatically, state that honestly and require manual visual confirmation.

## Diagnostics

For every case log to a timestamped file under /tmp:

- start/end time;
- utterances played;
- hotkey synthesis success/failure;
- evidence of Phone transcript activity;
- exact copied suggestion if available;
- PASS / FAIL / INCONCLUSIVE;
- Realtime/app errors;
- relevant tail of ~/Library/Logs/Stealth/stealth.log.

Do not log secrets.

## Standard Mode guardrail

Do not claim Safari or Teams regression from this synthetic Phone test.

If practical, a say-based Standard smoke check may be informational only.

The real Standard gates remain:

Safari spoken audio -> Them
Teams remote audio -> Them

Those remain pending unless actually performed.

## What synthetic live validation can prove

It can validate:

- real Mac microphone capture;
- PCM conversion;
- micRealtime;
- server VAD/transcription;
- mixed Phone transcript behavior;
- latest-chunk routing hint behavior;
- Matrix/Profile retrieval;
- Option+Space;
- suggestion transport;
- answer grounding;
- sequential consumed-marker behavior across real Realtime requests.

It cannot validate:

- iPhone phone-call codec;
- actual iPhone speaker characteristics;
- real iPhone-to-Mac distance;
- carrier artifacts;
- real interviewer voice characteristics.

Final wording after success must therefore be:

Synthetic Phone live validation: PASS
Real iPhone speakerphone smoke test: PENDING

Do not claim Phone Mode is fully live-validated.

## Git handling

Expected repository change is test-support script/helper files only.

Before commit:

git diff --check
git status --short
git diff --stat
git diff

Do not commit /tmp logs, screenshots, Application Support data, transcripts, API keys, or private generated answers.

If the reusable script is safe, commit with a focused message such as:

Add synthetic phone mode validation script

Push main and verify HEAD == origin/main and clean worktree.

## Acceptance criteria

Phase 6F.2 passes only if:

1. No production Swift logic changes.
2. A reusable synthetic acoustic runner exists.
3. Audio is played through physical Mac speakers with say.
4. Phone Mode receives it through the real Mac microphone.
5. Option+Space is triggered live.
6. Case A answers Why Komatsu rather than prior SAP/ERP speech.
7. Case B correctly answers ERP/SAP and preserves the no-direct-SAP boundary.
8. Case C answers urgent purchasing context.
9. Case D is executed and honestly reported PASS or FAIL.
10. Suggestion text is captured automatically where Accessibility permits.
11. Failure to extract UI content is reported honestly.
12. Realtime/debug evidence is collected.
13. No private output or secrets enter Git.
14. git diff --check passes.
15. Real iPhone validation remains explicitly PENDING.

## Completion report

Report:

1. starting HEAD;
2. final HEAD;
3. files created/changed;
4. default input/output devices observed;
5. whether Phone Mode and active Komatsu profile were verified automatically or manually;
6. whether Accessibility UI scripting was available;
7. exact synthetic script command;
8. Case A utterances, copied answer if available, PASS/FAIL;
9. Case B utterances, copied answer if available, PASS/FAIL;
10. Case C utterances, copied answer if available, PASS/FAIL;
11. Case D utterances, copied answer if available, PASS/FAIL;
12. optional Case E result;
13. evidence that the real mic/Realtime transcription path was exercised;
14. relevant log evidence;
15. hotkey/UI automation failures;
16. whether consumed-marker behavior was observed across sequential real requests;
17. whether any production code changed, expected NO;
18. git diff --check result;
19. HEAD / origin-main;
20. worktree status;
21. Synthetic Phone live validation status;
22. Real iPhone speakerphone status = PENDING;
23. residual risks.

Stop after Phase 6F.2.
