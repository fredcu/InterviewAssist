# Next Execute Prompt — Astra Planning Pass for Unverified Reference / Prep Knowledge

## Objective

Perform a **planning-only architecture pass** for the new Unverified Reference / Prep Knowledge feature.

Authoritative design specification:

docs/UNVERIFIED_REFERENCE_DESIGN.md

Current production baseline:

75775e1397282433687207cfac0df22b576ec782
Harden realtime failure recovery

The design specification is already approved at the product level.

Your job in this pass is to audit the current source against that design and produce an implementation plan that Luna can execute phase by phase.

## Critical rule

DO NOT modify production Swift code in this pass.

DO NOT implement the feature.

DO NOT change Router, Retriever, PromptBuilder, RealtimeClient, AppCoordinator, Matrix, UI, or tests except insofar as you need to inspect them.

This pass should change only planning/documentation files.

## Required source review

At minimum inspect the current versions of:

- StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
- StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
- StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
- StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
- StealthApp/Sources/Stealth/Knowledge/KnowledgeItem.swift
- StealthApp/Sources/Stealth/Knowledge/EditableMatrixDocument.swift
- StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift
- StealthApp/Sources/Stealth/Knowledge/MatrixPersistence.swift
- StealthApp/Sources/Stealth/KnowledgeManager/KnowledgeManagerView.swift
- StealthApp/Sources/Stealth/InterviewProfile/InterviewProfileStore.swift
- StealthApp/Sources/Stealth/StealthApp.swift
- existing AppCoordinator / Realtime / Matrix / Knowledge Manager tests
- docs/ARCHITECTURE.md
- docs/UNVERIFIED_REFERENCE_DESIGN.md

## Required output document

Create:

docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md

The plan must be detailed enough that Luna can implement without redesigning the feature.

## The plan must explicitly resolve

1. Exact knowledge-gap detection using current QuestionRoute + RetrievedKnowledge without changing Retriever ranking semantics.
2. Whether any minimal retrieval-provenance metadata is required; if yes, prove it does not change retrieval behavior.
3. Exact Reference data model and Codable schema.
4. Exact persistence path, field limits, record cap, malformed-file behavior, and atomic-write behavior.
5. Exact deterministic dedupe algorithm and thresholds.
6. Exact generation request / response contract.
7. Exact generation transport/concurrency design that cannot block a new Live Reply.
8. Cancellation/preemption behavior when a new interviewer question arrives while Reference generation is running.
9. AppCoordinator state additions and the exact success/failure lifecycle.
10. Proof that failed/cancelled/incomplete/timeout Live requests never create Reference records.
11. Proof that Reference state cannot mutate consumed markers, suggestion.isLoading, previousRetrievalContext, or Live response correlation.
12. Exact Overlay UX changes.
13. Exact Knowledge Manager navigation/list/detail design.
14. Exact Verify/Delete workflow.
15. Exact Verify-to-Matrix promotion mapping.
16. Stable/collision-safe runtime item ID strategy.
17. Matrix persistence and rollback semantics during promotion.
18. What happens if Matrix promotion succeeds but Reference status cleanup fails.
19. Exact tests to add in every phase.
20. Full regression/build commands and live-validation checklist.

## Required implementation phases

Plan separate reviewable commits for:

### Phase 1
Models + ReferencePersistence + ReferenceStore + eligibility + dedupe.
No network generation. No UI.

### Phase 2
ReferenceGenerating abstraction + strict generation schema + concrete background generator + fake/stub tests.
Must prove transport isolation from Live.

### Phase 3
AppCoordinator Live integration + post-success enqueue + failure/retry semantics + lightweight overlay status/view.

### Phase 4
Knowledge Manager References UI with list/search/detail + Verify/Delete controls.

### Phase 5
Verification editor + explicit user confirmation + ReferencePromotionService + Matrix compile/persist/hot reload + promoted linkage.

### Phase 6
Hardening + full tests + Debug/Release + live validation.

For every phase provide:

- production files added/changed;
- tests added/changed;
- state transitions;
- invariants;
- failure cases;
- exact acceptance criteria;
- recommended commit message;
- dependencies on earlier phases.

## Frozen behavior

The plan must preserve these current semantics unless a concrete compile-level reason requires a minimal representation-only change:

- QuestionAssembler behavior
- QuestionRouter behavior
- KnowledgeRetriever ranking/fallback behavior
- PromptBuilder Live factual-safety policy
- PreviousRetrievalContext behavior
- consumed-question marker semantics
- Realtime response correlation
- 15-second connection timeout
- 30-second answer timeout
- bounded reconnect behavior
- failed/cancelled/incomplete Retry behavior
- audio failure handling
- Interview Profile truth boundary

Unverified Reference content must remain impossible to use as verified evidence before promotion.

## Architecture preference

Prefer adding a separate Reference subsystem rather than overloading MatrixStore or RealtimeClient with unrelated state.

Prefer protocol seams and injectable persistence/generator dependencies so tests do not require live network calls.

Do not add embeddings or a second LLM classifier.

Do not add topic-to-story hard-coded mappings.

Reference generation may use model reasoning, but it is lower-priority post-answer work and must remain outside the Live critical path.

## Planning audit questions

Before finalizing the plan, explicitly challenge the design for:

- race conditions;
- stale completions;
- duplicate generation after Retry;
- app stop/restart during Reference generation;
- profile switch during Reference generation;
- malformed JSON;
- promotion rollback;
- Reference-to-Matrix truth contamination;
- Live latency regression;
- UI state leakage between Reference and Live suggestion.

If you identify a true design defect, document the smallest recommended design correction in the implementation plan. Do not implement it in this pass.

## Commit

Commit only the planning/documentation changes.

Recommended commit message:

Plan unverified reference workflow

Push to main.

## Completion report

Report:

1. commit SHA;
2. changed files;
3. implementation-plan path;
4. exact chosen gap-detection policy;
5. exact chosen generation transport/concurrency strategy;
6. exact persistence schema/limits;
7. exact dedupe rule;
8. exact Verify-to-Matrix promotion design;
9. phase/commit breakdown;
10. unresolved risks or design corrections;
11. confirmation that no production Swift files changed;
12. HEAD/origin-main sync and working-tree status.

Stop after the planning pass. Do not begin Phase 1 implementation.
