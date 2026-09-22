# Next Execute Prompt — Post-Refactor UAT Hotfix 1: Deictic Pack Follow-Up Continuity

Baseline: latest clean origin/main.

Current accepted architecture:
- Interview Pack refactor is FINAL COMPLETE through Phase 6B.1.
- Do not create a new architecture phase.
- This task is a narrow post-refactor UAT bug fix only.

Observed real UAT on Sydney Trains Pack:

1. 'Do you have SAP experience?'
   -> History source badge: Prepared Pack
   -> expected Q13 hit

2. Immediately after, with Q13 as the committed parent:
   'How would you learn that quickly?'
   -> History source badge: Verified Matrix
   -> expected contextual Pack follow-up

This proves a routing bug:

    current parent Q13
    + deictic contextual follow-up ('that')
    -> wrongly enters new-question cascade
    -> Questions miss
    -> Broad Questions miss
    -> PACK_MISS
    -> Verified Matrix

Work directly on main.
Do not create a branch.

---

## 1. Read before editing

Read:
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackRetriever.swift
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackRuntimeState.swift
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackAnswerContext.swift
- StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
- StealthApp/Tests/StealthTests/InterviewPackRetrieverTests.swift
- StealthApp/Tests/StealthTests/InterviewPackCoordinatorTests.swift
- docs/INTERVIEW_PACK_DESIGN.md
- docs/ARCHITECTURE.md

Preserve all accepted Pack-first invariants.

---

## 2. Root cause to address

Current InterviewPackRetriever parent continuity accepts:
- explicit prepared follow-up match;
- query.isGeneric;
- isCuedProbe(...).

The UAT turn:

    How would you learn that quickly?

falls through because:
- 'learn' is generic;
- 'quickly' leaves the query non-generic;
- bare deictic reference 'that' is not itself a contextual cue;
- it is therefore treated as a new question and misses the Pack.

Do not solve this by making every sentence containing 'that', 'it', or 'this' a follow-up.

---

## 3. Add a narrow deterministic deictic-context rule

Add a parent-scoped rule for turns that clearly refer back to the immediately current Pack parent through a deictic reference.

Required target examples:

    How would you learn that quickly?
    Which part of it would you learn first?
    Can you explain that in more detail?
    What would you do with that?

When a currentFamily exists, these should remain in that parent as contextualFollowUp if the turn is primarily a contextual probe rather than a self-contained new topic.

Preferred implementation direction:
- detect deictic tokens/references such as that / it / this / those / these only in a contextual-probe pattern;
- remove framing/generic probe intent before evaluating whether meaningful independent topic content remains;
- if the remaining non-generic topic content is empty or too weak to define a new topic, treat it as a contextual follow-up;
- keep the rule deterministic and local to InterviewPackRetriever.

Exact helper/function names are implementation choices.

Do not use the LLM, embeddings, transcript history, or Matrix to decide this.

---

## 4. Protect new-topic behavior

The fix must NOT swallow legitimate self-contained new questions.

These must continue through the normal Questions -> Broad Questions -> PACK_MISS cascade as appropriate:

    What would you focus on first?
    How would you manage SAP inventory?
    What would you do if a supplier failed at the last minute?
    How do you manage competing priorities?

Presence of 'that/it/this' alone is insufficient.

Add negative tests proving the rule does not trap clearly independent topic questions inside the old parent.

---

## 5. Preserve explicit follow-up precedence

Existing prepared follow-up matching remains first priority.

Required ordering with currentFamily:

    explicit prepared follow-up match
    -> generic contextual probe
    -> deictic contextual probe
    -> existing cued contextual probe
    -> otherwise new-question cascade

If implementation naturally combines generic/deictic/cued logic without changing behavior, that is acceptable.

Do not lower followUpMinimum or new-question thresholds.

Do not globally search follow-ups.

---

## 6. Runtime/provenance expectations

For the UAT sequence:

    Do you have SAP experience?
    How would you learn that quickly?

the second turn must:
- stay in currentFamily Q13;
- return decision .followUp;
- select kind .contextualFollowUp unless it matches an explicit Q13 follow-up;
- keep suggestion source as Prepared Pack;
- build a Pack prompt, not Matrix fallback;
- not create PreviousRetrievalContext from Matrix for that turn;
- not generate AI REFERENCE.

History provenance should therefore record Prepared Pack for the second answer.

Do not change History schema or source labels.

---

## 7. Required retriever tests

Add focused tests in InterviewPackRetrieverTests.

Required positives with a committed current parent:
1. 'How would you learn that quickly?' -> contextualFollowUp, same parent;
2. 'Which part of it would you learn first?' -> contextualFollowUp, same parent;
3. 'Can you explain that in more detail?' -> contextualFollowUp, same parent;
4. equivalent 'it' / 'this' wording remains parent-scoped when no independent topic exists.

Required negatives:
5. 'What would you focus on first?' is not forced into the parent merely because there is a currentFamily;
6. 'How would you manage SAP inventory?' remains eligible for normal new-question search;
7. a clearly different prepared question can still switch family;
8. with no currentFamily, deictic/generic low-information probes still miss rather than inventing a parent.

Also preserve existing tests:
- explicit follow-ups are parent-scoped;
- follow-ups are never globally searched;
- generic probes stay in current parent;
- cued probes stay in current parent;
- word overlap with previous answer alone does not force continuity;
- SAP? can switch from another parent to Q13.

---

## 8. Required AppCoordinator integration test

Add one real coordinator regression using the active Pack and committed state:

Sequence:
1. ask 'Do you have SAP experience?' (or the canonical Q13 wording);
2. simulate response.done so Q13 becomes committed currentFamily;
3. ask 'How would you learn that quickly?'.

Assert second turn:
- coordinator suggestion source == .preparedPack;
- debug pending Pack state currentFamily == .question('Q13');
- lastMatchKind == .contextualFollowUp (unless an explicit prepared follow-up is intentionally matched);
- generated request contains ACTIVE INTERVIEW PACK MATCH / PREPARED ANSWER context;
- generated request does not take the normal Matrix fallback path;
- no AI Reference pending context is created.

Use the existing test helpers/state transaction pattern.

---

## 9. Prompt grounding must remain unchanged

Do not rewrite PromptBuilder or InterviewPackAnswerContext unless a compile-only signature adjustment is absolutely necessary.

This bug is routing/classification, not answer-generation policy.

Do not strengthen or weaken prepared-answer adaptation instructions in this task.

---

## 10. Frozen subsystems

Do not modify:
- Interview Pack parser or format contract;
- persistence/store format migration;
- Active Interview UI;
- Matrix content/retrieval scoring;
- AI Reference policy;
- PromptBuilder behavior;
- History schema/provenance labels;
- Reference subsystem;
- Phone mode;
- audio capture;
- VAD;
- Realtime provider/model;
- Phase 6A/6B documentation authority except a minimal architecture note if necessary.

Do not reopen retired Profile/JD or legacy Markdown compatibility.

---

## 11. Documentation

Only if behavior documentation is now incomplete, make a very small update to docs/ARCHITECTURE.md or docs/INTERVIEW_PACK_DESIGN.md clarifying that low-information deictic probes tied to the current parent remain parent-scoped.

Do not create a new phase section.

---

## 12. Tests and gates

Before editing:
    git checkout main
    git pull --ff-only origin main
    git status --short
    git rev-parse HEAD

Run focused suites at minimum:
- InterviewPackRetrieverTests
- InterviewPackCoordinatorTests
- InterviewPackAnswerPathTests
- SessionHistoryProvenanceTests

Required: 0 failures.

Then full Debug from StealthApp:

    xcodegen generate
    rm -rf /tmp/InterviewAssist-uat-hotfix1-tests /tmp/InterviewAssist-uat-hotfix1-tests.xcresult
    xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-uat-hotfix1-tests -resultBundlePath /tmp/InterviewAssist-uat-hotfix1-tests.xcresult CODE_SIGNING_ALLOWED=NO test

Required: exit 0, 0 failures.

Release:

    rm -rf /tmp/InterviewAssist-uat-hotfix1-release
    xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release -derivedDataPath /tmp/InterviewAssist-uat-hotfix1-release CODE_SIGNING_ALLOWED=NO build

Required: exit 0.

Then:
    git diff --check
    git status --short

Do not stage build artifacts, xcresult files, personal interview Markdown, user InterviewPacks, History, or unrelated files.

---

## 13. Commit / push

Work directly on main.
Do not create a branch.

Suggested commit:
    Fix deictic Pack follow-up continuity

Push origin/main.

Stop after this hotfix.
Do not start another refactor phase.

---

## 14. Final report

Report:
1. starting/final SHA;
2. production files changed;
3. exact deictic classification rule added;
4. positive retriever cases;
5. negative/new-topic protection cases;
6. AppCoordinator integration result;
7. confirmation second SAP turn stays Prepared Pack;
8. confirmation no Matrix fallback/AI Reference on that turn;
9. focused test count/result;
10. full Debug total/failures;
11. Release result;
12. git diff --check;
13. documentation change, if any;
14. confirmation no frozen subsystem changed;
15. confirmation no branch;
16. confirmation no personal interview Markdown committed.

Stop after the report.