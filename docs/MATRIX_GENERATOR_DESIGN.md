# In-App Matrix Knowledge Manager — Design & Implementation Plan

## 1. Purpose

InterviewAssist needs an **in-app Matrix / knowledge editor**, not a developer-only command-line compiler.

The user must be able to open a menu item, enter a verified fact, choose one or more existing runtime knowledge items, choose which payload the fact belongs to, and click **Generate JSON**. The app then regenerates the runtime knowledge JSON locally and reloads the in-memory knowledge index without requiring Xcode, Terminal, a Git commit, or an app rebuild.

This document supersedes the earlier CLI-first Matrix compiler design.

The design must preserve the existing grounding guarantees:

- verified personal facts only;
- explicit hard boundaries;
- deterministic local generation;
- no LLM rewriting or inference;
- no network call for Matrix generation;
- no runtime changes to audio, VAD, transcription, prompt transport, or the Option+Space fallback.

---

## 2. User-Facing App Name

The user-facing product name is **InterviewAssist**.

For stability before interviews, keep these internal compatibility identifiers unchanged unless there is a separate migration later:

- Xcode target/module: `Stealth`;
- executable name: `Stealth`;
- bundle identifier: `com.stealth.app`;
- Keychain service: `com.stealth.app`;
- signing identity: `Stealth Local Signing`.

This preserves Screen Recording/TCC, Keychain, signing, tests, and the known-stable install path while allowing the visible UI to say InterviewAssist.

User-visible text should say:

- `InterviewAssist`;
- `InterviewAssist Settings`;
- `InterviewAssist — History`;
- `Quit InterviewAssist`.

---

## 3. Required Menu Entry

Add a new menu item to the menu-bar dropdown.

Recommended order:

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

Menu action:

```text
Knowledge Manager…
```

opens a normal macOS window owned by `AppDelegate`.

Suggested title:

```text
InterviewAssist — Knowledge Manager
```

The window is for preparation and maintenance. It does not need the stealth overlay behavior.

---

## 4. Primary User Workflow

The MVP workflow is:

1. Open the menu-bar app.
2. Click **Knowledge Manager…**.
3. Click **Add Fact**.
4. Enter the verified fact in plain English.
5. Choose a payload type:
   - Evidence
   - Boundary
   - Outcome
   - Bridge
6. Select one or more runtime items using checkboxes.
7. Click **Generate JSON**.
8. The app validates the Matrix.
9. The app writes a new runtime `knowledge.json` atomically.
10. The app reloads the in-memory KnowledgeStore.
11. A success message confirms the new fact is active immediately.

No Terminal command, Python script, Xcode build, app restart, or Git action is required for normal fact maintenance.

---

## 5. Knowledge Manager UI

The window has three sections: **Verified Facts**, **Runtime Items**, and **References**.
Runtime Items manages only `MatrixRuntimeItem` metadata: ID, title, category, question
types, topics, aliases, and priority. A new item is appended only after the deterministic
Matrix compile, prevalidation, atomic pair persistence, and `KnowledgeStore` hot reload all
succeed. Existing IDs are read-only; rename and deletion are deliberately out of scope.
Topics and aliases are one trimmed line each and reject normalized duplicates. This workflow
is local and deterministic: it does not call an LLM or the network.

Fact and Runtime Items drafts are independent. A dirty draft blocks saving the other editor
and blocks Reference promotion, so navigation preserves work without silently committing it.

### 5.1 Window Layout

Recommended initial size: approximately 860 x 600.

Use a three-area layout:

```text
+--------------------------------------------------------------+
| InterviewAssist — Knowledge Manager                         |
+----------------------+---------------------------------------+
| Fact Library         | Fact Editor                           |
|                      |                                       |
| Search facts...      | Fact                                 |
|                      | [ multiline TextEditor              ] |
| + Add Fact           | [                                  ] |
|                      |                                       |
| • Forecast Accuracy  | Type                                  |
| • IFS + Pronto WMS   | (•) Evidence  ( ) Boundary            |
| • No SAP             | ( ) Outcome   ( ) Bridge               |
| ...                  |                                       |
|                      | Runtime Items                          |
|                      | Search items...                        |
|                      | [x] planning.forecast-core             |
|                      | [x] planning.forecast-boundaries       |
|                      | [ ] planning.supply-core               |
|                      | ...                                   |
|                      |                                       |
|                      | [Delete]       [Generate JSON]         |
+----------------------+---------------------------------------+
| Status: Runtime knowledge ready · 25 items · 84 facts       |
+--------------------------------------------------------------+
```

The editors keep their action row outside the scrollable form and the status row outside the
split pane. At the minimum window height, the selector and form scroll while Delete, Generate
JSON, and status remain visible.

### 5.2 Fact Text

Use a multiline `TextEditor`.

Rules:

- required;
- trim leading/trailing whitespace;
- store the exact user-entered wording;
- do not paraphrase;
- do not automatically strengthen verbs;
- do not automatically add metrics;
- do not run the fact through an LLM.

Examples:

```text
I participated in the monthly forecast review with the Head of Sales and National Service Manager.
```

```text
Do not claim formal S&OP or IBP ownership.
```

### 5.3 Payload Type

A required segmented picker or radio-group:

```text
Evidence | Boundary | Outcome | Bridge
```

Mapping:

- Evidence -> `evidence[]`
- Boundary -> `boundaries[]`
- Outcome -> `outcomes[]`
- Bridge -> `bridges[]`

Default for a new fact: **Evidence**.

No automatic type classification in the MVP.

### 5.4 Runtime Item Selection

Runtime item selection must support both **single selection and multi-selection**.

Use checkboxes, not a native list that requires Command-click.

Each row should show:

```text
[x] planning.forecast-core
    Demand Forecasting and Forecast Accuracy
    planning
```

The user can select:

- exactly one item; or
- multiple items.

Validation requires at least one selected item.

Add a search field that matches:

- runtime item ID;
- title;
- category;
- topics;
- aliases.

Group rows by category where practical.

Examples of multi-select usage:

```text
Fact:
Do not claim MAPE, WAPE or forecast bias unless the formula is confirmed.

Selected runtime items:
[x] planning.forecast-core
[x] planning.forecast-boundaries
[x] boundaries.planning

Type:
Boundary
```

```text
Fact:
Hands-on WMS operational experience in both IFS and Pronto warehouse environments.

Selected runtime items:
[x] warehouse.wms
[x] erp.systems.core

Type:
Evidence
```

### 5.5 Fact Library

The left side should show all editable Matrix facts.

Required MVP actions:

- Add Fact
- Select Fact
- Edit Fact
- Delete Fact
- Search Facts

A fact row should show a compact preview plus a type badge.

Example:

```text
[EVIDENCE] IFS and Pronto WMS...
[BOUNDARY] No formal S&OP/IBP ownership...
```

Editing an existing fact and clicking Generate regenerates the entire runtime JSON.

Deleting a fact requires confirmation.

### 5.6 Generate Button

Primary action label:

```text
Generate JSON
```

The button must be disabled when:

- fact text is empty;
- no runtime item is selected;
- payload type is invalid;
- Matrix source has a structural validation error.

On success show, for example:

```text
Generated successfully · 25 runtime items · 86 facts · knowledge reloaded
```

On failure show a useful validation message and keep the previous runtime knowledge active.

---

## 6. Source of Truth

The previous design assumed the repository's Markdown file would always be the only editable source. That does not fit the required in-app workflow.

For the installed app, the editable source of truth becomes a local structured Matrix file:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
```

The generated runtime file is:

```text
~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json
```

The bundled repository file remains the seed/fallback:

```text
StealthApp/Resources/Knowledge/knowledge.json
```

The repository `Matrix.md` remains useful as human-readable project documentation and as a baseline evidence record, but the installed application must not attempt to edit files inside its signed app bundle or a developer source checkout.

### 6.1 Why Application Support

Do not write generated data into:

```text
/Applications/InterviewAssist.app/...
```

or the signed application bundle.

Reasons:

- the bundle is code-signed;
- updates overwrite bundle contents;
- normal runtime state should not depend on a Git checkout;
- a user-entered fact must survive app rebuilds and upgrades;
- Application Support is the correct macOS location for persistent application data.

---

## 7. Editable Matrix Data Model

Add a persistent Matrix model separate from `KnowledgeDocument`.

Suggested Swift types:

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

### 7.1 Stable IDs

`MatrixFact.id` is a UUID used only for editing.

Runtime item IDs remain the existing stable identifiers such as:

- `profile.core`
- `erp.systems.core`
- `erp.uat-migration`
- `planning.forecast-core`
- `planning.forecast-boundaries`
- `planning.supply-core`
- `inventory.core`
- `warehouse.wms`
- `boundaries.planning`
- `boundaries.procurement`
- `boundaries.warehouse`

Do not change existing runtime item IDs during this project.

---

## 8. Bootstrap / Migration from Existing knowledge.json

Existing users already have a validated bundled `knowledge.json`.

On first launch of the Knowledge Manager, if local `matrix.json` does not exist:

1. Load bundled `knowledge.json`.
2. Convert each runtime item's metadata into one `MatrixRuntimeItem`.
3. Convert all four payload arrays into `MatrixFact` records.
4. When the exact same text and payload kind occur in more than one runtime item, merge them into one `MatrixFact` whose `itemIDs` contains all relevant runtime item IDs.
5. Sort `itemIDs` in stable runtime-item order.
6. Save the resulting `matrix.json` atomically.
7. Compile it back to runtime knowledge in memory.
8. Assert that the compiled `KnowledgeDocument` is structurally equivalent to the bundled source.

This migration must not change verified meaning.

### 8.1 Exact-Text Merge Only

Only merge facts when:

```text
normalized exact text == normalized exact text
AND
payload kind == payload kind
```

Do not use semantic similarity.

Do not use embeddings.

Do not use an LLM.

---

## 9. Matrix Compiler

Implement a native Swift compiler because generation happens inside the app.

Suggested type:

```swift
struct MatrixCompiler {
    func compile(_ matrix: EditableMatrixDocument) throws -> KnowledgeDocument
}
```

Algorithm:

1. Validate Matrix schema.
2. Validate unique runtime item IDs.
3. Validate every selected item ID exists.
4. Validate each enabled fact has non-empty text.
5. Validate each enabled fact targets at least one runtime item.
6. Create one `KnowledgeItem` per `MatrixRuntimeItem`.
7. For each enabled fact:
   - append text to the selected item's correct payload array.
8. Preserve runtime item order from `matrix.runtimeItems`.
9. Preserve fact order from `matrix.facts`.
10. Reject exact duplicate text within the same item + payload kind.
11. Emit:
    - evidence
    - outcomes
    - boundaries
    - bridges
12. Return a complete `KnowledgeDocument`.

No heuristic rewriting is allowed.

---

## 10. Atomic Generation

Create a dedicated persistence service.

Suggested type:

```swift
final class MatrixPersistence {
    func loadOrBootstrapMatrix() throws -> EditableMatrixDocument
    func saveMatrix(_ matrix: EditableMatrixDocument) throws
    func writeRuntimeKnowledge(_ document: KnowledgeDocument) throws
}
```

Generate flow:

```text
User clicks Generate JSON
        |
        v
Validate editor state
        |
        v
Update in-memory EditableMatrixDocument
        |
        v
MatrixCompiler.compile(...)
        |
        v
Validate KnowledgeDocument
        |
        v
write matrix.json.tmp
write knowledge.json.tmp
        |
        v
atomic replace matrix.json
atomic replace knowledge.json
        |
        v
reload KnowledgeStore
        |
        v
success status
```

If any step fails:

- do not replace the currently active runtime file;
- do not clear the current in-memory KnowledgeStore;
- show the error;
- preserve the user's editor text.

---

## 11. Runtime Knowledge Loading

Current app behavior loads bundled `knowledge.json`.

Change load precedence to:

```text
1. Application Support / InterviewAssist / Knowledge / knowledge.json
2. bundled Resources / knowledge.json
3. safe failure mode
```

A local generated file must pass the same schema and duplicate-ID checks as the bundled file.

If the local generated file is invalid:

- log the reason;
- fall back to the bundled file;
- show a warning in Knowledge Manager;
- never crash the interview assistant.

Suggested diagnostic:

```text
KNOWLEDGE source=local loaded items=25 duration_ms=...
```

or:

```text
KNOWLEDGE local_invalid fallback=bundle reason="..."
```

---

## 12. Hot Reload after Generation

The newly generated facts must be usable immediately.

Add a controlled reload path to KnowledgeStore.

Conceptually:

```swift
func reload(from document: KnowledgeDocument) throws
```

or:

```swift
func reloadFromUserKnowledge() throws
```

The reload must rebuild all indexes:

- `byID`
- `topicToIDs`
- `categoryToIDs`
- `tokenToIDs`

After reload, the next Option+Space request uses the new Matrix facts.

No Realtime reconnect is required.

No app restart is required.

---

## 13. Runtime Item Selector Data Source

The Knowledge Manager runtime-item list should come from `EditableMatrixDocument.runtimeItems`, not from hard-coded Swift arrays.

This ensures the UI automatically reflects all existing runtime items.

Display fields:

- checkbox;
- ID;
- title;
- category.

Search fields:

- ID;
- title;
- category;
- topic;
- alias.

Selection storage:

```swift
Set<String>
```

When persisting:

- convert to an ordered `[String]`;
- preserve the same order as `runtimeItems`;
- do not depend on `Set` iteration order.

---

## 14. Editing Existing Facts

The MVP should support editing because factual corrections are safety-critical.

When a fact is selected:

- load its exact text;
- load its type;
- check all its runtime items;
- allow changes;
- Generate JSON applies the updated state.

Do not silently create a second copy when editing.

### 14.1 Delete

Delete must show confirmation:

```text
Delete this fact?

This will remove it from the generated runtime knowledge after you click Generate JSON.
```

For safety, deletion can be staged until Generate is pressed.

---

## 15. Optional Draft State

The UI may maintain unsaved edits in memory.

Recommended behavior:

- closing the window with unsaved changes prompts:
  - Discard
  - Cancel
  - Generate JSON
- normal app quit should not silently write partially edited facts.

This is optional for the first MVP if implementation time is constrained.

---

## 16. Existing Fact Safety Boundaries

The migration and compiler must preserve all currently validated facts and boundaries, especially:

### Systems

- no hands-on SAP;
- no Oracle ERP;
- no Dynamics;
- no SAP IBP/APO;
- no technical ERP migration/data-load ownership;
- no coding ERP fixes;
- no DBA ownership.

### Planning

- no formal S&OP/IBP ownership;
- do not claim leading/running/coordinating the monthly forecast review;
- Head of Sales confirmed revised demand/forecast;
- no factory/production scheduling ownership;
- do not label Forecast Accuracy as MAPE/WAPE/Bias without a confirmed formula.

### Procurement

- no strategic sourcing/category ownership;
- no formal tender/RFP/RFT leadership;
- no contract award authority;
- AUD10k is PO approval authority, not blanket corrective-expenditure authority.

### WMS

- IFS and Pronto are confirmed hands-on warehouse/WMS environments;
- handheld/scanner use is confirmed;
- receiving, put-away, location, transfers, picking, packing, dispatch, returns, stocktake/reconciliation and serial/inventory traceability are confirmed;
- no WMS administration/configuration/technical implementation/integration-build ownership.

### Technical Ownership

- developers performed technical data load and coded fixes;
- Fred owned business preparation, validation, defect clarification and retesting;
- no DBA or enterprise backend-development ownership.

---

## 17. Proposed File Structure

New files:

```text
StealthApp/Sources/Stealth/Knowledge/
    EditableMatrixDocument.swift
    MatrixCompiler.swift
    MatrixPersistence.swift
    MatrixStore.swift

StealthApp/Sources/Stealth/KnowledgeManager/
    KnowledgeManagerView.swift
    RuntimeItemSelectorView.swift
    FactEditorView.swift

StealthApp/Tests/StealthTests/
    MatrixCompilerTests.swift
    MatrixPersistenceTests.swift
    MatrixStoreTests.swift
```

Likely modified files:

```text
StealthApp/Sources/Stealth/StealthApp.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeStore.swift
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/project.yml        # only if new source paths require it
README.md
docs/ARCHITECTURE.md
```

Avoid changes to audio and realtime code.

---

## 18. AppDelegate Window Wiring

Add:

```swift
private var knowledgeManagerWindow: NSWindow?
```

Add:

```swift
func openKnowledgeManager()
```

Use one reusable window, similar to Settings and History.

Pseudo-flow:

```swift
func openKnowledgeManager() {
    if let knowledgeManagerWindow {
        knowledgeManagerWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return
    }

    let hosting = NSHostingController(
        rootView: KnowledgeManagerView(...)
    )

    let window = NSWindow(contentViewController: hosting)
    window.title = "InterviewAssist — Knowledge Manager"
    window.styleMask = [.titled, .closable, .resizable]
    window.isReleasedWhenClosed = false
    window.setContentSize(NSSize(width: 860, height: 600))
    ...
}
```

---

## 19. MatrixStore Responsibilities

Suggested `@MainActor` observable store:

```swift
@MainActor
final class MatrixStore: ObservableObject {
    @Published private(set) var matrix: EditableMatrixDocument
    @Published var selectedFactID: UUID?
    @Published var statusMessage: String
    @Published var lastError: String?

    func addFact()
    func updateFact(...)
    func stageDelete(...)
    func generate() throws
    func reloadFromDisk()
}
```

`MatrixStore` must not own audio, realtime, hotkeys, or transcript state.

---

## 20. Generate Action Contract

When the user presses **Generate JSON**, the implementation must:

1. validate the currently edited fact;
2. apply editor changes to MatrixStore;
3. compile the **entire** Matrix, not just the current fact;
4. validate generated KnowledgeDocument;
5. persist `matrix.json`;
6. persist `knowledge.json`;
7. hot reload runtime knowledge;
8. publish success status.

Do not patch arrays in the old runtime JSON in place.

Full deterministic regeneration is safer.

---

## 21. Duplicate Handling

Duplicate definition for MVP:

```text
same normalized text
+ same payload kind
+ overlapping same runtime item
```

If a duplicate would be created:

- block Generate;
- highlight the conflicting fact;
- show its existing runtime item mapping.

Do not silently deduplicate a user's new fact because the user may be correcting wording.

---

## 22. Import / Export

Not required for the first implementation, but the storage design must make it easy later.

Future buttons may include:

- Export Matrix…
- Import Matrix…
- Backup Matrix…

MVP priority is correct local editing and generation.

---

## 23. No AI Generation in the Knowledge Manager

The word "Generate" means **generate deterministic JSON**, not generate facts.

Do not call OpenAI when:

- saving facts;
- classifying payload type;
- choosing runtime items;
- compiling JSON.

The user explicitly controls all factual wording and item mappings.

This prevents accidental hallucination or ownership inflation.

---

## 24. Tests

### 24.1 Matrix Compiler

Required tests:

- one evidence fact -> one item;
- one evidence fact -> multiple selected items;
- boundary fact -> multiple boundary items;
- outcome mapping;
- bridge mapping;
- stable runtime item ordering;
- stable fact ordering;
- empty fact rejected;
- no selected item rejected;
- unknown runtime item rejected;
- duplicate runtime item ID rejected;
- duplicate payload rejected;
- disabled fact omitted.

### 24.2 Bootstrap Migration

Required tests:

- bundled knowledge converts to EditableMatrixDocument;
- identical text + kind across multiple items merges to one MatrixFact with multiple item IDs;
- compile(bootstrap(bundle)) reproduces equivalent KnowledgeDocument;
- high-risk boundary texts survive migration.

### 24.3 Persistence

Required tests:

- writes under Application Support abstraction/test temp directory;
- atomic write success;
- failed write keeps previous knowledge;
- malformed local JSON falls back to bundle;
- user Matrix survives app restart.

### 24.4 Hot Reload

Required tests:

- add fact;
- Generate JSON;
- KnowledgeStore reload;
- retriever sees new fact without app restart.

### 24.5 Existing Regression Suite

All current regression tests must remain green, including:

- ERP/SAP;
- supplier delay;
- serial-number defect;
- production scheduling boundary;
- WMS boundary;
- tender/RFP boundary;
- S&OP/IBP boundary;
- MAPE/WAPE/Bias boundary;
- consumed-through question handling.

---

## 25. Runtime Diagnostics

Add concise logs only:

```text
MATRIX bootstrapped facts=...
MATRIX loaded facts=...
MATRIX generated items=... facts=... duration_ms=...
MATRIX generation_failed reason="..."
KNOWLEDGE reloaded source=local items=...
```

Do not add per-keystroke or verbose editor logs.

---

## 26. Implementation Phases

### Phase A — Model + Compiler

Implement:

- KnowledgePayloadKind
- MatrixRuntimeItem
- MatrixFact
- EditableMatrixDocument
- MatrixCompiler
- unit tests

No UI yet.

### Phase B — Bootstrap + Persistence

Implement:

- convert current bundled knowledge into editable Matrix;
- Application Support paths;
- atomic persistence;
- runtime local-file load precedence;
- tests.

### Phase C — Knowledge Manager UI

Implement:

- menu item;
- reusable window;
- fact list;
- fact editor;
- payload type selector;
- runtime item checkbox selector;
- search;
- Generate JSON action;
- success/error state.

### Phase D — Hot Reload

Implement:

- KnowledgeStore reload;
- rebuild indexes;
- next reply uses updated data;
- integration tests.

### Phase E — Full Regression / Freeze

Run:

- all Swift tests;
- Debug build;
- Release build;
- live app launch;
- one manual Add Fact -> multi-select -> Generate JSON test;
- one manual interview question proving new fact is retrievable.

Then freeze core interview runtime again.

---

## 27. Acceptance Criteria

The feature is complete only when all of the following are true:

1. Menu shows **Knowledge Manager…**.
2. Clicking it opens a reusable window.
3. User can add a fact without touching source code.
4. User can choose Evidence / Boundary / Outcome / Bridge.
5. User can select exactly one runtime item.
6. User can select multiple runtime items.
7. Runtime item search works.
8. Generate JSON is disabled for invalid input.
9. Clicking Generate writes persistent Matrix source.
10. Clicking Generate writes persistent runtime knowledge JSON.
11. Generation is deterministic.
12. Invalid generation never destroys the previous valid runtime file.
13. KnowledgeStore hot reloads.
14. Newly entered fact is retrievable without app restart.
15. Existing hard boundaries remain present.
16. Existing interview-answer runtime tests remain green.
17. Audio/VAD/Realtime behavior is unchanged.
18. App remains signed and launchable.
19. User-visible app name is InterviewAssist.
20. The feature works without Terminal or Xcode.

---

## 28. Wednesday Interview Workflow

For a new confirmed Sydney Trains interview fact, the intended workflow is simply:

```text
InterviewAssist
  -> Knowledge Manager…
  -> Add Fact
  -> enter exact verified fact
  -> choose Evidence / Boundary / Outcome / Bridge
  -> select one or more runtime items
  -> Generate JSON
  -> done
```

The next interview answer uses the updated runtime Matrix immediately.

No repository edit is required for normal interview preparation.
