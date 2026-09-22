# Next Execute Prompt — Interview Pack Phase 4: Active Interview UI

Baseline: latest clean `origin/main`.

Owner update: manual smoke testing (§21) is deferred by explicit user instruction.
Complete the Phase 4 corrections and automated gates, then commit and push to `main`.
Record manual smoke as **NOT EXECUTED — deferred by owner**; do not claim live/UI
acceptance. This overrides the manual-smoke prerequisite in §25 only.

Phase 3 / Phase 3.1 Pack-First runtime is accepted. Do not redesign its retrieval, grounding, fallback, boundary, or AI-reference behavior.

The real product workflow is intentionally simple:

```text
before interview
-> open Active Interview
-> import/select one Markdown interview pack
-> confirm Ready
-> Start Listening
-> keep the same pack for the entire interview
-> Stop
```

This phase builds the user-facing **Active Interview** experience around the existing `InterviewPackStore`.

Work directly on `main`.
Do not create a branch.

Do not delete legacy Interview Profile production code/tests in this phase.

---

## 1. Read first

Read and understand before editing:

- `docs/INTERVIEW_PACK_DESIGN.md`
- `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`
- `docs/ARCHITECTURE.md`
- `docs/README.md`
- `StealthApp/Sources/Stealth/StealthApp.swift`
- `InterviewPackStore.swift`
- `InterviewPackPersistence.swift`
- current Interview Pack models/parser
- current `AppCoordinator.swift`
- current `InterviewProfileManagerView.swift`
- existing UI/window conventions and relevant tests

Current menu-bar UI still exposes the legacy Interview Profile model as:

```text
Active Interview: <profile>
Interview Profiles…
```

Phase 4 replaces that **primary user workflow** with Interview Packs.

---

## 2. Product goal

The user should prepare the interview in ChatGPT, receive one FINAL Markdown pack, then use InterviewAssist like this:

```text
Active Interview…
-> Import Markdown
-> choose .md
-> Ready
-> Start Listening
```

The user should not need to configure:

- JD analysis;
- Focus items;
- Support items;
- Matrix mappings;
- question routing;
- story selection;
- internal pack IDs;
- retrieval scores.

The Markdown is the interview configuration.

---

## 3. New Active Interview window

Create a native SwiftUI window for:

```text
InterviewAssist — Active Interview
```

Follow the existing app's visual conventions. Keep it compact and functional rather than building a document-management application.

Recommended information hierarchy:

```text
Active Interview

Sydney Trains
Warehouse Manager TFLE

Sydney_Trains_TFLE_InterviewAssist_FINAL.md

● Ready

Questions            16
Broad Questions        5
Follow-ups             42

[ Import / Replace Markdown ]

--------------------------------

Recent Interview Packs

Sydney Trains — Warehouse Manager TFLE
Komatsu — Purchase Officer
Stryker — Scheduler

--------------------------------

[ Deactivate ]
```

Exact visual styling is an implementation choice.

### Active summary must show

At minimum:

- Company;
- Role title;
- source Markdown filename;
- readiness/status;
- count of `Questions`;
- count of `Broad Questions`;
- total follow-up count across Q/B parents.

Optional if useful and visually compact:

- imported date/time;
- STAR count;
- warning count;
- Legacy Format indicator.

Do not expose in normal UI:

- UUID;
- source fingerprint;
- internal Q/B IDs;
- retrieval scores;
- Matrix IDs;
- parser schema internals.

---

## 4. User-facing status

Use clear human-facing states.

At minimum:

```text
No Active Interview
Ready
Ready — Legacy Format
Import Failed
```

A valid normative two-section pack displays:

```text
Ready
```

A valid older FINAL Markdown imported through legacy compatibility may display:

```text
Ready — Legacy Format
```

Do not reject an otherwise valid legacy pack merely because it predates the new authoring template.

Do not call a legacy pack normative/two-section when it is not.

Warnings are nonfatal.

A valid pack with warnings may show something compact such as:

```text
Ready
2 warnings
```

with optional expandable details.

---

## 5. Import Markdown

Provide one obvious action:

```text
Import Markdown
```

when no pack is active, and:

```text
Replace Markdown
```

or:

```text
Import / Replace Markdown
```

when an interview is already active.

Use native macOS file selection.

Accept supported Markdown file types, primarily:

```text
.md
.markdown
```

Use the existing parser/store. Do not build a second parsing/import path.

### Successful new import

On success:

1. call the existing `InterviewPackStore.importMarkdown(url:)`;
2. obtain the newly imported pack deterministically;
3. activate that pack;
4. update the window immediately;
5. surface nonfatal warnings unobtrusively.

The normal happy path should require no wizard:

```text
Import
-> choose FINAL.md
-> Ready
```

### Import failure

If parsing fails:

- do not activate the invalid pack;
- do not alter the current valid active pack;
- present a concise error summary;
- preserve the user's current Active Interview.

Example:

```text
Could not import interview pack

• Q04 is missing Possible phrasings.
• B02 is missing Answer.
```

Do not expose stack traces/raw Swift errors.

---

## 6. Replace behavior

When there is an active pack and the user chooses a different Markdown:

```text
old active pack
-> import new valid pack
-> new pack becomes active
```

The previous pack remains persisted in Recent Interview Packs.

If the new import is invalid:

```text
old active pack remains active
```

Do not delete/overwrite the old active pack as part of a failed replacement.

Prefer importing as a new pack for a different interview.

Use `InterviewPackStore.replace(packID:with:)` only for an explicit “replace this same stored pack/source” UX if that distinction is genuinely useful. Do not make ordinary import unnecessarily destructive.

---

## 7. Recent Interview Packs

Show a compact recent list backed by:

```swift
InterviewPackStore.recentPacks()
```

Display approximately the most recent 5–10 packs.

Each row should identify the pack with human-readable fields:

- Company;
- Role;
- source filename;
- status/legacy indicator if useful.

Selecting a recent pack should allow activation.

Reasonable row actions:

- Activate;
- Delete.

Do not build folders, tagging, version history, duplicate management, cloud sync, or a pack editor.

### Delete behavior

Deleting a non-active pack removes it from Interview Pack persistence.

Deleting the active pack is allowed only while the interview is stopped.

If deleting the active pack:

```text
deactivate
-> delete
-> No Active Interview
```

Use a normal confirmation for destructive deletion.

---

## 8. Lock pack-changing actions while listening

One pack is fixed for one interview.

When:

```swift
coordinator.isRunning == true
```

disable:

- Import / Replace;
- Activate another pack;
- Deactivate;
- Delete the active pack.

Show a concise explanation where useful:

```text
Stop the interview before changing the Active Interview.
```

Do not add runtime pack hot-swapping, lifecycle observers, revisions, or streaming pack-switch logic.

---

## 9. Deactivate

When not listening, allow:

```text
Deactivate
```

This clears only the active selection:

```text
Active Interview -> None
```

It does not delete the pack.

The pack remains available under Recent Interview Packs.

---

## 10. Menu-bar integration

Replace the current legacy menu-bar section:

```text
Active Interview: <Interview Profile>
Interview Profiles…
```

with a Pack-first entry.

Recommended shape:

```text
Active Interview: Sydney Trains — Warehouse Manager TFLE
Active Interview…
```

When none is active:

```text
Active Interview: None
Active Interview…
```

The exact title may be truncated if needed.

The menu-bar Active Interview state must be backed by:

```text
coordinator.interviewPackStore
```

not `InterviewProfileStore`.

Do not add a large nested menu containing every Q/B question.

### While running

The menu may continue showing the active pack name/status, but it must not offer live pack switching.

---

## 11. Legacy Interview Profiles leave the primary workflow

Do not delete these production components yet:

- `InterviewProfile`;
- `InterviewProfileStore`;
- `InterviewProfileManagerView`;
- `InterviewProfileEditorView`;
- `JDProfileAnalyzer`;
- their persistence;
- their tests.

They remain migration/legacy code until the later retirement phase.

However:

- they must no longer be labelled or presented as the normal **Active Interview** workflow;
- remove the current Interview Profile selector from the main menu;
- remove `Interview Profiles…` from the primary menu path.

If access is still useful during migration, place it under a clearly secondary location such as:

```text
Legacy / Advanced
-> Interview Profiles…
```

or leave the window implementation callable only from debug/internal code.

Do not spend time polishing legacy Profile UI.

---

## 12. Important runtime coexistence rule: active Pack must ignore legacy Profile bias

There is one runtime cleanup required for the new UI to be truthful.

Today, after a Pack returns `PACK_MISS`, the legacy Matrix fallback path may still pass:

```swift
profileStore.runtimeSnapshot()
```

into `KnowledgeRetriever`.

A previously active legacy Interview Profile must not silently influence a Pack-driven interview.

Required behavior:

### Active Interview Pack exists

```text
Pack hit
-> prepared Pack path

Pack miss
-> VERIFIED Matrix fallback
-> NO legacy Interview Profile Focus/Support augmentation
```

Use the global VERIFIED Matrix + existing boundaries only.

### No Active Interview Pack

Preserve the existing legacy Interview Profile behavior for backward compatibility.

Preferred implementation:

- when a Pack is active, pass `interviewContext: nil` to the Matrix fallback path;
- do not automatically delete/deactivate the stored legacy profile;
- do not mutate InterviewProfileStore just because a Pack becomes active.

This keeps legacy state intact while preventing it from contaminating the new Pack-first workflow.

Tests must prove:

1. active Pack + PACK_MISS + legacy Profile active -> Profile Focus/Support is not injected;
2. active Pack + PACK_MISS still retrieves relevant global VERIFIED Matrix evidence;
3. no Pack active -> existing Interview Profile fallback behavior remains unchanged.

Do not redesign Matrix retrieval.

---

## 13. Pack counts and summary helpers

Avoid duplicating count logic throughout SwiftUI.

Add small pure helpers/view models if useful.

Definitions:

### Questions

```swift
pack.questions.count
```

### Broad Questions

```swift
pack.broadQuestions.count
```

### Follow-ups

Total:

```text
sum(pack.questions.followUps.count)
+
sum(pack.broadQuestions.followUps.count)
```

STAR-library follow-ups from legacy source compatibility should not be presented as Q/B Follow-ups in the normative Active Interview summary unless the compiled model deliberately migrated them into Q/B parents.

Use one consistent definition and test it.

---

## 14. Legacy-format display

The UI needs a deterministic way to know whether an imported pack is legacy-compatible versus normative two-section.

Prefer using existing parser/pack information if available.

If the current compiled model does not retain this fact cleanly, add the smallest explicit persisted metadata needed, for example:

```swift
sourceFormat: .twoSection / .legacy
```

or equivalent.

If adding persisted model data:

- update Codable/schema compatibility deliberately;
- preserve ability to load current packs or provide a clear migration path;
- add tests.

Do not infer legacy status from arbitrary question counts.

---

## 15. Import diagnostics presentation

Create a small UI representation of parser diagnostics.

Fatal diagnostics:

- prevent import;
- display clearly.

Warnings:

- allow import;
- show compactly.

Do not expose internal parser enum names to the user.

Good:

```text
Q04 is missing Possible phrasings.
```

Avoid:

```text
InterviewPackDiagnostic.Code.missingPossiblePhrasings
```

---

## 16. Window lifecycle

Follow the existing `AppDelegate` window pattern.

Add something equivalent to:

```swift
private var activeInterviewWindow: NSWindow?
func openActiveInterview()
```

Requirements:

- repeated menu clicks bring the existing window to front;
- do not create duplicate windows;
- window is resizable only if useful;
- give it a sensible compact default size;
- closing the window does not deactivate the Pack;
- no Dock icon changes.

Do not migrate the entire application to a new SwiftUI WindowGroup architecture in this phase.

---

## 17. App startup / persistence behavior

Existing `InterviewPackStore` persistence already restores packs and active selection.

Use it.

On application launch:

- if a persisted active pack is valid, menu/window show it as active;
- if persistence cleared an invalid active pack, show No Active Interview;
- surface `InterviewPackStore.loadWarnings` in the Active Interview window, not as blocking startup alerts.

Do not automatically open the Active Interview window at every launch.

---

## 18. Start Listening behavior

Do not require an active Pack to start listening.

Reason: legacy/no-pack mode remains available during migration.

However, when an active Pack exists, Start Listening uses the already accepted Phase 3 Pack-first runtime automatically.

Optional small UX improvement:

When no Pack is active, the Active Interview area may say:

```text
No Active Interview
Replies will use fallback knowledge/runtime behavior.
```

Do not add a blocking confirmation.

---

## 19. No Markdown editor

The Active Interview window is not an authoring environment.

Do not add:

- Markdown editing;
- Q/B editing;
- STAR editing;
- automatic rewriting;
- LLM generation inside the app;
- JD analysis;
- question-generation UI.

ChatGPT generates the Markdown externally; InterviewAssist imports and executes it.

---

## 20. Tests

Add focused tests for state/view-model/store logic. Do not rely only on manual SwiftUI inspection.

At minimum cover:

### Summary

- active normative pack -> Company/Role/filename/counts/Ready;
- no active pack -> No Active Interview;
- legacy pack -> Ready — Legacy Format;
- warning count;
- follow-up count definition.

### Import

- valid import -> persisted + activated;
- valid import with warnings -> activated;
- invalid import -> old active pack remains unchanged;
- newly imported different pack does not delete previous pack.

### Activation

- activate recent pack;
- deactivate;
- delete non-active;
- delete active when stopped;
- blocked mutation while `isRunning`.

### Persistence

- restart/recreate store -> active pack and recent list restored;
- load warning visible in view state.

### Menu

- menu title comes from InterviewPackStore active pack, not InterviewProfileStore;
- None state;
- legacy profile active must not appear as main Active Interview label.

### Legacy-profile isolation

- active Pack + PACK_MISS ignores Profile Focus/Support;
- global VERIFIED Matrix fallback remains available;
- no Pack -> existing Profile behavior unchanged.

### Window

Where practical, test the view model/controller logic rather than fragile pixel/UI automation.

---

## 21. Manual smoke test

After automated tests, manually launch the built app and verify:

1. menu bar shows `Active Interview: None`;
2. open Active Interview window;
3. import a valid new two-section Markdown;
4. it becomes Ready and active;
5. counts look correct;
6. close/reopen the window — state remains;
7. Start Listening — mutation controls disable;
8. Stop — controls re-enable;
9. activate a recent different pack;
10. deactivate;
11. import an invalid Markdown and confirm previous valid active pack is preserved;
12. legacy Interview Profiles are no longer the primary Active Interview workflow.

If a real FINAL pack is locally available, use a copy/read-only selection for smoke testing. Do not commit the personal pack.

---

## 22. Scope exclusions

Do NOT in this phase:

- delete Interview Profile source files/tests;
- delete JDProfileAnalyzer;
- remove legacy fallback compatibility;
- remove Matrix fallback;
- redesign PromptBuilder/retriever;
- change AI Reference policy;
- add History provenance;
- add pack editing;
- add cloud sync;
- add drag-and-drop unless essentially free;
- add runtime pack switching;
- start Phase 5/6 cleanup.

---

## 23. Documentation

After implementation:

- update `docs/ARCHITECTURE.md` to say Active Interview UI is now Pack-first/live;
- update `README.md` only if the user-facing workflow documented there is now wrong;
- keep `docs/INTERVIEW_PACK_DESIGN.md` as target authority;
- do not recreate deleted legacy design docs.

Do not mark Interview Profile code deleted; it is only removed from the primary workflow.

---

## 24. Gates

Before editing:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Use the actual latest clean `origin/main`.

Run focused Interview Pack / Active Interview / AppCoordinator tests.

Then:

```sh
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-pack-phase4-tests /tmp/InterviewAssist-pack-phase4-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-phase4-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-phase4-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required:

```text
exit 0
0 failures
```

Then:

```sh
rm -rf /tmp/InterviewAssist-pack-phase4-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-phase4-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage:

- build stamps;
- DerivedData;
- xcresult bundles;
- copied personal interview Markdown;
- unrelated local files.

---

## 25. Commit / push

Work directly on `main`.

Do not create a feature branch.

Only commit/push after all automated gates pass. Manual smoke testing is deferred by
the owner update above and remains required before claiming live/UI acceptance.

Suggested commit:

```text
Add Active Interview Pack management UI
```

Then:

```sh
git push origin main
```

Stop after Phase 4.

Do not start legacy code/test deletion or Phase 5 history work.

---

## 26. Final report

Report evidence for:

1. starting/final SHA;
2. changed files;
3. Active Interview window structure;
4. menu-bar changes;
5. import/activate flow;
6. invalid-import transaction behavior;
7. Recent Interview Packs behavior;
8. mutation lock while listening;
9. deactivate/delete behavior;
10. normative vs legacy display behavior;
11. Q/B/follow-up count definitions/results;
12. legacy Interview Profile main-menu removal/secondary access;
13. active-Pack PACK_MISS legacy-profile isolation;
14. no-Pack legacy-profile compatibility;
15. focused test count/result;
16. full Debug total/failures;
17. Release build result;
18. `git diff --check`;
19. manual smoke-test result;
20. confirmation no branch was created;
21. confirmation no personal Markdown was committed;
22. confirmation legacy Profile production code/tests were not deleted;
23. confirmation Phase 5/6 work was not started.

Stop after the report.

## Phase 4 implementation report — 2026-09-22

- Starting HEAD: `68839c492f9babcd491965c7f43950cbe42dabdf`, on `main`; no branch created.
  The resulting implementation commit contains this report.
- Added the reusable native Active Interview window and Pack-backed menu label; legacy
  Profiles remain under Legacy / Advanced, with their source, persistence and tests intact.
- Import uses the existing parser/store, persists and activates the returned pack, retains
  previous packs, and preserves the active selection on invalid Markdown. Recent packs,
  confirmed deletion, deactivation and listening-time mutation guards are implemented.
- Summary shows company, role, filename, readiness, warnings, Q/B counts and only Q/B-parent
  follow-ups. Missing format metadata is recovered from fingerprint-checked saved Markdown
  using the existing parser, without rewriting stored files or guessing legacy status.
  Load warnings do not expose internal UUIDs or compiled-format details.
- Active-Pack misses use global VERIFIED Matrix evidence without legacy Profile Focus/Support;
  no-Pack operation preserves Profile behavior. Tests cover both Focus and Support plus
  activation blocking while listening, format recovery and user-facing load warnings.
- Automated evidence root: `/tmp/InterviewAssist-phase4-fix.YGHD1B/`.
  `xcodegen generate` exited 0. Focused tests: 155, 0 failures, exit 0
  (`02-focused-retry.log`, `focused-retry.xcresult`). Full Debug tests: 659, 0 failures,
  exit 0 (`03-full-tests.log`, `full-tests.xcresult`). Release build: exit 0
  (`04-release.log`). Initial sandboxed compilation could not start the SwiftUI macro
  plugin; the successful runs used the required external permissions.
- `git diff --check` passed. Changed scope: Active Interview UI/tests, Pack model/parser/
  persistence/store, menu/window wiring, coordinator isolation/tests, README, architecture
  and this handoff. No personal Markdown, build products, stamps or result bundles included.
- Manual smoke: **NOT EXECUTED — deferred by owner**. Automated results do not establish
  live/UI acceptance. No app installation or provider/audio validation was performed in
  this correction pass. Complete §21 separately before claiming that acceptance.
- No legacy Profile deletion or Phase 5/6 work. Stop after committing/pushing this Phase 4
  change; the remaining work is the deferred manual smoke test.
