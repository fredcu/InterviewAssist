# Unverified Reference / Prep Knowledge — Detailed Design and Development Specification

## 1. Product Goal

Add a safe Prep / Reference layer to Stealth. When a live interviewer asks something that is not sufficiently supported by the verified Matrix, the app must still give Fred a useful Live Reply immediately, then generate richer preparation material in the background.

For a general, working-style, hypothetical, scenario, or future-role knowledge gap, create an unverified Reference Answer. For a behavioural or specific-past-example gap, create both a Reference Answer and a complete illustrative STAR story with Situation, Task, Action, and Result.

The generated material is stored locally inside the app's Knowledge area, but remains UNVERIFIED. It becomes usable as Fred's factual evidence only after Fred opens it later, reviews or edits it, explicitly confirms it is real, and saves it as Verified.

Core rule: AI-generated reference material is preparation content, not personal evidence.

## 2. Knowledge States

Stealth must keep four concepts separate.

VERIFIED means user-confirmed personal facts or real events and may be used in Live.

BOUNDARY means a confirmed limitation or non-experience and must constrain Live.

TRANSFERABLE means a verified real experience used for an adjacent question and may be used with accurate framing.

UNVERIFIED REFERENCE means AI-generated preparation material based on verified background and must never be used as factual Live evidence.

The only valid promotion flow is:

UNVERIFIED REFERENCE -> Verify -> user reviews/edits -> explicit confirmation -> Save as Verified -> Matrix compile -> KnowledgeStore hot reload.

## 3. Live Experience

When a knowledge gap is detected, the normal Live Reply must always be generated first using the existing safe PromptBuilder policy.

Reference generation must not delay Live first-token latency or Live completion.

Only after a successful, non-empty Live answer may background Reference generation start.

The overlay may then show a lightweight secondary state such as Preparing reference..., followed by Reference saved - Unverified and a View action.

Expanded Reference content must show a persistent warning such as UNVERIFIED - AI-generated from verified background - for preparation only.

Reference generation failure must never fail, replace, or invalidate the successful Live Reply.

## 4. Runtime Isolation

Unverified References must never be loaded into KnowledgeStore, returned by KnowledgeRetriever, included in RetrievedKnowledge, selectable as Interview Profile Focus/Support, added to previousRetrievalContext, supplied to PromptBuilder as verified evidence, or compiled into knowledge.json before user verification.

Explicit boundaries remain authoritative. If a question asks about an explicitly unsupported area such as SAP implementation, the feature may create a bridge or approach reference if useful, but must never create a fake past event contradicting the boundary.

## 5. Performance and Concurrency

The current latency-critical Live path remains:

QuestionAssembler -> QuestionRouter -> KnowledgeRetriever -> PromptBuilder -> one Live answer request.

Reference generation is post-answer, lower-priority work.

It must not own or mutate the Live consumed marker, pendingRetrievalDisposition, Live response-correlation state, suggestion.isLoading, or previousRetrievalContext.

The Realtime failure/retry semantics introduced in commit 75775e1397282433687207cfac0df22b576ec782 must remain intact.

A new interviewer question and a new Live Reply always outrank Reference generation. Astra must choose a transport and concurrency design that cannot block a new Live Reply. Do not reuse the current single pending Live-response slot in a way that prevents a new Live request.

## 6. Knowledge-Gap Detection

Do not define a gap simply as retrieved.itemIDs being empty. The current Retriever deliberately returns precise matches, grouped fallbacks, profile.core, follow-up continuity, and boundaries.

Add a small deterministic local policy, not another LLM classifier. Recommended component: ReferenceEligibilityEvaluator.

Its inputs are the assembled question, route, retrieved knowledge, and optional active interview context. Its output says whether to generate, whether the type is Answer or STAR, and the gap reason.

Recommended v1 behavior:

- Precise verified retrieval: no Reference.
- Explicit boundary or gapBridge: no synthetic past-event STAR.
- Generic follow-up that successfully reuses verified prior context: no new Reference.
- Broad open-ended introduction: no unnecessary Reference.
- Behavioural question with no precise verified story, for example grouped fallback only: generate Reference STAR.
- PersonalExperience question with no sufficiently specific verified match: generate Reference Answer.
- Hypothetical or Scenario question with no sufficiently specific verified match: generate Reference Answer.

Preserve Retriever ranking, thresholds, candidate selection, and fallback behavior. If provenance metadata is genuinely necessary, add only minimal metadata that does not change retrieval results.

## 7. Reference Types

ReferenceKind has two values: answer and star.

Reference Answer is used for working style, general competency, hypothetical, scenario, and future-role method questions. It may use verified background for relevance, but it must not convert professional reasoning into a claimed past incident.

Reference STAR is used for behavioural or specific-past-example gaps. It must contain complete Situation, Task, Action, and Result fields. Until verification, the entire story is illustrative only.

Generated metrics, employer facts, systems, authority levels, certifications, dates, or outcomes do not become verified merely because they appear in a Reference.

## 8. Proposed Data Model

Persist References separately from EditableMatrixDocument.

ReferenceDocument should be schema-versioned and contain an array of UnverifiedReference.

ReferenceStatus should support at least unverified and promoted.

ReferenceSTAR contains situation, task, action, and result.

UnverifiedReference should contain:

- UUID id
- status
- kind
- title
- originalQuestion
- associatedQuestions
- route
- referenceAnswer
- optional STAR
- sourceKnowledgeItemIDs
- sourceBoundaryItemIDs
- optional profileID, profileName, company, and roleTitle
- gapReason
- occurrenceCount
- createdAt, updatedAt, lastSeenAt
- optional promotedKnowledgeItemID

The source item IDs are provenance only. They remain the verified source material.

Suggested gap reasons include groupedBehaviouralFallback, groupedPersonalFallback, profileFallback, unsupportedScenario, and unsupportedHypothetical.

Do not persist the full JD or the complete model prompt inside Reference records.

## 9. Persistence

Recommended local path:

~/Library/Application Support/InterviewAssist/Knowledge/references.json

This keeps References inside the Knowledge workspace without contaminating matrix.json or compiled knowledge.json.

Recommended components are ReferenceModels, ReferencePersistence, and ReferenceStore.

Persistence requirements:

- schema-versioned JSON
- atomic writes
- injectable base directory for tests
- malformed file must not stop app startup
- failed save preserves the previous good file
- local-only
- deterministic newest-first UI
- bounded record and field sizes

Recommended initial record cap is 200 and associatedQuestions maximum is 5. Astra must specify exact string limits after inspecting existing persistence conventions.

## 10. Deduplication

Do not add embeddings and do not make another LLM call for dedupe.

Recommended deterministic v1:

- exact normalized-question match first
- require compatible Reference kind, route, and profile
- optionally use a conservative high token-overlap threshold for paraphrases
- when matched, increment occurrenceCount, update lastSeenAt, and append the new associated question if unique and under the cap
- never overwrite user-edited content automatically

Prefer two separate references over incorrectly merging unrelated experiences.

## 11. Generation Contract

Create a ReferenceGenerating abstraction with an async generate request.

The request should include only bounded information needed for generation:

- original question
- route
- Reference kind
- verified evidence
- verified outcomes
- boundaries
- bridges
- source knowledge item IDs
- completed Live answer as context only, not evidence
- optional active interview context

The output should contain a title, a referenceAnswer, and optional STAR.

Generation instructions must state that the output is preparation-only, generated details are not verified, all explicit boundaries must be obeyed, and employer names, systems, metrics, certifications, authority, dates, regulated credentials, or specific achievements must not be invented as facts.

For STAR, Situation, Task, Action, and Result must all be non-empty after local validation.

The generator should return a strict parseable structure with no prose outside the contract.

The generator transport must be isolated from the current single pending Live-suggestion state. An independent architecture reviewer must select the exact implementation after reviewing the current API/client architecture.

## 12. AppCoordinator Integration

Add bounded immutable pending state such as PendingReferenceContext.

Create it while preparing a Live Reply only when ReferenceEligibilityEvaluator reports a gap. Snapshot the assembled question, route, retrieved verified content, active profile context, Reference kind, and gap reason.

Successful Live sequence remains:

completed non-empty response -> suggestion finishes -> consumed marker commits -> previousRetrievalContext applies -> listening state updates.

Only after that, if PendingReferenceContext exists, enqueue background Reference generation and clear the pending Reference state from the Live request.

On Live error, timeout, cancelled, incomplete, disconnect, or audio failure, clear the pending Reference context for that attempt. Never save a Reference from a partial Live answer. The interviewer question remains retryable.

If retry later succeeds, normal eligibility runs again and may enqueue one Reference. Deduplication prevents accidental duplicates.

A Reference completion arriving late must stay tied to its own immutable question/context and must not attach to a later interviewer question.

## 13. Overlay UX

The Live Reply remains the primary card.

After successful Live completion with a gap, show only a compact secondary state:

Preparing reference...

then:

Reference saved - Unverified   View

Expanded Reference view shows the warning, the Reference Answer, and the full illustrative STAR when applicable.

Do not put Verify in the high-pressure Live overlay in v1. Verification belongs in Knowledge Manager.

## 14. Knowledge Manager UX

Extend the existing Knowledge Manager instead of creating a separate top-level application.

Recommended navigation:

Verified Facts | References (count)

Reference rows show UNVERIFIED, title, question/snippet, route/type, profile name when applicable, date/last seen, and occurrence count.

Reference detail shows:

- prominent unverified warning
- Original Question
- Associated Questions
- Reference Answer
- STAR fields if present
- source verified item IDs/titles
- profile metadata
- Verify...
- Delete

Delete requires confirmation and must never alter Matrix knowledge.

## 15. Verification Flow

Verify opens an editable sheet.

For STAR, Fred can edit title, Situation, Task, Action, and Result. Show original question, source verified items, profile metadata, and explicit boundaries as read-only context.

Require a confirmation checkbox:

I confirm that the edited version describes an experience that actually happened.

Save as Verified stays disabled until confirmation and validation succeed.

For a non-STAR Reference Answer, show editable verified wording and the derived classification. Require explicit confirmation that the edited wording reflects Fred's real working method or experience.

Recommended ReferencePromotionService responsibilities:

1. validate confirmed content
2. create a new MatrixRuntimeItem or an explicitly selected target
3. create MatrixFact records only from user-confirmed text
4. compile through existing MatrixCompiler
5. persist using existing Matrix guarantees
6. hot reload KnowledgeStore
7. only after verified knowledge is active, mark the Reference promoted
8. remove it from the default Unverified list

Recommended v1 STAR mapping:

- new runtime item
- category behavioural or verified-reference
- questionTypes behavioural + personalExperience
- Situation, Task, Action become evidence facts
- Result becomes an outcome fact
- no boundary is auto-created

For Reference Answer, promote only the edited user-confirmed wording, not the generated warning or metadata.

Astra must define a collision-safe stable runtime-item ID strategy.

## 16. Failure Semantics

Generation failure: Live Reply remains successful; no Reference is required; use diagnostics or a non-blocking Reference status only.

Reference persistence failure: Live remains successful; Matrix stays untouched; expose the issue only in Reference/Knowledge state.

Verification or promotion failure: Matrix remains unchanged, Reference stays unverified, edited draft remains available, and there is no partial runtime reload.

If Matrix promotion succeeds but Reference cleanup fails, do not roll back verified truth. Surface a recoverable Reference-store error and retain enough linkage for reconciliation.

## 17. Existing Semantics That Must Remain Stable

Do not regress QuestionAssembler, QuestionRouter, KnowledgeRetriever ranking/fallback, PromptBuilder Live factual-safety policy, PreviousRetrievalContext, consumed-question marker behavior, Realtime request correlation, 15-second connection timeout, 30-second answer timeout, bounded reconnect, failed/cancelled/incomplete retry, audio failure handling, or Interview Profile truth boundaries.

Unverified Reference content must not alter any of these systems.

## 18. Suggested File Split

An architecture reviewer should confirm names after source review.

Possible production files:

StealthApp/Sources/Stealth/Reference/ReferenceModels.swift
StealthApp/Sources/Stealth/Reference/ReferenceEligibilityEvaluator.swift
StealthApp/Sources/Stealth/Reference/ReferencePersistence.swift
StealthApp/Sources/Stealth/Reference/ReferenceStore.swift
StealthApp/Sources/Stealth/Reference/ReferenceGenerator.swift
StealthApp/Sources/Stealth/Reference/ReferencePromotionService.swift
StealthApp/Sources/Stealth/Reference/ReferenceManagerView.swift
StealthApp/Sources/Stealth/Reference/ReferenceDetailView.swift
StealthApp/Sources/Stealth/Reference/ReferenceVerificationView.swift

Possible tests:

ReferenceEligibilityTests
ReferencePersistenceTests
ReferenceStoreTests
ReferenceGenerationContractTests
ReferencePromotionTests
ReferenceCoordinatorRegressionTests

Knowledge Manager may host the Reference views rather than creating a separate window.

## 19. Required Test Matrix

Eligibility tests must cover precise verified ERP, explicit SAP boundary, unknown behavioural/grouped behavioural fallback, unknown personal-experience, unknown hypothetical, unknown scenario, open-ended introduction, and verified generic follow-up.

Live-failure tests must prove failed/cancelled/incomplete/timeout answers never trigger Reference generation, retry success creates at most one Reference, and partial Live text is never persisted as a completed source.

Concurrency tests must prove a new Live Reply works immediately while Reference generation runs, Reference failure cannot set suggestion.error, Reference completion cannot change the consumed marker or previousRetrievalContext, and a late Reference cannot attach to another question.

Isolation tests must prove unverified References are absent from KnowledgeStore, Retriever, Interview Profile selector, and PromptBuilder evidence; restart preserves References; and a malformed references file does not break Live.

Deduplication tests must prove exact repeat increments occurrence count, conservative paraphrase may merge, and unrelated questions do not merge.

Verification tests must prove explicit confirmation is required, edited text rather than original generated text is promoted, STAR creates correct evidence/outcome facts, promotion hot reloads KnowledgeStore, future Retriever can find the new verified item, failed promotion leaves the Reference unverified, Delete never changes Matrix, and promoted items survive restart.

All existing tests must remain green.

## 20. Development Phases

Phase 1 - Models, persistence, eligibility, dedupe. No network generation and no UI.

Phase 2 - Background generation contract. Add abstraction, strict schema, real generator, validation, test fake/stub, and transport isolation.

Phase 3 - Live integration. Add pending Reference context, enqueue only after successful Live completion, failure/retry semantics, and lightweight overlay status/view.

Phase 4 - Knowledge Manager References UI. Add Verified/References navigation, list/search/detail, Verify/Delete.

Phase 5 - Verify to Matrix promotion. Add verification editor, explicit confirmation, Matrix promotion, compile/persist/hot reload, and promoted linkage.

Phase 6 - Hardening/live validation. Test unknown behavioural, unknown scenario, unknown software, boundary case, repeated paraphrase, Live network failure, Reference network failure, rapid next question, restart, and full Verify/Delete lifecycle.

Each phase must be independently reviewable and committed separately. Do not implement as one giant commit.

## 21. Acceptance Scenarios

Unknown behavioural: Tell me about a time you handled an industrial relations issue.

Expected: honest Live answer; after success, complete illustrative STAR plus Reference Answer; saved UNVERIFIED; Retriever cannot use it; Knowledge Manager offers Verify/Delete.

Unknown hypothetical: How would you manage fatigue risk in a mining environment?

Expected: safe Live answer; optional unverified Reference Answer; no claim Fred worked in mining; STAR not required.

Explicit boundary: Tell me about your SAP implementation experience.

Expected: existing boundary governs Live; no synthetic SAP implementation STAR and no contradictory Reference.

Verify later: Fred opens Knowledge Manager References, edits a generated STAR to the real event, checks the confirmation, and saves.

Expected: Matrix updates, knowledge compiles, KnowledgeStore hot reloads, Reference becomes promoted, and future similar questions can use the verified story.

## 22. Definition of Done

The feature is complete only when Live answers remain as fast and safe as before; knowledge gaps can create useful Prep/Reference content; behavioural gaps create complete illustrative STARs; References persist locally and appear in Knowledge Manager; Unverified References expose Verify/Delete; unverified material cannot be retrieved as verified evidence; verification requires review/edit plus explicit confirmation; promotion goes through Matrix compiler and hot reload; failures never damage Live or verified knowledge; new Live questions proceed while Reference work exists; current Router/Retriever/Realtime regressions stay green; Debug and Release builds pass; and live validation shows no material latency/state-machine regression.

## 23. Independent Architecture Review Requirement

Before production implementation begins, an independent architecture reviewer must audit this specification against the current source and produce a file-by-file implementation plan.

The independent architecture reviewer must explicitly resolve:

1. gap detection without changing Retriever semantics
2. Reference generation isolation from Live pending-response state
3. background priority/cancellation when a new Live question arrives
4. persistence schema and exact bounds
5. dedupe algorithm
6. Knowledge Manager integration
7. Verify to Matrix promotion mapping
8. failure/rollback behavior
9. tests per phase
10. commit boundaries and implementation order

During planning, the reviewer should change only planning/documentation files. Production code starts only after the plan is reviewed.
