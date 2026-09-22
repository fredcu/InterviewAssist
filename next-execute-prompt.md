# Next Execute Prompt — Interview Pack Phase 2: Retriever + Follow-Up State

Phase 1 accepted implementation baseline: 912bf3dbb4fe0e8462e2a0c50a8426cf1383c851.

Start from latest clean origin/main. Work directly on main. Do not create a branch.

This phase implements local Interview Pack retrieval and conversational pack state only.
Do NOT integrate the new retriever into AppCoordinator, PromptBuilder, Realtime, History UI or Active Interview UI. That is Phase 3.

## 1. Read first
- docs/INTERVIEW_PACK_DESIGN.md
- current InterviewPack models/parser/store
- TextNormalizer
- QuestionRouter
- existing legacy follow-up helpers only as reference; avoid coupling the new Pack retriever to Matrix retrieval.

## 2. Goal
Implement a deterministic local InterviewPackRetriever with four high-level outcomes:
- PACK_EXACT
- PACK_FOLLOWUP
- PACK_BROAD
- PACK_MISS

Prepared source kinds:
- primary Q
- Q follow-up
- Technical Quick Answer
- direct STAR
- STAR follow-up
- contextual continuation
- broad bounded candidate set

No network, no vector DB, no embeddings, no LLM call in Phase 2.
For ambiguous PACK_BROAD, return candidates only. LLM tie-break comes in Phase 3.

## 3. New runtime-state model
Add InterviewPackRetriever.swift and InterviewPackRuntimeState.swift under the InterviewPack module.

State must support both question and story families:
- InterviewPackFamilyRef.question(Qxx)
- InterviewPackFamilyRef.story(STAR ID / Reserve STAR)

InterviewPackRuntimeState should carry at minimum:
- activePackID
- currentFamily
- lastMatchedItemID
- lastMatchKind

Do not model continuity only as currentPrimaryQuestionID. Direct Reserve STAR answers have their own prepared follow-ups.

Match/result types should distinguish:
- primaryQuestion
- questionFollowUp
- quickAnswer
- story
- storyFollowUp
- contextualFollowUp
- broad

Retrieval result must expose:
- decision
- selected candidate if resolved
- broad candidates if ambiguous
- broad intent (pastExample / approach) where applicable
- proposed state
- auditable diagnostics including score, margin and reason.

## 4. Candidate priority
Use this conceptual order:
1. explicit follow-ups under current active family
2. strong new-topic switch detection
3. generic contextual continuation inside current family
4. globally searchable explicit follow-ups
5. primary Q title + Likely variants
6. Technical Quick Answer title
7. direct STAR fallback for behavioural/personal questions
8. PACK_BROAD candidate formation
9. PACK_MISS

## 5. Explicit follow-ups
Examples:
- current Q08 + 'How much did you save?' -> prepared Q08 follow-up, keep Q08 family.
- current Reserve STAR + 'Did it change the database directly?' -> Reserve STAR.F01, keep story family.
- no current family + 'Why Example Rail?' -> global Q01 follow-up and set Q01 family.
- a sufficiently specific STAR follow-up may also match globally and set the corresponding story family.

Never require the parent to have been asked first for an explicit prepared follow-up.

## 6. Generic contextual follow-up
Recognise low-information turns such as:
- Why?
- What happened next?
- What did you personally do?
- What was your role?
- What was the result?
- What changed?
- What did you learn?
- How did you decide?
- How did they respond?
- Would you do anything differently?
- Can you explain that?
- Can you give me more detail?

If there is an active family and no strong new-topic match, return PACK_FOLLOWUP / contextualFollowUp and preserve the family.

Short strong topics must break continuity. Examples:
- SAP?
- Inventory accuracy?
- First 90 days?
- Freight?
- Forecasting?

## 7. Strong topic switch
Continuity is a bonus, not a lock.
Examples:
- current Q06 + 'What ERP systems have you used?' -> ERP/WMS/SAP Quick Answer; clear Q06 family.
- current Q02 + 'What KPIs would you use?' -> Q10.

A new-topic override needs a strong deterministic signal. Weak lexical noise must not break continuity.

## 8. Primary questions
Search primary Q title and Likely variants as the strongest normal retrieval signals.
A strong title/variant match returns PACK_EXACT / primaryQuestion and sets question(Qxx) family.
Panel Listening For is role-side context, not evidence; if used for retrieval at all it must be weak and never outrank title/variant evidence.

## 9. Technical Quick Answers
Quick Answer headings are first-class.
Examples:
- What ERP systems have you used? What about SAP?
- Tell me about forecasting/reporting.
- How do you manage inventory accuracy?
- What would you focus on in your first 90 days?

A Quick Answer hit returns PACK_EXACT / quickAnswer and normally clears the previous question/story family.
Short strong queries such as SAP? must work.

## 10. Direct STAR fallback inside the Pack
This is required.
The STAR library is part of the active Markdown and can be a direct prepared answer source.

Search STARs only after no strong explicit follow-up, Q title/variant or Quick Answer match.
Signals may use STAR title, capabilities, evidence text and STAR follow-up question text.
Require meaningful score and top-vs-second margin.

Example: 'Tell me about a time you used automation to improve a repetitive manual process.'
If Reserve Automation STAR is the only clearly relevant prepared event:
- PACK_EXACT
- kind = story
- family = story(Reserve STAR)

Then a prepared STAR follow-up such as 'What was the result?' stays in that story family.
Direct STAR fallback must never beat a strong Q match.
Never blend STARs.

## 11. PACK_BROAD
Broad questions are a first-class outcome.

Examples:
- Tell me about a challenge you faced.
- Tell me about a difficult situation.
- Tell me about a time you improved something.
- How do you manage priorities?
- How do you deal with pressure?

Broad past-example cues include tell me about a time / give me an example / describe a situation / when have you.
Broad approach cues include how do you / what is your approach / how would you normally / what steps do you take.

Rules:
- follow-up continuity outranks broad handling;
- strong exact/variant/quick/follow-up match outranks broad;
- max broad candidates = 3;
- candidates come only from the active Pack;
- Q sections and direct STAR items may be broad candidates;
- if one candidate clearly wins deterministically, selected may be populated;
- if ambiguity remains, selected must be nil and bounded candidates returned;
- no Matrix retrieval;
- no LLM call;
- no arbitrary story selection from document order;
- if nothing meaningfully fits, return PACK_MISS.

For unresolved PACK_BROAD, do not permanently advance currentFamily until Phase 3 chooses one.

## 12. PACK_MISS
Phase 2 returns a miss only.
Do not invoke KnowledgeRetriever, Matrix fallback, PromptBuilder or LLM reasoning.
A clear new-topic miss must not keep an unrelated old family as answer context.

## 13. Deterministic scoring
Reuse TextNormalizer. No embeddings.
Use named constants and tests, not scattered magic numbers.
Diagnostics must explain:
- exact/phrase match
- title/variant/follow-up-heading signal
- meaningful token overlap
- continuity bonus
- new-topic signal
- absolute score
- top-vs-second margin
- why exact / broad / miss was chosen.

Do not force high confidence from one generic token. A wrong STAR is worse than a miss.

## 14. State transitions
- primary Q -> currentFamily question(Qxx), lastMatchedItemID Qxx
- Q follow-up -> keep question(Qxx), lastMatchedItemID Qxx.Fnn
- direct STAR -> currentFamily story(STAR ID)
- STAR follow-up -> keep story(STAR ID)
- Quick Answer -> currentFamily nil
- contextual follow-up -> currentFamily unchanged
- unresolved broad -> no arbitrary family assignment
- active pack ID change -> reset family and last matched item.

A small helper for applying a later broad selection is allowed, but no LLM is called in Phase 2.

## 15. Acceptance fixture
Add a synthetic retrieval acceptance fixture in the established FINAL Markdown style.
It should structurally mirror the Sydney Trains pack without copying Fred's private full answers.

Include:
- Q01-Q12 question categories matching the production shapes
- Likely variants
- prepared Q follow-ups
- STAR 1-8 plus Reserve Automation STAR
- Reserve STAR sibling follow-ups
- Technical Quick Answers
- boundaries and timing.

Answers can be short fictional placeholders.

## 16. Required tests
Primary/variant:
- Q01-Q12 main prompts select intended Q.
- representative Likely variants select intended Q.
- weak unrelated question does not force a Q.

Explicit follow-up:
- current Q02 + How did you decide what to prioritise? -> Q02 follow-up.
- current Q08 + How much did you save? -> Q08 follow-up.
- no family + Why Example Rail? -> Q01 follow-up globally.
- current Q12 + Can you give a real example? -> Q12 explicit follow-up.

Generic continuation:
- current Q06 + What did you personally do? -> contextual Q06.
- current Q03 + Why? -> contextual Q03.
- current family + generic result question with no explicit child -> same family.

Topic switch:
- current Q06 + What ERP systems have you used? -> ERP quick answer.
- current Q03 + SAP? -> ERP quick answer.
- current Q02 + What KPIs would you use? -> Q10.

Direct STAR:
- automation/manual-process question -> Reserve Automation STAR when clearly strongest.
- current Reserve STAR + Did it change the database directly? -> Reserve STAR.F01.
- no family + exact Reserve STAR follow-up -> global STAR follow-up and story family.
- direct STAR never beats a strong Q match.

Broad:
- Tell me about a challenge you faced. -> PACK_BROAD, <=3 candidates.
- Tell me about a difficult situation. -> PACK_BROAD, not arbitrary story.
- How do you manage priorities? -> PACK_BROAD + approach intent.
- Tell me about a time you improved something. -> PACK_BROAD + pastExample intent.
- unresolved broad does not advance an arbitrary family.
- current-family generic Why? remains follow-up, not broad.

Miss:
- clearly unrelated personal example -> PACK_MISS.
- miss does not call Matrix/LLM.
- clear new-topic miss does not reuse stale family.

## 17. Real Sydney Trains structural expectations
Independent source inspection of the actual FINAL pack shows:
- 12 primary Q sections
- 42 explicit Q follow-up questions
- 9 STAR stories including Reserve STAR
- 4 Reserve STAR follow-ups
- 6 Technical Quick Answers
- 6 Do Not Overclaim boundaries

If the full real file is locally available, run read-only parser/retrieval probes against it. Do not commit it.
Parser target: 0 structural warnings, 0 errors.
Retrieval probes should include Q02, Q06, Q08 follow-up 'How much did you save?', Q12 -> 'Can you give a real example?', ERP question, a broad challenge question, and an automation/manual-process question.
If unavailable, report NOT EXECUTED.

## 18. No live integration
Do not wire InterviewPackRetriever into:
- AppCoordinator
- PromptBuilder
- Realtime request flow
- History
- menu bar / Active Interview UI.

Do not replace Interview Profiles yet.
Do not implement Matrix fallback from Pack miss yet.
Do not implement LLM tie-break for PACK_BROAD yet.
This phase must remain inert in production runtime.

## 19. Documentation
After implementation, update docs/ARCHITECTURE.md only to list the new inert retriever/runtime-state subsystem.
Do not describe Pack First as live until Phase 3.
Do not recreate deleted legacy design docs.

## 20. Gates
Run focused Interview Pack parser/store/retriever tests.
Then run xcodegen generate.
Then full Debug xcodebuild test with fresh DerivedData/result bundle: required exit 0 and 0 failures.
Then Release build with CODE_SIGNING_ALLOWED=NO: required exit 0.
Then git diff --check and git status --short.
Do not stage build stamps or local artifacts.

## 21. Commit/push
Work directly on main. Do not create a branch.
Only commit/push after all gates pass.
Suggested commit: Add Interview Pack retrieval and follow-up state
Push origin main.
Stop after Phase 2. Do not continue into live runtime integration.

## 22. Final report
Report:
1. starting/final SHA;
2. changed files;
3. retrieval result/state model;
4. exact candidate priority order;
5. follow-up continuity rule;
6. strong topic-switch rule;
7. direct STAR fallback rule;
8. PACK_BROAD candidate/tie semantics;
9. max broad candidate count;
10. acceptance fixture structure;
11. focused test count/result;
12. Q01-Q12 retrieval summary;
13. explicit follow-up regressions;
14. Reserve STAR direct/follow-up results;
15. broad-question results;
16. real Sydney Trains probe or NOT EXECUTED;
17. full Debug total/failures;
18. Release build result;
19. git diff --check;
20. confirmation no branch was created;
21. confirmation AppCoordinator/PromptBuilder/UI/Realtime were not wired.

Stop after the report.