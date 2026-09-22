# Next Execute Prompt — Interview Pack Phase 6A: Retire Interview Profile / JD Runtime

Baseline: `1360e04e106eb669180f373bd0d6caf208475642` on `main`.

Accepted state:

- Phase 3 / 3.1 Pack-First runtime: ACCEPTED.
- Phase 4 Active Interview UI: FINAL ACCEPTED, manual smoke 10/10.
- Phase 5 / 5.1 History provenance + test isolation: ACCEPTED.

The approved target design says Phase 6 removes the legacy Interview Profile / JD-analyzer path and obsolete compatibility code after regression coverage exists.

This pass is intentionally **Phase 6A only**:

> Retire Interview Profile / JD Analyzer from production runtime and UI, and make no-Pack operation a simple global-Matrix fallback.

Do **not** remove old Markdown-pack compatibility in this pass. Legacy Pack parser/import cleanup is deferred to Phase 6B so two independent migration risks are not mixed together.

Work directly on `main`.
Do not create a branch.

---

## 1. Read first

Before editing, read:

- `docs/INTERVIEW_PACK_DESIGN.md`
- `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`
- `docs/README.md`
- `docs/ARCHITECTURE.md`
- `README.md`
- `StealthApp/Sources/Stealth/StealthApp.swift`
- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift`
- `StealthApp/Sources/Stealth/Interview/PromptBuilder.swift`
- `StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift`
- all files under `StealthApp/Sources/Stealth/InterviewProfile/`
- Reference models/store/generator where legacy profile metadata is still persisted
- all Interview Profile / AppCoordinator / PromptBuilder / KnowledgeRetriever tests

Treat `docs/INTERVIEW_PACK_DESIGN.md` as product authority.

---

# Part A — Final runtime model after Phase 6A

## 2. Target product behavior

After this pass the production answer model is:

```text
Active Interview Pack exists
    -> current parent follow-up
    -> Questions
    -> Broad Questions
    -> PACK_MISS
         -> global VERIFIED Matrix / boundary-safe bridge
         -> AI REFERENCE — UNVERIFIED when policy allows

No Active Interview Pack
    -> global VERIFIED Matrix + professional/general reasoning
```

There is no Interview Profile relevance layer anymore.

There is no JD analysis/runtime role-context layer anymore.

The Matrix remains Fred's verified truth store.

The Markdown Pack is the only interview-specific context.

---

## 3. Remove Interview Profile from AppCoordinator

Remove production ownership/dependency on:

```swift
InterviewProfileStore
ActiveInterviewContext
profileStore.runtimeSnapshot()
```

from `AppCoordinator`.

The coordinator initializer should no longer require or accept an Interview Profile store.

Current logic equivalent to:

```swift
let interviewContext = packMiss == nil ? profileStore.runtimeSnapshot() : nil
```

must disappear.

Instead, normal Matrix retrieval always uses the global Matrix retrieval contract.

### With active Pack

Preserve accepted Pack behavior exactly.

### With no active Pack

Use global Matrix retrieval with no role/profile boost or top-up.

Do not introduce a replacement profile abstraction.

Do not make Active Interview Pack optional metadata flow through the old Profile API.

---

# Part B — KnowledgeRetriever cleanup

## 4. Remove Profile-specific retrieval behavior

Remove `ActiveInterviewContext` from `KnowledgeRetriever.retrieve(...)`.

Delete Profile-specific ranking/top-up logic, including:

- Focus boost;
- Support boost;
- open-ended profile top-up;
- scenario/hypothetical profile top-up;
- profile-specific candidate injection.

Keep all global Matrix behavior:

- lexical/topic retrieval;
- explicit boundary triggers;
- deterministic fallback;
- behavioural primary selection;
- previous-context continuity;
- evidence/outcome/bridge/boundary handling.

### profile.core is not an Interview Profile

The Matrix item ID:

```text
profile.core
```

is a verified global Matrix item and may remain.

If a runtime variable is currently named:

```swift
profileFallbackItemID
```

rename it to something semantically accurate such as:

```swift
generalFallbackItemID
```

while preserving the actual Matrix item ID `profile.core`.

Do not rename persisted Matrix IDs.

---

# Part C — PromptBuilder cleanup

## 5. Remove ActiveInterviewContext / Active Role prompt sections

Remove production support for:

- `ActiveInterviewContext`;
- `ACTIVE INTERVIEW ROLE`;
- `ROLE CONTEXT — JOB-SIDE INFORMATION`;
- `INTERVIEW NOTES — ROLE/PANEL CONTEXT`;
- `maxRoleContextChars`;
- `hasActiveProfile`;
- Profile/JD-specific prompt policy.

The standard Matrix prompt should be built from:

- current interviewer turn;
- route;
- retrieved VERIFIED Matrix evidence;
- boundaries;
- professional reasoning rules;
- bounded recent conversational context where the existing non-Pack contract allows it.

Prepared Pack and AI Reference prompt builders remain unchanged.

### AnswerRequest diagnostics

If `AnswerRequest.roleContextChars` exists only for the retired Profile feature, remove it and update tests/callers.

Do not replace it with Pack-specific diagnostics unless a current requirement already needs that.

---

# Part D — Remove Interview Profile UI and persistence

## 6. Delete legacy production Profile feature

Remove the production Interview Profile subsystem:

- `InterviewProfile.swift`
- `InterviewProfileStore.swift`
- `InterviewProfilePersistence.swift`
- `JDProfileAnalyzer.swift`
- `InterviewProfileManagerView.swift`
- `InterviewProfileEditorView.swift`
- `ProfileItemSelectorView.swift`
- any other source file whose sole purpose is Interview Profile/JD management.

Remove the menu path:

```text
Legacy / Advanced
-> Interview Profiles…
```

Remove corresponding window/controller state from `StealthApp.swift`.

After Phase 6A there should be no user-facing Interview Profile feature.

Do not delete the user's existing:

```text
~/Library/Application Support/InterviewAssist/Profiles/
```

files from disk.

Retirement means the app stops reading/using them; it does not destroy user files.

---

# Part E — Historical Reference compatibility

## 7. Preserve old Reference files safely

Some existing `UnverifiedReference` records contain optional legacy metadata:

- `profileID`;
- `profileName`;
- company / role fields associated with that historical profile.

Do not break decoding of old `references.json`.

It is acceptable — and preferred in this pass — to keep legacy optional persisted fields in `ReferenceModels.swift` solely for backward compatibility.

Historical Reference UI may continue displaying stored old profile/company/role metadata if present.

### New runtime

New live requests must no longer source any data from InterviewProfileStore.

If `ReferenceGenerationRequest` still has optional profile-related fields solely because of older Reference contracts/tests, either:

A. keep them temporarily but always pass nil/empty from the new runtime; or

B. remove them only if backward compatibility and all Reference tests remain clean.

Prefer the smaller-risk option A for Phase 6A.

Do not perform a Reference schema migration unless necessary.

---

# Part F — History provenance

## 8. Preserve Phase 5 History schema

Do not change the accepted History provenance model unnecessarily.

Keep:

- Active Interview Pack snapshot;
- Prepared Pack source;
- Verified Matrix source;
- AI REFERENCE — UNVERIFIED source;
- Recap;
- Follow-up;
- successful-only transaction semantics;
- old-session JSON compatibility.

### legacyOrGeneral

`SessionSuggestionSource.legacyOrGeneral` may remain as a persisted compatibility enum value for old History files.

Do not rename persisted enum raw values in Phase 6A.

For new no-Pack replies, continuing to archive this source is acceptable in this pass.

If the user-facing label is changed, it must remain backward-compatible and must not make old content look verified when it was not.

Do not make History live evidence.

---

# Part G — Tests

## 9. Remove Profile-only tests intentionally

The following categories are obsolete after production Profile removal and should be deleted rather than artificially rewritten:

- InterviewProfile persistence tests;
- InterviewProfile store tests;
- JDProfileAnalyzer tests;
- Profile editor/validation tests;
- Profile-specific PromptBuilder tests;
- Profile-specific retrieval boost/top-up tests.

Likely files include:

```text
InterviewProfilePersistenceTests.swift
InterviewProfileStoreTests.swift
InterviewProfileValidationTests.swift
InterviewProfilePromptTests.swift
InterviewProfileRetrievalTests.swift
JDProfileAnalyzerTests.swift
```

Audit actual files before deleting.

Every deleted test must correspond to deleted production behavior.

Do not delete general Matrix/PromptBuilder/AppCoordinator tests merely because they currently instantiate a Profile helper.

---

## 10. Rewrite mixed tests around the new truth

Tests that combine Profile and otherwise-live behavior must be rewritten to assert the final runtime contract.

Required new/updated regressions:

### No Pack

1. no Active Pack -> global Matrix retrieval still answers verified ERP/system questions;
2. no Active Pack -> global explicit SAP boundary still fires;
3. no Active Pack -> broad/open-ended fallback still has the global `profile.core` Matrix anchor where current retrieval policy requires it;
4. no Active Pack -> no role/company/JD section appears in the prompt.

### Active Pack

5. Pack exact hit unchanged;
6. Pack follow-up unchanged;
7. Questions -> Broad Questions -> PACK_MISS unchanged;
8. PACK_MISS Matrix fallback unchanged;
9. Pack AI Reference still uses Company/Role from the Pack;
10. no old Profile/JD sentinel can appear anywhere in an active-Pack prompt.

### PromptBuilder

11. standard Matrix prompt has no `ACTIVE INTERVIEW ROLE`;
12. standard Matrix prompt has no `INTERVIEW NOTES`;
13. standard Matrix prompt remains correctly grounded in evidence/boundaries;
14. Phone mode mixed-conversation behavior remains unchanged.

### Reference compatibility

15. old Reference JSON containing `profileID/profileName/company/roleTitle` still decodes;
16. new Reference generation from live runtime does not require InterviewProfileStore.

### History

17. old Phase 5 History still decodes;
18. Pack session snapshot still works;
19. no-Pack session snapshot remains nil.

---

# Part H — Codebase residue audit

## 11. Search for retired production references

After implementation, audit:

```sh
grep -R "InterviewProfile" StealthApp/Sources/Stealth
grep -R "ActiveInterviewContext" StealthApp/Sources/Stealth
grep -R "JDProfileAnalyzer" StealthApp/Sources/Stealth
grep -R "profileStore" StealthApp/Sources/Stealth
grep -R "ACTIVE INTERVIEW ROLE" StealthApp/Sources/Stealth
grep -R "INTERVIEW NOTES" StealthApp/Sources/Stealth
```

Expected:

- no live production InterviewProfile/JD implementation remains;
- legacy persisted Reference metadata names may remain only where explicitly justified;
- historical docs are not part of this grep target.

If any production reference remains, explain why.

Do not rename unrelated uses of the ordinary English word “profile” when they refer to the global Matrix `profile.core` item.

---

# Part I — Documentation

## 12. Update current-authority docs

Update `docs/ARCHITECTURE.md` to describe the final Phase 6A runtime:

```text
Active Pack -> Pack-first
Pack miss -> global Matrix
No Pack -> global Matrix
```

Remove the section that presents Interview Profiles as a live compatibility subsystem.

Update `README.md`:

- remove `Legacy / Advanced -> Interview Profiles…`;
- remove JD Analyzer / Focus / Support workflow descriptions;
- describe Active Interview Markdown as the sole interview-specific setup.

Update `docs/README.md` approved direction if it still describes migration as ongoing.

Do not rewrite historical validation/design documents whose purpose is historical evidence.

Do not restore deleted old Profile design docs.

---

# Part J — Explicit Phase 6B deferral

## 13. Do not remove old Pack format compatibility yet

Phase 6A must **not** change:

- `InterviewPackParser` legacy FINAL-format support;
- `InterviewPackSourceFormat.legacy`;
- persisted legacy pack loading;
- `Ready — Legacy Format`;
- legacy pack parser tests;
- Phase-4 pack metadata recovery.

Those will be audited separately in Phase 6B after Profile removal is accepted.

Do not combine the two cleanups.

---

# Part K — Runtime invariants that are frozen

## 14. Do not change

Do not alter:

- Pack parser normative two-section contract;
- `Possible phrasings` requirement;
- parent-scoped follow-ups;
- Questions -> Broad Questions -> PACK_MISS;
- retrieval tuning/thresholds;
- exact Primary STAR linking;
- Matrix truth/boundary content;
- AI Reference trigger/boundary policy;
- standard Pack prompt recent-context isolation;
- Phone mode routing;
- audio capture;
- VAD;
- Realtime model/provider;
- Active Interview Phase-4 UI structure;
- Phase-5 History provenance semantics.

If removal of Profile code appears to require changing one of these, stop and report instead of silently redesigning.

---

# Part L — Build/test gates

## 15. Before editing

Run:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Expected starting HEAD:

```text
1360e04e106eb669180f373bd0d6caf208475642
```

If `origin/main` intentionally advanced, inspect and use the actual latest clean main.

Never reset newer work.

---

## 16. Focused tests

Run the relevant surviving suites after refactor, including at minimum:

- InterviewPack parser/retriever/state tests;
- InterviewPackAnswerPathTests;
- InterviewPackCoordinatorTests;
- ActiveInterviewViewModelTests;
- AppCoordinatorRegressionTests;
- PromptBuilderTests;
- KnowledgeRetrieverTests;
- BehaviouralPrimaryProductionBenchmarkTests;
- Reference generation/store/persistence/manager/isolation tests;
- SessionHistoryProvenanceTests.

All focused tests must pass.

Record deleted test files and resulting focused test count honestly.

---

## 17. Full Debug

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-phase6a-tests /tmp/InterviewAssist-phase6a-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6a-tests \
  -resultBundlePath /tmp/InterviewAssist-phase6a-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required:

```text
exit 0
0 failures
```

---

## 18. Release build

```sh
rm -rf /tmp/InterviewAssist-phase6a-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-phase6a-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage:

- DerivedData;
- xcresult;
- build stamps;
- personal interview packs;
- user Profiles directory;
- user History;
- unrelated files.

---

# Part M — Manual smoke

## 19. Short smoke only

After automated gates, launch the installed app if practical and verify:

1. menu has Active Interview and no Interview Profiles / Legacy Profile UI;
2. existing Sydney Trains normative Pack still shows Ready;
3. Start Listening with the Pack still works;
4. Reply still uses prepared Pack path;
5. Stop/History still works;
6. with Active Interview deactivated, app can still produce a global Matrix fallback reply;
7. no Profile/JD setup is required.

Do not repeat the full Phase 4 ten-item gate.

If provider/live audio makes an item impractical, report it as not executed.

---

# Part N — Commit / push

## 20. Commit only when green

Work directly on `main`.

Do not create a branch.

Suggested commit:

```text
Retire legacy Interview Profile runtime
```

Push `origin/main`.

Stop after Phase 6A.

Do not start Phase 6B automatically.

---

# Part O — Final report

## 21. Report

Report:

1. starting/final SHA;
2. production files deleted;
3. tests deleted and why each was obsolete;
4. AppCoordinator final dependency list;
5. KnowledgeRetriever final no-Profile signature/behavior;
6. PromptBuilder Profile/JD removal;
7. menu/UI Profile removal;
8. no-Pack global Matrix regressions;
9. active-Pack regressions;
10. Reference backward-compatibility result;
11. History compatibility result;
12. residue grep results;
13. focused test count/result;
14. full Debug total/failures;
15. Release result;
16. `git diff --check`;
17. manual smoke result;
18. confirmation user Profile files were not deleted;
19. confirmation no branch;
20. confirmation legacy Pack-format compatibility was not changed;
21. confirmation Phase 6B was not started.

Stop after the report.
