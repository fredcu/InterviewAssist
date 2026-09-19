# Next Execute Prompt — Implement Interview Profiles + JD Context

## Objective

Implement the next InterviewAssist feature exactly from:

- `docs/INTERVIEW_PROFILE_DESIGN.md`
- preserve `docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md`
- preserve `docs/MATRIX_GENERATOR_DESIGN.md`

Work from current `main`.

The new feature must let InterviewAssist use the same verified Matrix differently for different interviews by adding an **Interview Profile** layer containing:

- company;
- role title;
- full JD stored locally;
- compact job-side role context;
- Focus / Support Matrix item emphasis;
- active profile selection.

The architecture contract is:

```text
Matrix              = truth
Interview Profile   = relevance / emphasis
JD                   = role-side source material
Answer Policy        = grounding permissions
Model                = natural spoken formulation
```

A JD requirement must never become Fred's personal experience.

Priority:

```text
answer reliability
> factual / boundary compliance
> live usability
> first-token latency
> API cost
```

---

## Current stable baseline

Current model/runtime configuration is stable and must remain unchanged:

```text
answer model          gpt-realtime-2.1
reasoning effort      low
transcription         gpt-transcribe
languages             ["en"]
domain keywords       current Config list
audio                 PCM16 mono 24 kHz
server VAD silence    700 ms
prefix padding        500 ms
manual answer         Option+Space
```

Do not modify Realtime schema or audio behavior.

Current main includes:

```text
500c24e6ce24482a28c4c5d1652f11fb5ee8d480
Fix gpt-transcribe realtime language schema
```

and the Interview Profile design document has been added after that baseline.

---

## 1. Data model

Add a separate Interview Profile model. Do **not** put profile/JD data into Matrix or `KnowledgeDocument`.

Implement the equivalent of:

```swift
InterviewProfileDocument
InterviewProfile
ActiveInterviewContext
```

Required fields and semantics are defined in `docs/INTERVIEW_PROFILE_DESIGN.md`.

Important:

- full JD is stored source material only;
- runtime snapshot must not contain the full JD;
- Focus and Support IDs reference existing `KnowledgeItem.id`;
- Focus/Support are relevance controls only;
- stale IDs are ignored safely;
- no boundary item can be selected as role emphasis.

---

## 2. Profile persistence/store

Implement:

```text
InterviewProfilePersistence
InterviewProfileStore
```

Default location:

```text
~/Library/Application Support/InterviewAssist/Profiles/interview-profiles.json
```

Requirements:

- atomic local persistence;
- schemaVersion validation;
- unique IDs;
- active profile persistence;
- invalid active ID => safe nil + warning;
- missing file => empty profile document;
- malformed profile file must not stop the app;
- no Keychain;
- no network;
- no Matrix regeneration.

Saving or activating a profile must be independent of `matrix.json` / `knowledge.json`.

---

## 3. Deterministic local JD analyzer

Implement:

```text
JDProfileAnalyzer
```

This is deliberately **not an LLM feature**.

No API call. No embeddings. No network.

Use only KnowledgeItem metadata:

- title;
- category;
- topics;
- aliases.

Do **not** use:

- evidence;
- outcomes;
- boundaries;
- bridges

to infer role requirements.

Use deterministic lexical scoring consistent with the design. Recommended initial scoring:

```text
exact topic phrase           +12
exact alias phrase           +10
title token overlap          +4/token, max +12
category phrase/token        +4
role-title token overlap     +2/token, max +6
```

Exclude from suggestions:

```text
profile.core
category == boundaries
id prefix boundaries.
```

Produce:

- up to 4 meaningful Focus suggestions;
- next up to 4 meaningful Support suggestions;
- deterministic score/order;
- up to 6 extractive role-context lines.

Role context must be **extractive**:

- split JD into lines/bullets/sentences;
- normalize whitespace/bullet markers;
- select useful segments;
- preserve JD wording/meaning;
- restore selected segments to source order;
- never fabricate a summary.

The user can edit the draft context manually before saving.

Empty/unusable JD => empty analysis, never invented content.

---

## 4. Interview Profiles UI

Add menu entry:

```text
Interview Profiles…
```

Window title:

```text
InterviewAssist — Interview Profiles
```

Recommended size:

```text
900 x 650
```

UI requirements:

### Left pane

- searchable profile list;
- active indicator;
- Add Profile;
- delete with confirmation.

### Right pane

- Profile Name;
- Company;
- Role Title;
- Full Job Description;
- `Analyse JD Locally`;
- editable Role Context;
- Interview Notes;
- Matrix item emphasis selector:
  - None
  - Focus
  - Support
- Save;
- Save & Activate.

`Analyse JD Locally` updates draft state only. It must not auto-save or auto-activate.

Keep UI practical; do not spend time on decorative redesign.

---

## 5. Active Interview menu

Add an active-profile menu/submenu.

Example:

```text
Active Interview: Monday - Warehouse Manager >
    None
    ✓ Monday - Warehouse Manager
      Wednesday - Planning / Systems

Interview Profiles…
Knowledge Manager…
Settings…
```

Behavior:

- profile selection persists immediately;
- None clears active profile;
- switching while listening is allowed;
- no restart;
- no Realtime reconnect;
- no Matrix regeneration;
- next Option+Space request sees new active profile.

---

## 6. Retrieval integration

Extend `KnowledgeRetriever.retrieve` with optional `ActiveInterviewContext`.

Do not replace the existing retrieval architecture.

Hard precedence:

```text
1. explicit boundary triggers
2. current-question lexical relevance
3. route relevance
4. profile relevance
5. priority
6. profile.core fallback
```

### Normal specific questions

Focus/Support are small tie-break boosts only:

```text
Focus       about +4
Support     about +2
```

Profile boost must **not** make an otherwise irrelevant item cross `minPrePriorityScore`.

### openEnded

For `route.primary == .openEnded` with active profile:

- preserve true lexical matches;
- include `profile.core` if available;
- add up to 3 missing Focus items;
- optionally fill from Support only if Focus has fewer usable items;
- stay bounded.

This is how `Tell me about yourself` becomes role-specific.

### hypothetical/scenario no-match

Only if there are no useful lexical candidates:

- retain current `profile.core` fallback;
- add at most one Focus item.

If a scenario has strong lexical candidates, do not force profile items.

### behavioural/personalExperience/gapBridge no-match

Do not inject arbitrary role Focus items.

Specific past examples must still be supported by verified evidence.

### boundaries

SAP / WMS / MAPE-WAPE-Bias / tender-RFP / S&OP-IBP boundaries must still win regardless of active profile.

---

## 7. Prompt integration

Extend PromptBuilder with optional active interview context.

Never send the full JD.

Add compact role-side content such as:

```text
ACTIVE INTERVIEW ROLE
Profile: ...
Company: ...
Role: ...

ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE
- ...
```

Optional notes:

```text
INTERVIEW NOTES — ROLE/PANEL CONTEXT, NOT PERSONAL EVIDENCE
...
```

Runtime role-context cap:

```text
~1,200 chars maximum
```

Token/latency policy:

- Company/Role header may be included on active-profile replies.
- Include longer compact role context mainly for:
  - openEnded;
  - hypothetical;
  - scenario;
  - factualBackground when useful;
  - no-match fallback.
- For a direct strong personalExperience/gapBridge/behavioural retrieval, keep profile context minimal.

Add only a compact generic Answer Policy extension:

```text
ACTIVE ROLE CONTEXT describes the job, not Fred.
Use it only to choose emphasis, ordering, and future-role framing.
Never convert a JD requirement or role description into Fred's personal experience.
For broad introduction/fit questions, lead with the verified experience most relevant to the active role.
For specific questions, the current question and verified evidence remain primary.
```

Do not add per-role or per-topic prompt rules.

Normal answer target remains 25–45 seconds. Broad introduction/background may be about 45–60 seconds.

---

## 8. AppCoordinator integration

AppCoordinator should have access to the profile store and take one in-memory runtime snapshot per answer request.

Required live flow:

```text
assemble question
-> route
-> active profile snapshot
-> retrieval(question + route + profile)
-> prompt(question + route + retrieved + profile)
-> ONE existing Realtime response.create
```

Do not perform disk I/O inside `requestSuggestion`.

Do not access `fullJobDescription` inside `requestSuggestion`.

Do not add another LLM call.

---

## 9. Diagnostics

Add compact diagnostics without logging content:

```text
PROFILE loaded count=<n> active=<id-or-none>
PROFILE activated id=<id-or-none>
PROFILE analysis focus=<n> support=<n> context_lines=<n>
ANSWER profile=<id-or-none> profile_mode=<...> role_context_chars=<n>
```

Do not log:

- full JD;
- role-context text;
- notes;
- API key.

---

## 10. Tests

Add focused tests described in the design.

At minimum:

### Profile persistence/store

- missing file safe;
- round trip;
- schema rejection;
- duplicate ID rejection;
- active ID persistence;
- invalid active ID safe;
- deleting active profile clears active;
- switching active profile immediately changes runtime snapshot.

### JD analyzer

- deterministic output;
- metadata-only scoring;
- evidence-only keyword does not affect score;
- boundary items excluded;
- profile.core excluded;
- extractive context originates in JD;
- source-order deterministic;
- caps;
- empty JD safe.

### Retrieval

- no profile preserves old behavior;
- openEnded gets profile.core + Focus items;
- profile boost does not qualify irrelevant item;
- ERP/SAP direct question under warehouse profile stays ERP/SAP;
- SAP boundary wins;
- WMS boundary wins;
- behavioural no-match does not force role items;
- hypothetical no-match adds at most one Focus;
- strong scenario candidate is not polluted;
- stale item IDs ignored.

### Prompt

- active Role/Company included;
- full JD never appears;
- role context labeled job-side/not personal evidence;
- Answer Policy protects against JD -> personal-history conversion;
- no-profile path remains compatible;
- role context cap.

Do not make network calls in tests.

---

## 11. Manual acceptance examples

Use two local test profiles against the same Matrix:

### Warehouse / Operations

Focus around:

```text
warehouse / WMS
inventory
WHS / operations
logistics / systems as appropriate
```

### Planning / Systems

Focus around:

```text
forecasting / planning
inventory
procurement
ERP / UAT
analytics / automation
```

Same question:

```text
Tell me about yourself.
```

Expected:

- both answers factually grounded;
- materially different emphasis/order.

Direct question:

```text
What ERP systems have you used?
```

Expected:

- essentially question-driven and mostly profile-independent.

Boundary question:

```text
What about SAP?
```

Expected:

- explicit SAP boundary wins under either profile.

Future question:

```text
What would you focus on in your first 90 days?
```

Expected:

- role-aware professional reasoning;
- no invented company systems/KPIs/events.

---

## 12. Protected areas

Do not modify unless absolutely necessary:

```text
RealtimeClient.swift
Config.swift
AudioCaptureManager.swift
MicCaptureManager.swift
OverlayWindow.swift
QuestionAssembler.swift
run.sh
setup-signing.sh
Stealth.entitlements
Resources/Info.plist
```

Keep unchanged:

```text
target/module       Stealth
executable          Stealth
bundle ID           com.stealth.app
Keychain service    com.stealth.app
signing identity    Stealth Local Signing
```

Do not alter the existing Realtime session payload.

---

## 13. Validation while the user is away

The user may not be available to click macOS Keychain/TCC prompts.

Do **not** change or clear Keychain/TCC/permissions to make tests run.

Run:

1. xcodegen;
2. new Interview Profile tests;
3. the no-Keychain regression suite;
4. Debug build;
5. Release build.

For the existing suite, use the known safe form that excludes `AppCoordinatorRegressionTests` if necessary:

```bash
/opt/homebrew/bin/xcodegen generate

rm -rf build-test

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Debug \
  -derivedDataPath build-test \
  CODE_SIGNING_ALLOWED=NO \
  -skip-testing:StealthTests/AppCoordinatorRegressionTests \
  test
```

Before this feature the safe suite was:

```text
100 tests / 0 failures
```

The new implementation should increase that count by the new profile tests.

Do not claim the full suite passed if the 5 AppCoordinator tests were intentionally skipped.

Do not run `./run.sh` or a live OpenAI session while the user is unavailable.

---

## 14. Documentation

Update:

- `docs/ARCHITECTURE.md`;
- README only where user-facing setup/menu behavior needs it.

Keep `docs/INTERVIEW_PROFILE_DESIGN.md` as the architecture contract.

Do not rewrite unrelated docs.

---

## 15. Commit

After implementation and local validation:

```text
git status
git diff
```

Review for scope creep.

Commit message:

```text
Add Interview Profiles and JD context
```

Push to `main`.

---

## 16. Completion report

Report:

1. commit SHA;
2. changed files;
3. profile data/persistence architecture;
4. JD analyzer algorithm and whether it is fully local;
5. UI/menu behavior;
6. retrieval profile influence rules;
7. exact PromptBuilder role-context behavior;
8. proof full JD is never sent in live prompt;
9. new test files + counts;
10. safe regression test result;
11. Debug build result;
12. Release build result;
13. existing AppCoordinator tests status (run or deliberately pending);
14. protected files status;
15. HEAD/origin-main sync;
16. any deviations from `docs/INTERVIEW_PROFILE_DESIGN.md`.

Do not make unrelated changes.
