# Next Execute Prompt — Post-Refactor UAT Hotfix 1.1: Prevent Deictic Rule from Swallowing Short Topic Switches

Baseline: latest clean origin/main.

Hotfix 1 implementation commit:
  b41f033d2d704dcef06fb5dac2baa3877582cbff
  Fix deictic Pack follow-up continuity

Independent audit result:
- original UAT bug ('How would you learn that quickly?' -> Verified Matrix) is addressed;
- positive deictic follow-up coverage exists;
- AppCoordinator integration coverage exists;
- frozen subsystems were respected;
- BUT final acceptance is HOLD because the new heuristic can swallow a legitimate one-topic new question.

This is a narrow correction to Hotfix 1. Do not create a new architecture phase.
Work directly on main. Do not create a branch.

---

## 1. Specific regression in current implementation

Current isDeicticProbe computes:
  topic = query.content - genericStems - deicticStems
  return topic.count < InterviewPackRetrievalTuning.weightedMinimumTokens

weightedMinimumTokens == 2.

This is not a safe definition of 'no independent topic'. It is only the threshold for the weighted-match branch. The new-question cascade separately supports 1–2 word topic matches.

Therefore a turn such as:
  Current parent: Q06
  Interviewer: 'What about that SAP?'

has one real independent topic token: SAP.

The current deictic rule sees topic.count == 1 and returns contextualFollowUp BEFORE the Questions search can switch to Q13.

That violates the existing invariant already tested by:
  SAP? from another parent -> Q13

and violates the design rule that a clear new topic must break continuity.

---

## 2. Required behavior

Preserve the successful Hotfix-1 UAT case:
  Q13 committed
  'How would you learn that quickly?'
  -> contextualFollowUp
  -> Q13
  -> Prepared Pack

Also preserve:
  'Which part of it would you learn first?'
  -> contextualFollowUp

  'Can you explain that in more detail?'
  -> contextualFollowUp

But a short, strong topic switch must NOT be swallowed merely because only one independent topic token remains.

Required examples:
  Current parent Q06 + 'What about that SAP?'
  -> must switch through normal new-question search to Q13

  Current parent Q06 + 'What about this SAP?'
  -> must switch to Q13

  Current parent Q06 + 'SAP?'
  -> must still switch to Q13

Presence of that/this/it is not enough to override a strong prepared-topic hit.

---

## 3. Implementation constraint

Do NOT fix this by changing weightedMinimumTokens.
Do NOT lower or raise retrieval thresholds.
Do NOT globally search follow-ups.
Do NOT add LLM/embedding/transcript classification.

Use a deterministic local rule.

Preferred design principle:
  a deictic continuity candidate must not pre-empt a strong normal Questions/Broad Questions hit that clearly identifies another prepared family.

One acceptable approach:
- after explicit prepared follow-up / purely generic probe handling;
- detect a possible deictic contextual probe;
- if the turn contains independent topic content, allow the normal Q/B search to prove a strong new-family match first;
- if there is no strong prepared new-family hit and the turn is otherwise a low-information deictic probe, keep the current parent;
- preserve PACK_MISS for genuinely self-contained unprepared new questions instead of automatically forcing every deictic sentence into the old parent.

Another deterministic implementation is acceptable if all positive and negative regressions below pass.

Do not couple the fix to Q13 specifically.

---

## 4. Required retriever regression tests

Keep all Hotfix-1 tests, and add at minimum:

Positive continuity:
1. Q13 + 'How would you learn that quickly?' -> contextualFollowUp Q13;
2. Q13 + 'Which part of it would you learn first?' -> contextualFollowUp Q13;
3. Q13 + 'Can you explain that in more detail?' -> contextualFollowUp Q13.

Short prepared-topic switches:
4. Q06 + 'What about that SAP?' -> exact/question Q13, not contextualFollowUp;
5. Q06 + 'What about this SAP?' -> exact/question Q13, not contextualFollowUp;
6. Q06 + 'SAP?' -> exact/question Q13.

Independent new-question protection:
7. Q13 + 'What would you focus on first?' -> not contextualFollowUp;
8. Q13 + 'How would you manage SAP inventory?' -> normal new-question cascade, not contextualFollowUp;
9. a clearly different prepared question still switches family;
10. no current parent + low-information deictic probe -> PACK_MISS.

Add a direct regression demonstrating that a single meaningful topic token is not automatically classified as 'too little topic content'.

---

## 5. AppCoordinator integration

Retain the existing Hotfix-1 coordinator test proving:
  Q13 -> 'How would you learn that quickly?' -> Prepared Pack / contextualFollowUp.

Add one coordinator-level topic-switch regression if practical:
  commit Q06;
  ask 'What about that SAP?';
  assert Prepared Pack;
  assert pending family Q13;
  assert lastMatchKind is question, not contextualFollowUp;
  assert the Q13 prepared answer context is sent.

Do not change History/provenance schema.

---

## 6. Frozen subsystems

Do not modify:
- parser or Pack format contract;
- persistence/store migration;
- Active Interview UI;
- Matrix retrieval/scoring/content;
- PromptBuilder;
- InterviewPackAnswerContext unless compile-only necessity;
- AI Reference policy;
- History schema/source labels;
- Reference subsystem;
- Phone mode;
- audio/VAD/Realtime.

Do not reopen Profile/JD or legacy Markdown support.

---

## 7. Documentation

Only adjust docs/ARCHITECTURE.md if the Hotfix-1 wording becomes inaccurate.

The documentation must not imply that any deictic sentence with fewer than two topic tokens is automatically parent-scoped.

---

## 8. Gates

Before editing:
  git checkout main
  git pull --ff-only origin main
  git status --short
  git rev-parse HEAD

Focused tests at minimum:
- InterviewPackRetrieverTests
- InterviewPackCoordinatorTests
- InterviewPackAnswerPathTests
- SessionHistoryProvenanceTests

Required: 0 failures.

Then full Debug from StealthApp:
  xcodegen generate
  rm -rf /tmp/InterviewAssist-uat-hotfix11-tests /tmp/InterviewAssist-uat-hotfix11-tests.xcresult
  xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-uat-hotfix11-tests -resultBundlePath /tmp/InterviewAssist-uat-hotfix11-tests.xcresult CODE_SIGNING_ALLOWED=NO test

Required: exit 0, 0 failures.

Release:
  rm -rf /tmp/InterviewAssist-uat-hotfix11-release
  xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release -derivedDataPath /tmp/InterviewAssist-uat-hotfix11-release CODE_SIGNING_ALLOWED=NO build

Required: exit 0.

Then:
  git diff --check
  git status --short

Do not stage build artifacts, xcresult files, personal interview Markdown, InterviewPacks, History, or unrelated files.

---

## 9. Commit / push

Work directly on main.
Do not create a branch.

Suggested commit:
  Protect short topic switches from deictic continuity

Push origin/main.
Stop after Hotfix 1.1.

---

## 10. Final report

Report:
1. starting/final SHA;
2. changed production files;
3. corrected deictic decision rule;
4. original Sydney Trains UAT case result;
5. 'What about that SAP?' result;
6. 'What about this SAP?' result;
7. SAP? topic-switch regression result;
8. independent new-question protection results;
9. coordinator integration results;
10. focused tests;
11. full Debug result;
12. Release result;
13. git diff --check;
14. documentation adjustment, if any;
15. confirmation thresholds unchanged;
16. confirmation frozen subsystems unchanged;
17. confirmation no branch;
18. confirmation no personal interview Markdown committed.

Stop after the report.