# Next Execute Prompt — Interview Pack Phase 2.1 Retrieval Hardening

Baseline: c9cf589c32573d9af03ac89cf254b0a54178a36e on main.

Phase 2 implementation is structurally sound and inert, but independent review found two retrieval-contract gaps that must be closed before Phase 3 live integration.

Read first:
- docs/INTERVIEW_PACK_DESIGN.md
- docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md
- docs/ARCHITECTURE.md
- InterviewPackRetriever.swift
- InterviewPackRuntimeState.swift
- InterviewPack parser/store tests and retrieval fixture/tests.

Work directly on main. Do not create a branch.

## 1. Preserve the current Phase 2 architecture
Keep:
- PACK_EXACT / PACK_FOLLOWUP / PACK_BROAD / PACK_MISS;
- question and story family state;
- direct STAR fallback;
- <=3 broad candidates;
- deterministic TextNormalizer/local scoring;
- no Matrix/network/embeddings/LLM;
- no AppCoordinator/PromptBuilder/Realtime/UI integration.

Do not redesign the retriever from scratch.

## 2. Fix globally searchable generic explicit follow-ups
Current bug:
- makeQuery marks turns such as 'What was the result?' and 'Can you give a real example?' as generic.
- retrieve() currently returns PACK_MISS immediately for a generic turn with no current family, before global explicit follow-up search.
- This violates the design rule that every explicit prepared follow-up is globally searchable when sufficiently unique/specific.

The real FINAL pack contains unique explicit prepared follow-ups including:
- Reserve STAR: 'What was the result?'
- Q12: 'Can you give a real example?'

Required behaviour:
1. Current-family explicit follow-up remains highest priority.
2. With no current family, before generic-no-family miss, search exact/strong global explicit Q and STAR follow-ups.
3. Resolve only when one follow-up clearly wins by exact/strong phrase plus margin.
4. If the same generic follow-up wording exists in multiple families and cannot be disambiguated, do not guess. Return a safe unresolved result (PACK_MISS is acceptable in Phase 2; PACK_BROAD only if you deliberately model bounded follow-up ambiguity and test it).
5. A generic turn with no unique explicit prepared follow-up still returns PACK_MISS.

Add tests:
- no family + exact 'Can you give a real example?' -> Q12.Fxx and family Q12;
- no family + exact Reserve STAR 'What was the result?' -> Reserve STAR follow-up and story family, when unique in fixture;
- duplicate identical 'What was the result?' under two families -> no arbitrary selection;
- no family + bare 'Why?' with no unique explicit prepared child -> miss;
- current family + generic wording still prefers that family over a global child elsewhere.

## 3. Harden direct STAR personal-experience coverage
Current direct STAR evaluation is gated mainly by broadIntent == pastExample.
This is too narrow for natural personal-experience wording that does not literally use the existing cue phrases.

Required examples that should be eligible for direct STAR fallback when no Q/Quick Answer strongly matches:
- 'Have you used automation to improve a process?'
- 'What automation have you done?'
- 'What experience do you have with automation?'
- 'Tell me about your automation experience.'

Do not simply classify every 'have you used X' as a behavioural STAR question if a stronger Q or Quick Answer exists.
Priority remains:
explicit follow-up > strong Q/variant/Quick Answer > direct STAR.

Implement the smallest deterministic personal-example/personal-experience intent expansion needed.
You may extend query intent detection or reuse existing QuestionRouter semantics if doing so does not create undesirable coupling. Prefer a small local rule if sufficient.

Add negative/control tests:
- 'Have you used SAP?' -> ERP/SAP Quick Answer, not STAR;
- 'What is automation?' -> not a direct personal STAR;
- 'How would you automate this future process?' -> scenario/general, not a past STAR unless a prepared Q/Quick Answer explicitly covers it.

## 4. Validate the new authoring-template strategy
docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md intentionally does NOT add a separate Broad Questions answer section.

Broad preparation uses existing runtime-supported fields:
- generic past-example wording is deliberately placed in Likely variants of exactly one preferred Q;
- broad approach/method wording is prepared as method-first Technical Quick Answers;
- PACK_BROAD remains fallback for genuinely unmapped/ambiguous wording.

Add focused retrieval tests proving this contract:

A. Deliberately mapped broad past example
- Fixture: add 'Tell me about a challenge you faced.' as a Likely variant of exactly one chosen Q.
- Query must return PACK_EXACT for that Q, not PACK_BROAD.

B. Deliberately prepared approach answer
- Fixture: add Quick Answer 'Prioritisation Approach'.
- 'How do you manage priorities?' should return that Quick Answer as PACK_EXACT rather than a STAR or broad candidate set.

C. Ambiguous/unmapped broad remains fallback
- A different generic broad question not deliberately mapped still returns PACK_BROAD with <=3 candidates.

D. Duplicate authoring mistake
- If the exact same generic Likely variant appears under two Qs, the retriever must not pick one merely by document order.
- It should remain ambiguous / PACK_BROAD or miss according to existing decision semantics.

Optional but recommended: add a parser warning for the same normalised Likely variant appearing under multiple Qs. If added, make it a warning, not a fatal error, and cover it with parser tests.

## 5. Do not put full duplicate broad answers in the Markdown
Do not introduce a new parsed 'Broad Question Playbook' model in this pass.
The approved authoring policy is:
- past-example broad wording -> map to one existing Q via Likely variants;
- approach broad wording -> method-first Quick Answer;
- unresolved broad -> bounded PACK_BROAD for Phase 3 LLM selection.

This avoids duplicated answer text, fact drift and conflicting STAR ownership.

## 6. Re-check current family/state semantics
Retain:
- resolved primary Q -> question family;
- resolved direct STAR -> story family;
- explicit Q/STAR follow-up -> same family;
- Quick Answer -> clears family;
- unresolved broad -> no arbitrary family;
- miss/new topic -> no stale family reuse.

Add a regression test that a globally resolved generic explicit follow-up correctly establishes its parent family.

## 7. Real FINAL structural/reference expectations
Independent inspection of the current Sydney Trains FINAL source shows:
- 12 Q sections;
- 42 explicit Q follow-ups;
- 9 STAR stories including Reserve STAR;
- 4 Reserve STAR follow-ups;
- 6 Technical Quick Answers;
- 6 Do Not Overclaim boundaries.

If the real file is locally available, run read-only probes for:
- no family + 'Can you give a real example?';
- no family + 'What was the result?';
- 'Have you used automation to improve a process?';
- 'What ERP systems have you used?';
- deliberately broad 'Tell me about a challenge you faced.' (note whether current source maps it or leaves it broad/miss);
- 'How do you manage priorities?' (note current source behaviour; future generated packs will include approach Quick Answers).

Do not commit the personal source file.
If unavailable, report NOT EXECUTED.

## 8. Scope
Expected changes are limited mainly to:
- InterviewPackRetriever.swift;
- InterviewPackRetrievalFixture.swift;
- InterviewPackRetrieverTests.swift;
- optionally InterviewPackParser.swift / parser tests only for duplicate-Likely-variant warning;
- docs/ARCHITECTURE.md only if implementation semantics materially changed.

Do not wire live runtime yet.

## 9. Gates
Before editing:
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD

Expected starting HEAD: c9cf589c32573d9af03ac89cf254b0a54178a36e unless origin/main intentionally advanced.

Run focused Interview Pack parser/store/retriever tests.
Then xcodegen generate.
Then full Debug xcodebuild test with fresh DerivedData/result bundle: required exit 0, 0 failures.
Then Release build with CODE_SIGNING_ALLOWED=NO: required exit 0.
Then git diff --check.

Do not stage build stamps or local artifacts.

## 10. Commit/push
Work directly on main. No branch.
Only commit/push after all gates pass.
Suggested commit: Harden Interview Pack broad and follow-up retrieval
Push origin main.

Stop after Phase 2.1. Do not begin AppCoordinator/PromptBuilder/Realtime/UI integration.

## 11. Final report
Report:
1. starting/final SHA;
2. changed files;
3. global generic explicit-follow-up fix;
4. duplicate/ambiguous global follow-up behaviour;
5. direct STAR personal-experience intent expansion;
6. authoring-template contract tests;
7. mapped broad -> PACK_EXACT result;
8. approach Quick Answer -> PACK_EXACT result;
9. unmapped broad -> PACK_BROAD result;
10. duplicate Likely variant behaviour;
11. focused test count/result;
12. real FINAL probe or NOT EXECUTED;
13. full Debug total/failures;
14. Release build result;
15. git diff --check;
16. confirmation no branch was created;
17. confirmation live Phase 3 integration was not started.

Stop after the report.