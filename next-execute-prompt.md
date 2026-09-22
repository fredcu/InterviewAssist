# Next Execute Prompt — Interview Pack Phase 5: Pack-First Consolidation + History Provenance

Baseline: latest clean `origin/main`.

Owner acceptance update:

- Phase 3 / 3.1 Pack-First runtime: ACCEPTED.
- Phase 4 Active Interview UI: FINAL ACCEPTED.
- Phase 4 manual smoke: 10 / 10 checks passed on Fred's Mac using the Sydney Trains two-section pack.
- Do not reopen Phase 4 unless a concrete regression is found.

The production workflow is now:

```text
ChatGPT prepares FINAL Markdown
-> Active Interview imports/activates one Pack
-> Start Listening
-> current-parent follow-up
-> Questions
-> Broad Questions
-> PACK_MISS
-> VERIFIED Matrix / boundary-safe bridge / AI REFERENCE — UNVERIFIED
-> Stop
-> History
```

Phase 5 is a consolidation pass. It must make this Pack-first model internally consistent, preserve useful provenance into History, and remove remaining legacy Interview Profile assumptions from the primary product path.

Work directly on `main`.
Do not create a branch.

Do not add unrelated new features.

---

## 1. Read first

Before editing, read:

- `docs/INTERVIEW_PACK_DESIGN.md`
- `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`
- `docs/ARCHITECTURE.md`
- `README.md`
- `StealthApp/Sources/Stealth/StealthApp.swift`
- `InterviewPack/*`
- `Stores/AppCoordinator.swift`
- `Stores/SuggestionStore.swift`
- `Stores/SessionRecord.swift`
- `Stores/SessionStore.swift`
- `Settings/HistoryView.swift`
- `InterviewProfile/*`
- existing Interview Pack / Profile / History / AppCoordinator tests

Treat `docs/INTERVIEW_PACK_DESIGN.md` as product authority for Pack-first behavior.

Do not use old deleted design documents as current authority.

---

## 2. Goals

Phase 5 has four goals only:

1. persist useful **answer provenance** into session History;
2. make the History UI show which answer source was used;
3. finish isolating legacy Interview Profile behavior from the Pack-first primary path;
4. remove stale primary-workflow wording/tests/docs and small Phase 4 UI-state residue.

Do not redesign retrieval or prompts.

---

# Part A — Session / History provenance

## 3. Persist successful suggestion records

Current `SessionRecord` saves only transcript lines.

Add a backward-compatible persisted record for completed suggestions generated during the session.

Recommended logical model:

```swift
struct SessionSuggestionRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let at: Date
    let mode: SuggestionMode
    let source: SessionSuggestionSource
    let interviewerQuestion: String?
    let answer: String
    let packItemID: String?
}
```

The exact type names are implementation choices.

Use a persisted source enum with stable values representing at least:

```text
preparedPack
matrixFallback
aiReferenceUnverified
legacyOrGeneral
recap
followUp
```

Do not persist the runtime `SuggestionSource.none` ambiguously if a clearer persisted representation is easy.

### Rules

Persist a suggestion record only after a successful non-empty response completion.

Do not persist:

- partial streaming text;
- failed replies;
- cancelled/incomplete replies;
- transport errors;
- empty completions;
- a source badge without an answer.

A retry that later succeeds should create only the successful history record.

Do not let History persistence alter consumed markers, Pack family state, retrieval state, or Reference generation.

---

## 4. Persist Active Interview snapshot with the session

At session start, snapshot the active Interview Pack identity for History display.

Persist only human-useful metadata:

- company;
- role title;
- source filename;
- optional Pack UUID if useful internally.

Do not persist:

- the full Markdown;
- source fingerprint unless strictly needed for diagnostics;
- all Q/B content;
- Matrix content;
- prompt text;
- API key.

The pack is fixed during the interview, so one session-level snapshot is sufficient.

If no Pack is active, the snapshot may be nil.

Do not turn legacy Interview Profile into the new session identity.

---

## 5. Capture exact runtime provenance without recomputing it later

Do not infer source from answer text after the response.

Use the same runtime decision that already sets:

```swift
SuggestionSource.preparedPack
SuggestionSource.matrixFallback
SuggestionSource.aiReferenceUnverified
```

For prepared Pack answers, also retain the selected Q/B/F item ID for History/diagnostics.

Examples:

```text
Q03
Q08.F04
B02
B01.F02
```

Do not expose scores or internal fingerprints.

For Matrix fallback, no Matrix item dump is required in History.

For AI Reference, History must preserve that it was unverified.

---

## 6. Provenance must be transactional

The pending History provenance must follow the existing successful-response transaction boundary.

Required:

```text
request accepted
-> pending suggestion provenance

stream succeeds with non-empty response.done
-> append one SessionSuggestionRecord

stream fails / error / empty / cancelled
-> discard pending provenance
```

Do not append at request-send time.

Recap and Follow-up hotkey answers should also be persisted when successful, but they do not participate in Pack Q/B family state.

---

## 7. Backward-compatible SessionRecord decoding

Existing session JSON files contain only:

- id;
- startedAt;
- endedAt;
- lines.

Do not break them.

New fields such as:

```text
interviewSnapshot
suggestions
```

must decode old session files safely.

Preferred semantics:

```text
missing interviewSnapshot -> nil
missing suggestions       -> []
```

Do not migrate/rewrite all old files eagerly.

Old History must continue loading normally.

Add explicit decode regression tests using a legacy JSON fixture without the new fields.

---

# Part B — History UI

## 8. Show Active Interview identity in History

When a saved session has a Pack snapshot, show:

```text
Sydney Trains
Warehouse Manager TFLE
```

and optionally the source filename in secondary text.

For old/no-Pack sessions, retain the existing date/time presentation without fake metadata.

Do not display Pack UUIDs.

---

## 9. Add a Replies / Suggestions section

History currently shows only the transcript.

Add a simple user-facing way to inspect successful generated outputs from that session.

A reasonable implementation is:

```text
Transcript | Replies
```

or two vertically separated sections.

Prefer clarity over visual complexity.

Each reply row/card should show:

- time;
- mode;
- interviewer question when available;
- generated answer;
- source label.

Recommended user-facing source labels:

```text
Prepared Pack
Verified Matrix
AI REFERENCE — UNVERIFIED
Legacy / General
Recap
Follow-up
```

The exact styling is flexible.

### Critical safety rule

`AI REFERENCE — UNVERIFIED` must remain visibly distinguishable in History.

Do not allow an old AI Reference answer to look like verified personal history merely because it is archived.

---

## 10. Copy behavior

Preserve existing transcript copy behavior.

Do not silently change `SessionRecord.plainText` to mix AI replies into the transcript.

If useful, add a separate:

```text
Copy Replies
```

or per-answer Copy action.

This is optional; do not block the phase on it.

---

# Part C — Legacy Interview Profile consolidation

## 11. Pack-first path must never depend on legacy Profile state

Phase 4 already changed PACK_MISS to pass:

```swift
interviewContext: nil
```

when a Pack is active.

Preserve this and audit the complete active-Pack Reply path.

When an Active Interview Pack exists, legacy Interview Profile data must not affect:

- Pack exact/follow-up retrieval;
- Questions -> Broad Questions cascade;
- Matrix fallback ranking;
- PromptBuilder role context;
- AI Reference generation;
- persisted session interview identity;
- suggestion source/provenance.

The only job-side identity for an active Pack interview is the Pack.

Add/retain regressions proving an active legacy Profile cannot leak Focus/Support, role context, company, role title, or notes into an active-Pack answer.

---

## 12. Keep no-Pack legacy compatibility narrow

Do not delete `InterviewProfileStore` or its persistence in this phase.

When there is **no Active Interview Pack**, preserve the existing legacy Profile behavior for backward compatibility.

This is intentionally secondary compatibility, not the main product model.

Do not spend time improving JD analysis or Profile UI.

---

## 13. Remove remaining Profile-first product wording

Audit user-facing and authoritative documentation.

The normal workflow must describe:

```text
Active Interview Pack / Markdown
```

not Interview Profile.

Update stale wording in:

- `README.md`;
- `docs/ARCHITECTURE.md`;
- comments that describe Profile as the normal Active Interview;
- menu/help text if any remains.

A clearly labelled secondary entry:

```text
Legacy / Advanced
-> Interview Profiles…
```

may remain.

Do not delete legacy implementation documentation solely for cleanup unless it is already designated obsolete and unreferenced.

Do not recreate deleted design docs.

---

## 14. Audit obsolete Profile-main-path tests

Review Interview Profile tests and related AppCoordinator tests.

Delete or rewrite a test only when all of the following are true:

1. it asserts an explicitly obsolete **primary workflow** behavior;
2. the production behavior was intentionally superseded by Pack-first;
3. equivalent legacy compatibility is either no longer required or separately covered;
4. removal improves rather than weakens regression coverage.

Do not delete tests merely to reduce test count.

Retain tests for:

- Profile persistence integrity;
- no-Pack compatibility;
- truth-boundary isolation;
- Reference isolation where Profile metadata is still part of legacy behavior.

Report every deleted test and why it was obsolete.

---

# Part D — Phase 4 UI state polish

## 15. Clear stale import-failure presentation

A previous failed Markdown import must not remain visually attached to an unrelated later successful action.

At minimum:

- successful import clears old import errors;
- activating a valid Recent Pack clears stale import-error state;
- deactivating clears stale import-error state if the error no longer represents the current screen action.

Do not erase persistent store load warnings merely because an import succeeds.

Keep import errors and store-load warnings semantically separate.

Add focused ViewModel tests.

---

## 16. Keep Active Interview UI simple

Do not add:

- Markdown editor;
- Q/B browser;
- story editor;
- pack search engine;
- folder/tag management;
- cloud sync;
- duplicate/version manager;
- drag-and-drop unless already implemented trivially;
- pack switching during a running interview.

The Phase 4 UI is accepted; Phase 5 should only polish concrete state/provenance gaps.

---

# Part E — Runtime invariants

## 17. Do not change Pack retrieval behavior

Freeze:

```text
parent-scoped follow-up
-> Questions
-> Broad Questions
-> PACK_MISS
```

Do not alter:

- parser contract;
- Possible phrasings requirement;
- Q/B wording ownership;
- retrieval scores/thresholds;
- STAR direct-search prohibition;
- explicit-boundary behavior;
- AI Reference trigger policy;
- phone-mode routing;
- Realtime model/audio/VAD.

If a test appears to require changing one of these, stop and report instead of silently changing it.

---

## 18. Do not weaken unverified truth isolation

Persisting an AI Reference answer in History does **not** promote it.

History is archival provenance only.

An archived AI Reference must never enter:

- Matrix;
- KnowledgeStore;
- KnowledgeRetriever;
- Interview Pack;
- legacy Profile Focus/Support;
- PreviousRetrievalContext as verified evidence;
- ReferenceStore as verified content.

Do not make History searchable as live evidence.

Add an isolation regression using a unique sentinel if useful.

---

# Part F — Tests

## 19. Required focused regressions

Add focused tests covering at least:

### Session model / persistence

- new Pack session snapshot round-trip;
- suggestions round-trip;
- old transcript-only JSON decodes with nil snapshot + empty suggestions;
- new session JSON remains deterministic/valid;
- old sessions still appear in History.

### Provenance capture

- prepared Q hit -> one successful `preparedPack` history record;
- prepared follow-up -> correct Qxx.Fxx item ID;
- Broad hit -> correct Bxx source/item ID;
- Pack miss -> Matrix fallback source;
- Pack miss -> AI Reference source;
- no active Pack legacy reply -> legacy/general source;
- Recap -> recap source;
- Follow-up hotkey -> follow-up source;
- realtime failure -> zero persisted suggestion record;
- retry success -> exactly one;
- empty completion -> zero.

### Pack metadata

- active Pack session stores company/role/source filename;
- no Pack -> nil Pack snapshot;
- active legacy Profile alone does not masquerade as a Pack snapshot.

### Profile isolation

- active Pack + active legacy Profile -> no Profile Focus/Support in Reply;
- active Pack + PACK_MISS -> no Profile role context;
- active Pack AI Reference -> company/role come from Pack, not Profile;
- no Pack -> legacy Profile behavior still works.

### History UI / view state

- Prepared Pack label;
- Verified Matrix label;
- AI REFERENCE — UNVERIFIED label;
- legacy session without suggestions renders safely;
- Pack metadata appears only when present.

### Active Interview polish

- failed import shows error;
- activate valid recent Pack clears stale import error;
- successful import clears stale import error;
- store load warnings remain separate.

---

## 20. Existing regression suites

Re-run relevant suites including:

- InterviewPack parser/retriever/store/state;
- ActiveInterviewViewModelTests;
- InterviewPackCoordinatorTests;
- AppCoordinatorRegressionTests;
- PromptBuilderTests;
- KnowledgeRetrieverTests;
- InterviewProfileStoreTests;
- InterviewProfilePromptTests where still valid;
- Reference isolation/regression tests;
- new Session/History provenance tests.

Do not weaken unrelated working coverage.

---

# Part G — Documentation

## 21. Update architecture to current reality

After implementation is green, update `docs/ARCHITECTURE.md` so its main data flow reflects:

```text
Active Interview Pack
-> Pack Retriever
-> prepared answer
or
-> PACK_MISS -> Matrix fallback / AI Reference
```

Move legacy Interview Profile material into an explicitly labelled compatibility/legacy subsection.

Update the Session/History section to describe persisted suggestion provenance.

Do not claim History is evidence.

---

## 22. Update README user workflow

README should describe the actual current preparation path:

```text
ChatGPT FINAL Markdown
-> Active Interview…
-> Import
-> Ready
-> Start Listening
```

Interview Profiles should not be advertised as the normal setup workflow.

If still documented, label them Legacy / Advanced.

Also remove references to deleted old design files if any remain.

---

# Part H — Gates

## 23. Before editing

Run:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Use the actual latest clean `origin/main`.

Do not reset newer intentional work.

---

## 24. Focused tests

Run the focused Phase 5 suites first.

Record:

- exact commands;
- test count;
- failures;
- skipped tests.

All required focused tests must pass before full-suite execution.

---

## 25. Full Debug gate

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-pack-phase5-tests /tmp/InterviewAssist-pack-phase5-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-phase5-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-phase5-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required:

```text
exit 0
0 failures
```

---

## 26. Release gate

```sh
rm -rf /tmp/InterviewAssist-pack-phase5-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-phase5-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage build artifacts, DerivedData, xcresult files, copied personal interview packs, or unrelated local changes.

---

## 27. Manual smoke

After automated gates, perform only a short History-focused smoke if practical:

1. import/activate a valid Pack;
2. Start Listening;
3. generate one prepared answer;
4. generate one Pack-miss/Matrix answer if practical;
5. Stop;
6. open History;
7. confirm Pack company/role is shown;
8. confirm reply source labels are correct;
9. confirm transcript is unchanged;
10. confirm no AI Reference is presented as verified.

If live-provider access makes a specific branch impractical, report that item as not executed rather than inventing a result.

Do not reopen the already accepted Phase 4 ten-item UI gate.

---

# Part I — Scope exclusions

## 28. Do not implement

Do not add:

- pack editing;
- pack content browser;
- embeddings/vector search;
- cloud sync;
- automatic interview-pack generation inside the app;
- analytics dashboards;
- answer scoring;
- model-provider changes;
- audio/transcription redesign;
- new Profile/JD features;
- History-as-live-evidence;
- Reference auto-promotion;
- live pack hot-swapping;
- branch-based development.

Do not start Phase 6.

---

# Part J — Commit / report

## 29. Commit and push

Work directly on `main`.

Do not create a branch.

Only commit/push after required gates pass.

Suggested commit:

```text
Consolidate Pack-first history provenance
```

Push `origin/main`.

---

## 30. Final report

Report:

1. starting/final SHA;
2. changed files;
3. new Session/History provenance model;
4. backward-compatible old-session decode result;
5. active Pack snapshot persistence;
6. prepared Q/B/follow-up provenance results;
7. Matrix fallback provenance result;
8. AI REFERENCE — UNVERIFIED history result;
9. failed/empty/retry transaction results;
10. active-Pack legacy Profile isolation;
11. no-Pack legacy compatibility result;
12. stale import-error polish result;
13. obsolete tests deleted/rewritten, with justification;
14. focused test count/result;
15. full Debug total/failures;
16. Release build result;
17. `git diff --check`;
18. manual History smoke result;
19. confirmation no branch was created;
20. confirmation no personal interview Markdown was committed;
21. confirmation History remains non-evidentiary;
22. confirmation Phase 6 was not started.

Stop after the report.
