# Next Execute Prompt — Implement In-App Knowledge Manager

## Objective

Implement the in-app **Knowledge Manager** for InterviewAssist exactly as specified in:

- `docs/MATRIX_GENERATOR_DESIGN.md`

This task replaces the earlier CLI/Python Matrix-generator idea.

Do **not** redesign the architecture. Do **not** implement a terminal-only workflow.

The user must be able to maintain interview facts entirely inside the macOS app.

---

## Required User Flow

From the menu-bar app:

```text
InterviewAssist
  -> Knowledge Manager…
  -> Add Fact
  -> enter exact verified fact
  -> choose payload type:
       Evidence
       Boundary
       Outcome
       Bridge
  -> choose one OR multiple runtime items using checkboxes
  -> Generate JSON
  -> app validates and writes local knowledge
  -> KnowledgeStore hot reloads
  -> next Option+Space answer can use the new fact
```

Normal use must require **no Terminal, Python, Xcode, Git, rebuild, or app restart**.

---

## Current Baseline

Work from current `main`.

Before editing:

1. Pull/read current main.
2. Read `docs/MATRIX_GENERATOR_DESIGN.md` completely.
3. Inspect the existing:
   - `KnowledgeItem.swift`
   - `KnowledgeStore.swift`
   - `KnowledgeRetriever.swift`
   - `AppCoordinator.swift`
   - `StealthApp.swift`
   - current bundled `Resources/Knowledge/knowledge.json`
   - current tests
4. Preserve all currently validated runtime behavior.

Do not overwrite or weaken the recent consumed-question fix or hard-boundary retrieval behavior.

---

## 1. User-Facing App Name

Visible product name:

```text
InterviewAssist
```

Keep these internal compatibility identifiers unchanged:

- Xcode target/module: `Stealth`
- executable: `Stealth`
- bundle identifier: `com.stealth.app`
- Keychain service: `com.stealth.app`
- signing identity: `Stealth Local Signing`
- current install/signing model

Do not rename bundle ID, target, module, Keychain service, or signing identity.

This is intentional to preserve Screen Recording/TCC, API-key Keychain access, signing, and the proven install path.

Verify user-facing text says:

- InterviewAssist
- InterviewAssist Settings
- InterviewAssist — History
- Quit InterviewAssist

---

## 2. Add Menu Entry

Add:

```text
Knowledge Manager…
```

Recommended menu order:

```text
Idle

Start Listening
Suggest Reply (⌥Space)
Unmute Mic (You)
Show / Hide Overlay (⌥H)
────────────────────────
History…
Knowledge Manager…
Settings…
Quit InterviewAssist
────────────────────────
v0.1.0 (...)
```

Clicking it opens a reusable NSWindow.

Window title:

```text
InterviewAssist — Knowledge Manager
```

Recommended initial size:

```text
860 x 600
```

Use the same reusable-window pattern as Settings / History.

---

## 3. Knowledge Manager UI

Implement a native SwiftUI Knowledge Manager.

Suggested folder:

```text
StealthApp/Sources/Stealth/KnowledgeManager/
```

Suggested files:

```text
KnowledgeManagerView.swift
FactEditorView.swift
RuntimeItemSelectorView.swift
```

A different decomposition is acceptable only if it remains focused and clean.

### Left side — Fact Library

Must provide:

- search field
- Add Fact
- list of existing facts
- compact type badge:
  - EVIDENCE
  - BOUNDARY
  - OUTCOME
  - BRIDGE
- fact preview
- select fact to edit

Required actions:

- Add
- Search
- Select
- Edit
- Delete

### Right side — Fact Editor

#### Fact text

Use multiline `TextEditor`.

Rules:

- required
- trim leading/trailing whitespace
- preserve exact user wording
- do not paraphrase
- do not strengthen verbs
- do not invent metrics
- do not call an LLM

#### Payload type

Required:

```text
Evidence | Boundary | Outcome | Bridge
```

Default for a new fact:

```text
Evidence
```

Mapping:

- Evidence -> `evidence[]`
- Boundary -> `boundaries[]`
- Outcome -> `outcomes[]`
- Bridge -> `bridges[]`

#### Runtime item selection

This is mandatory.

Use checkboxes so the user can select:

- exactly one runtime item
- multiple runtime items

Do not require Command-click.

Each row should show:

```text
[x] planning.forecast-core
    Demand Forecasting and Forecast Accuracy
    planning
```

Search must match:

- runtime item ID
- title
- category
- topics
- aliases

The runtime-item list must come from editable Matrix metadata, not a hard-coded Swift list.

Persist selected IDs in runtime-item order, never Set iteration order.

#### Actions

Must include:

- Delete
- Generate JSON

Primary action:

```text
Generate JSON
```

Disable Generate when:

- text is empty
- no runtime item is selected
- payload type invalid
- current Matrix has a structural validation error

---

## 4. Editable Matrix Model

Implement native Swift editable Matrix types.

Follow `docs/MATRIX_GENERATOR_DESIGN.md`.

Conceptually:

```swift
enum KnowledgePayloadKind: String, Codable, CaseIterable {
    case evidence
    case boundary
    case outcome
    case bridge
}

struct MatrixRuntimeItem: Codable, Identifiable, Equatable {
    let id: String
    var title: String
    var category: String
    var questionTypes: [QuestionType]
    var topics: [String]
    var aliases: [String]
    var priority: Int
}

struct MatrixFact: Codable, Identifiable, Equatable {
    let id: UUID
    var text: String
    var kind: KnowledgePayloadKind
    var itemIDs: [String]
    var isEnabled: Bool
    let createdAt: Date
    var updatedAt: Date
}

struct EditableMatrixDocument: Codable, Equatable {
    var schemaVersion: Int
    var runtimeItems: [MatrixRuntimeItem]
    var facts: [MatrixFact]
}
```

Refine naming only if necessary.

Keep this separation:

```text
EditableMatrixDocument != KnowledgeDocument
```

Editable Matrix is the maintenance source.

KnowledgeDocument remains the runtime retrieval structure.

---

## 5. Storage

Do not modify files inside the signed app bundle.

Do not depend on a Git checkout at runtime.

Use Application Support.

Editable Matrix:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
```

Generated runtime knowledge:

```text
~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json
```

Bundled fallback remains:

```text
StealthApp/Resources/Knowledge/knowledge.json
```

Use FileManager's applicationSupportDirectory.

Create directories as needed.

All persistent writes must be atomic.

---

## 6. First-Run Bootstrap

If local `matrix.json` does not exist:

1. Load the bundled `knowledge.json`.
2. Convert each KnowledgeItem metadata section to one MatrixRuntimeItem.
3. Convert:
   - evidence[]
   - outcomes[]
   - boundaries[]
   - bridges[]
   into MatrixFact records.
4. Merge facts only when:
   - exact normalized text matches
   - payload kind matches
5. If the same exact text/kind exists under multiple runtime items:
   create one MatrixFact with multiple `itemIDs`.
6. Preserve stable runtime-item ordering.
7. Save `matrix.json` atomically.
8. Compile it back into a KnowledgeDocument.
9. Verify the compiled result is structurally equivalent to the bundled source.

No semantic similarity.

No embeddings.

No LLM.

No fuzzy merge.

Exact-text merge only.

---

## 7. Native Matrix Compiler

Implement a deterministic Swift compiler.

Suggested API:

```swift
struct MatrixCompiler {
    func compile(_ matrix: EditableMatrixDocument) throws -> KnowledgeDocument
}
```

Rules:

- validate schema
- runtime item IDs unique
- each enabled fact has non-empty trimmed text
- each enabled fact targets at least one runtime item
- all referenced item IDs exist
- priority valid
- preserve runtime item ordering
- preserve fact ordering
- disabled facts omitted
- reject exact duplicate:
  - same runtime item
  - same payload kind
  - same normalized fact text
- never rewrite fact wording
- never infer facts

Every generated KnowledgeItem must preserve:

- id
- title
- category
- questionTypes
- topics
- aliases
- priority

Always regenerate a complete KnowledgeDocument.

Do not patch arrays in the existing runtime JSON.

---

## 8. Persistence Layer

Implement a dedicated persistence service.

Suggested responsibilities:

```swift
final class MatrixPersistence {
    func loadOrBootstrapMatrix() throws -> EditableMatrixDocument
    func saveMatrix(_ matrix: EditableMatrixDocument) throws
    func writeRuntimeKnowledge(_ document: KnowledgeDocument) throws
}
```

Persistence must be testable with an injected temporary base directory.

Use stable JSON encoding.

Recommended:

- prettyPrinted
- sortedKeys where safe
- consistent ISO8601 date handling

Do not depend on dictionary iteration order.

---

## 9. Generate JSON Flow

When the user clicks Generate JSON:

1. validate current editor state
2. apply current editor changes to EditableMatrixDocument
3. compile the entire Matrix
4. validate the generated KnowledgeDocument
5. prepare Matrix persistence
6. prepare runtime knowledge persistence
7. atomically write valid files
8. hot reload KnowledgeStore
9. show success

Success example:

```text
Generated successfully · 25 runtime items · 86 facts · knowledge reloaded
```

Failure requirements:

- old runtime knowledge stays active
- old valid local knowledge.json is not destroyed
- do not clear KnowledgeStore
- show useful error
- keep user editor contents

---

## 10. KnowledgeStore Local Precedence

Change load precedence to:

```text
1. Application Support / InterviewAssist / Knowledge / knowledge.json
2. bundled Resources / knowledge.json
3. current safe failure mode
```

A local file must pass the same structural validation as bundled knowledge.

If local is invalid:

- log reason
- fall back to bundle
- do not crash

Suggested diagnostics:

```text
KNOWLEDGE source=local loaded items=25 duration_ms=...
KNOWLEDGE local_invalid fallback=bundle reason="..."
KNOWLEDGE source=bundle loaded items=25 duration_ms=...
```

Keep logs concise.

---

## 11. KnowledgeStore Hot Reload

New knowledge must become active immediately after Generate.

Add a safe reload path, for example:

```swift
func reload(from document: KnowledgeDocument) throws
```

or equivalent.

Reload must rebuild all current retrieval indexes:

- byID
- topicToIDs
- categoryToIDs
- tokenToIDs

Build/validate replacement state before swapping active state.

The next Option+Space request must use the new knowledge.

Do not:

- reconnect Realtime
- reset transcript
- restart audio
- restart app

---

## 12. MatrixStore / View Model

Create a focused observable store.

Suggested shape:

```swift
@MainActor
final class MatrixStore: ObservableObject {
    @Published private(set) var matrix: EditableMatrixDocument
    @Published var selectedFactID: UUID?
    @Published var statusMessage: String
    @Published var lastError: String?

    func addFact()
    func selectFact(...)
    func updateFact(...)
    func deleteFact(...)
    func generate()
    func reloadFromDisk()
}
```

It must not own:

- audio
- mic
- transcript
- RealtimeClient
- hotkeys

---

## 13. Add / Edit / Delete

### Add

New draft defaults:

```text
kind = Evidence
itemIDs = []
text = ""
```

### Edit

Selecting a fact loads:

- exact text
- current type
- all selected runtime item IDs

Generating after edit updates that existing fact.

Do not create a duplicate copy during edit.

### Delete

Require confirmation.

Suggested message:

```text
Delete this fact?

This will remove it from the generated runtime knowledge after generation.
```

Implementation may stage deletion or mutate the editable Matrix immediately, but behavior must be explicit and testable.

---

## 14. Duplicate Protection

Duplicate definition:

```text
same normalized fact text
+ same payload kind
+ overlapping same runtime item
```

Normalization may:

- trim surrounding whitespace
- normalize line endings

Do not semantic-normalize.

If duplicate conflict exists:

- block Generate
- show useful error
- identify the existing fact if practical

Do not silently deduplicate user-entered corrections.

---

## 15. Preserve Existing High-Risk Facts and Boundaries

Bootstrap/compiler must preserve current validated grounding.

### Systems

- no hands-on SAP
- no Oracle ERP
- no Microsoft Dynamics
- no SAP IBP/APO
- no technical ERP migration/data-load ownership
- no coding ERP fixes
- no DBA ownership

### Planning

- no formal S&OP/IBP ownership
- do not claim leading/running/coordinating the monthly forecast review
- Fred participated/contributed to the monthly review
- Head of Sales confirmed revised demand/forecast
- no factory/production scheduling ownership
- Forecast Accuracy must not be called MAPE/WAPE/Bias unless formula confirmed

### Procurement

- no strategic sourcing/category ownership
- no formal tender/RFP/RFT leadership
- no contract award authority
- AUD10k is PO approval authority only
- not blanket air freight/corrective-expenditure authority

### WMS

- IFS and Pronto are confirmed hands-on WMS/warehouse environments
- handheld/scanner use confirmed
- receiving
- put-away
- bin/location control
- transfers
- picking
- packing
- dispatch
- returns
- stocktake/reconciliation
- serial/inventory traceability
- no WMS admin ownership
- no WMS configuration ownership
- no technical WMS implementation ownership
- no technical ERP/WMS integration-build ownership

### Technical ownership

- developers performed technical data load
- developers coded application fixes
- Fred owned business preparation, validation, defect clarification, retesting
- no DBA ownership
- no enterprise backend-development ownership

Do not weaken these boundaries.

---

## 16. Preserve Existing Runtime Behavior

Do not break:

- ERP/SAP grounding
- supplier-delay scenario
- behavioural serial-number defect
- production scheduling boundary
- WMS boundary
- tender/RFP boundary
- S&OP/IBP boundary
- MAPE/WAPE/Bias boundary
- consumed-through marker
- duplicate Option+Space prevention
- <8 sec question isolation
- current transcription
- current overlay screen-sharing exclusion

All current regression tests must remain green.

---

## 17. Expected Files

Likely new files:

```text
StealthApp/Sources/Stealth/Knowledge/
    EditableMatrixDocument.swift
    MatrixCompiler.swift
    MatrixPersistence.swift
    MatrixStore.swift

StealthApp/Sources/Stealth/KnowledgeManager/
    KnowledgeManagerView.swift
    FactEditorView.swift
    RuntimeItemSelectorView.swift

StealthApp/Tests/StealthTests/
    MatrixCompilerTests.swift
    MatrixPersistenceTests.swift
    MatrixStoreTests.swift
```

Likely small modifications:

```text
StealthApp/Sources/Stealth/StealthApp.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeStore.swift
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/project.yml
README.md
docs/ARCHITECTURE.md
```

Keep scope focused.

---

## 18. Protected Runtime Files

Do not modify unless unavoidable for a compile-only reason:

```text
StealthApp/Sources/Stealth/Audio/AudioCaptureManager.swift
StealthApp/Sources/Stealth/Audio/MicCaptureManager.swift
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift
StealthApp/Sources/Stealth/Interview/QuestionRouter.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Overlay/OverlayWindow.swift
StealthApp/run.sh
StealthApp/setup-signing.sh
StealthApp/Resources/Stealth.entitlements
```

Also do not change:

- `gpt-realtime`
- `gpt-4o-transcribe`
- 24 kHz PCM16
- VAD silence/threshold settings
- Option+Space manual fallback
- `sharingType = .none`
- bundle ID
- Keychain service
- signing identity

---

## 19. Tests

### MatrixCompiler tests

Required:

- evidence -> one item
- evidence -> multiple items
- boundary -> one item
- boundary -> multiple items
- outcome mapping
- bridge mapping
- stable runtime-item ordering
- stable fact ordering
- disabled fact omitted
- empty fact rejected
- no item selected rejected
- unknown item rejected
- duplicate runtime item ID rejected
- duplicate same item/type/text rejected

### Bootstrap tests

Required:

- bundled knowledge -> EditableMatrixDocument
- identical text + same type across multiple items merges to one MatrixFact
- multi-item mapping preserved
- compile(bootstrap(bundle)) structurally equivalent to source
- existing high-risk boundaries survive conversion

### Persistence tests

Use temp directories.

Required:

- first-run bootstrap
- matrix.json write
- knowledge.json write
- persistence across reload
- atomic success
- failed generation keeps old valid runtime knowledge
- malformed local knowledge falls back to bundled source

### Hot-reload integration

Required path:

1. bootstrap Matrix
2. add new fact
3. select runtime item
4. compile
5. save
6. reload KnowledgeStore
7. KnowledgeRetriever sees new fact
8. no app restart

### Existing suite

Run the complete current Swift test suite.

Do not delete or loosen existing tests.

---

## 20. Manual Smoke Test

After automated tests pass, run the app and verify:

1. menu shows Knowledge Manager…
2. window opens and reuses
3. existing facts appear
4. Add Fact works
5. Evidence/Boundary/Outcome/Bridge works
6. one runtime item selection works
7. multi-selection works
8. item search works
9. Generate JSON succeeds
10. Application Support files are written
11. app remains running
12. KnowledgeStore reloads local knowledge
13. a newly entered fact is retrievable without restart

Use only a temporary/reversible test fact.

Remove the temporary test fact before the final commit.

---

## 21. Build Validation

Run full tests.

Then run:

- Debug build
- Release build

Do not modify `run.sh`.

Ensure the current signing/install workflow still works.

---

## 22. Documentation

Update README / architecture documentation enough to explain:

- Knowledge Manager menu
- Application Support storage
- matrix.json as editable local source
- local generated knowledge.json
- deterministic native Swift compilation
- KnowledgeStore hot reload
- bundled fallback

Do not leave instructions that say the user must run a Python Matrix generator.

---

## 23. Implementation Order

Implement in this order:

### Phase A
Editable Matrix model + MatrixCompiler + unit tests

### Phase B
Bootstrap conversion + persistence + tests

### Phase C
KnowledgeStore local precedence + hot reload + tests

### Phase D
Knowledge Manager UI + menu/window wiring

### Phase E
Full regression + builds + manual smoke test

Do not begin by modifying audio/realtime code.

---

## 24. Acceptance Criteria

Do not claim completion unless all are true:

1. visible app name = InterviewAssist
2. menu contains Knowledge Manager…
3. reusable Knowledge Manager window opens
4. Add Fact works
5. edit works
6. delete works
7. Evidence/Boundary/Outcome/Bridge works
8. single runtime-item selection works
9. multi-item selection works
10. runtime-item search works
11. Generate JSON works
12. local matrix.json persists
13. local knowledge.json persists
14. writes are atomic
15. invalid generation keeps previous valid runtime knowledge
16. KnowledgeStore hot reload works
17. next retrieval sees newly added fact
18. app restart preserves Matrix
19. malformed local knowledge falls back safely
20. bootstrap preserves current knowledge semantics
21. high-risk hard boundaries remain intact
22. existing interview tests pass
23. consumed-question regressions pass
24. Debug build passes
25. Release build passes
26. audio/VAD/Realtime protected files unchanged
27. bundle/signing/Keychain identifiers unchanged

---

## 25. Commit

After all validation passes:

```text
Add in-app Matrix knowledge manager
```

Push to `main`.

Prefer one focused final implementation commit after local iteration.

---

## 26. Completion Report

Report:

1. commit SHA
2. files added
3. files modified
4. Knowledge Manager UI status
5. Application Support paths
6. runtime items bootstrapped
7. Matrix facts bootstrapped
8. multi-item facts after exact-text merge
9. MatrixCompiler test results
10. persistence/bootstrap test results
11. hot-reload integration test result
12. total Swift tests / failures
13. Debug build result
14. Release build result
15. manual menu/window smoke test
16. manual Generate JSON smoke test
17. whether new knowledge became retrievable without restart
18. protected runtime file status
19. bundle/signing/Keychain identifier status
20. HEAD/origin-main synchronization status

If anything fails, report the exact issue.

Do not weaken runtime safety, grounding boundaries, or existing tests just to make the task pass.
