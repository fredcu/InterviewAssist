# Next Execute Prompt — Interview Pack Phase 2.1: Two-Section Retrieval Contract

Baseline: latest clean origin/main.

This pass replaces the current cross-domain broad/STAR retrieval assumptions with the newly approved Markdown contract.

Read first:
- docs/INTERVIEW_PACK_DESIGN.md
- docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md
- docs/ARCHITECTURE.md
- current InterviewPack parser/models/retriever/state/tests

Work directly on main. Do not create a branch.

## 1. Target answer domains

The only searchable prepared-answer sections are:

- ## Questions
- ## Broad Questions

Supporting STAR Library remains parsed but is not a primary search domain.

Remove the target/runtime concept of:
- Technical Quick Answers as a separate search domain;
- direct STAR selection as a normal Pack retrieval source;
- PACK_BROAD cross-Q/STAR candidate selection;
- global follow-up search across unrelated parent questions.

Do not wire live runtime yet.

## 2. New block format

Support the normative structure:

## Questions

### Q01. Canonical question
**Possible phrasings:** phrasing 1 | phrasing 2 | phrasing 3
**Panel is listening for:** optional
**Primary evidence:** optional
**Backup:** optional

#### Answer

prepared answer

#### Follow-ups

##### Q01.F01. follow-up question
prepared answer

##### Q01.F02. follow-up question
prepared answer

## Broad Questions

### B01. Canonical broad question
**Possible phrasings:** phrasing 1 | phrasing 2
**Broad type:** Past example | Approach
**Primary evidence:** optional

#### Answer

prepared answer

#### Follow-ups

##### B01.F01. follow-up question
prepared answer

The parser may preserve backward compatibility with the existing old FINAL format during migration, but all new fixtures and authoring tests must prefer this format.

## 3. Model changes

Compile Questions and Broad Questions separately.

Preferred shape:
- questions: [InterviewPackQuestion]
- broadQuestions: [InterviewPackQuestion]

Question IDs:
- Q01...QNN only in Questions
- B01...BNN only in Broad Questions

Follow-up IDs must use the parent namespace:
- Q02.F01
- B03.F02

Rename likelyVariants to possiblePhrasings in the target model if practical. If backward Codable compatibility matters, add an explicit migration/compatibility strategy rather than silently breaking stored packs.

STAR remains supporting evidence referenced by Primary evidence / Backup.

Remove STAR as a runtime family in the target state.

Family should be:
- question(Qxx)
- broad(Bxx)

## 4. Follow-up ownership

Follow-ups are strictly parent-scoped.

Required:
- current Q06 -> search Q06 follow-ups only;
- current B02 -> search B02 follow-ups only;
- generic contextual probe remains inside current parent;
- no global follow-up competition;
- no family + "Why?" -> PACK_MISS;
- no family + "What was the result?" -> PACK_MISS unless it is itself a full Q/B canonical/possible phrasing;
- clearly new full question can break continuity and run normal classification/search.

Delete or rewrite tests that require globally searchable follow-ups.

## 5. Specific vs broad classification

Before new-question retrieval, deterministically classify the turn as specific or broad.

Specific -> search Questions only.
Broad -> search Broad Questions only.

Broad examples:
- Tell me about a challenge you faced.
- Describe a difficult situation.
- How do you manage priorities?
- How do you work under pressure?
- How do you manage stakeholders?
- How do you solve problems?

Specific examples:
- What ERP systems have you used? What about SAP?
- Tell me about a time you protected inventory accuracy during stocktake.
- What would you do if a critical material was unavailable?
- Which KPIs would you use to manage warehouse performance?

Classification must not depend on candidate scores from both sections; choose the domain first.

Use conservative deterministic rules and tests.

## 6. Search inside one section

Within the selected section:
1. exact canonical question;
2. exact Possible phrasing;
3. strong phrase/paraphrase;
4. weighted token match with named thresholds;
5. adequate top-vs-second margin;
6. otherwise PACK_MISS.

No document-order winner on ambiguity.

Possible phrasings are the primary paraphrase index.

## 7. Outcomes

Target outcomes:
- PACK_EXACT
- PACK_FOLLOWUP
- PACK_MISS

Retire PACK_BROAD as a cross-candidate mode.

A broad question that matches B02 is PACK_EXACT on B02.
A broad question with no Broad Questions match is PACK_MISS.

PACK_MISS is a valid first-class outcome. Do not over-expand matching or fixtures just to eliminate misses. In Phase 3, a miss will hand off to either VERIFIED Matrix evidence or an LLM-generated reference answer/story. Do not implement that LLM fallback in this Phase 2.1 pass.

## 8. Technical questions

Do not keep a separate Technical Quick Answers search domain in new fixtures.

Represent them as normal Q blocks, for example:
- Q13 ERP / SAP
- Q14 Forecasting / Reporting
- Q15 Inventory Accuracy
- Q16 First 90 Days

Short phrasings such as "SAP?" belong in that Q's Possible phrasings.

## 9. Broad questions

Create explicit B blocks in the fixture, for example:
- B01 Challenge / difficult situation — Past example
- B02 Prioritisation / pressure — Approach
- B03 Stakeholder management — Approach
- B04 Problem solving — Approach

Each B block has its own answer and optional follow-ups.

Broad search must never inspect Q answers, Q variants or STAR evidence to choose a B result.

## 10. STAR support

STAR Library remains parsed and stored.

After selecting Q/B, linked Primary evidence may be attached later in Phase 3.

Phase 2 retriever must not directly select STAR 1 / Reserve STAR as the answer source.

Automation questions therefore need an explicit Q or B block in the prepared Markdown if they should be Pack-covered.

## 11. Parser diagnostics

Add tests/diagnostics for:
- duplicate Q/B ID;
- Q ID under Broad Questions;
- B ID under Questions;
- missing Answer;
- malformed follow-up ID that does not belong to parent;
- duplicate Possible phrasing inside the same search section;
- unknown section handling.

Keep old-format compatibility tests separately labelled as migration compatibility tests if retained.

## 12. Acceptance tests

At minimum:

Questions:
- Q01..QNN exact canonical titles.
- representative Possible phrasings.
- "SAP?" -> ERP Q.
- exact technical/scenario/behavioural questions search Questions only.

Broad Questions:
- "Tell me about a challenge you faced." -> B01.
- "Describe a difficult situation." -> B01 via Possible phrasings.
- "How do you manage priorities?" -> B02.
- "How do you work under pressure?" -> B02 via Possible phrasings.
- broad query cannot select Q02/Q06/STAR directly.
- unmapped broad wording -> PACK_MISS.

Follow-ups:
- current Q08 + "How much did you save?" -> Q08.Fxx.
- current B01 + "What did you learn?" -> B01.Fxx if present.
- current Q06 + generic "Why?" -> contextual Q06.
- current B02 + generic "Can you explain that?" -> contextual B02.
- no family + "Why?" -> miss.
- no family + "What was the result?" -> miss.
- duplicate same follow-up text under Q02/Q06 does not matter because only current parent's children are searched.

Topic change:
- current Q06 + "SAP?" -> ERP Q and switch family.
- current B02 + a specific inventory-accuracy question -> Questions section Qxx.
- current Q03 + broad "How do you manage priorities?" -> Broad B02 and switch family.

State:
- question family stores Qxx;
- broad family stores Bxx;
- no story family in target path;
- miss clears stale family for a new unrelated full question.

## 13. Fixture

Replace/add a synthetic fixture in the new template shape.

Do not copy Fred's full private answers.

Include enough Q and B entries to prove:
- specific/broad separation;
- possible phrasings;
- parent-scoped follow-ups;
- technical questions as Q blocks;
- supporting STAR references;
- boundaries/timing.

## 14. Backward compatibility

Because existing saved/imported packs may use the old structure, choose an explicit strategy:

Preferred:
- parser accepts old format and compiles/migrates it into the new internal model where safely possible;
- old Technical Quick Answers can migrate to generated Q entries or remain compatibility-only with clear diagnostics;
- do not silently infer broad entries from old Q/STAR content.

If a safe automatic migration is not possible, preserve read compatibility but require re-generation/re-import for the new two-section behaviour.

Document the choice.

## 15. Gates

Run focused parser/store/retriever/state tests.

Then:
- xcodegen generate
- full Debug xcodebuild test with fresh DerivedData/result bundle: exit 0, 0 failures
- Release build with CODE_SIGNING_ALLOWED=NO: exit 0
- git diff --check

Do not stage build stamps/local artifacts.

## 16. Commit/push

Work directly on main.
No branch.
Only commit/push after all gates pass.

Suggested commit:
Adopt two-section Interview Pack retrieval contract

Stop after Phase 2.1. Do not start AppCoordinator/PromptBuilder/Realtime/UI integration.

## 17. Final report

Report:
1. starting/final SHA;
2. changed files;
3. exact parser format;
4. Questions vs Broad Questions classification rule;
5. possible-phrasing search rule;
6. follow-up parent scoping;
7. removal/retirement of global follow-up search;
8. removal/retirement of direct STAR selection;
9. technical-question migration;
10. PACK_BROAD retirement;
11. backward-compatibility strategy;
12. focused test count/result;
13. full Debug total/failures;
14. Release result;
15. git diff --check;
16. confirmation no branch;
17. confirmation live Phase 3 integration not started.
