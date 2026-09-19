# Next Execute Prompt — Retriever v2 Follow-up Hardening

## Objective

Harden the Retriever Generalization v2 implementation introduced in commit 24d23215991d661b95ef425ae0548a3fdd441e2a.

The core Retriever v2 architecture is correct. Do not redesign it. Fix only the remaining correctness issues found in review:

1. Broad grouped behavioural retrieval loses story grouping again on follow-up.
2. Boundary-only retrieval can lose the boundary on follow-up.
3. The global normal lexical threshold was changed from 8 to 10 and must be restored.
4. Previous retrieval context is currently committed before the realtime answer successfully completes.
5. Remove the unrelated Info.plist build timestamp change introduced with Retriever v2.

Preserve the one-answer-model architecture:
Transcript -> QuestionAssembler -> QuestionRouter -> KnowledgeRetriever -> PromptBuilder -> ONE gpt-realtime-2.1 answer call.

Ownership remains:
- Matrix / knowledge.json = verified truth.
- Interview Profile = relevance and emphasis.
- QuestionRouter = intent.
- KnowledgeRetriever = safe evidence candidate selection.
- PromptBuilder = grounded packaging.
- gpt-realtime-2.1 = semantic selection and spoken formulation.

Do not add a second LLM call, embeddings, vector search, external retrieval, competency-to-story mappings, new Matrix aliases, or new personal facts.

## Scope

Expected production files:
- StealthApp/Sources/Stealth/Knowledge/KnowledgeItem.swift
- StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
- StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
- StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
- StealthApp/Sources/Stealth/Stores/SuggestionStore.swift only if needed to expose the completed generated answer safely

Expected tests:
- KnowledgeRetrieverTests.swift
- PromptBuilderTests.swift
- AppCoordinatorRegressionTests.swift
- InterviewProfileRetrievalTests.swift only if required

Do not modify:
- QuestionRouter.swift or its tests
- QuestionAssembler.swift or its tests
- Matrix.md
- knowledge.json
- JDProfileAnalyzer.swift
- Interview Profile editor/persistence
- Overlay/UI files
- audio capture
- signing/Keychain/TCC
- run.sh

Adaptive Overlay is a separate task.

## A. Restore normal lexical threshold

Retriever v2 changed minPrePriorityScore from 8 to 10. Restore the normal candidacy threshold to 8.

If follow-up logic needs a stronger independent-current-topic threshold, introduce a separate concept such as strongCurrentLexicalThreshold = 10.

Required semantic distinction:
- normal lexical candidacy threshold = 8
- strong-new-topic override threshold = 10, if needed

Do not use one property for both meanings.

Add a regression test proving an item/query scoring 8–9 can still qualify normally. A small synthetic KnowledgeStore is acceptable. Do not change production Matrix aliases to manufacture the test.

## B. Fix grouped behavioural follow-up

Current bug:
Q1 broad behavioural -> multiple RetrievedExampleCandidate items -> model chooses ONE story.
AppCoordinator then stores only all item IDs.
Q2 generic follow-up -> current code resolves those IDs and flattens multiple stories into shared evidence/outcomes arrays.

This reintroduces cross-story blending risk and must be fixed.

Extend PreviousRetrievalContext so it can safely reproduce previous retrieval semantics. Conceptually retain:
- itemIDs
- route
- questionText
- exampleCandidateIDs
- whether the prior retrieval was grouped-candidate retrieval
- explicit boundary item IDs
- completed generated answer text

Exact field names may differ.

Do not store duplicate full Matrix evidence if IDs can resolve it from KnowledgeStore.
Do not persist this state to disk.
Ignore stale IDs safely.

## C. Preserve the actual completed spoken answer

For grouped behavioural follow-up, the next answer model must know which candidate it actually used.

Do not infer the chosen story locally with keyword matching.
Do not add another LLM call.

Instead preserve the actual completed suggestion text from the previous realtime answer.

The previous generated answer is conversation context only. It is not verified evidence and must never become a new truth source.

When the prior retrieval was grouped behavioural and the current question is a genuine generic follow-up with no current explicit boundary and no strong independent current-topic match:
- reconstruct the same grouped candidates from KnowledgeStore;
- keep them grouped;
- provide the previous completed spoken answer to PromptBuilder;
- instruct the ONE gpt-realtime-2.1 call to continue the same verified candidate used in the previous answer;
- forbid switching to another candidate;
- forbid combining candidates;
- require all factual continuation to remain supported by that candidate's verified evidence/outcomes/boundaries.

Add a dedicated prompt section only for this path:
PREVIOUS SPOKEN ANSWER
---
<completed previous answer>
---

Prompt policy semantics:
- Previous spoken answer is conversational context only.
- Use it only to identify which verified candidate was used previously.
- Continue the same verified example.
- Do not switch or combine candidates.
- Any factual claim must still be supported by verified candidate evidence/boundaries.

Bound the previous-answer text so prompt size stays controlled.

Do not include this section on every request.

## D. Preserve precise single-item follow-up

If Q1 used a precise item such as erp.serial-truncation, then Q2 "What was the outcome?" may continue using that item normally.

Do not broaden a precise single-item follow-up into the full behavioural pool.

Preserve that item's evidence, outcomes, boundaries and bridges.

## E. Preserve boundaries through follow-up

Current follow-up code filters out boundary items. This is incorrect for boundary-only or gap answers.

Example:
Q1: Have you led formal tenders?
Retrieved truth: boundaries.procurement
Q2: What exactly was your role in that?

The procurement boundary must remain available in Q2.

PreviousRetrievalContext must preserve previous boundary item IDs, or an equivalent safe structure.

Generic follow-up reconstruction must include previous verified boundaries.

This applies to all existing boundaries, including:
- SAP/systems
- production scheduling
- S&OP/IBP
- WMS configuration/admin
- tender/RFP
- technical ownership
- forecast methodology
- all other existing boundary items

Boundary precedence must remain:
1. current explicit boundary
2. current strong independent lexical/new-topic match
3. previous boundary + previous evidence continuity
4. route-aware broad fallback
5. profile fallback

Never discard a previous verified boundary merely because its item category is boundaries.

## F. Strong current topic overrides stale context

Previous-turn continuity is only for genuine follow-ups.

Correct:
Q1: Tell me about the serial truncation issue.
Q2: What was the outcome?
=> continue serial truncation.

Correct new-topic override:
Q1: Tell me about the serial truncation issue.
Q2: What experience do you have with SAP?
=> current SAP boundary/system evidence wins; prior serial context must not contaminate Q2.

Also:
Q1: Tell me about a stocktake issue.
Q2: Tell me about your BOM automation.
=> current BOM lexical match wins.

Implement the conceptual decision order:
1. Detect current explicit boundary.
2. Detect strong independent current lexical/new-topic match.
3. If no strong new topic, allow generic follow-up continuity.
4. Otherwise use existing behavioural/personal route-aware fallback.
5. Preserve existing profile fallback.

Use normal lexical candidacy threshold 8. Use a separate stronger threshold only for deciding whether a current question clearly starts a new topic.

## G. Commit previous context only after successful answer completion

Current bug:
AppCoordinator records previousRetrievalContext before the realtime suggestion has successfully completed.

Wrong lifecycle:
retrieval succeeds -> previous context updated -> realtime request fails -> next turn inherits context from an answer the user never received.

Replace this with pending-vs-committed state, or an equivalent design.

Required lifecycle:
1. requestSuggestion builds retrieval.
2. Save PENDING retrieval context for that request.
3. Send realtime request.
4. Stream answer into the existing SuggestionStore.
5. On successful response.done / suggestion completion, capture the completed suggestion text.
6. Promote pending context to committed previousRetrievalContext.
7. Clear pending state.

On failure/error/cancellation:
- clear pending state;
- leave previous successful context unchanged.

Do not overwrite a valid previous context with a failed request.
Do not commit follow-up state merely because retrieval completed.

Prefer using the existing SuggestionStore as the source of the completed answer. If it already exposes final text, use it. If a tiny read-only accessor is needed, add it there.

Do not create a second response buffer that can diverge from what the user saw.
Do not modify RealtimeClient unless absolutely necessary.

## H. Session/reset behavior

Both pending and committed follow-up state must reset appropriately on:
- start()
- stop()
- resetConsumedMarker()
- any existing teardown/reset path where old turn context must not leak

A new interview session must never inherit old retrieval or generated-answer continuity.

## I. Preserve grouped candidate integrity

For grouped follow-up:
- keep RetrievedExampleCandidate grouping;
- do not replace it with flattened evidence/outcomes;
- preserve candidate title/ID and bounded evidence/outcomes/boundaries;
- preserve explicit global boundaries separately when needed;
- keep the existing rule forbidding cross-candidate fact blending.

Do not change the current data-driven broad behavioural fallback:
- route primary behavioural
- no useful precise lexical candidate
- eligible items selected by questionTypes behavioural
- Profile only ranks eligible items
- deterministic order
- cap 8
- no hard-coded item-ID story map

Do not change the current PersonalExperience fallback except as needed to preserve safe follow-up state.

Do not regress multi-part whole-question + subquery coverage.

Do not regress already-live-validated scenario/hypothetical behavior.

## J. Tests

Add focused regression coverage for all of the following.

### J1. Grouped behavioural follow-up

Q1:
Tell me about a time you had to manage competing priorities.

Expected:
- grouped behavioural candidates;
- not bare profile.core;
- not flattened.

Simulate a completed answer that clearly uses one candidate.

Q2:
What was the outcome?

Expected:
- grouped candidate structure remains intact;
- previous spoken answer is available as continuity context;
- candidates are not flattened;
- prompt contains same-story continuity policy;
- prompt states previous answer is context, not evidence.

Do not assert that the retriever itself must pick stocktake P0 for "competing priorities". Final semantic story selection belongs to the answer model.

### J2. Precise follow-up

Q1:
Tell me about a system issue you identified and resolved.

Q2:
What was the outcome?

Expected:
- prior precise item reused;
- no unnecessary broad candidate pool;
- outcome remains tied to that same item.

### J3. Boundary-only follow-up

Q1:
Have you led formal tenders?

Q2:
What exactly was your role in that?

Expected:
- procurement boundary survives into Q2;
- no invented tender leadership;
- boundary item is not filtered out.

Add a systems/SAP boundary follow-up case if useful.

### J4. New-topic override

Q1:
Tell me about a system issue you identified and resolved.

Q2:
What experience do you have with SAP?

Expected:
- current SAP boundary/system evidence wins;
- prior defect context does not leak.

Also test:
Q1 stocktake issue.
Q2 BOM automation.

Expected:
- current BOM lexical match wins;
- old stocktake context not reused.

### J5. Threshold regression

Prove normal candidacy threshold is restored to 8 and that an 8–9 lexical score remains eligible.
If a separate strong-current threshold exists, test that separately.

### J6. Failed request does not commit context

Case A:
- previous successful context = A
- new retrieval = B
- simulated realtime suggestion failure
Expected:
- committed previous context remains A
- pending context cleared

Case B:
- no previous successful context
- new request fails
Expected:
- committed previous context remains nil

Use mocks/test hooks. No live network calls.

### J7. Successful completion commits context

Simulate:
request -> pending context -> answer deltas -> successful completion

Expected:
- committed previousRetrievalContext corresponds to that request;
- generatedAnswerText equals the completed suggestion text;
- pending context cleared.

### J8. Reset behavior

Verify stop/reset/new session clears both pending and committed follow-up context.

Preserve all existing consumed-marker regressions.

## K. Existing tests that must remain green

Preserve:
- competing-priorities broad behavioural fallback
- behavioural paraphrases
- specific behavioural precise retrieval
- abstract PersonalExperience fallback
- stale previous IDs ignored
- multi-part ERP/UAT
- SAP boundary
- WMS guards
- Interview Profile tie-break behavior
- scenario/hypothetical Profile behavior
- PromptBuilder grouped-candidate story-boundary tests

Do not weaken existing assertions just to make the hardening pass pass.

## L. Clean unrelated Info.plist change

Commit 24d23215991d661b95ef425ae0548a3fdd441e2a also changed:

StealthApp/Resources/Info.plist
CFBundleVersion:
20260630.2353 -> 20260919.2139

That timestamp change was unrelated to Retriever v2.

Restore the parent-commit value unless there is a later intentional version change after 24d2321.

Do not run ./run.sh because it may mutate the timestamp again.

The hardening commit must contain no unrelated build-version churn.

## M. Diagnostics

Preserve existing diagnostics:
- QUESTION assembled
- QUESTION routed
- RETRIEVAL items
- ANSWER request
- ANSWER profile
- ANSWER first_token
- response.done

If useful, add only compact low-volume retrieval-state metadata such as:
- retrieval_mode=precise
- retrieval_mode=behaviouralCandidates
- retrieval_mode=followUpGrouped
- retrieval_mode=followUpPrecise

Do not log full Matrix evidence, full generated answers, or full prompts.

## N. Performance

The hardening must remain:
- local
- deterministic
- synchronous for retrieval
- no embeddings
- no extra network request
- no second LLM
- no disk I/O on answer path
- bounded prompt growth

Follow-up reconstruction from IDs should remain negligible relative to model TTFT.

## O. Build and test

Run focused tests first:
- KnowledgeRetrieverTests
- PromptBuilderTests
- AppCoordinatorRegressionTests
- InterviewProfileRetrievalTests if changed

Then run the safe suite.

Use:

cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test

Then run AppCoordinatorRegressionTests independently:

xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -only-testing:StealthTests/AppCoordinatorRegressionTests test

Run Debug and Release builds with CODE_SIGNING_ALLOWED=NO.

Do NOT run:
- ./run.sh
- installed app
- live OpenAI tests

## P. Pre-commit audit

Verify:
1. QuestionRouter unchanged.
2. QuestionAssembler unchanged.
3. Matrix.md unchanged.
4. knowledge.json unchanged.
5. Overlay/UI unchanged.
6. no embeddings/vector DB.
7. no second LLM.
8. no competency-to-story production mapping.
9. normal minPrePriorityScore restored to 8.
10. strong-current-match concept, if needed, is separate.
11. grouped behavioural follow-up remains grouped.
12. previous completed spoken answer is carried only for grouped continuity.
13. previous answer is explicitly context, not evidence.
14. grouped follow-up cannot switch/combine stories.
15. precise follow-up remains precise.
16. boundary-only follow-up preserves boundaries.
17. current boundary overrides previous context.
18. strong unrelated current lexical topic overrides previous context.
19. failed suggestion does not commit pending context.
20. successful completion commits context and completed answer.
21. session reset clears pending and committed state.
22. Profile remains relevance-only.
23. scenario/hypothetical behavior unchanged.
24. unrelated Info.plist timestamp change cleaned.
25. working tree has no unrelated changes.

## Q. Commit

Commit message:

Harden follow-up evidence continuity

Push to main.

Do not rewrite or squash 24d2321.

## R. Completion report

Report:
1. commit SHA
2. changed files
3. exact PreviousRetrievalContext changes
4. pending-vs-committed lifecycle
5. how completed answer text is captured
6. grouped behavioural follow-up reconstruction
7. precise-item follow-up behavior
8. boundary-only follow-up behavior
9. strong-current-topic override logic
10. confirmation normal threshold restored to 8
11. any separate strong-current threshold and rationale
12. proof no competency-to-story mapping
13. proof Matrix.md/knowledge.json unchanged
14. proof Router/Assembler unchanged
15. proof Overlay/UI untouched
16. exact tests added/changed
17. focused test results
18. safe-suite XCTest count/result
19. AppCoordinatorRegressionTests count/result
20. Debug build result
21. Release build result
22. Info.plist cleanup result
23. HEAD/origin-main sync
24. working-tree status
25. deviations from this prompt

## S. Live validation plan — do not execute

After code review, the user/assistant will run:

Sequence A:
Q1: Tell me about a time you had to manage competing priorities.
Q2: What was the outcome?
Q3: What did you learn from that?

Success:
- Q1 uses one coherent verified story.
- Q2 continues the same story.
- Q3 continues the same story.
- no cross-candidate blending.
- no fabricated incident/metric/authority.
- boundaries preserved.

Sequence B:
Q1: Tell me about a system issue you identified and resolved.
Q2: What experience do you have with SAP?

Success:
- Q2 uses current SAP boundary/current ERP evidence.
- previous defect story does not leak.

Sequence C:
Ask an existing verified gap/boundary question, then:
What exactly was your role in that?

Success:
- boundary survives.
- no unsupported ownership claim.

Only after this hardening passes code review and live validation should Retriever v2 be frozen and the separate adaptive-overlay task begin.
