# Next Execute Prompt — Interview Pack Core + Deterministic Parser

Baseline: `6b6f8709825b5154ba93ab10cd04b04a0b8803b9` on `main`.

This is **Phase 1 only** of the approved Interview Pack First refactor.

The design authority is:

1. `docs/INTERVIEW_PACK_DESIGN.md`
2. `docs/README.md`
3. `docs/ARCHITECTURE.md` only as the current-code baseline

Do **not** restore or follow the removed legacy design documents:
`INTERVIEW_PROFILE_DESIGN.md`, `INTERVIEW_ASSIST_DESIGN.md`,
`IMPLEMENTATION_PLAN.md`, or the old Sydney Trains profile setup document.

The current production app still contains Interview Profiles. That is expected. This pass adds the new Interview Pack foundation **without changing live answer routing yet**.

---

## 1. Goal

Implement the new local Interview Pack core so InterviewAssist can deterministically parse, persist, load, replace, activate and deactivate FINAL interview Markdown files in the existing human-readable format.

The accepted source format is the current FINAL Markdown style:

```markdown
## Q01. Tell us about yourself...
**Likely variants:** Walk us through your background. | Why this company?
**Panel is listening for:** ...
**Primary evidence:** Opening - no STAR required
**Backup:** STAR 8

### Spoken answer

...

### Likely follow-ups

**Why this company?**
...

**What would you do differently?**
...
```

It also contains:

```markdown
## Core STAR Library
### STAR 1 - ...
**Capabilities:** ...
...

## Technical Quick Answers
### ERP / WMS / SAP
...

## Do Not Overclaim
- ...

## 30-Minute Interview Timing
- ...
```

**Do not introduce required YAML/frontmatter.**
**Do not use an LLM to parse Markdown.**

Explicit `### Likely follow-ups` questions must be compiled as **first-class structured items** in this pass, even though live retrieval will be implemented later.

---

## 2. Scope — implement these files/modules

Create a new module under the repository's existing Swift source conventions, preferably:

```text
StealthApp/Sources/Stealth/InterviewPack/
    InterviewPack.swift
    InterviewPackParser.swift
    InterviewPackPersistence.swift
    InterviewPackStore.swift
```

Names may be adjusted only to match established code style.

Also add focused tests under:

```text
StealthApp/Tests/StealthTests/
```

Do not add Retriever/UI/runtime integration in this pass unless a tiny supporting type is required for compilation.

---

## 3. Required data model

Implement Codable/Sendable models equivalent in semantics to:

```swift
struct InterviewPack: Codable, Identifiable {
    let id: UUID
    var title: String
    var company: String?
    var roleTitle: String?

    var primaryQuestions: [InterviewPackQuestion]
    var quickAnswers: [InterviewPackQuickAnswer]
    var starStories: [InterviewPackStory]

    var globalBoundaries: [String]
    var timingGuidance: [String]

    var sourceFileName: String
    var sourceFingerprint: String
    var importedAt: Date
}

struct InterviewPackQuestion: Codable, Identifiable {
    let id: String                 // Q01...
    var title: String
    var likelyVariants: [String]
    var panelListeningFor: String?
    var primaryEvidence: String?
    var backupEvidence: String?
    var spokenAnswer: String
    var followUps: [InterviewPackFollowUp]
}

struct InterviewPackFollowUp: Codable, Identifiable {
    let id: String                 // Q01.F01...
    var question: String
    var spokenAnswer: String
}

struct InterviewPackQuickAnswer: Codable, Identifiable {
    let id: String
    var title: String
    var spokenAnswer: String
}

struct InterviewPackStory: Codable, Identifiable {
    let id: String                 // STAR 1 / Reserve STAR...
    var title: String
    var capabilities: [String]
    var evidenceText: String
    var followUps: [InterviewPackFollowUp]
}
```

Use stable deterministic IDs for compiled child items.

Do not derive random IDs for Q/follow-up/quick-answer/story records each time the same source is parsed.

The pack itself may use UUID identity at import time.

---

## 4. Parser contract

Implement a deterministic offline parser.

### 4.1 Primary questions

Recognise headings:

```regex
^##\s+Q(\d+)\.\s+(.+)$
```

Normalise Q ID to zero-padded form where appropriate, e.g. `Q01`.

Parse:

- title;
- `**Likely variants:**` split on `|`;
- `**Panel is listening for:**`;
- `**Primary evidence:**`;
- optional `**Backup:**`.

### 4.2 Spoken answer

Text after:

```text
### Spoken answer
```

until:

- `### Likely follow-ups`; or
- next `##`; or
- end of current section.

Preserve paragraph boundaries.

Do not include metadata labels in the spoken answer.

### 4.3 Likely follow-ups

After:

```text
### Likely follow-ups
```

each bold-only question begins a new follow-up item:

```markdown
**How did you decide what to prioritise?**
prepared answer...
```

Collect answer paragraphs until:

- next bold follow-up question;
- next `###`;
- next `##`;
- EOF.

Assign deterministic IDs such as `Q02.F01`, `Q02.F02` in document order.

**This is a hard acceptance requirement.**
Do not store the whole follow-up subsection as unstructured text.

### 4.4 STAR library

Recognise:

```text
## Core STAR Library
### STAR 1 - ...
### STAR 2 - ...
### Reserve STAR - ...
```

Parse:

- story ID;
- title;
- optional `**Capabilities:**`;
- evidence text.

Support explicit STAR-specific follow-up subsections where present.

### 4.5 Technical Quick Answers

Under:

```text
## Technical Quick Answers
```

each `###` child becomes a first-class quick-answer object.

Use deterministic IDs derived from heading text with collision-safe handling.

### 4.6 Global boundaries

Parse bullet lines under:

```text
## Do Not Overclaim
```

into `globalBoundaries`.

Do not reinterpret or rewrite them.

### 4.7 Timing

Parse bullet lines under:

```text
## 30-Minute Interview Timing
```

into `timingGuidance`.

### 4.8 Top-level metadata

Derive title/company/role conservatively from top headings only when supported by source text.

Do not invent missing company/role metadata.

Optional values may remain nil.

---

## 5. Parser diagnostics

Do not silently discard structural problems.

Return a parse result that can carry warnings/errors, for example:

- duplicate Q ID;
- Q section missing Spoken answer;
- empty follow-up answer;
- duplicate quick-answer ID after normalisation;
- malformed known metadata line.

Missing optional fields such as Backup or Likely follow-ups are **not** errors.

Define which conditions are fatal versus warnings.

Fatal parse failure must not create/activate a corrupted pack.

---

## 6. Source fingerprint

Compute a deterministic fingerprint of the exact imported Markdown bytes.

Use a stable local hash available in the project/platform (SHA-256 preferred).

Store the fingerprint in the compiled pack.

Parsing the same bytes repeatedly must produce the same fingerprint and the same structured child IDs.

---

## 7. Persistence contract

Store imported packs under Application Support without modifying the signed bundle.

Target shape:

```text
~/Library/Application Support/InterviewAssist/
    InterviewPacks/
        <UUID>/
            source.md
            pack.json
        index.json   // or equivalent store metadata if needed
```

Exact metadata layout may follow existing project persistence conventions.

Requirements:

- copy imported Markdown into managed storage;
- write compiled JSON atomically;
- never depend permanently on original external URL;
- never edit user's original source file;
- malformed persisted metadata must fail safely and not prevent app launch;
- file I/O should follow existing atomic-write / error-handling conventions.

Do not touch the Matrix/Knowledge files.

---

## 8. InterviewPackStore contract

Implement a store with semantics equivalent to:

```swift
importMarkdown(url:)
replace(packID: with:)
activate(packID:)
deactivate()
delete(packID:)
activePack()
recentPacks()
```

Requirements:

- imported pack becomes available immediately in memory;
- activation is persisted;
- active pack survives store reconstruction/restart;
- replacing a pack preserves pack identity unless the design has a strong reason not to;
- replace recompiles source/fingerprint/JSON;
- replacing the active pack refreshes the in-memory active pack;
- deleting the active pack safely deactivates it;
- deleting a non-active pack does not disturb active selection;
- missing pack directory or malformed pack file is handled safely;
- deterministic ordering for `recentPacks()` (e.g. imported/updated date with a stable tie-break).

Use `@MainActor ObservableObject` only if that matches existing stores and is genuinely useful. Keep parser/persistence pure/testable where possible.

---

## 9. No production routing changes in this pass

Do **not** change the live answer path yet.

Specifically, do not modify behaviour in:

- `KnowledgeRetriever`;
- `BehaviouralPrimarySelector`;
- `QuestionRouter`;
- `PromptBuilder`;
- `AppCoordinator.requestSuggestion`;
- Interview Profile Focus/Support ranking;
- Unverified Reference flow.

Do not delete InterviewProfile code.

Do not change current menu UI in this pass.

The purpose of Phase 1 is to land a tested foundation that is inert until later integration.

If project generation requires new source discovery, use the existing XcodeGen conventions rather than hand-editing generated Xcode project files.

---

## 10. Tests — required

Create focused tests using representative Markdown fixtures matching the approved FINAL format.

Do not use YAML.

At minimum test:

### Model/parser

1. Q01/Q02 primary headings parse with stable IDs.
2. Likely variants split correctly on `|`.
3. Panel-is-listening-for parsed.
4. Primary evidence parsed exactly.
5. Backup parsed when present.
6. Missing Backup is allowed.
7. Spoken answer preserves multiple paragraphs.
8. Metadata is excluded from spoken answer.
9. Multiple explicit follow-ups become separate `InterviewPackFollowUp` objects.
10. Follow-up answer can contain multiple paragraphs.
11. STAR 1 / normal STAR parses.
12. Reserve STAR parses.
13. Capabilities split/represented deterministically.
14. Technical Quick Answers become separate first-class items.
15. Do Not Overclaim bullets are preserved exactly.
16. Timing bullets are preserved.
17. Duplicate Q ID produces deterministic fatal diagnostic.
18. Missing Spoken answer produces the chosen documented diagnostic severity.
19. Empty follow-up answer produces warning/error as designed.
20. Same bytes -> same fingerprint and same child IDs.

### Persistence/store

21. import copies source into managed directory.
22. compiled JSON is readable after import.
23. active selection persists across store reconstruction.
24. deactivate persists.
25. replace updates source/fingerprint/content.
26. replace active pack refreshes active value.
27. delete active pack deactivates safely.
28. delete inactive pack keeps active pack.
29. malformed persisted pack/index does not crash app startup.
30. recent ordering is deterministic.

Use temporary directories. Never write test data to Fred's real Application Support folder.

---

## 11. Real-format fixture requirement

Tests must include at least one representative fixture with:

- one opening Q;
- one behavioural Q;
- 3 likely variants;
- Primary evidence + Backup;
- a multi-paragraph Spoken answer;
- at least 3 explicit Likely follow-ups;
- Core STAR Library;
- Technical Quick Answers;
- Do Not Overclaim;
- 30-Minute Interview Timing.

The fixture must match the **existing FINAL Markdown style exactly**.

Do not create a second invented schema.

If the full Sydney Trains FINAL pack is not available in the repository, use a compact representative fixture and explicitly state that full production-pack acceptance is deferred to the later retrieval/integration phase. Do not claim the full Q01-Q12 pack was tested unless it actually was.

---

## 12. Documentation

Update `docs/ARCHITECTURE.md` only enough to add the new **inert InterviewPack subsystem** to the module map/current baseline after implementation.

Do not rewrite the architecture as if Pack First routing is already live.

Update `docs/INTERVIEW_PACK_DESIGN.md` only if implementation reveals a necessary clarification. Do not silently change product direction.

Do not recreate deleted legacy design docs.

---

## 13. Stop conditions

Stop and report without committing implementation if:

- the existing FINAL Markdown style cannot be parsed deterministically without changing the source format;
- implementation would require YAML/frontmatter;
- persistence would overwrite Matrix/Knowledge/Profile files;
- production live routing must be changed to make Phase 1 compile;
- tests reveal ambiguous parser boundaries that need a product decision;
- full Debug tests fail for reasons caused by this change;
- Release build fails for reasons caused by this change.

Do not paper over a parser ambiguity with an LLM call.

---

## 14. Build/test gates

From `StealthApp`, use the repository's real XcodeGen/test conventions.

At minimum:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-pack-core-tests /tmp/InterviewAssist-pack-core-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-core-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-core-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test

rm -rf /tmp/InterviewAssist-pack-core-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-core-release \
  CODE_SIGNING_ALLOWED=NO build

git diff --check
```

If the repository currently requires an equivalent command adjustment, document the exact command used and why.

Do not claim a gate passed unless its command actually exited 0.

---

## 15. Diff discipline

Expected implementation diff is primarily:

```text
StealthApp/Sources/Stealth/InterviewPack/**
StealthApp/Tests/StealthTests/InterviewPack*Tests.swift
StealthApp/Tests/... fixtures if needed
docs/ARCHITECTURE.md
docs/INTERVIEW_PACK_DESIGN.md only if clarification is necessary
```

Do not modify:

- bundled or live Matrix facts;
- Sydney Trains verified story truth;
- PromptBuilder answer policy;
- Retriever ranking;
- Router;
- Realtime transport/audio;
- Reference promotion rules;
- generated Xcode project unless repository convention commits it (verify first).

Do not stage unrelated build-stamp or local build artifacts.

---

## 16. Commit/push rule

Work **directly on `main`**. Do not create a feature branch for this refactor phase.

Before editing, verify all of the following:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Required starting state:

- current branch is `main`;
- HEAD is exactly `6b6f8709825b5154ba93ab10cd04b04a0b8803b9`, unless `origin/main` has intentionally advanced after this prompt was written;
- local `main` is up to date with `origin/main`;
- working tree is clean.

If `origin/main` has advanced, inspect the intervening commits before continuing. Do not reset or discard newer main work merely to force the old baseline SHA.

Do **not** create or push any temporary/refactor branch.

Only commit to `main` after focused tests + full Debug tests + Release build + `git diff --check` pass.

Suggested commit:

```text
Add Interview Pack parser and persistence core
```

After the commit, push:

```sh
git push origin main
```

Do not push if any required gate failed.

Stop after this Phase 1 implementation. Do **not** continue into retrieval/runtime/UI in the same coding pass.

The next pass will be independently reviewed before a new prompt authorises Phase 2.

---

## 17. Final evidence report

Report:

1. starting baseline SHA and final commit SHA;
2. confirmation that implementation ran directly on `main` and no feature branch was created;
3. changed files;
4. final model/parser/persistence structure;
5. parser diagnostics policy;
6. exact fixture structure used;
7. focused test names/count and result;
8. full Debug test count/failures and xcresult path;
9. Release build exit result;
10. `git diff --check` result;
11. confirmation that live routing/Profile/Matrix/PromptBuilder/Router were not changed;
12. confirmation that no real Application Support user data was written;
13. any deferred issues for Phase 2;
14. full Sydney Trains FINAL pack acceptance status — say **NOT EXECUTED** unless the actual full pack was tested.

Stop after the report.
