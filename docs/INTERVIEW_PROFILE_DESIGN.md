# InterviewAssist — Interview Profile & JD Context Design

Status: implementation specification for the next feature after the Realtime model/transcription upgrade.

## 1. Objective

InterviewAssist currently has a strong permanent source of truth for Fred's verified personal experience:

```text
Matrix / KnowledgeStore
= what Fred actually did
= explicit boundaries
= stable personal facts
```

That is intentionally role-neutral. The same verified background must support different interviews without duplicating or contaminating the Matrix.

The next feature adds a separate **Interview Profile** layer:

```text
Interview Profile
= which role/company this interview is for
= what this JD emphasises
= which verified Matrix areas should receive relevance emphasis
```

The core distinction is mandatory:

```text
Matrix              = truth
Interview Profile   = relevance / emphasis
JD                   = role-side source material
Answer Policy        = permission / grounding rules
Model                = natural spoken formulation
```

An Interview Profile must never create personal evidence. A JD requirement such as “SAP preferred” must never become “Fred has SAP experience”.

The feature must preserve the existing runtime priority:

```text
answer reliability
> factual / boundary compliance
> live usability
> first-token latency
> API cost
```

Cost is not an optimisation target, but **no extra live model call** is allowed.

---

## 2. Primary use case

Different interviews require different emphasis from the same verified career history.

Example A — warehouse / operations role:

```text
Tell me about yourself.
```

Relevant emphasis may be:

- Warehouse Manager background;
- warehouse operations;
- WMS;
- inventory accuracy / stocktake;
- WHS / hazard management;
- operational coordination;
- then planning / systems as broader capability.

Example B — planning / systems role:

Relevant emphasis may be:

- supply planning and forecasting;
- purchasing / procurement;
- inventory analysis;
- ERP / UAT;
- Power Query / SQL / automation;
- warehouse operations as the practical foundation.

Both answers use the same Matrix. Only relevance and ordering differ.

The same layer also improves:

- Why are you interested in this role?
- Why this company?
- What can you bring to the role?
- What are your strengths?
- Walk me through your background.
- What would you focus on in your first 90 days?
- What would you aim to achieve in six months?
- broad future-role / onboarding questions.

---

## 3. Non-goals

Do not:

- create a second knowledge base per job;
- copy JD text into the Matrix;
- store JD requirements as personal evidence;
- call an LLM on every hotkey press to interpret the JD;
- send the full JD with every answer request;
- add a second live LLM classification/retrieval call;
- add embeddings/vector databases;
- redesign QuestionRouter broadly;
- change Realtime/WebSocket/audio/VAD/transcription behavior;
- change bundle ID, Keychain service, signing identity, or stable install path;
- automatically browse the web for company facts;
- dynamically change transcription keywords in this phase.

A later feature may add optional pre-interview AI-assisted JD analysis, but the first implementation must be deterministic and local.

---

## 4. Runtime architecture

Target runtime path:

```text
interviewer audio
  -> current transcription pipeline
  -> QuestionAssembler
  -> QuestionRouter
  -> KnowledgeRetriever
       + Active Interview Profile relevance
  -> PromptBuilder
       + compact Active Role Context
       + verified evidence
       + boundaries
  -> ONE gpt-realtime-2.1 answer request
  -> streamed answer
```

There must be:

- no network call for profile selection;
- no disk read on Option+Space;
- no full-JD injection at Option+Space;
- no second model request;
- no WebSocket reconnect when switching profile.

The active profile is loaded into memory at app startup. Switching profiles updates in-memory state immediately. The **next** answer request uses the newly active profile.

---

## 5. Data model

Create a new local profile model. Do not put this into `EditableMatrixDocument`.

Recommended types:

```swift
public struct InterviewProfileDocument: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var activeProfileID: UUID?
    public var profiles: [InterviewProfile]
}

public struct InterviewProfile: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID

    public var name: String
    public var company: String
    public var roleTitle: String

    // Stored source material. Never sent wholesale in the live prompt.
    public var fullJobDescription: String

    // Compact job-side context. Extracted locally from the JD and/or edited by the user.
    public var roleContextLines: [String]

    // Optional role/panel notes supplied by the user.
    public var interviewNotes: String

    // Relevance controls only. These IDs reference existing KnowledgeItem IDs.
    public var focusItemIDs: [String]
    public var supportingItemIDs: [String]

    public let createdAt: Date
    public var updatedAt: Date
}
```

Important semantics:

- `focusItemIDs` and `supportingItemIDs` are relevance metadata only;
- the same item must not appear in both lists; focus wins during normalization;
- missing/stale KnowledgeItem IDs must be ignored safely at runtime and surfaced as a nonfatal warning in the editor;
- `fullJobDescription` must never be treated as verified evidence;
- `roleContextLines` must never be treated as verified evidence;
- `interviewNotes` must never be treated as verified evidence.

Do not introduce a “deprioritize” list in v1. Focus/support is sufficient and keeps retrieval behavior understandable.

---

## 6. Persistence

Store profiles separately from Matrix/Knowledge files:

```text
~/Library/Application Support/InterviewAssist/Profiles/interview-profiles.json
```

Recommended type:

```text
InterviewProfilePersistence
```

Requirements:

1. atomic file writes;
2. schemaVersion validation;
3. unique profile IDs;
4. activeProfileID must resolve to a stored profile or normalize to nil with a warning;
5. malformed/missing file must not stop InterviewAssist from launching;
6. missing file means an empty profile collection;
7. no bundle fallback is required;
8. no Keychain use;
9. no network use.

Profile persistence is independent from Matrix generation. Saving/activating/deleting a profile must not regenerate `knowledge.json`.

Suggested limits:

```text
profile name            <= 120 chars
company                 <= 160 chars
role title              <= 160 chars
full JD                 <= 50,000 chars
roleContextLines        <= 8 lines
one context line        <= 300 chars
interviewNotes          <= 1,500 chars
runtime role context    <= 1,200 chars total
```

Validation should reject impossible schema/data corruption but should not be overly strict about ordinary JD wording.

---

## 7. In-memory store

Create an observable store, for example:

```text
InterviewProfileStore
```

Responsibilities:

- load all profiles once;
- expose profiles;
- expose `activeProfile`;
- create/edit/delete profiles;
- activate/deactivate a profile;
- persist changes atomically;
- return a compact immutable runtime snapshot;
- expose nonfatal validation/stale-item warnings.

Recommended runtime snapshot:

```swift
public struct ActiveInterviewContext: Equatable, Sendable {
    public let profileID: UUID
    public let profileName: String
    public let company: String
    public let roleTitle: String
    public let roleContextLines: [String]
    public let interviewNotes: String
    public let focusItemIDs: [String]
    public let supportingItemIDs: [String]
}
```

Critically, the runtime snapshot should **not contain the full JD**. That makes accidental full-JD prompt injection harder.

---

## 8. Local deterministic JD analysis

### 8.1 Why local

The profile editor needs to help map a JD to Matrix areas, but this preprocessing must not add runtime latency or another live API dependency.

Implement a local deterministic analyzer:

```text
JDProfileAnalyzer
```

No LLM. No embeddings. No network.

### 8.2 Inputs

- full JD text;
- role title;
- current `KnowledgeStore.items` metadata.

The analyzer may use:

- item title;
- item category;
- item topics;
- item aliases.

It must **not use personal evidence/outcomes/boundaries/bridges as JD role requirements**.

This keeps job-side analysis separated from personal-history content.

### 8.3 Item scoring

A simple deterministic score is sufficient.

Recommended starting weights:

```text
exact topic phrase match         +12
exact alias phrase match         +10
title-token overlap              +4/token, cap +12
category phrase/token match      +4
role-title overlap               +2/token, cap +6
```

Do not score:

- `profile.core`;
- items in category `boundaries`;
- IDs beginning with `boundaries.`.

Suggested classification:

```text
top 4 meaningful matches  -> Focus suggestions
next 4 meaningful matches -> Supporting suggestions
```

Use a minimum score threshold so weak noise is not suggested.

The exact constants may be tuned in tests, but the behavior must remain deterministic.

### 8.4 Extractive role context

Do not generate an abstractive summary in v1.

Split the JD into candidate segments using:

- nonempty lines / bullets;
- sentence boundaries for very long paragraphs.

Normalize whitespace and bullet markers, but do not rewrite meaning.

Score JD segments against the metadata of the suggested/selected focus and supporting items.

Select up to 6 high-value segments, then restore their original JD order.

This creates an **extractive** compact role context: every automatically produced context line must be traceable to exact JD wording.

This avoids hallucination and eliminates a preprocessing LLM call.

The user may edit the role context manually before Save.

### 8.5 Analyzer guarantees

Tests must prove:

- deterministic output;
- no boundary/profile.core suggestion;
- personal evidence text alone cannot make an item score;
- extracted context text comes from the JD;
- output limits are enforced;
- empty/unusable JD produces empty suggestions/context rather than invented content.

---

## 9. Profile UI

Add:

```text
Interview Profiles…
```

to the menu bar UI near Knowledge Manager.

Recommended window title:

```text
InterviewAssist — Interview Profiles
```

Recommended minimum size:

```text
900 x 650
```

### 9.1 Layout

Left pane:

- profile search;
- profile list;
- active indicator;
- `+ Add Profile`;
- duplicate optional;
- delete with confirmation.

Right pane:

- Profile Name;
- Company;
- Role Title;
- Full Job Description multi-line editor;
- `Analyse JD Locally` button;
- Role Context editor / extracted-line preview;
- Interview Notes editor;
- Matrix item emphasis selector;
- Save;
- Save & Activate.

### 9.2 Matrix item emphasis selector

Each eligible runtime KnowledgeItem should support exactly one state:

```text
None
Focus
Support
```

Show:

- title;
- category;
- ID;
- optional matched-score indicator after JD analysis.

Exclude boundary items from manual emphasis selection. Boundaries remain governed by normal retrieval triggers and Matrix truth.

### 9.3 Analyze JD behavior

`Analyse JD Locally`:

1. analyzes the current draft JD;
2. produces draft Focus/Support suggestions;
3. produces draft extractive Role Context;
4. does not save automatically;
5. does not activate automatically;
6. does not call OpenAI;
7. allows manual edits before Save.

For an existing dirty profile, re-analysis may replace the **draft** context/selection after a simple confirmation if necessary; persisted data remains untouched until Save.

---

## 10. Menu and active profile selection

Add a compact menu section, for example:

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

- selecting a profile persists `activeProfileID`;
- selecting None clears it;
- no app restart;
- no Realtime reconnect;
- no Matrix regeneration;
- next Option+Space uses the new active profile;
- profile switching while listening is allowed.

If no active profile exists, runtime behavior must be byte/semantically equivalent to the current profile-free path except for harmless diagnostics.

---

## 11. Retrieval integration

Do not replace the current deterministic retriever.

Extend its API to accept an optional runtime context:

```swift
retrieve(
    question: AssembledQuestion,
    route: QuestionRoute,
    interviewContext: ActiveInterviewContext?
)
```

### 11.1 Truth/safety precedence

Precedence remains:

```text
1. explicit boundary triggers
2. current-question lexical relevance
3. current route
4. Interview Profile relevance boost
5. item priority
6. profile/core fallback
```

Interview Profile must never override a boundary.

### 11.2 Tie-break boost

For normal specific questions:

```text
Focus item       small score boost, e.g. +4
Supporting item  smaller boost, e.g. +2
```

Important: this boost affects **ranking only after normal candidacy**.

It must not make an otherwise irrelevant item cross `minPrePriorityScore`.

That prevents a Warehouse profile from polluting a direct ERP/SAP question.

### 11.3 Broad/open-ended profile injection

For `route.primary == .openEnded` with an active profile:

- keep any genuine lexical candidates;
- ensure `profile.core` is available if present;
- add up to 3 missing Focus items, using profile order;
- if fewer than needed, optionally fill from Supporting items;
- remain within a small bounded context.

This is the main mechanism for role-tailored answers to:

- Tell me about yourself;
- Why this role?;
- Why should we hire you?;
- What are your strengths?;
- Tell me about your background.

### 11.4 No-match future/scenario fallback

If there are **no useful lexical candidates** and the route is `.hypothetical` or `.scenario`:

- keep the current `profile.core` fallback;
- with an active profile, add at most **one** Focus item.

This helps broad questions such as first-90-days without flooding a specific supplier-delay scenario.

If a scenario already has relevant lexical candidates, do not force profile items into the retrieved set.

### 11.5 Behavioural/personal/gap safety

For:

- `.behavioural`;
- `.personalExperience`;
- `.gapBridge`;

a no-match result must not force arbitrary Focus items merely because the active role values them.

Keep the current safe `profile.core` fallback and explicit boundary behavior.

A request for a specific past example still requires verified evidence.

### 11.6 Boundary invariants

Examples that must remain true regardless of active profile:

```text
SAP question
-> boundaries.systems still wins

MAPE/WAPE/Bias question
-> planning boundaries still included

formal tender/RFP
-> procurement boundary still included

WMS implementation/config/admin
-> warehouse boundary still included
```

Profile emphasis cannot suppress or rewrite these boundaries.

---

## 12. Prompt integration

Do not send `fullJobDescription`.

Add a compact role-side section to the existing input only when an active profile exists.

Recommended structure:

```text
ACTIVE INTERVIEW ROLE
Profile: Monday - Warehouse Manager
Company: Sydney Trains
Role: Warehouse Manager

ROLE CONTEXT — JOB-SIDE INFORMATION, NOT PERSONAL EVIDENCE
- ...
- ...
```

Optional:

```text
INTERVIEW NOTES — ROLE/PANEL CONTEXT, NOT PERSONAL EVIDENCE
...
```

### 12.1 Runtime context policy

To minimize tokens while allowing interview-specific delivery guidance:

- Company + Role header may be included for every reply when a profile is active.
- `interviewNotes` may also be included for every active-profile reply when the user uses them for compact panel/answer guidance such as response timing, STAR structure, or KPI memory cues. They remain role/panel context only and are never personal evidence.
- Full compact `roleContextLines` should be included for:
  - openEnded;
  - hypothetical;
  - scenario;
  - factualBackground when useful;
  - no-match fallback.
- For direct personalExperience / gapBridge / behavioural questions with strong retrieval, omit the longer role-context lines unless needed; compact Interview Notes may remain.
- Never exceed the runtime role-context cap.

The exact implementation may centralize this decision in PromptBuilder.

### 12.2 Answer Policy addition

Add only a compact generic rule. Do not create role-specific prompt blocks.

Required semantics:

```text
ACTIVE ROLE CONTEXT describes the job, not Fred.
Use it only to choose emphasis, ordering, and future-role framing.
Never convert a JD requirement or role description into Fred's personal experience.
For broad introduction/fit questions, lead with the verified experience most relevant to the active role.
For specific questions, the current question and verified evidence remain primary.
INTERVIEW NOTES are role/panel-side context, not personal evidence. They may override only default presentation choices such as answer timing, STAR structure, or concision; they never override verified evidence or boundaries.
```

Keep the rest of the existing compact Answer Policy intact.

### 12.3 Introduction length

Optional but recommended:

- normal answers remain about 25–45 seconds;
- broad introduction/background answers may target about 45–60 seconds;
- an active profile may deliberately request a different interview-specific presentation target in `interviewNotes` (for example 60–90 seconds for behavioural STAR answers).

Do not add verbose role summaries to every answer.

---

## 13. AppCoordinator integration

Recommended ownership:

```text
AppCoordinator
  owns KnowledgeStore
  owns KnowledgeRetriever
  owns InterviewProfileStore
```

On every reply request:

```text
activeContext = interviewProfileStore.runtimeSnapshot()

route = QuestionRouter.classify(question)

retrieved = knowledgeRetriever.retrieve(
    question: question,
    route: route,
    interviewContext: activeContext
)

request = promptBuilder.buildRequest(
    ...,
    interviewContext: activeContext
)
```

Do not perform profile persistence I/O inside `requestSuggestion`.

Do not access the full JD inside `requestSuggestion`.

---

## 14. Diagnostics

Add compact diagnostics without logging private content:

```text
PROFILE loaded count=<n> active=<id-or-none>
PROFILE activated id=<id>
PROFILE analysis focus=<n> support=<n> context_lines=<n>
ANSWER profile=<id-or-none> profile_mode=<none|tieBreak|openEnded|fallback> role_context_chars=<n>
```

Do not log:

- full JD;
- role-context text;
- interview notes;
- API key.

Diagnostics are for routing/latency verification only.

---

## 15. Failure behavior

The profile layer is optional enhancement, not a hard dependency.

If profile loading fails:

```text
InterviewAssist continues with current Matrix-only behavior.
```

If active profile contains stale item IDs:

- ignore stale IDs at runtime;
- retain company/role/role context;
- show warning in profile editor;
- do not fail answer generation.

If role context is empty:

- Company/Role still available;
- retrieval profile boosts still work;
- do not invent role details.

If the JD is empty:

- profile may still be created manually;
- local analyzer returns no suggestions;
- user can choose focus/support and enter context manually.

---

## 16. Performance budget

The live path must remain effectively unchanged in latency.

Targets:

```text
Profile snapshot access         in-memory, sub-ms
Profile relevance scoring      local, negligible vs current retrieval
Role-context construction      local string assembly
Additional network calls       0
Additional disk reads/hotkey   0
Full JD sent per answer         never
Realtime reconnection          never for profile switch
```

Prompt growth target:

```text
role header + compact context <= ~1,200 chars
```

The profile feature must not materially affect first-token latency.

---

## 17. File/module plan

Suggested new files:

```text
Sources/Stealth/InterviewProfile/InterviewProfile.swift
Sources/Stealth/InterviewProfile/InterviewProfilePersistence.swift
Sources/Stealth/InterviewProfile/InterviewProfileStore.swift
Sources/Stealth/InterviewProfile/JDProfileAnalyzer.swift
Sources/Stealth/InterviewProfile/InterviewProfileManagerView.swift
Sources/Stealth/InterviewProfile/InterviewProfileEditorView.swift
Sources/Stealth/InterviewProfile/ProfileItemSelectorView.swift
```

Expected focused modifications:

```text
StealthApp.swift
AppCoordinator.swift
KnowledgeRetriever.swift
PromptBuilder.swift
InterviewDiagnostics.swift
docs/ARCHITECTURE.md
README.md
```

Do not modify unless truly required:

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

Do not change:

```text
bundle ID          com.stealth.app
Keychain service   com.stealth.app
signing identity   Stealth Local Signing
target/module      Stealth
executable         Stealth
```

---

## 18. Test plan

Add dedicated tests.

### 18.1 Persistence

- empty/missing file loads safely;
- round trip preserves profiles;
- unsupported schema rejected safely;
- duplicate IDs rejected;
- active ID persists;
- invalid active ID normalizes safely;
- delete active profile clears active ID;
- atomic save round trip.

### 18.2 JD analyzer

- deterministic score/order;
- focus/support thresholds;
- boundary items excluded;
- `profile.core` excluded from suggestions;
- evidence-only keyword does not influence scoring;
- extracted role context consists only of JD-derived text;
- context ordering deterministic;
- caps enforced;
- empty JD returns empty analysis.

### 18.3 Retrieval

- no active profile preserves existing behavior;
- openEnded + active profile returns profile.core + relevant Focus items;
- support fills only when appropriate;
- Focus boost breaks ties but does not qualify an irrelevant item;
- direct ERP/SAP question under Warehouse profile remains ERP/SAP-focused;
- SAP boundary still wins;
- WMS boundary still wins;
- behavioural no-match does not force arbitrary focus evidence;
- hypothetical no-match gets profile.core + max one Focus item;
- scenario with strong lexical candidates is not polluted by profile forcing;
- stale profile item IDs are ignored.

### 18.4 Prompt

- active company/role header included;
- compact role context included only in allowed modes;
- full JD never appears in live prompt;
- role context is explicitly labeled job-side/not personal evidence;
- Answer Policy says JD requirements cannot become personal experience;
- no active profile preserves current prompt shape/semantics;
- runtime role context cap enforced.

### 18.5 Store/UI logic

- save profile;
- activate/deactivate;
- switching active profile changes runtime snapshot immediately;
- delete confirmation path;
- analysis updates draft only until Save.

Prefer pure/store tests over UI screenshot tests.

---

## 19. Regression requirements

All existing grounding behavior must remain green, especially:

- ERP/SAP;
- WMS;
- MAPE/WAPE/Bias;
- formal tender/RFP;
- S&OP/IBP;
- supplier-delay scenario;
- specific behavioural examples;
- no-retrieval profile.core fallback;
- consumed interviewer-turn protection;
- multi-part question handling;
- compact generic Answer Policy;
- Realtime session payload tests.

Do not alter the current:

```text
gpt-realtime-2.1
reasoning effort low
gpt-transcribe
languages ["en"]
keyword hints
24 kHz PCM16
700 ms VAD silence
500 ms prefix padding
manual Option+Space response
```

---

## 20. Manual acceptance scenarios

Create at least two profiles with the same Matrix.

### Profile A — warehouse / operations

Example role context:

```text
warehouse operations
WHS / safety
inventory control
team coordination
WMS / ERP
continuous improvement
```

Expected introduction emphasis:

```text
warehouse leadership / operations
-> inventory / WMS / WHS
-> broader planning / systems
```

### Profile B — planning / systems

Example role context:

```text
forecasting
replenishment
inventory analysis
ERP / systems
stakeholder management
continuous improvement
```

Expected introduction emphasis:

```text
planning / forecasting / inventory
-> purchasing / systems / analytics
-> warehouse foundation
```

Then test the same question under both profiles:

```text
Tell me about yourself.
```

The answers should use only verified facts but differ materially in ordering/emphasis.

Also test:

```text
What ERP systems have you used?
```

The answer should remain essentially profile-independent because the question itself is specific.

Test:

```text
What about SAP?
```

The explicit no-SAP boundary must win under both profiles.

Test:

```text
What would you focus on in your first 90 days?
```

The answer may use professional reasoning and active role context without inventing employer-specific systems/KPIs.

---

## 21. Acceptance criteria

Implementation is complete when:

1. multiple Interview Profiles can be created and persisted;
2. one profile can be active or None;
3. full JD is stored locally but never sent wholesale during live answering;
4. JD analysis is local/deterministic/no-network;
5. role-context extraction is extractive, not hallucinated;
6. focus/support Matrix item suggestions are generated locally and editable;
7. active profile affects broad/open-ended answer emphasis;
8. specific questions remain question-first;
9. explicit boundaries remain authoritative;
10. JD requirements never become personal evidence;
11. no second live model call is added;
12. no hotkey-time disk I/O is added;
13. switching profiles requires no restart/reconnect;
14. no active profile preserves current behavior;
15. all new unit tests pass;
16. existing no-Keychain regression suite remains green;
17. Debug and Release builds pass;
18. protected audio/Realtime/signing/Keychain identifiers remain unchanged;
19. manual A/B profile test shows materially different but equally grounded introductions.

---

## 22. Deferred ideas

Do not implement these in v1:

- LLM-generated JD summary;
- automatic web research on employer/company;
- embeddings/vector search;
- profile-specific transcription keyword mutation;
- profile-specific hardcoded answer scripts;
- cloud profile sync;
- resume/JD document upload parser;
- automatic interview-calendar switching.

The v1 architecture should leave room for these later without coupling them into the live answer path.
