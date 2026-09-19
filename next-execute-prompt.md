# Next Execute Prompt — Make Question Assembly Turn-Aware for Long Interview Scenarios

## Objective

Harden QuestionAssembler for real interview usage where the interviewer may spend 45–90+ seconds describing a scenario, pause between clauses, and only ask the actual question at the end.

This task follows review of the current live pipeline at commit:

`264992644b8914dbeb1e4deda3cf5715e62b5ff4`

Important real-use assumption:
- during interviews, the candidate microphone will normally be muted in InterviewAssist;
- reply generation is manually triggered with Option+Space;
- the existing consumed-marker logic therefore provides the primary turn boundary;
- we do NOT need semantic endpointing, backchannel classification, another LLM, or new network logic.

The current weakness is in QuestionAssembler:
- it stops when adjacent interviewer transcript chunks are more than 8 seconds apart;
- it allows at most 60 seconds initially;
- if old `scenarioCues` do not match, it trims the assembled content back to 45 seconds;
- therefore a long scenario can lose its opening constraints before the hardened QuestionRouter ever sees them.

Primary goal:
**assemble the complete unconsumed interviewer turn first, then let QuestionRouter classify it.**

Priority:
preserve interviewer constraints > consumed-marker safety > regression safety > minimal implementation > no runtime latency increase

---

## 1. Read current code before editing

Inspect at minimum:

- `StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift`
- `StealthApp/Tests/StealthTests/QuestionAssemblerTests.swift`
- the reply path in `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift` only to understand the existing consumed-marker flow

Important current architecture:

```
AppCoordinator.requestSuggestion(.reply)
    -> QuestionAssembler.unconsumedLines(
         from: transcript.lines,
         lastConsumedID: lastConsumedThemLineID,
         lastConsumedAt: lastConsumedThemAt
       )
    -> questionAssembler.assemble(from: candidateLines)
    -> QuestionRouter.classify(assembled.text)
    -> KnowledgeRetriever
    -> PromptBuilder
    -> ONE answer-model request
```

The consumed marker is already advanced only after a reply request is successfully assembled.

Do not redesign AppCoordinator.

---

## 2. Scope

Modify ONLY:

- `StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift`
- `StealthApp/Tests/StealthTests/QuestionAssemblerTests.swift`

Do NOT modify:
- AppCoordinator.swift
- QuestionRouter.swift
- QuestionRouterTests.swift
- PromptBuilder.swift
- KnowledgeRetriever.swift
- TranscriptStore.swift
- Config.swift
- RealtimeClient.swift
- AudioCaptureManager.swift
- MicCaptureManager.swift
- Interview Profile code
- Matrix code
- run.sh
- signing/TCC/Keychain files
- model/transcription configuration

If another file appears necessary, STOP and report why instead of widening scope.

---

## 3. Replace time/cue-driven retention with turn-driven assembly

Current behavior conceptually does:

```
latest Them
-> walk backward
-> stop if a You line appears
-> stop if adjacent gap > 8 sec
-> stop outside 60 sec
-> detect old scenarioCues
-> if no cue, trim to 45 sec
```

This is no longer the desired behavior.

New behavior for `assemble(from:)`:

```
latest Them
-> walk backward through the supplied unconsumed lines
-> include interviewer (.them) lines belonging to the current turn
-> stop on a real .you line as a defensive boundary
-> DO NOT stop because of an 8-second gap
-> DO NOT trim based on 45-second normal lookback
-> DO NOT trim based on 60-second scenario lookback
-> DO NOT let scenarioCues decide how much text is retained
-> enforce maxCharacterLimit = 4000 as the safety cap
```

The main boundary is already the set of unconsumed lines supplied by AppCoordinator after the last Option+Space consumption marker.

This is intentional.

Do not introduce a new fixed 90/120-second cutoff unless an existing invariant absolutely requires one. The 4000-character cap is the safety bound.

---

## 4. Preserve consumed-marker behavior

Do NOT change the semantics of:

```swift
QuestionAssembler.unconsumedLines(
    from:lastConsumedID:lastConsumedAt:
)
```

It must continue to guarantee:

- if consumed ID exists, only lines strictly after it are eligible;
- if consumed ID has rolled out of transcript history, timestamp fallback is used;
- if there are no new lines after the marker, assembly is empty;
- a previously answered interviewer question must not be reassembled into the next answer request.

Existing consumed-marker regression tests must remain green.

---

## 5. Preserve .you as a defensive turn boundary

Even though the candidate mic is expected to be muted during real interviews, retain the current defensive behavior:

- walking backward from the latest interviewer line;
- if a `.you` line is encountered, stop;
- never include candidate speech inside the assembled interviewer question.

Do NOT add:
- short-backchannel detection;
- "yeah/right/okay" special cases;
- semantic speaker-turn inference.

They are unnecessary for the intended muted-mic workflow and would add complexity.

---

## 6. Scenario cues must no longer control retention

The existing:

```swift
scenarioCues
containsScenarioCue
```

may remain for backward compatibility / diagnostics if useful.

However:

**`containsScenarioCue` must not control which lines are retained.**

Specifically remove behavior equivalent to:

- scenario cue -> 60-second retention;
- no scenario cue -> 45-second retention.

Do not expand `scenarioCues` with another large phrase list.

Do not call an LLM.

Do not use QuestionRouter as a prerequisite for retaining text.

The hardened QuestionRouter must receive the already-assembled turn, not determine how much transcript survives.

If `containsScenarioCue` remains legacy/diagnostic-only, document that clearly in code comments.

---

## 7. Long-scenario regression tests

Update the existing tests to reflect the new turn-first semantics.

The current test:

```
testStopsOnExcessiveTimeGap
```

is now conceptually obsolete.

Replace or rewrite it so a large pause between interviewer chunks is preserved when no `.you` boundary and no consumed marker separates them.

Add focused tests covering all of the following.

### A. Long scenario: 70–90 seconds, multiple large pauses

Construct interviewer lines spanning roughly 75–90 seconds, with multiple adjacent gaps greater than 8 seconds.

Use wording that does NOT depend on the old `scenarioCues`, for example concepts such as:

```
You are responsible for two urgent requests from different managers.
One affects a customer commitment.
The other affects an internal reporting deadline.
There are dependencies on Finance and warehouse operations.
How do you choose which to tackle first?
```

Requirements:
- all interviewer lines are retained;
- earliest scenario constraints are present in `assembled.text`;
- final question is present;
- `lineCount` reflects all included interviewer lines;
- no 45-second truncation;
- no 60-second truncation.

### B. Long ordinary/non-scenario multi-part question

Create an interviewer turn spanning >45 seconds that is NOT a scenario.

Example structure:

```
I'd like to understand your background.
First, talk me through the ERP systems you have used.
Then explain your role in UAT.
Finally, what was your involvement after go-live?
```

Requirements:
- opening context is retained even without scenario cues;
- all chunks are included.

### C. Large adjacent silence

At least one test where two interviewer lines are separated by >8 seconds but belong to the same unconsumed turn.

Expected:
- both remain assembled.

### D. Defensive .you boundary

Keep or strengthen the current `testStopsOnYouLine`.

Expected:
- interviewer content before the candidate line is excluded;
- candidate line is excluded;
- only the interviewer turn after the candidate line is assembled.

### E. Consumed-marker separation

Preserve:
- two questions <8 seconds apart can still be separated by the consumed marker;
- previously consumed question never reappears.

This is important because removing the 8-second gap heuristic makes the consumed marker even more authoritative.

### F. 4000-character safety cap

Add or retain a test proving:
- a very long interviewer turn is capped at `maxCharacterLimit`;
- newest content, especially the final question, is preserved;
- no crash / invalid String indexing occurs.

Do not over-engineer exact line-level truncation unless necessary.

---

## 8. Important contrast: do not merge already-consumed questions

Removing the 8-second gap cutoff must NOT cause this regression:

```
Q1 answered with Option+Space
5 seconds later interviewer asks Q2
Option+Space again
```

Q2 assembly must contain only Q2 because AppCoordinator passes only unconsumed lines.

The existing test:

```
testTwoDifferentQuestionsUnder8SecondsApartAssembly
```

already captures this concept and must continue to pass.

Do not solve this with time heuristics.

---

## 9. Preserve public API compatibility

Do not change:

```swift
AssembledQuestion
QuestionAssembler.assemble(...)
QuestionAssembler.unconsumedLines(...)
```

unless a tiny internal refactor is required.

Keep:
- `text`
- `lineCount`
- `startedAt`
- `endedAt`
- `containsScenarioCue`

No downstream call-site changes should be necessary.

---

## 10. Runtime / architecture constraints

Must remain:
- synchronous
- local
- deterministic
- no LLM
- no network
- no embeddings
- no disk I/O
- no new model call
- no semantic endpointing
- no background task

Question assembly should remain simple linear processing over a small in-memory transcript slice.

Do not alter the existing one-model answer architecture.

---

## 11. Test and build

Run focused QuestionAssembler tests first.

Then run the safe test suite:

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
- change Keychain/TCC
- modify model/transcription settings
- run AppCoordinatorRegressionTests unless required by an actual compile dependency

---

## 12. Diff review before commit

Before committing, verify:

1. only QuestionAssembler.swift and QuestionAssemblerTests.swift changed;
2. adjacent interviewer gap >8 seconds no longer cuts the current unconsumed turn;
3. 45-second non-scenario trimming is gone;
4. 60-second scenario retention ceiling is gone;
5. scenarioCues no longer decide retention;
6. .you remains a hard defensive boundary;
7. consumed-marker tests still pass;
8. long scenario >60 seconds preserves opening constraints;
9. long ordinary question >45 seconds preserves opening context;
10. maxCharacterLimit still protects oversized turns;
11. no Router/Prompt/Retriever/Realtime changes;
12. no new runtime dependency.

---

## 13. Commit

Commit message:

```
Make question assembly turn-aware
```

Push to `main`.

---

## 14. Completion report

Report:

1. commit SHA;
2. changed files;
3. exact new assembly algorithm;
4. which old time-based rules were removed;
5. role of consumed marker after the change;
6. behavior on `.you` lines;
7. whether `scenarioCues` remains and, if so, its exact remaining purpose;
8. long-scenario test duration/span and result;
9. long ordinary-question span and result;
10. >8-second gap regression result;
11. consumed-marker regression result;
12. 4000-character cap test result;
13. focused QuestionAssembler test result;
14. safe-suite result and final XCTest method count;
15. Debug build result;
16. Release build result;
17. protected-file status;
18. HEAD/origin-main sync;
19. any deviation from this prompt.

Do not make unrelated changes.
