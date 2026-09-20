# Next Execute Prompt — Gemini 3.8 Flash Phase 1: Reference Models, Persistence, Eligibility, Dedupe

## Objective

Implement **Phase 1 only** of the approved Unverified Reference / Prep Knowledge feature.

Authoritative design:
- `docs/UNVERIFIED_REFERENCE_DESIGN.md`

Authoritative implementation plan:
- `docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md`

Current planning baseline:
- `5a365ee3be52f29eec24502d2a4216fd7a6a8b39`
- `Refine reference plan for interview performance`

Current production baseline behavior that must remain frozen:
- `75775e1397282433687207cfac0df22b576ec782`
- `Harden realtime failure recovery`

This phase adds only:
1. Reference models
2. Reference persistence
3. Reference store
4. deterministic Reference eligibility
5. deterministic exact dedupe
6. representation-only retrieval provenance metadata

Do **not** implement model/network generation, AppCoordinator integration, Overlay UI, Knowledge Manager UI, Verify/Promotion, or Matrix changes in this phase.

---

## 1. Implementation Agent

This task is for **Gemini 3.8 Flash**.

Work only within this Phase 1 scope.

Do not redesign the approved architecture.

If you discover a true blocker requiring architecture changes, stop and report it rather than broadening the task.

---

## 2. Expected Production Files

Add:

- `StealthApp/Sources/Stealth/Reference/ReferenceModels.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceEligibilityEvaluator.swift`
- `StealthApp/Sources/Stealth/Reference/ReferencePersistence.swift`
- `StealthApp/Sources/Stealth/Reference/ReferenceStore.swift`

Modify only as required for representation-only provenance:

- `StealthApp/Sources/Stealth/Knowledge/KnowledgeItem.swift`
- `StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift`

You may update `StealthApp/project.yml` only if XcodeGen requires no special action; normally the existing Sources directory inclusion should already pick up the new files.

Do not modify production code in:

- QuestionRouter.swift
- QuestionAssembler.swift
- PromptBuilder.swift
- AppCoordinator.swift
- RealtimeClient.swift
- SuggestionStore.swift
- AudioCaptureManager.swift
- OverlayView.swift
- StealthApp.swift
- MatrixStore.swift
- MatrixPersistence.swift
- MatrixCompiler.swift
- EditableMatrixDocument.swift
- InterviewProfileStore.swift
- InterviewProfile UI
- Knowledge Manager UI
- Config.swift
- run.sh
- Info.plist

---

## 3. Retrieval Provenance Metadata

Add representation-only metadata to `RetrievedKnowledge`.

Recommended types:

```swift
public enum RetrievalOrigin: Equatable, Sendable {
    case unknown
    case selected
    case groupedBehaviouralFallback
    case groupedPersonalFallback
    case profileFallback
    case reusedPrevious
}

public struct RetrievalProvenance: Equatable, Sendable {
    public let origin: RetrievalOrigin
    public let hasPreciseVerifiedMatch: Bool
    public let hasExplicitBoundaryTrigger: Bool
}
```

Add:

```swift
public let provenance: RetrievalProvenance
```

to `RetrievedKnowledge`, with a default equivalent to:

```swift
.unknown / false / false
```

so existing call sites remain source-compatible.

Do not make this Codable.

Do not change knowledge.json or its schema.

### Exact provenance behavior

Instrument existing return paths without changing which path is selected:

- previous-context successful reuse -> `.reusedPrevious`
- behavioural grouped fallback -> `.groupedBehaviouralFallback`
- personalExperience grouped fallback -> `.groupedPersonalFallback`
- profile/core fallback -> `.profileFallback`
- normal final selected result -> `.selected`

For selected result:

- `hasExplicitBoundaryTrigger` reflects the existing explicit trigger state
- `hasPreciseVerifiedMatch` is true only if an actual selected regular item, excluding profile.core, satisfies the existing precise-match predicate and contains substantive evidence or outcomes

Do not feed provenance back into Retriever scoring, sorting, fallback selection, thresholds, continuity, boundary behavior, or WMS guards.

The existing old-field output must remain byte-for-byte / array-order equivalent for the same inputs.

---

## 4. Reference Models

Implement Codable / Equatable / Sendable models.

### ReferenceDocument

```swift
public struct ReferenceDocument: Codable, Equatable, Sendable
```

Fields:
- schemaVersion
- references

Current schema version = 1.

### ReferenceKind

- answer
- star

### ReferenceStatus

- unverified
- promoted

### ReferenceRoute

Persist:
- primary: QuestionType
- secondary: [QuestionType]

Requirements:
- secondary sorted by rawValue when created
- secondary unique
- primary must not also appear in secondary
- QuestionRoute itself remains unchanged and non-Codable

### ReferenceGapReason

Exactly:

- groupedBehaviouralFallback
- groupedPersonalFallback
- profileFallback
- noPreciseBehaviouralMatch
- noPrecisePersonalMatch
- unsupportedScenario
- unsupportedHypothetical

Do not mislabel a non-precise selected result as profileFallback.

### ReferenceSTAR

Fields:
- situation
- task
- action
- result

### UnverifiedReference

Fields:

- id: UUID
- status: ReferenceStatus
- kind: ReferenceKind
- title: String
- originalQuestion: String
- associatedQuestions: [String]
- route: ReferenceRoute
- referenceAnswer: String
- star: ReferenceSTAR?
- sourceKnowledgeItemIDs: [String]
- sourceBoundaryItemIDs: [String]
- profileID: UUID?
- profileName: String?
- company: String?
- roleTitle: String?
- gapReason: ReferenceGapReason
- occurrenceCount: Int
- createdAt: Date
- updatedAt: Date
- lastSeenAt: Date
- promotedKnowledgeItemID: String?

Do not add:
- full JD
- model prompt
- API key
- Live partial text
- arbitrary generated metadata

---

## 5. Validation Limits

Implement centralized validation rather than scattering limits.

Use normalized/trimmed text consistent with existing Matrix normalization where practical.

Required limits:

- max records: 200
- title: 1...160 chars
- originalQuestion: 1...4000 chars
- associatedQuestions: max 5; each 1...4000 chars
- referenceAnswer: 1...6000 chars
- each STAR field: 1...3000 chars
- sourceKnowledgeItemIDs: max 32 distinct, each 1...200 chars
- sourceBoundaryItemIDs: max 32 distinct, each 1...200 chars
- sourceBoundaryItemIDs must be a subset of sourceKnowledgeItemIDs
- profileName: max 120
- company: max 160
- roleTitle: max 160
- occurrenceCount: 1...1_000_000
- promotedKnowledgeItemID:
  - nil when unverified
  - non-empty, max 200 when promoted
- profileID == nil requires profileName/company/roleTitle all nil
- createdAt <= updatedAt
- createdAt <= lastSeenAt
- single encoded record <= 256 KiB
- whole document <= 32 MiB

STAR requirements:
- kind == .star -> star must be non-nil and all four fields valid
- kind == .answer -> star must be nil

Reject invalid persisted content.

Do not silently truncate records.

---

## 6. Persistence

Default file:

```text
~/Library/Application Support/InterviewAssist/Knowledge/references.json
```

Implement an injectable persistence seam suitable for tests.

Recommended:

```swift
public protocol ReferencePersisting: Sendable
```

with async load/save semantics.

Use:
- schema-versioned JSON
- ISO8601 dates
- prettyPrinted + sortedKeys
- atomic single-file write
- bounded read; do not blindly read an arbitrarily large file first

### Missing file

Return empty writable ReferenceDocument.

### Malformed / oversized / unsupported file

Requirements:
- app Reference subsystem becomes read-only / unavailable with warning
- preserve the original corrupt file bytes
- do not auto-overwrite or silently reset
- Live interview functionality must not depend on Reference load success

Do not modify Matrix/knowledge files.

### Failed save

- previously published state remains unchanged
- previous disk file remains unchanged

---

## 7. ReferenceStore

Implement a MainActor observable facade.

It should publish:
- references snapshot
- load/write warning or error state
- writable/read-only state
- relevant operation busy state

Use persist-before-publish semantics.

Do not perform large JSON encode/decode or blocking filesystem work directly on MainActor.

Use a serialized worker/actor or equivalent bounded design.

No optimistic publish before persistence success.

No general event bus or database.

### Required store mutations in Phase 1

Support enough internal API for tests and later phases:

- load
- record occurrence / dedupe lookup
- save generated reference content or candidate record
- delete by ID
- mark promoted by ID + itemID

Even though generation/promotion UI is not implemented yet, the storage operations must be testable.

If the store is read-only because the file is corrupt:
- writes/deletes/promote must fail safely
- do not touch the corrupt file

---

## 8. Exact Dedupe Policy

Phase 1 uses **exact normalized matching only**.

No embeddings.

No LLM.

No semantic similarity.

No token-overlap fuzzy merge.

Dedupe key:

- ReferenceKind
- primary route
- sorted secondary route
- profileID or nil
- normalized question

Question match may check originalQuestion and existing associatedQuestions.

Normalization:
- use the existing normalization behavior consistently
- preserve negation semantics
- do not use a stop-word-removing token set as the dedupe key

When exact duplicate found:

- do not create a new record
- increment occurrenceCount with saturation at 1_000_000
- monotonically update updatedAt / lastSeenAt
- add associated question only if it is distinct and within cap
- do not overwrite title/referenceAnswer/STAR/source context automatically
- if already promoted, keep promoted; do not regenerate

Different profile UUID -> different record.

Different kind -> different record.

Different route set -> different record.

Paraphrase that normalizes differently -> separate record in v1.

---

## 9. Reference Eligibility Evaluator

Implement a pure deterministic evaluator.

Inputs:

- AssembledQuestion
- QuestionRoute
- RetrievedKnowledge
- knowledgeAvailable: Bool

Output:

```swift
ReferenceEligibility?
```

with:
- kind
- gapReason

Use the exact ordered policy:

1. knowledge unavailable -> no generation
2. empty question -> no generation
3. provenance unknown -> no generation
4. primary gapBridge OR secondary gapBridge OR explicit boundary trigger -> no generation
5. provenance reusedPrevious -> no generation
6. primary openEnded or factualBackground -> no generation
7. hasPreciseVerifiedMatch -> no generation
8. primary behavioural:
   - groupedBehaviouralFallback -> STAR + groupedBehaviouralFallback
   - profileFallback -> STAR + profileFallback
   - otherwise -> STAR + noPreciseBehaviouralMatch
9. primary personalExperience:
   - groupedPersonalFallback -> Answer + groupedPersonalFallback
   - profileFallback -> Answer + profileFallback
   - otherwise -> Answer + noPrecisePersonalMatch
10. primary hypothetical -> Answer + unsupportedHypothetical
11. primary scenario -> Answer + unsupportedScenario

A scenario primary with behavioural secondary remains Answer.

Do not add another question classifier.

Do not use question topic words to choose STAR stories.

---

## 10. Important Product Intent

The current product goal is strong interview performance without contaminating verified truth.

Phase 1 does not generate content yet, but its data model must support later behavior:

- unknown behavioural -> illustrative complete STAR Reference
- unknown personal/hypothetical/scenario -> Reference Answer
- all such content remains UNVERIFIED
- later Verify/Delete occurs in Knowledge Manager
- unverified content must never enter Live factual retrieval

Do not implement any shortcut that places Reference records inside KnowledgeStore.

---

## 11. Tests to Add

Add:

- `ReferenceEligibilityTests.swift`
- `ReferencePersistenceTests.swift`
- `ReferenceStoreTests.swift`

Extend:
- `KnowledgeRetrieverTests.swift`

### Eligibility required cases

Use real Router + Retriever fixtures where practical:

- precise verified ERP question -> no Reference
- SAP explicit boundary -> no Reference
- open-ended introduction -> no Reference
- reused verified follow-up -> no Reference
- grouped behavioural fallback -> STAR + groupedBehaviouralFallback
- behavioural selected but non-precise -> STAR + noPreciseBehaviouralMatch
- profile fallback behavioural -> STAR + profileFallback
- grouped personal fallback -> Answer + groupedPersonalFallback
- personal selected but non-precise -> Answer + noPrecisePersonalMatch
- profile fallback personal -> Answer + profileFallback
- unknown hypothetical -> Answer + unsupportedHypothetical
- unknown scenario -> Answer + unsupportedScenario
- scenario primary + behavioural secondary -> Answer

### Retrieval parity tests

For existing corpus, compare all old fields before/after provenance instrumentation:

- itemIDs
- evidence
- outcomes
- boundaries
- bridges
- exampleCandidates
- previousSpokenAnswer

Confirm no order/content change.

Explicitly cover:
- WMS path
- explicit boundary path
- grouped behavioural fallback
- grouped personal fallback
- previous-context reuse
- profile fallback
- selected precise
- selected weak/non-precise

### Persistence tests

Cover:
- missing file -> empty writable
- valid round trip
- unsupported schema
- malformed JSON
- duplicate UUID
- oversized document
- invalid field bounds
- promoted/unverified item linkage validation
- failed save preserves prior bytes
- corrupt bytes remain untouched
- ISO8601 dates
- record cap 200

### Store/dedupe tests

Cover:
- exact duplicate increments count
- exact duplicate does not overwrite generated content
- paraphrase remains separate
- negation-distinct question remains separate
- different profile separate
- different route separate
- different kind separate
- promoted duplicate remains promoted
- count saturates
- failed mutation does not publish
- read-only store rejects mutation
- delete only changes references document
- concurrent/busy mutation behavior is deterministic

---

## 12. Existing Regression Tests

Run focused Phase 1 tests first.

Then run the full existing XCTest suite.

At minimum confirm these families remain green:

- QuestionAssemblerTests
- QuestionRouterTests
- KnowledgeRetrieverTests
- KnowledgeStoreTests
- PromptBuilderTests
- AppCoordinatorRegressionTests
- RealtimeClientSessionPayloadTests
- RealtimeClientLifecycleTests
- MatrixCompilerTests
- MatrixPersistenceTests
- MatrixStoreTests
- InterviewProfile tests
- JDProfileAnalyzerTests

Do not weaken old assertions to make tests pass.

---

## 13. Build Verification

Run from `StealthApp`:

```sh
xcodegen generate
```

Focused tests, then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug CODE_SIGNING_ALLOWED=NO test
```

Then:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

and:

```sh
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release CODE_SIGNING_ALLOWED=NO build
```

Do not run `./run.sh`.

Do not launch the installed app.

Do not make live OpenAI calls.

---

## 14. Pre-Commit Audit

Verify:

1. no network code added
2. no UI code added
3. no AppCoordinator changes
4. no RealtimeClient changes
5. no PromptBuilder changes
6. no Router changes
7. Retriever selection/scoring behavior unchanged
8. old RetrievedKnowledge content fields unchanged for existing cases
9. unverified records stored only in references.json
10. no Reference content in knowledge.json
11. no Matrix schema changes
12. no Interview Profile exposure
13. exact-only dedupe
14. no embeddings
15. no second classifier
16. no topic-to-story mapping
17. no hard-coded interview stories
18. no unrelated changes

---

## 15. Commit

Commit message:

```text
Add isolated reference storage and eligibility
```

Push to `main`.

Do not squash or rewrite previous commits.

---

## 16. Completion Report

Report:

1. commit SHA
2. exact changed files
3. exact new files
4. provenance design implemented
5. proof Retriever old-field output is unchanged
6. exact eligibility table results
7. persistence path and limits
8. malformed-file behavior
9. exact dedupe behavior
10. test files added
11. focused test counts/results
12. full XCTest count/result
13. Debug build result
14. Release build result
15. proof no network/UI/AppCoordinator/Realtime production changes
16. proof Matrix/knowledge schemas unchanged
17. HEAD/origin-main sync
18. working-tree status
19. deviations from this prompt

Stop after Phase 1.

Do not start Phase 2.
