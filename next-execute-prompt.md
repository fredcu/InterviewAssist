# Next Execute Prompt — Interview Pack Phase 2.2: Retrieval Invariant Hardening

Baseline: latest clean origin/main.

Phase 2.1 successfully migrated Interview Pack to the two-section contract, but independent review found three correctness gaps that must be closed before Phase 3 live integration.

Read first:
- docs/INTERVIEW_PACK_DESIGN.md
- docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md
- docs/ARCHITECTURE.md
- InterviewPack.swift
- InterviewPackParser.swift
- InterviewPackRetriever.swift
- InterviewPackRuntimeState.swift
- InterviewPack parser/retriever/store tests

Work directly on main. Do not create a branch.

## 1. Preserve the accepted Phase 2.1 architecture

Keep:
- exactly two searchable prepared-answer domains: Questions and Broad Questions;
- Qxx / Bxx families only;
- parent-scoped follow-ups only;
- STAR Library as supporting evidence only;
- PACK_EXACT / PACK_FOLLOWUP / PACK_MISS;
- no global follow-up search;
- no direct STAR selection;
- no PACK_BROAD candidate pool;
- no Matrix/network/LLM in Phase 2.x;
- no AppCoordinator/PromptBuilder/Realtime/UI wiring yet.

Do not revert to the earlier cross-Q / cross-STAR design.

## 2. Normative Possible phrasings must be required

Current gap:
- the authoring contract says every Q/B block has Possible phrasings;
- current parser still allows a normative two-section Q/B block with zero possible phrasings;
- an existing parser test explicitly treats missing phrasings as optional.

Change the normative two-section parser contract:

Every Qxx/Bxx block under:
- ## Questions
- ## Broad Questions

must contain a non-empty:

**Possible phrasings:** ...

Requirements:
- one or more non-empty pipe-separated values;
- empty/missing field is a fatal parse error for normative two-section blocks;
- legacy-format migration may continue to produce entries with no possible phrasings when the old source genuinely has none;
- do not invent phrasings during migration.

Add a dedicated diagnostic such as missingPossiblePhrasings rather than overloading missingAnswer.

Tests:
- Q block missing Possible phrasings -> no pack + fatal diagnostic;
- B block missing Possible phrasings -> no pack + fatal diagnostic;
- blank Possible phrasings -> fatal;
- valid one-phrasing block -> accepted;
- legacy Technical Quick Answer migration with no phrasings -> still accepted under legacyFormat warning.

Update/remove the old test that says missing Possible phrasings is allowed for normative blocks.

## 3. Search wording must have one owner across the whole pack

Current gap:
- duplicate canonical/possible wording is checked only inside each section;
- the parser currently allows the same normalized wording in a Q block and a B block;
- retriever domain(for:) checks authored Broad wording before authored Questions wording, so a cross-section duplicate silently prefers Broad Questions.

That is ambiguous and violates the deterministic two-section contract.

Required:
- canonical title + Possible phrasings form the searchable wording set;
- after TextNormalizer normalization, every non-empty searchable wording may belong to exactly one Q/B parent across the entire pack;
- repetition within the same parent is harmless but may be de-duplicated;
- ownership by two different parents is fatal, including:
  - Q vs Q;
  - B vs B;
  - Q vs B;
  - one block's canonical title vs another block's possible phrasing.

Prefer a dedicated fatal diagnostic such as ambiguousSearchWording.

Do not rely on Broad-first ordering or document order.

Tests:
- same phrasing Q01/Q02 -> fatal;
- same phrasing B01/B02 -> fatal;
- same phrasing Q01/B01 -> fatal;
- Q01 canonical title == B01 possible phrasing -> fatal;
- same normalized wording repeated inside Q01 itself -> accepted / de-duplicated;
- casing/punctuation-only differences count as the same normalized wording.

## 4. Parent-scoped follow-up first, then Questions -> Broad Questions -> PACK_MISS

This is the core runtime contract.

Current retriever behavior still has two concepts that must be removed/rewritten:
- domain(for:) specific-vs-broad classification before retrieval;
- generic parentText lexical-overlap continuation that can swallow a new question.

Required order:

A. If there is a current parent, resolve only a genuine parent-scoped follow-up/contextual probe first.

Examples:
- current Q06 + "Why?" -> contextual Q06
- current Q06 + "What did you personally do about the negative stock?" -> contextual Q06
- current B02 + "Can you explain that?" -> contextual B02
- current Q08 + "How much did you save?" -> Q08.Fxx

B. Otherwise treat the turn as a new full question and search Questions first.

C. If no Q independently clears the Questions score + margin gates, search Broad Questions.

D. If no B independently clears the Broad Questions score + margin gates, return PACK_MISS and clear stale family.

There is no pre-search specific-vs-broad classifier.

There is no combined Q/B ranking.

The cascade is exactly:

Questions -> Broad Questions -> PACK_MISS

A weak/partial Q match must not prevent a strong Broad Questions match.

Examples:
- "SAP?" -> Q13 directly.
- "Tell me about a challenge you faced." -> Questions searched first; if no strong Q match, then B01.
- "How do you manage priorities?" -> Questions searched first; if no strong Q match, then B02.
- unprepared broad wording -> Questions miss -> Broad Questions miss -> PACK_MISS.
- unprepared specific wording -> Questions miss -> Broad Questions miss -> PACK_MISS.

## 5. Do not let stale parent overlap swallow an unprepared new question

Remove or sharply constrain the generic parentText coverage fallback.

A self-contained new full question must enter the Questions -> Broad Questions cascade even if it shares vocabulary with the current parent.

Examples that must NOT be swallowed by parent continuity when unprepared:
- current Q06 -> "How would you handle inaccurate inventory records across several warehouses?"
- current Q02 -> "Tell me about a time you dealt with a supplier safety incident."
- current B02 -> "Tell me about a time you automated a repetitive manual process."
- current Q03 -> "How would you manage a supplier that repeatedly missed delivery dates?"

If neither Questions nor Broad Questions matches:
-> PACK_MISS

Implementation guidance:
- prefer explicit contextual-probe cues/patterns for continuity;
- lexical overlap with parent answer alone is insufficient;
- uncertain self-contained questions should fall through the normal cascade rather than inherit the old parent;
- a wrong inherited answer is worse than PACK_MISS because Phase 3 has a safe Matrix / AI-reference path.

## 6. PACK_MISS remains intentional

Do not reduce misses by loosening thresholds.

The approved Phase 3 fallback is:
- prepared Q/B;
- on personal-history miss: relevant VERIFIED Matrix if available;
- otherwise AI REFERENCE — UNVERIFIED;
- on scenario/general miss: generated professional reference answer.

Phase 2.2 must only preserve a correct PACK_MISS handoff. Do not implement the LLM/Matrix fallback yet.

## 7. Legacy compatibility

Keep source-Markdown compatibility for the pre-two-section FINAL format.

Legacy rules may remain:
- old Q sections -> questions;
- old Technical Quick Answers -> generated Q blocks;
- no Broad Questions inferred;
- one legacyFormat warning.

Old compiled pack.json incompatibility may remain documented because Interview Pack is still inert and old source.md can be re-imported.

Do not force new Possible phrasings requirements onto migrated legacy blocks that never had them.

## 8. Tests and fixture

Update the normative synthetic fixture only as needed.

Required focused regressions include all cases above plus:
- parent-scoped duplicate follow-up text remains safe;
- no-parent generic follow-up still misses;
- current parent -> prepared full new Q switches family;
- current parent -> prepared Broad question falls from Questions to Broad and switches family;
- current parent -> unprepared full new question falls through Questions and Broad to PACK_MISS;
- broad query never directly selects STAR;
- Q/B state remains the only runtime family type;
- STAR never appears as a selected retrieval item;
- no domain(for:) classifier is required for the new cascade.

## 9. Documentation

Update docs/ARCHITECTURE.md only if the implemented behavior materially changes its current Phase 2.1 description.

Do not rewrite the target design documents unless implementation uncovers a contradiction requiring a product decision. If so, stop and report rather than silently changing the design.

## 10. Gates

Before editing:

git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD

Use the actual latest clean origin/main.

Run focused Interview Pack parser/store/retriever/state tests.

Then:
- cd StealthApp
- xcodegen generate
- full Debug xcodebuild test with fresh DerivedData/result bundle: exit 0, 0 failures
- Release build with CODE_SIGNING_ALLOWED=NO: exit 0
- git diff --check

Do not stage build stamps or local artifacts.

## 11. Commit/push

Work directly on main.
Do not create a branch.

Only commit/push if all gates pass.

Suggested commit:
Harden two-section Interview Pack retrieval invariants

Stop after Phase 2.2. Do not start live Phase 3 integration.

## 12. Final report

Report:
1. starting/final SHA;
2. changed files;
3. Possible phrasings required-field behavior;
4. global Q/B wording ownership rule;
5. cross-section duplicate regression result;
6. parent-scoped follow-up rule;
7. Questions -> Broad Questions -> PACK_MISS cascade implementation;
8. removal/retirement of pre-search specific-vs-broad classification;
9. stale-parent overlap fix;
10. prepared Broad fallback result after Questions miss;
11. unprepared new full question -> PACK_MISS result after both layers miss;
12. legacy compatibility result;
13. focused test count/result;
14. full Debug total/failures;
15. Release result;
16. git diff --check;
17. confirmation no branch;
18. confirmation Phase 3 live integration was not started.

Stop after the report.
