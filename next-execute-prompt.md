# Next Execute Prompt — Knowledge Manager Runtime Item Editing + Layout Hardening

## Objective

Implement the next focused InterviewAssist Knowledge Manager upgrade on the current main branch.

This task has two required deliverables:

1. Add first-class Knowledge Manager support for:
   - Add Runtime Item
   - Edit Runtime Item Metadata
2. Fix the current Verified Facts editor layout bug where the bottom Delete and Generate JSON buttons are partially clipped/hidden by the bottom of the window/status area.

This is an implementation task, not a design-only task. Inspect the current source, implement the feature, add/adjust tests, run the offline regression/build gate, update relevant docs, commit, and push main.

Use the existing Matrix architecture. Do not create a second metadata store, do not hand-edit generated knowledge.json, and do not introduce an LLM into Knowledge Manager.

---

## 1. Current context and motivating use case

The current Knowledge Manager can edit verified facts and map them to existing runtime items, but it cannot create or edit runtime-item metadata.

That limitation now blocks a legitimate verified behavioural-story workflow. We need to be able to create a runtime item like this entirely through the UI:

ID: behavioural.wa-customer-transfer
Title: Urgent WA Customer Interstate Stock Transfer
Category: behavioural
Question Types:
- behavioural
- personalExperience
Topics:
- urgent customer requirement
- customer service
- stock shortage
- interstate stock transfer
- material availability
- warehouse coordination
- inventory
- service support
Aliases:
- urgent customer request
- urgent customer need
- customer requirement
- customer service example
- no stock available
- interstate transfer
- stock transfer
- urgent material request
Priority: 60

This is only the motivating example. Do NOT seed this personal item or its facts into bundled project knowledge. The feature must enable Fred to create it later in the local Matrix UI.

The current Knowledge Manager screenshot also shows the Verified Facts right pane pushing its action row below the visible content area. At the current window size, only the upper halves of Delete and Generate JSON are visible. Fix this robustly. Do not merely increase default window height.

---

## 2. Read and inspect before editing

Read current versions of:

docs/MATRIX_GENERATOR_DESIGN.md
docs/ARCHITECTURE.md
docs/INTERVIEW_PROFILE_DESIGN.md
docs/UNVERIFIED_REFERENCE_DESIGN.md
docs/UNVERIFIED_REFERENCE_IMPLEMENTATION_PLAN.md
docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md
README.md

Inspect at minimum:

StealthApp/Sources/Stealth/Knowledge/EditableMatrixDocument.swift
StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift
StealthApp/Sources/Stealth/Knowledge/MatrixCompiler.swift
StealthApp/Sources/Stealth/Knowledge/MatrixPersistence.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeStore.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift

StealthApp/Sources/Stealth/KnowledgeManager/KnowledgeManagerView.swift
StealthApp/Sources/Stealth/KnowledgeManager/FactEditorView.swift
StealthApp/Sources/Stealth/KnowledgeManager/RuntimeItemSelectorView.swift

StealthApp/Sources/Stealth/Reference/ReferencePromotionService.swift

StealthApp/Sources/Stealth/InterviewProfile/InterviewProfile.swift
StealthApp/Sources/Stealth/InterviewProfile/InterviewProfileStore.swift
StealthApp/Sources/Stealth/InterviewProfile/ProfileItemSelectorView.swift

Inspect relevant existing tests before adding new tests. Reuse current helpers and patterns.

The current model already supports runtime metadata through MatrixRuntimeItem:

- id: String
- title: String
- category: String
- questionTypes: [QuestionType]
- topics: [String]
- aliases: [String]
- priority: Int

Facts remain separate MatrixFact values and reference runtime-item IDs.

The editable source of truth remains:

~/Library/Application Support/InterviewAssist/Knowledge/matrix.json

Compiled runtime knowledge remains:

~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json

Do not change this architecture.

---

## 3. Non-negotiable invariants

Preserve all of the following:

1. Matrix is the editable truth. Runtime JSON is deterministically compiled from Matrix.
2. No LLM/network call is used to create, classify, rewrite, infer, or select runtime metadata.
3. Existing runtime-item IDs remain stable.
4. Editing metadata for an existing item must not rewrite facts or change fact ordering.
5. Adding/editing an item must use the existing compile -> prevalidate -> atomic persist -> KnowledgeStore hot-reload path.
6. On validation/compile/persistence/reload failure, currently active runtime knowledge remains unchanged.
7. User drafts remain available after a failed operation.
8. Existing Reference verification/promotion semantics remain intact.
9. Existing Interview Profiles continue to store/reference item IDs; metadata edits must not break profile selections.
10. Existing Retriever/Router/PromptBuilder scoring and truth-boundary behavior must not be redesigned in this task.
11. Do not touch real user Application Support data in tests.
12. Do not change run.sh, signing, bundle ID, target/module compatibility names, audio/transcription code, Realtime behavior, QuestionAssembler, or QuestionRouter.
13. Runtime-item deletion is out of scope for this task.
14. Runtime-item rename is out of scope for this task.

---

# Part A — Runtime Item Manager

## 4. Add Runtime Items section to Knowledge Manager

Extend top segmented navigation from:

Verified Facts | References (N)

to:

Verified Facts | Runtime Items | References (N)

Recommended enum:

KnowledgeManagerSection:
- verifiedFacts
- runtimeItems
- references

Keep References count semantics unchanged.

Do not create another top-level application or unrelated window.

---

## 5. Runtime Items section UI

Use a native macOS two-pane layout consistent with Verified Facts.

### 5.1 Left pane

Required:

- Search runtime items...
- + Add Runtime Item
- list of runtime items

Search must match:
- ID
- title
- category
- topics
- aliases

Each row must show at least:
- ID in monospaced text
- title
- category

A compact question-type summary is optional if visually clean.

Selecting a row loads that item's metadata into the editor.

+ Add Runtime Item starts a clean new-item draft.

### 5.2 Right pane

Expose every current MatrixRuntimeItem metadata field:

- ID
- Title
- Category
- Question Types
- Topics
- Aliases
- Priority

Use standard SwiftUI/AppKit controls. Keep the editor usable at the Knowledge Manager minimum supported window size.

---

## 6. ID semantics

### Existing item

For an existing runtime item:
- show ID
- make it read-only
- do not implement rename

Reason: IDs are referenced by facts, Interview Profiles, Reference promotion linkage, diagnostics, and retrieval tests.

### New item

The ID is editable only before first successful creation.

Validation rules for newly created IDs:
- trim surrounding whitespace for validation
- non-empty
- maximum 200 characters
- lowercase only
- no whitespace
- allowed characters: a-z, 0-9, dot, underscore, hyphen
- first character must be alphanumeric
- must not collide with another Matrix runtime item
- must not collide with the active KnowledgeStore
- never silently rewrite the entered ID

Conceptual regex:

^[a-z0-9][a-z0-9._-]{0,199}$

Show a clear user-facing validation error.

Do not apply a migration/rename rule to existing IDs.

---

## 7. Metadata editor behavior

### Title
Required after trimming.

### Category
Required after trimming.
Use a normal text field; categories are open-ended.

### Question Types
Allow multi-selection using the existing exact QuestionType enum and deterministic enum order:

- personalExperience
- behavioural
- gapBridge
- hypothetical
- scenario
- openEnded
- factualBackground

Require at least one question type for a newly created runtime item.

For existing items, preserve exact stored values unless edited.

### Topics
Use a multiline editor with guidance such as "One topic per line".

On save:
- trim each line
- ignore empty lines
- preserve user order
- reject duplicates after TextNormalizer normalization
- do not rewrite or semantically expand text
- do not automatically split phrases into generic high-weight words
- no AI

Topics may be empty because the existing schema permits empty arrays. Do not introduce a global schema rule that makes previously valid items invalid.

### Aliases
Use a multiline editor with "One alias per line".

On save:
- trim
- remove empty lines
- preserve order
- reject normalized duplicates
- allow empty array
- no AI

### Priority
Use an integer control, e.g. TextField plus Stepper.

Allowed range:
0...100

Default for a new manually-created runtime item:
50

Do not alter existing priorities automatically.

---

## 8. MatrixStore integration

Do not place persistence logic directly in SwiftUI.

Extend MatrixStore or introduce a very small focused runtime-item draft type owned by MatrixStore.

A reasonable shape is:

- selectedRuntimeItemID
- runtimeDraftID
- runtimeDraftTitle
- runtimeDraftCategory
- runtimeDraftQuestionTypes
- runtimeDraftTopicsText or structured topics draft
- runtimeDraftAliasesText or structured aliases draft
- runtimeDraftPriority

Exact names may differ.

Required operations:
- addRuntimeItem()
- selectRuntimeItem(_ id: String)
- reset/discard runtime draft
- saveRuntimeItemAndGenerate() or equivalent

### Existing-item edit

When an existing runtime item is selected:
- load metadata into draft
- ID is immutable
- allow other metadata edits
- Generate replaces only metadata for that ID
- facts are untouched
- fact itemIDs are untouched
- fact ordering is untouched
- runtime-item ordering is preserved

### New item

When Add Runtime Item is selected:
- clear selection
- reset draft
- default priority 50
- allow ID editing
- validate
- append to matrix.runtimeItems only on successful commit
- preserve prior item ordering; append new item deterministically

An item with zero facts is allowed by the current runtime schema. After hot reload it should appear in selectors, enabling Fred to map facts to it next.

---

## 9. Dirty-state and Reference-promotion safety

The current MatrixStore has fact-editor cleanliness semantics used by Reference promotion.

Extend cleanliness so unsaved runtime-item metadata edits count as dirty.

Requirements:
- isEditorClean must be false if the runtime-item editor has unsaved changes
- Reference verification/promotion must remain blocked while either the fact editor OR runtime-item editor contains unsaved changes
- runtime-item editing must not accidentally save an unrelated unsaved fact draft
- fact generation must not accidentally save an unrelated runtime-item draft
- switching Knowledge Manager sections must not silently discard a dirty draft

Choose one clear UX for navigating away with dirty runtime-item edits:
- preserve the draft while switching sections, OR
- present an explicit discard confirmation

Do not silently discard.

Keep existing ReferencePromotionService truth guarantees.

---

## 10. Atomic generate/persist/hot reload

Reuse current MatrixCompiler, MatrixPersistence, and KnowledgeStore prepared reload flow.

For runtime item creation/editing, candidate flow must be:

1. validate runtime draft
2. build candidate EditableMatrixDocument in memory
3. MatrixCompiler.compile(candidate)
4. KnowledgeStore prevalidation / prepare reload
5. atomic persistence of matrix.json and knowledge.json
6. apply prepared reload
7. update MatrixStore.matrix and clear dirty state
8. update status message

If any step fails:
- active knowledge remains unchanged
- persisted Matrix/runtime knowledge remains unchanged
- runtime draft remains available
- selected runtime item remains sensible
- show a useful error

Do not patch generated knowledge.json directly.

---

## 11. Compiler validation

Do not redesign compiler semantics.

Add only validation necessary for runtime-item metadata correctness if it is not already enforced elsewhere.

At minimum ensure compile or prevalidation rejects:
- duplicate runtime item IDs
- fact references to unknown item IDs

For user-entered new-item ID syntax, title/category/question-type requirements, topic/alias duplicate checks, and priority range, validation can live in MatrixStore/editor validation if that avoids changing existing persisted schema compatibility.

Do not add a global validation rule that breaks already valid bundled/local Matrix data unnecessarily.

---

## 12. Runtime Item selector integration

The existing Verified Facts RuntimeItemSelectorView already reads store.runtimeItems.

After successful runtime-item creation and hot reload:
- new item must appear immediately in Verified Facts Runtime Items selection
- no app restart
- no rebuild
- search must find it by ID/title/category/topics/aliases

After metadata edit:
- selector must immediately show updated title/category
- its stable ID and existing fact bindings remain intact

---

## 13. Interview Profile integration

Interview Profile selectors and stored selections are ID-based.

Requirements:
- metadata edit of an existing item keeps existing Focus/Support profile selections valid
- new items become available to profile item selection via existing data flow if that selector reads current knowledge/matrix items
- stale-ID handling remains unchanged
- do not redesign profile retrieval boosts
- do not auto-add a new item to any profile

If current profile selector takes a snapshot that does not refresh after Matrix hot reload, fix only that focused data-refresh issue. Do not redesign profile architecture.

Add a regression test if a production fix is required.

---

## 14. Reference promotion integration

Reference verification already creates a new MatrixRuntimeItem through MatrixStore.promoteReference.

Preserve that path.

Manual Add Runtime Item must:
- use the same Matrix as promoted references
- reject ID collision with verified-reference IDs or any other existing item
- not alter ReferenceStore
- not create/update a Reference record
- not weaken confirmation rules

Reference promotion after this feature must still work and existing tests must remain green.

---

# Part B — Knowledge Manager Layout Fix

## 15. Reproduce the bug

Current Verified Facts right pane structure is effectively:

- Fact TextEditor
- Type picker
- Runtime Item selector
- error
- action HStack with Delete and Generate JSON

At the current window height the runtime selector/content consumes available vertical space and the bottom action row is clipped behind/below the visible region and status bar.

Do not fix this by raising only the window minHeight.

---

## 16. Required layout behavior

At Knowledge Manager minimum window size:
- full Delete button visible
- full Generate JSON button visible
- full status row visible
- buttons clickable
- no overlap with status bar
- content above can scroll as needed
- split panes remain resizable
- Runtime Item selector itself remains scrollable
- no excessive empty space at larger window sizes

Recommended solution:

1. Pin the editor action row outside the scrollable/flexible form content.
2. Put vertically expandable editor content in a ScrollView or otherwise constrain it.
3. Give RuntimeItemSelectorView a bounded/flexible height rather than allowing it to push the footer offscreen.
4. Prefer an explicit fixed footer/status layout over relying on overlapping safeAreaInset behavior if that is the cause.

A good conceptual structure is:

Verified Facts section:
- HSplitView with left fact list and right FactEditorView, maxHeight infinity
- fixed status row below HSplitView

FactEditorView:
- scrollable/flexible editor content
- Divider
- fixed bottom action row: Delete ... Spacer ... Generate JSON

The exact implementation may differ, but the invariant is that the action row stays fully visible.

Do not regress keyboard shortcut Command-Return for Generate JSON.

---

## 17. Runtime Items editor layout

Apply the same layout discipline to the new Runtime Items section:
- scrollable metadata form if necessary
- fixed visible Generate JSON/Save action row
- validation errors visible
- controls remain usable at minimum window size

Do not create another clipping bug.

---

# Part C — Tests

## 18. Required MatrixStore/runtime-item tests

Add focused tests for at least:

1. addRuntimeItem resets to a clean new draft
2. selecting existing item loads exact metadata
3. existing item ID is not changed during metadata edit
4. valid new item is appended
5. duplicate ID is rejected
6. invalid ID syntax rejected
7. missing title rejected
8. missing category rejected
9. no question types on new item rejected
10. priority below 0 rejected
11. priority above 100 rejected
12. duplicate normalized topics rejected
13. duplicate normalized aliases rejected
14. failed validation leaves Matrix unchanged
15. failed compiler/prevalidation leaves Matrix and active KnowledgeStore unchanged
16. failed persistence leaves active knowledge unchanged
17. successful creation persists and hot reloads
18. successful metadata edit persists and hot reloads
19. metadata edit leaves all facts unchanged
20. metadata edit leaves fact itemIDs unchanged
21. metadata edit preserves runtime-item ordering
22. new item appears in runtimeItems after success
23. dirty runtime metadata makes isEditorClean false
24. clean selected item makes runtime editor clean
25. dirty runtime editor blocks Reference promotion using existing cleanliness guard
26. fact edit and runtime-item edit do not accidentally commit each other

Use temp persistence locations. Never modify real Application Support in tests.

---

## 19. Compiler/persistence regression tests

Preserve and/or add tests proving:
- duplicate runtime item IDs rejected
- unknown fact target rejected
- a runtime item with zero facts compiles if otherwise valid
- item metadata round-trips through Matrix persistence
- generated KnowledgeItem metadata exactly matches MatrixRuntimeItem metadata
- bootstrap/compile equivalence remains valid for existing bundled knowledge
- atomic persistence behavior remains intact

Do not duplicate existing coverage unnecessarily.

---

## 20. Profile/reference regression tests

Run all existing tests.

If needed, add focused regression proving:
- a profile storing an existing item ID remains valid after title/topics/aliases/priority edit
- promoted verified-reference item creation still works after manual runtime-item UI/store additions

Do not weaken or remove existing Reference promotion tests.

---

## 21. UI logic/layout tests

Do not introduce a large UI-testing framework only for this feature.

Where practical, extract small pure helpers/state suitable for unit testing:
- runtime item filtering
- line-list parsing/duplicate validation
- editor dirty-state calculation

For the clipping bug, perform a manual/native validation after build at the minimum Knowledge Manager size and report it.

Required manual UI checks:
- Verified Facts at min size: Delete fully visible
- Verified Facts at min size: Generate JSON fully visible
- status line fully visible
- selector scrolls
- Fact text editor usable
- Runtime Items section at min size usable
- add/select/edit flow usable
- References section still opens

If Accessibility scripting is already available and easy, it may be used, but do not add test-only production hooks.

---

# Part D — Retrieval guardrail

## 22. Do not hard-code the motivating WA story

This task exists partly because Fred needs to represent a verified customer-service behavioural story as its own runtime item.

Do NOT solve that by:
- hard-coding customer-service routing
- modifying QuestionRouter for "urgent customer"
- modifying KnowledgeRetriever weights
- suppressing Stocktake P0
- adding personal WA facts to bundled project resources
- auto-creating that user item in migration

The correct output of this task is the general-purpose runtime-item editor.

After Fred creates such an item locally, the existing deterministic retrieval system should be able to use its metadata and facts.

Any retrieval change is out of scope unless an existing regression test exposes an unrelated real bug.

---

# Part E — Documentation

## 23. Update docs

Update docs only to reflect implemented behavior.

At minimum:
- docs/ARCHITECTURE.md
- docs/MATRIX_GENERATOR_DESIGN.md
- README.md if its Knowledge Manager feature summary should now mention runtime-item metadata management

Document:
- Runtime Items section
- manual add/edit metadata support
- existing IDs immutable in UI
- no runtime-item deletion in this phase
- deterministic local Matrix compile/persist/hot reload
- no AI involved

Do not rewrite unrelated historical design sections.

---

# Part F — Git and validation

## 24. Baseline

Before editing record:

git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -5 --oneline

Confirm no unexpected dirty files.

If local main is behind origin/main, fast-forward before editing.
Do not discard unrelated user work.

---

## 25. Offline test/build gate

From StealthApp run the full existing Debug suite with a clean explicit derived-data path. Use the project's current canonical test command if docs/scripts specify one. Otherwise:

rm -rf /tmp/InterviewAssist-runtime-item-tests
rm -rf /tmp/InterviewAssist-runtime-item-tests.xcresult

xcodegen generate

xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -destination 'platform=macOS'   -configuration Debug   -derivedDataPath /tmp/InterviewAssist-runtime-item-tests   -resultBundlePath /tmp/InterviewAssist-runtime-item-tests.xcresult   CODE_SIGNING_ALLOWED=NO   test

Record:
- command
- exit status
- executed test count if available
- failures/skips
- result bundle path

Then run a Release build:

rm -rf /tmp/InterviewAssist-runtime-item-release

xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -configuration Release   -derivedDataPath /tmp/InterviewAssist-runtime-item-release   CODE_SIGNING_ALLOWED=NO   build

Do not claim PASS unless commands actually succeed.

---

## 26. Manual validation

Build/install using the normal existing project workflow only after tests pass if practical.

Open Knowledge Manager and validate:

### Verified Facts
- minimum supported size
- bottom buttons fully visible
- status fully visible
- select a fact
- scroll runtime items
- no clipping

### Runtime Items
Use synthetic/non-personal test data if you need to exercise the installed app; do not leave junk in Fred's real Matrix.

Validate:
- Add Runtime Item
- ID validation
- question-type multi-select
- multiline topics/aliases
- priority
- Generate JSON
- new item appears in Verified Facts item selector without restart
- edit title/metadata
- Generate JSON
- same ID retained
- selector reflects updated metadata

If exercising Fred's real Application Support cannot be done without altering it, skip destructive manual creation and report that limitation. Unit/temp-store coverage must still be complete.

---

## 27. Diff review

Before commit:

git diff --check
git status --short
git diff --stat
git diff

Inspect for:
- accidental generated files
- Application Support data
- API keys
- transcripts/references
- DerivedData
- xcresult
- unrelated changes

---

## 28. Commit and push

Use focused commits. One commit is acceptable if coherent, for example:

Add runtime item editing to Knowledge Manager

If the layout fix is clearly separable, two focused commits are also acceptable:
- Add runtime item editing to Knowledge Manager
- Keep Knowledge Manager actions visible

Push main.

Verify:

git rev-parse HEAD
git rev-parse origin/main
git status --short

Expected final worktree: clean.

---

# Acceptance Criteria

The task is complete only if all are true:

1. Knowledge Manager shows Verified Facts | Runtime Items | References (N).
2. User can add a runtime item without Terminal editing.
3. User can edit title/category/questionTypes/topics/aliases/priority of an existing runtime item.
4. Existing runtime item ID is read-only.
5. New ID validation is strict and collision-safe.
6. Runtime-item delete is not added.
7. Runtime-item rename is not added.
8. Save/generate uses existing Matrix compiler/persistence/hot-reload guarantees.
9. Metadata edit does not change facts or fact mappings.
10. New item appears in Verified Facts mapping UI after successful hot reload.
11. Profile ID semantics remain intact.
12. Reference promotion still passes.
13. Dirty runtime-item drafts participate in Matrix cleanliness/reference blocking.
14. No AI/network calls added to Knowledge Manager.
15. No Retriever/Router hard-coding for the WA story.
16. At minimum window size Delete is fully visible.
17. At minimum window size Generate JSON is fully visible.
18. Status row is fully visible and non-overlapping.
19. Runtime Items editor itself has no bottom clipping.
20. Full Debug tests pass.
21. Release build passes.
22. git diff --check passes.
23. main is pushed.
24. HEAD equals origin/main.
25. worktree is clean.

---

# Completion Report

Report concisely but completely:

1. starting HEAD
2. final HEAD
3. commits created
4. files changed/created
5. Runtime Items navigation/UI implementation
6. add-item behavior
7. edit-item behavior
8. ID validation rules implemented
9. question-type/topics/aliases/priority behavior
10. MatrixStore dirty-state changes
11. atomic compile/persist/hot-reload behavior
12. Interview Profile compatibility
13. Reference promotion compatibility
14. exact layout-clipping root cause found
15. exact layout fix
16. minimum-size manual UI result
17. tests added/changed
18. full Debug test command/result/test count
19. Release build command/result
20. git diff --check
21. HEAD/origin-main
22. worktree status
23. residual risks or intentionally deferred items

Stop after this task. Do not begin retrieval tuning or create Fred's WA behavioural runtime item automatically.
