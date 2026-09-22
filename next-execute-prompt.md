# Next Execute Prompt — Interview Pack Phase 1.2 Acceptance Completion

Baseline: 63435f0ed0c7b0c28e31681021982718abb94f0f on main.

This is the final acceptance pass for Interview Pack Phase 1. Do not start Phase 2 retrieval/runtime/UI integration yet.

Design authority:
1. docs/INTERVIEW_PACK_DESIGN.md
2. docs/README.md
3. docs/ARCHITECTURE.md as the current implementation baseline

Work directly on main. Do not create a branch.

---

## 1. Current review status

Commit cb9c86420d9bcc919c928cf733d56f12f9f4979e correctly added:
- sibling STAR follow-up support;
- known auxiliary handling for Focus Capability Coverage / Panel Lens / Questions to Ask the Panel;
- H1 Company/Role inference for one clear " - " separator;
- source.md SHA-256 integrity checking during load;
- stronger production-shape fixtures;
- targeted stale truth/retrieval test corrections;
- small QuestionRouter corrections.

Reported gates:
- Interview Pack focused tests: 54/54 passed;
- Release build: passed;
- git diff --check: clean;
- full Debug: 556 tests with 3 remaining assertion failures in the behavioural benchmark area.

Phase 1.1 is therefore not accepted yet.

Independent review also found two real FINAL-pack wrapper headings missing from the current production fixture/parser allow-list:
- ## InterviewAssist FINAL Training Pack - <date>
- ## High-Probability Panel Questions

The real Sydney Trains FINAL file contains both. A valid FINAL pack must not import with warnings because of these standard wrappers.

---

## 2. Recognise the remaining real FINAL wrapper sections

Update InterviewPackParser so:

A. Any level-2 heading beginning case-insensitively with:
InterviewAssist FINAL Training Pack
is treated as a known preparation/header wrapper.

Its body is non-runtime in Phase 1 and must not become personal evidence.

B. The exact level-2 heading:
High-Probability Panel Questions
is treated case-insensitively as a known grouping wrapper.

It creates no runtime item. Following Q01...Q12 headings continue to parse normally.

C. Truly unknown level-2 sections must still emit unrecognisedSection.

Do not make the allow-list so broad that arbitrary "Interview..." headings become accepted.

---

## 3. Update the production-shape fixture

The production-shape fixture must mirror the real top-level shape more closely and include:

# Example Rail - Warehouse Manager TFLE
## InterviewAssist FINAL Training Pack - 23 Sep 2026

with representative lines:
- Interview:
- Answer rule:
- Official emphasis:
- Core strategy:

Then:
- ## Focus Capability Coverage
- ## Core STAR Library
- Reserve STAR plus sibling ### Likely follow-ups for the Reserve Automation STAR
- ## High-Probability Panel Questions
- Q01 and Q02 with normal ### Likely follow-ups
- ## Technical Quick Answers
- ## Panel Lens
- ## Questions to Ask the Panel
- ## Do Not Overclaim
- ## 30-Minute Interview Timing

Acceptance:
- zero parser warnings/errors for the production-shape fixture;
- Q items preserved;
- Reserve STAR follow-ups preserved;
- Company/Role derived from H1;
- quick answers/boundaries/timing preserved;
- wrapper prose never leaks into Q/STAR/Quick Answer evidence;
- a genuinely unknown wrapper still warns.

---

## 4. Resolve the remaining 3 Debug failures

Rerun the full Debug suite first and capture the exact:
- XCTest method name;
- question text;
- expected primaryBehaviouralItemID;
- actual primaryBehaviouralItemID;
- actual itemIDs;
- BehaviouralPrimarySelector top/runner/confidence/signals.

Do not guess.

Classify each failure as:
1. stale benchmark expectation;
2. QuestionRouter defect;
3. retrieval candidacy/ranking defect;
4. BehaviouralPrimarySelector ambiguity/selection defect.

Rules:
- do not change Fred's verified facts or boundaries to satisfy tests;
- do not weaken the selector so it always chooses a story;
- wrong story is worse than abstention;
- do not add more Sydney-Trains-specific aliases to keep expanding the legacy Matrix selector;
- do not redesign Profile Focus/Support;
- do not implement Pack Broad here.

docs/INTERVIEW_PACK_DESIGN.md now defines PACK_BROAD for Phase 2. If a legacy benchmark question is genuinely broad/ambiguous and the selector should abstain, update a stale expected story to nil only when that is consistent with the current answer-policy contract and document why.

For high-probability questions already represented in the Interview Pack, do not add new global Matrix hacks merely to make the old Profile-first benchmark select a story.

If a truth/product decision is required, stop and report.

Target gate: full Debug suite = 0 failures.

---

## 5. Re-check Phase 1.1 QuestionRouter changes

Preserve these semantics:
- "Describe a warehouse process improvement you introduced." -> behavioural
- "Tell us about a difficult operational problem you identified and solved." -> behavioural
- "What would you do if a critical material was not available when production needed it?" -> scenario

Preserve negative controls:
- "What is warehouse process improvement?" -> factual/background
- "Describe an improvement you would introduce." -> not behavioural
- "What does unavailable stock mean?" -> factual/background

Do not broaden Router phrases beyond demonstrated need.

---

## 6. H1 partial-metadata edge case

Add a focused test for:

# Example Rail - Warehouse Manager TFLE
**Company:** Example Rail NSW

Current code only infers H1 fields when both Company and Role are missing.

Choose and document one deterministic policy:
- keep explicit Company and leave missing Role nil; or
- keep explicit Company and infer only the missing Role.

Never overwrite an explicit metadata field.

No broad parser redesign is needed.

---

## 7. Preserve source integrity behaviour

Focused tests must still prove:
- unchanged source.md + pack.json loads;
- missing source.md skips with warning;
- modified source.md causes stale pack.json to be skipped;
- active ID pointing to an integrity-failed pack is cleared;
- tests never write Fred's real Application Support data.

No auto-recompile-on-load in Phase 1.

---

## 8. Actual Sydney Trains FINAL parser probe

If the real full Sydney Trains FINAL Markdown is available locally, run a read-only parser probe.

Expected structure includes:
- H1 Company - Role;
- InterviewAssist FINAL Training Pack wrapper;
- Focus Capability Coverage;
- Core STAR Library;
- sibling Reserve STAR follow-ups;
- High-Probability Panel Questions wrapper;
- Q01-Q12;
- Technical Quick Answers;
- Panel Lens;
- Questions to Ask the Panel;
- Do Not Overclaim;
- 30-Minute Interview Timing.

Report:
- primary question count;
- total Q follow-up count;
- STAR count;
- Reserve STAR follow-up count;
- quick-answer count;
- boundary count;
- warnings/errors.

Target: 0 warnings, 0 errors for known format structure.

Do not commit the personal pack.
If unavailable, report NOT EXECUTED.

---

## 9. Scope

Primary expected changes:
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackParser.swift
- StealthApp/Tests/StealthTests/InterviewPackFixtures.swift
- StealthApp/Tests/StealthTests/InterviewPackParserTests.swift

Plus only the minimum legacy test/production files genuinely required to make the remaining 3 Debug failures green after diagnosis.

Do not implement:
- InterviewPackRetriever;
- pack follow-up runtime state;
- AppCoordinator Pack First routing;
- PromptBuilder pack path;
- Active Interview UI;
- Matrix changes for the new architecture;
- Unverified Reference changes;
- Realtime/audio changes;
- Pack Broad runtime.

---

## 10. Gates

Before editing:
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD

Expected starting HEAD: 63435f0ed0c7b0c28e31681021982718abb94f0f.
If main advanced, inspect and use the current clean main. Never reset newer work.

Run focused Interview Pack tests.

Then:
cd StealthApp
xcodegen generate

Run full Debug tests with a fresh DerivedData/result bundle.
Required: exit 0 and 0 failures.

Run Release build with CODE_SIGNING_ALLOWED=NO.
Required: exit 0.

Then:
git diff --check
git status --short

Do not stage build stamps or local artifacts.

---

## 11. Commit/push rule

Work directly on main.
Do not create a branch.

Only commit/push when:
- focused Interview Pack tests pass;
- production-shape fixture passes;
- full Debug has 0 failures;
- Release build passes;
- git diff --check is clean.

Suggested commit:
Complete Interview Pack Phase 1 acceptance

Then push origin main.

If Debug still has failures, do not declare Phase 1 complete. Stop and report exact blockers.

---

## 12. Final report

Report:
1. starting/final SHA;
2. changed files;
3. handling of the two additional real FINAL wrapper sections;
4. production-shape fixture result;
5. partial H1 metadata policy;
6. sibling STAR follow-up regression result;
7. source-integrity regression result;
8. exact original 3 failing assertions and root cause for each;
9. exact fix/expectation correction for each;
10. focused test count/result;
11. full Debug total/failures (must be 0 for acceptance);
12. Release build result;
13. git diff --check result;
14. actual Sydney Trains parser probe result or NOT EXECUTED;
15. confirmation no branch was created;
16. confirmation Phase 2 code was not started.

Stop after this pass.
