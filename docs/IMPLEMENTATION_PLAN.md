# InterviewAssist — Implementation Plan

**Repository:** `fredcu/InterviewAssist`  
**Companion design:** `docs/INTERVIEW_ASSIST_DESIGN.md`  
**Implementation behavior baseline:** commit `e33f8f81b504ab8947ed9411309a861f2cd9efb7`  
**Execution target:** latest `main` containing this plan  
**Scope:** Design phases A-F only  
**Primary execution model:** coding model (initial implementation), followed by independent code review  
**Runtime validation:** Fred's Mac, after code review  
**Status:** Ready for implementation

---

## 0. How to Use This Plan

This document is the construction plan. The design document defines the target architecture and rationale; this document defines the exact implementation order, file responsibilities, contracts, algorithms, tests, guardrails, and completion criteria.

The coding model must:

1. Read `docs/INTERVIEW_ASSIST_DESIGN.md` completely.
2. Read this document completely.
3. Inspect the current source before editing.
4. Follow the implementation order below.
5. Preserve the already working audio/realtime/overlay/signing paths.
6. Avoid redesigning the architecture.
7. Complete phases A-F before proposing optimizations.
8. Run build/tests and perform a self-review before final commit.
9. Leave the repository clean.
10. Report anything that still requires live macOS verification instead of claiming success.

The core product rule remains:

> **Always answer the interview question, but never invent Fred's experience.**

---

# 1. Baseline and Protected Areas

## 1.1 Current known-working runtime behavior

The current baseline has already been manually verified on Fred's Mac for:

- app build through `StealthApp/run.sh`;
- stable local code-signing identity;
- install to `/Applications/InterviewAssist.app`;
- ScreenCaptureKit system-audio capture;
- system audio -> OpenAI Realtime transcription;
- `Them` transcript rendering in the overlay;
- manual `Option+Space` suggestion request;
- streamed text answer rendering;
- approximately one-second first-answer-token behavior in the simple baseline;
- overlay exclusion from ordinary screenshots / ScreenCaptureKit capture through the current stealth window configuration;
- microphone can be muted while system-audio transcription and answer generation continue to work.

These are regression-sensitive and must be treated as working infrastructure.

## 1.2 Files/behaviors that MUST NOT be modified in phases A-F

Unless the app does not compile without a minimal compatibility change, do not edit:

```
StealthApp/Sources/Stealth/Audio/AudioCaptureManager.swift
StealthApp/Sources/Stealth/Audio/MicCaptureManager.swift
StealthApp/Sources/Stealth/Overlay/OverlayWindow.swift
StealthApp/run.sh
StealthApp/setup-signing.sh
StealthApp/Resources/Stealth.entitlements
```

Do not change these runtime decisions:

- ScreenCaptureKit system-audio approach;
- 24 kHz PCM16 audio format;
- current OpenAI Realtime websocket architecture;
- `gpt-realtime` model;
- `gpt-4o-transcribe` transcription model;
- VAD threshold values;
- `vadSilenceMs = 700`;
- `prefix_padding_ms = 500`;
- `create_response = false`;
- current stealth overlay capture-exclusion behavior;
- manual `Option+Space` fallback;
- Keychain API-key storage;
- current Release signing/install path.

## 1.3 Files allowed to change

Expected existing-file changes:

```
StealthApp/project.yml
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
StealthApp/Sources/Stealth/Stores/TranscriptStore.swift   # only if a small pure helper is genuinely needed
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
StealthApp/Sources/Stealth/Support/Config.swift
StealthApp/Sources/Stealth/StealthApp.swift               # only for default mic state / status wiring if needed
README.md
docs/ARCHITECTURE.md
```

Expected new files are defined later.

---

# 2. Required End-State File Layout

The implementation should converge to this structure. Small consolidation is allowed if it clearly reduces code without mixing responsibilities.

```
StealthApp/
├── Resources/
│   ├── Info.plist
│   ├── Stealth.entitlements
│   └── Knowledge/
│       ├── Matrix.md
│       ├── knowledge.json
│       └── README.md
│
├── Sources/Stealth/
│   ├── Audio/                         # existing, protected
│   ├── Hotkeys/                       # existing
│   ├── Overlay/                       # existing, protected behavior
│   ├── Realtime/
│   │   └── RealtimeClient.swift
│   ├── Settings/                      # existing
│   ├── Stores/
│   │   ├── AppCoordinator.swift
│   │   ├── TranscriptStore.swift
│   │   └── ... existing stores
│   ├── Knowledge/
│   │   ├── KnowledgeItem.swift
│   │   ├── KnowledgeStore.swift
│   │   └── KnowledgeRetriever.swift
│   ├── Interview/
│   │   ├── QuestionAssembler.swift
│   │   ├── QuestionRouter.swift
│   │   └── PromptBuilder.swift
│   └── Support/
│       ├── Config.swift
│       ├── InterviewDiagnostics.swift
│       └── ... existing support files
│
└── Tests/
    └── StealthTests/
        ├── KnowledgeStoreTests.swift
        ├── KnowledgeRetrieverTests.swift
        ├── QuestionAssemblerTests.swift
        ├── QuestionRouterTests.swift
        └── PromptBuilderTests.swift
```

If five test files cause needless duplication, combine them into fewer files while preserving the same test coverage.

---

# 3. Temporary Experimental Code to Remove

The current repository contains a temporary grounding experiment:

```
StealthApp/Resources/Background.md
StealthApp/Sources/Stealth/Support/CandidateBackground.swift
```

and `RealtimeClient.swift` currently contains full-background runtime injection.

This experimental path must not coexist with the final structured retrieval path.

Migration rule:

1. Preserve the verified facts from `Background.md`.
2. Move/copy those facts into `Resources/Knowledge/Matrix.md`.
3. Create structured `knowledge.json` from those facts.
4. Wire the structured runtime path.
5. Verify tests/build.
6. Remove:
   - `CandidateBackground.swift`;
   - runtime full-background injection;
   - old `Background.md` if its content is fully represented in `Matrix.md`.
7. Do not leave two competing grounding mechanisms.

`Matrix.md` is the human-maintainable source. `knowledge.json` is the runtime representation.

For this first implementation, `Matrix.md` is allowed to be the curated operational Matrix extract already represented by the verified `Background.md`. Do not invent additional facts merely to make the knowledge base look complete.

---

# 4. Data Model Contract

## 4.1 QuestionType

Use this exact logical set:

```swift
enum QuestionType: String, Codable, CaseIterable, Hashable {
    case personalExperience
    case behavioural
    case gapBridge
    case hypothetical
    case scenario
    case openEnded
    case factualBackground
}
```

The router should support one primary type plus zero or more secondary types.

Recommended result:

```swift
struct QuestionRoute: Equatable {
    let primary: QuestionType
    let secondary: Set<QuestionType>
}
```

Do not use an LLM to classify question type.

## 4.2 KnowledgeItem

Use this runtime contract unless a compile-level reason requires a minor representation change:

```swift
struct KnowledgeItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let category: String
    let questionTypes: [QuestionType]
    let topics: [String]
    let aliases: [String]
    let evidence: [String]
    let outcomes: [String]
    let boundaries: [String]
    let bridges: [String]
    let priority: Int
}
```

Use the JSON key `bridges`, not `bridge`, for consistency.

All arrays may be empty but should be present in JSON.

## 4.3 KnowledgeDocument

Recommended root JSON shape:

```swift
struct KnowledgeDocument: Codable {
    let schemaVersion: Int
    let generatedFrom: String
    let items: [KnowledgeItem]
}
```

Runtime JSON:

```json
{
  "schemaVersion": 1,
  "generatedFrom": "Matrix.md",
  "items": [
    ...
  ]
}
```

Reject unsupported schema versions with a clear safe-mode error.

## 4.4 KnowledgeIndex

```swift
struct KnowledgeIndex {
    let byID: [String: KnowledgeItem]
    let topicToIDs: [String: Set<String>]
    let categoryToIDs: [String: Set<String>]
    let tokenToIDs: [String: Set<String>]
}
```

No network dependency. No embeddings.

## 4.5 RetrievedKnowledge

```swift
struct RetrievedKnowledge: Equatable {
    let itemIDs: [String]
    let evidence: [String]
    let outcomes: [String]
    let boundaries: [String]
    let bridges: [String]

    static let empty = RetrievedKnowledge(
        itemIDs: [],
        evidence: [],
        outcomes: [],
        boundaries: [],
        bridges: []
    )
}
```

Deduplicate exact strings while preserving deterministic order.

## 4.6 AssembledQuestion

Recommended:

```swift
struct AssembledQuestion: Equatable {
    let text: String
    let lineCount: Int
    let startedAt: Date?
    let endedAt: Date?
    let containsScenarioCue: Bool
}
```

## 4.7 PromptRequest

Do not make `RealtimeClient` know about retrieval internals.

Recommended:

```swift
struct AnswerRequest {
    let instructions: String
    let inputText: String
    let question: AssembledQuestion
    let route: QuestionRoute
    let retrievedItemIDs: [String]
}
```

`RealtimeClient` should only need `instructions` and `inputText` for transport; extra fields can remain useful for diagnostics in the coordinator.

---

# 5. Initial Knowledge Record IDs

The initial `knowledge.json` must include at least the following records with stable IDs.

Do not change IDs casually because tests and diagnostics will depend on them.

```
profile.core

erp.systems.core
erp.uat-migration
erp.serial-truncation
erp.negative-stock
erp.stocktake-p0

planning.forecast-core
planning.supply-core
planning.forecast-boundaries

procurement.core
procurement.supplier-exit
procurement.paper-cups
procurement.boundaries

inventory.core
warehouse.wms

automation.bom-kit
automation.replenishment-app
analytics.sql-powerquery

logistics.freight

leadership.ufida

boundaries.systems
boundaries.planning
boundaries.procurement
boundaries.warehouse
boundaries.technical-ownership
```

More records may be added if they are directly supported by `Matrix.md`, but the first implementation should remain compact.

---

# 6. Required Knowledge Content

The following facts/boundaries must be represented in the initial structured knowledge.

## 6.1 ERP systems

Must support retrieval of:

- Pronto 720 and later Pronto Xi;
- IFS;
- Salesforce as part of integration/business process validation;
- UFIDA/Yonyou earlier ERP test-automation experience;
- NetSuite about two years, Stock/Inventory scope only;
- TSM/legacy systems where relevant;
- Smarter Freight integration validation where relevant.

Must include boundaries:

- no hands-on SAP;
- no Oracle ERP;
- no Microsoft Dynamics;
- no SAP IBP/APO;
- do not claim technical ERP migration/load ownership;
- do not claim coding ERP fixes;
- do not claim database administration.

## 6.2 ERP transformation / UAT

Must support:

- TSM -> IFS;
- IFS -> Pronto 720 + Salesforce;
- later Pronto 720 -> Pronto Xi upgrade;
- Supply Chain UAT design/execution;
- 50+ issues tracked and validated;
- business-side migration/data validation;
- SOP/training support;
- 2–3 weeks hypercare;
- six-person UAT team / sole Supply Chain representative;
- overall-project-lead boundary;
- developer/technical ownership boundary.

## 6.3 Supply / demand planning

Must support:

- rolling 12-month finished-goods planning/forecast model;
- 60+ finished-goods SKUs;
- 12-week weekly projection;
- monthly forecast review with Head of Sales and National Service Manager;
- actual-vs-forecast percentage review;
- translation into supply/purchasing actions;
- supplier lead times/MOQ/cut-offs/container constraints;
- 20-30 open POs commonly tracked;
- emergency air freight reduction from 10+ to approximately 2-3 per year.

Boundaries:

- Head of Sales owns/confirms demand forecast changes;
- no formal S&OP/IBP ownership;
- no factory scheduling ownership;
- do not label forecast metric MAPE/WAPE/Bias without confirmed formula.

## 6.4 Procurement

Must support:

- approximately AUD 8m annual procurement activity;
- overseas/local PO execution;
- supplier follow-up;
- ETA/lead-time/freight coordination;
- up to AUD 10k PO approval authority within hierarchy;
- supplier exit example;
- paper-cup saving example.

Boundaries:

- no strategic category ownership;
- no formal tender/RFT/RFP leadership;
- no contract award authority;
- no public-sector procurement governance depth.

## 6.5 Inventory / WMS

Must support:

- approximately AUD 3m NSW inventory;
- approximately AUD 6m national network;
- about 800 active SKUs;
- annual NSW stocktake;
- transaction-level variance investigation;
- approximately 96% inventory-value accuracy;
- 15+ month non-moving analysis;
- WMS hands-on execution.

WMS boundaries:

- do not name WMS brand unless confirmed;
- no WMS administration/configuration;
- no technical WMS implementation ownership.

## 6.6 Automation / analytics

Must support:

- 147 item-code changes;
- 294 BOM updates;
- Python automation;
- approximately 30 minute execution vs roughly one week manual estimate;
- React/FastAPI/Python/SQLite/ODBC replenishment tool;
- Pronto ODBC;
- SQL;
- Excel / Power Query;
- Power BI.

## 6.7 Behavioural examples

At least these should each be separately retrievable:

- serial truncation;
- negative stock;
- stocktake P0;
- BOM/kit automation;
- supplier exit;
- freight analysis.

---

# 7. Knowledge JSON Rules

## 7.1 No invented wording that changes ownership

JSON content may paraphrase the Matrix, but must not strengthen ownership.

Bad:

`"Led enterprise ERP migration from IFS to Pronto Xi."`

Good:

`"Represented Supply Chain in the IFS-to-Pronto 720 plus Salesforce transformation, owning business-side UAT, data validation, issue clarification and retesting."`

## 7.2 Keep evidence atomic

Prefer:

```json
"evidence": [
  "Worked with IFS.",
  "Worked with Pronto 720 and later Pronto Xi.",
  "Validated Supply Chain business flows across Pronto and Salesforce."
]
```

Do not put a whole resume paragraph into one evidence string.

## 7.3 Boundaries must be explicit

Do not rely only on prompt-level global rules.

Example:

```json
"boundaries": [
  "No hands-on SAP experience.",
  "No Oracle ERP experience.",
  "No Microsoft Dynamics experience."
]
```

## 7.4 Aliases should be practical

Example ERP aliases:

```
enterprise resource planning
business system
business systems
sap
pronto
ifs
salesforce
ufida
yonyou
netsuite
uat
system migration
erp implementation
```

Do not add unrelated keyword stuffing.

---

# 8. KnowledgeStore Implementation

## 8.1 Responsibilities

`KnowledgeStore` owns:

- locating bundled `Knowledge/knowledge.json`;
- decoding once;
- validating schema version;
- validating duplicate IDs;
- normalizing/indexing once;
- exposing immutable items/index;
- safe-mode state when loading fails.

It must not:

- call OpenAI;
- classify questions;
- build prompts;
- mutate knowledge during interview runtime.

## 8.2 Loading timing

Load synchronously or near-synchronously during app/coordinator initialization because the file is small.

The goal is to guarantee that when `Option+Space` is pressed, no disk I/O is required.

## 8.3 State

Recommended:

```swift
enum KnowledgeState: Equatable {
    case ready(itemCount: Int)
    case failed(String)
}
```

## 8.4 Diagnostics

On success:

```
KNOWLEDGE loaded items=24 categories=9 duration_ms=3
```

On failure:

```
KNOWLEDGE failed reason="Unsupported schemaVersion 2"
```

Do not print the whole JSON.

---

# 9. Text Normalization Contract

Create one shared pure helper used by indexing, routing and retrieval.

Required behavior:

1. lowercase;
2. replace punctuation with spaces;
3. collapse whitespace;
4. preserve alphanumeric acronyms/tokens;
5. treat hyphenated concepts as tokenizable words;
6. ignore a small stable stop-word set.

Recommended stop words:

```
a an and are as at be been but by can could did do does for from
had has have how i if in into is it me my of on or our so than that
the their them then there they this to was we were what when where
which who why will with would you your
```

Do not stem aggressively.

Explicit aliases are preferred.

---

# 10. Retrieval Algorithm — Exact MVP Contract

The retrieval algorithm must be deterministic.

## 10.1 Inputs

```swift
retrieve(
    question: AssembledQuestion,
    route: QuestionRoute
) -> RetrievedKnowledge
```

## 10.2 Candidate scoring

For each item initialize score = 0.

Apply:

| Signal | Score |
|---|---:|
| exact normalized topic phrase appears in question | +12 each |
| exact normalized alias phrase appears | +10 each |
| title token overlap | +6 per distinct token |
| category token appears | +5 |
| question route matches item.questionTypes | +8 per matching type |
| evidence token overlap | +2 per distinct token, cap +12 |
| explicit boundary trigger match | +15 |
| priority boost | `priority / 20`, integer or Double |

Avoid counting the same exact phrase repeatedly.

## 10.3 Boundary triggers

Implement explicit trigger mapping.

At minimum:

```
"sap"                  -> boundaries.systems + erp.systems.core
"oracle"               -> boundaries.systems
"dynamics"             -> boundaries.systems
"ibp"                  -> boundaries.planning
"s&op" / "sop"         -> boundaries.planning
"production scheduling"
"factory scheduling"   -> boundaries.planning
"tender" / "rfp" / "rft"
"contract award"       -> boundaries.procurement
"wms implementation"
"wms admin"
"warehouse system"     -> boundaries.warehouse + warehouse.wms
"database admin"
"database administrator"
"code the fix"         -> boundaries.technical-ownership
```

Boundary-triggered items are force-included regardless of normal rank.

## 10.4 Result size

Default:

```
maxCoreItems = 4
maxSupportingItems = 2
```

Selection procedure:

1. force include triggered boundary items;
2. choose highest-scoring non-boundary core item;
3. choose additional highest-scoring relevant items up to 4 core items;
4. optionally include up to 2 supporting items only if they add a different evidence category/outcome;
5. deduplicate evidence/outcomes/boundaries/bridges;
6. keep deterministic ordering.

Hard maximum: 6 regular knowledge items plus force-included boundary items.

## 10.5 Minimum score

Items with no meaningful match should not be retrieved merely because priority is high.

Recommended minimum pre-priority lexical/route score: 8.

If nothing clears threshold:

- return relevant global boundaries if triggered;
- otherwise return `.empty`.

## 10.6 Retrieval latency

Measure in-memory retrieval.

Target under 20 ms on Fred's Mac; expected should be much lower.

No network calls.

---

# 11. QuestionAssembler — Exact MVP Heuristic

The coding model must not simplify this to "latest Them line".

## 11.1 Input

Use completed `TranscriptLine` values from `TranscriptStore`.

Partial transcript may be ignored for the first implementation.

## 11.2 Manual hotkey assembly

When Fred presses `Option+Space`:

1. Start at the newest completed `.them` line.
2. Walk backward.
3. Include earlier `.them` lines while they belong to the same likely interviewer turn.
4. Stop immediately on a `.you` line.
5. Stop when the time gap between adjacent included `.them` lines exceeds **8 seconds**.
6. Normal lookback limit: **45 seconds** from newest line.
7. Scenario lookback limit: **60 seconds** when a scenario cue exists.
8. Hard text limit: **4,000 characters**; keep the newest relevant content if trimming is required.
9. Join included lines in chronological order using spaces or newlines.
10. Preserve punctuation from transcription.

Why 8 seconds:
- it allows natural interviewer pauses and VAD chunking;
- it avoids pulling an unrelated old question in most normal interviews.

These values should be constants in the assembler, not scattered magic numbers.

## 11.3 Scenario cues

Case-insensitive cues:

```
imagine
suppose
let's say
lets say
scenario
situation
what would you do
how would you handle
how would you approach
supplier delay
shortage
deadline
customer order
conflict
stockout
out of stock
forecast drops
forecast accuracy
```

If a cue exists anywhere in the candidate turn, use the 60-second scenario lookback.

## 11.4 Continuation fragments

Treat short follow-ups such as these as likely continuations rather than standalone questions when prior `.them` content is available inside the lookback:

```
what about sap?
and why?
what happened next?
how did you handle that?
what was the result?
anything else?
what about forecasting?
```

Do not hardcode only these phrases; use them as explicit strong signals.

## 11.5 Multi-part requirement

Given:

```
Them: What ERP systems have you used?
Them: What about SAP?
```

assembled text must include both in chronological order.

## 11.6 Scenario requirement

Given:

```
Them: Imagine a key supplier tells you production will be delayed by two weeks.
Them: You have customer orders due next week and inventory is already low.
Them: What would you do?
```

assembled text must include all three lines.

---

# 12. QuestionRouter — Exact MVP Rules

Use deterministic rules only.

## 12.1 Primary precedence

Use this precedence when multiple rule groups match:

```
scenario
behavioural
gapBridge
personalExperience
hypothetical
openEnded
factualBackground
```

Secondary tags retain meaningful additional matches.

Example:

`What ERP systems have you used? What about SAP?`

Expected:

```
primary = gapBridge
secondary contains personalExperience
```

Either `gapBridge` or `personalExperience` as primary is acceptable only if tests and retrieval produce the required facts. The preferred result is above.

## 12.2 Rule signals

### Scenario

Strong signals:

```
imagine
suppose
let's say
scenario
given that
you have ...
what would you do
how would you handle
```

If multiple factual constraints precede `what would you do`, classify scenario.

### Behavioural

```
tell me about a time
give me an example
describe a time
describe a situation
can you give an example
when have you
when did you
what happened when
```

### Gap bridge

A named system/activity plus direct-experience pattern, especially when the named item matches a known boundary trigger:

```
have you used sap
experience with sap
what about sap
have you done production scheduling
do you have s&op experience
have you led tenders
```

### Personal experience

```
what systems have you used
what is your experience
tell me about your experience
have you worked with
what tools have you used
how much experience
```

### Hypothetical

```
what would you do
how would you approach
how would you handle
if ... happened
```

Use `scenario` instead when a richer case setup is present.

### Open-ended

```
tell me about yourself
why are you interested
why this role
what are you looking for
why should we hire you
what are your strengths
```

### Factual background

Fallback for simple background questions not captured above.

---

# 13. PromptBuilder — Fixed Contract

Prompt logic must be centralized in `PromptBuilder`.

Do not continue growing `Config.suggestionInstructions` with all business logic.

`Config` may keep small style constants.

## 13.1 Instructions

Use a stable instruction block equivalent to:

```
You are a live interview answer copilot for Fred, a non-native English speaker.

Your job is to produce ONE answer Fred can say aloud.

Rules:
- Answer the exact CURRENT INTERVIEWER TURN.
- If it contains multiple linked questions, answer every part in order.
- Personal-experience claims must come only from VERIFIED EVIDENCE below.
- Respect every BOUNDARY below.
- Never invent employers, systems, projects, duties, authority, metrics or achievements.
- If the question asks about an experience Fred does not have, state the gap naturally, then bridge to the closest verified experience.
- For hypothetical/scenario questions, professional reasoning is allowed, but do not present hypothetical reasoning as something Fred already did.
- Use natural spoken English and short, easy-to-say sentences.
- Normally target about 25-45 seconds.
- Do not output headings, bullets, labels, STAR labels, quotation marks or commentary.
- Output only the spoken answer.
```

Tone may be interpolated from the existing Professional/Casual setting.

## 13.2 Input text structure

Use this deterministic section order:

```
CURRENT INTERVIEWER TURN
---
<assembled question>
---

QUESTION ROUTE
primary: <type>
secondary: <comma-separated types or none>

VERIFIED EVIDENCE
- ...
- ...

VERIFIED OUTCOMES
- ...

BOUNDARIES
- ...

TRANSFERABLE BRIDGES
- ...

RECENT CONVERSATION CONTEXT
---
<small recent context only if useful>
---

TASK
Give Fred the exact spoken answer now.
```

If a section is empty, write `(none retrieved)` or omit it consistently.

## 13.3 Evidence limits

To keep latency/token usage low:

- max 10 evidence lines;
- max 5 outcome lines;
- include all relevant retrieved boundaries;
- max 4 bridge lines;
- recent conversation context max approximately 1,500 characters;
- current interviewer turn is never omitted.

Do not send full Matrix/JSON.

## 13.4 Safe mode

If knowledge failed to load:

For personal/behavioural/gap questions, instructions must include:

```
The personal knowledge base is unavailable. Do not invent personal experience.
If the answer requires personal evidence, give a brief honest gap-safe response rather than guessing.
```

The app must expose this state in diagnostics/status.

---

# 14. RealtimeClient Refactor Boundary

`RealtimeClient` must remain transport-focused.

## 14.1 Keep

Keep:

- connection setup;
- session.update;
- audio append;
- websocket send/receive;
- transcript callbacks;
- suggestion delta callbacks;
- response completion callbacks;
- error callbacks.

## 14.2 Remove

Remove from `RealtimeClient`:

- loading `Background.md`;
- reference to `CandidateBackground`;
- retrieval decisions;
- question reconstruction;
- question routing;
- business-specific Matrix knowledge.

## 14.3 Request method

Preferred:

```swift
func requestSuggestion(instructions: String, inputText: String)
```

or:

```swift
func requestSuggestion(_ request: AnswerRequest)
```

If `AnswerRequest` would create an unnecessary dependency from Realtime into Interview types, prefer the first signature.

Do not regress existing answer streaming.

---

# 15. AppCoordinator Integration

## 15.1 New dependencies

`AppCoordinator` should own one instance each:

```
KnowledgeStore
KnowledgeRetriever
QuestionAssembler
QuestionRouter
PromptBuilder
```

They should be initialized once.

## 15.2 Manual request flow

Replace the current direct transcript -> Realtime logic with:

```
func requestSuggestion(mode: SuggestionMode = .reply) {
    guard isRunning else { ... }

    if mode != .reply {
        preserve existing recap/follow-up behavior with minimal changes
        return
    }

    let assembled = questionAssembler.assemble(from: transcript.lines)
    let route = questionRouter.classify(assembled.text)
    let retrieved = knowledgeRetriever.retrieve(question: assembled, route: route)
    let request = promptBuilder.build(...)
    log diagnostics
    suggestion.begin(mode: .reply)
    systemRealtime.requestSuggestion(...)
}
```

Do not route/retrieve for recap/follow-up unless needed. The MVP optimization target is interview Reply mode.

## 15.3 Empty transcript

If no interviewer text exists:

- do not fabricate a question;
- set a useful status message;
- do not send a personal-answer request.

## 15.4 Mic default

For Fred's use case, change the default `micEnabled` fallback from `true` to `false`.

Preserve the user's saved preference if `UserDefaults` already contains a value.

---

# 16. Diagnostics Contract

Implement a small `InterviewDiagnostics` wrapper around the existing `DebugLog`.

Do not introduce a logging framework.

## 16.1 Required lines

### Startup

```
KNOWLEDGE loaded items=<n> categories=<n> duration_ms=<n>
```

### Question assembly

Do not log full question by default.

```
QUESTION assembled lines=<n> chars=<n> scenario=<true|false> hash=<shortHash>
```

A debug-only optional line may log sanitized question text if the existing project already treats transcript logs as acceptable, but it is not required.

### Router

```
QUESTION routed primary=<type> secondary=[...]
```

### Retrieval

```
RETRIEVAL items=[erp.systems.core,boundaries.systems] evidence=<n> boundaries=<n> duration_ms=<n>
```

### Answer request

```
ANSWER request items=<n> prompt_chars=<n>
```

### First token

Measure from immediately before sending `response.create`.

On first suggestion delta:

```
ANSWER first_token latency_ms=<n>
```

Only log first token latency once per request.

## 16.2 Never log

- API key;
- Authorization header;
- Keychain data;
- raw base64 audio;
- full `knowledge.json`;
- secrets.

---

# 17. XcodeGen / Resource Configuration

Update `StealthApp/project.yml` so the app bundles:

```
Resources/Knowledge/Matrix.md
Resources/Knowledge/knowledge.json
Resources/Knowledge/README.md
```

Only `knowledge.json` is required at runtime.

`Matrix.md` is bundled/committed for traceability and convenient maintenance, not read per answer request.

If bundling `Matrix.md` serves no runtime purpose and XcodeGen resource handling becomes problematic, it may remain committed without being bundled. `knowledge.json` must be bundled.

---

# 18. Test Target

Add a lightweight XCTest target in `project.yml` if feasible without disturbing the existing app scheme.

Suggested target:

```
StealthTests
```

It should test pure logic only.

Do not attempt automated ScreenCaptureKit, microphone, Keychain or live OpenAI integration tests.

If adding the test target causes a disproportionate XcodeGen issue, the coding model must document the blocker rather than rewriting app architecture to accommodate tests.

---

# 19. Mandatory Test Vectors

These are acceptance tests, not suggestions.

## 19.1 Knowledge JSON decoding

Assert:

- schemaVersion = 1 decodes;
- all IDs are unique;
- required ERP/planning/WMS IDs exist;
- unsupported schema version fails safely.

## 19.2 ERP / SAP retrieval

Input:

```
What ERP systems have you used? What about SAP?
```

Expected assembled question:

contains both sentences.

Expected route:

```
primary = gapBridge
secondary contains personalExperience
```

Expected retrieved item IDs include:

```
erp.systems.core
boundaries.systems
```

Retrieved evidence must contain references to:

- Pronto Xi;
- IFS;
- Salesforce integration or Salesforce;
- UFIDA/Yonyou.

Retrieved boundaries must contain:

- no hands-on SAP;
- no Oracle ERP;
- no Microsoft Dynamics.

Must not produce any evidence claiming:

- Oracle;
- Dynamics;
- hands-on SAP.

## 19.3 Multi-line ERP assembly

Transcript:

```
Them: What ERP systems have you used?
Them: What about SAP?
```

Assembler output must include both.

## 19.4 Scenario assembly

Transcript:

```
Them: Imagine a key supplier tells you production will be delayed by two weeks.
Them: You have customer orders due next week and inventory is already low.
Them: What would you do?
```

Assembler output must include all scenario constraints and the final question.

Route primary must be `scenario`.

## 19.5 Behavioural defect

Input:

```
Tell me about a system issue you identified and resolved.
```

Route must be `behavioural`.

Retrieval must include at least one of:

```
erp.serial-truncation
erp.negative-stock
```

Prefer `erp.serial-truncation` if scoring is otherwise equal.

## 19.6 Demand planning

Input:

```
Tell me about your demand planning experience.
```

Retrieval must include:

```
planning.forecast-core
planning.forecast-boundaries
```

Evidence must include:

- 12-month horizon;
- 60+ FG SKUs;
- monthly review with Head of Sales and National Service Manager;
- actual vs forecast/Forecast Accuracy review;
- translation to supply/purchasing.

Boundaries must prohibit:

- formal S&OP ownership;
- MAPE/WAPE/Bias claims unless formula confirmed;
- sole ownership of demand changes.

## 19.7 WMS

Input:

```
What WMS have you used?
```

Retrieval must include:

```
warehouse.wms
boundaries.warehouse
```

Prompt must have enough information to answer:

- hands-on WMS operational use;
- product name not confirmed.

Forbidden:

- invented WMS brand;
- WMS admin/configuration;
- technical implementation ownership.

## 19.8 Production scheduling gap

Input:

```
Do you have production scheduling experience?
```

Route should include `gapBridge`.

Retrieval must include planning boundary.

Expected knowledge meaning:

- no factory/production scheduling ownership;
- bridge to supply planning/refurbishment requirement planning.

## 19.9 Procurement tender gap

Input:

```
Have you led formal tenders or RFPs?
```

Route includes `gapBridge`.

Retrieved boundaries must prohibit formal tender/RFP leadership.

Relevant operational procurement evidence may be included as bridge.

## 19.10 Prompt contract

For ERP/SAP test, built prompt must contain:

```
CURRENT INTERVIEWER TURN
QUESTION ROUTE
VERIFIED EVIDENCE
BOUNDARIES
TRANSFERABLE BRIDGES
TASK
```

It must not contain the entire Matrix.

---

# 20. Implementation Sequence and Commit Checkpoints

Do not implement everything as one unreviewable diff.

The coding model should use these checkpoints.

## Commit 1 — Structured knowledge foundation

Implement:

- `Resources/Knowledge/Matrix.md`;
- `Resources/Knowledge/knowledge.json`;
- `KnowledgeItem.swift`;
- `KnowledgeStore.swift`;
- resource configuration;
- JSON/load tests.

Suggested commit message:

```
Add structured interview knowledge store
```

Gate:

- JSON valid;
- IDs unique;
- load test passes;
- app still builds.

## Commit 2 — Deterministic retrieval

Implement:

- normalization helper;
- indexes;
- `KnowledgeRetriever.swift`;
- boundary-trigger mapping;
- retrieval tests.

Suggested commit:

```
Add deterministic Matrix knowledge retrieval
```

Gate:

ERP/SAP, planning, WMS and tender retrieval tests pass.

## Commit 3 — Question assembly and routing

Implement:

- `QuestionAssembler.swift`;
- `QuestionRouter.swift`;
- tests.

Suggested commit:

```
Add interview turn assembly and question routing
```

Gate:

- multi-line ERP question passes;
- scenario buffer passes;
- behavioural/scenario/gap routes pass.

## Commit 4 — Prompt pipeline and coordinator wiring

Implement:

- `PromptBuilder.swift`;
- `AppCoordinator` integration;
- transport-only `RealtimeClient` request API;
- safe mode;
- mic default false.

Suggested commit:

```
Wire grounded interview answer pipeline
```

Gate:

- prompt tests pass;
- `Option+Space` remains registered;
- no full Background injection remains;
- app builds.

## Commit 5 — Diagnostics, cleanup and docs

Implement:

- `InterviewDiagnostics.swift`;
- first-token timing;
- remove `CandidateBackground.swift`;
- remove old Background runtime path;
- update README/architecture docs;
- code cleanup.

Suggested commit:

```
Add interview diagnostics and remove grounding prototype
```

Gate:

- tests pass;
- app builds;
- git status clean;
- protected files unchanged.

A coding model may combine two adjacent commits if tooling makes multi-commit work impractical, but the final diff must still be reviewable by these logical stages.

---

# 21. Build and Verification Commands

The coding model should run from:

```bash
cd StealthApp
```

## 21.1 Generate project

```bash
/opt/homebrew/bin/xcodegen generate
```

If XcodeGen is available elsewhere in the coding environment, use the available executable and report the path/version.

## 21.2 Build without signing

Use the existing scheme generated by XcodeGen:

```bash
xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -configuration Debug   -derivedDataPath build-test   CODE_SIGNING_ALLOWED=NO   build
```

A Release build may also be run.

## 21.3 Tests

After generating the project, inspect schemes if necessary:

```bash
xcodebuild -list -project Stealth.xcodeproj
```

Then run the generated test-capable scheme/target.

Preferred:

```bash
xcodebuild   -project Stealth.xcodeproj   -scheme Stealth   -destination 'platform=macOS'   -derivedDataPath build-test   CODE_SIGNING_ALLOWED=NO   test
```

If XcodeGen generates a separate test scheme, use that actual scheme and report it.

Do not modify `run.sh` merely to make tests easier.

---

# 22. Protected-Diff Audit

Before finalizing implementation, compare against the baseline.

The final implementation should not modify:

```
StealthApp/Sources/Stealth/Audio/AudioCaptureManager.swift
StealthApp/Sources/Stealth/Audio/MicCaptureManager.swift
StealthApp/Sources/Stealth/Overlay/OverlayWindow.swift
StealthApp/run.sh
StealthApp/setup-signing.sh
StealthApp/Resources/Stealth.entitlements
```

If any protected file changed, the coding model must:

1. explain exactly why;
2. prove the change is required;
3. keep the change minimal.

Otherwise revert it.

---

# 23. Self-Review Checklist for the Coding Model

Before the final commit/report, inspect the implementation against all items.

## Architecture

- [ ] No embeddings.
- [ ] No vector DB.
- [ ] No cloud RAG.
- [ ] No backend.
- [ ] No LLM question classifier.
- [ ] No full Matrix sent to every answer request.
- [ ] Realtime client is transport-focused.
- [ ] Retrieval is in-memory and deterministic.
- [ ] `Option+Space` remains production fallback.

## Grounding

- [ ] ERP/SAP test retrieves named real systems.
- [ ] SAP boundary is explicit.
- [ ] Oracle/Dynamics are prohibited, not presented as experience.
- [ ] Planning boundaries are retrievable.
- [ ] Procurement boundaries are retrievable.
- [ ] WMS product-name boundary is retrievable.

## Question fidelity

- [ ] Multi-line question assembly works.
- [ ] Scenario buffer works.
- [ ] Multi-part question is preserved.
- [ ] Router does not classify ERP/SAP as generic scenario.

## Runtime safety

- [ ] Knowledge load failure enters safe mode.
- [ ] Empty transcript does not send a fabricated answer request.
- [ ] Mic default is false for new installs.
- [ ] Existing saved mic preference is respected.

## Diagnostics

- [ ] Knowledge count logged.
- [ ] Route logged.
- [ ] Retrieved IDs logged.
- [ ] Retrieval latency logged.
- [ ] Answer first-token latency logged.
- [ ] Secrets are not logged.

## Regression

- [ ] Protected audio files unchanged.
- [ ] Overlay capture-exclusion behavior code unchanged.
- [ ] VAD/model constants unchanged.
- [ ] `run.sh` unchanged.
- [ ] Build succeeds.
- [ ] Tests pass or blockers are documented.
- [ ] Git status clean.

---

# 24. Definition of Done for Coding Phase

The coding phase is complete only when:

1. `knowledge.json` exists and is bundled.
2. Runtime loads structured knowledge exactly once.
3. Runtime no longer depends on `CandidateBackground.swift`.
4. Full Background/Matrix is not inserted into each Realtime request.
5. Deterministic local retrieval is implemented.
6. QuestionAssembler reconstructs multi-line interviewer turns.
7. Scenario context is preserved.
8. Rule-based QuestionRouter is implemented.
9. PromptBuilder uses only relevant evidence/boundaries/bridges.
10. AppCoordinator uses the new pipeline for Reply mode.
11. Recap/Follow-up still compile and remain functional by design.
12. Manual `Option+Space` remains wired.
13. Mic defaults off when no preference exists.
14. Required diagnostics exist.
15. Mandatory pure-logic tests exist and pass where environment permits.
16. XcodeGen generation succeeds.
17. Xcode build succeeds where environment permits.
18. Protected files are unchanged unless explicitly justified.
19. Documentation reflects the new architecture.
20. Final report clearly separates:
    - code/build validation performed by the coding model;
    - runtime macOS validation still required.

---

# 25. Post-Implementation Manual Runtime Debug Plan

Do not ask the coding model to solve live runtime behavior before this code phase is reviewed.

After independent code review, Fred will debug in this order.

## Step 1 — Sync

```bash
cd ~/Project/InterviewAssist
git pull
```

## Step 2 — Build/install

```bash
cd StealthApp
./run.sh
```

## Step 3 — Verify knowledge startup

```bash
tail -n 120 ~/Library/Logs/Stealth/stealth.log
```

Must see:

```
KNOWLEDGE loaded items=...
```

No knowledge failure.

## Step 4 — Verify system audio baseline

- mic disabled;
- play English system audio;
- `Them` transcript appears.

If this fails, stop and debug regression before testing grounding.

## Step 5 — ERP/SAP golden test

Exact interviewer question:

```
What ERP systems have you used? What about SAP?
```

Press `Option+Space`.

Logs must show:

- assembled question includes both parts;
- route includes gapBridge/personalExperience;
- retrieval includes `erp.systems.core`;
- retrieval includes `boundaries.systems`.

Answer should name real systems such as:

- Pronto Xi;
- IFS;
- Salesforce integration;
- UFIDA/Yonyou;

and state no direct SAP experience.

It must not say:

- no ERP experience;
- Oracle experience;
- Dynamics experience;
- SAP module experience.

## Step 6 — Multi-part test

Use another two-part question and confirm both parts are answered.

## Step 7 — Scenario test

Use a 20-30 second scenario ending in `What would you do?`.

Confirm the answer reflects specific scenario constraints.

## Step 8 — Behavioural test

Use:

```
Tell me about a system issue you identified and resolved.
```

Confirm a real example such as serial truncation is retrieved.

## Step 9 — Planning test

Use:

```
Tell me about your demand planning experience.
```

Confirm real facts and no S&OP/MAPE inflation.

## Step 10 — Latency

Compare to baseline:

- transcript completion delay;
- hotkey -> first token.

Local retrieval should add negligible latency.

## Step 11 — Overlay regression

Confirm:

- visible to Fred;
- draggable/resizable;
- excluded from screenshot/screen-sharing capture as before.

Only after these pass should auto-question detection be designed/implemented.

---

# 26. Out of Scope for This Coding Pass

The coding model must stop rather than implementing these early:

- auto-answer / automatic question triggering;
- new Realtime/transcription model;
- lowering VAD to chase latency;
- word-by-word transcription migration;
- embeddings;
- vector search;
- local LLM;
- cloud database;
- web dashboard;
- account/login;
- Windows version;
- JD web scraping;
- automatic Matrix editing;
- voice playback;
- OCR/screenshots;
- screenshot-based answer generation;
- UI redesign.

These can be considered after the manual grounded pipeline is stable.

---

# 27. Independent Review Instructions

After the coding model finishes, the reviewer should inspect in this order:

1. Diff summary and protected-file changes.
2. `knowledge.json` factual accuracy / overclaim risk.
3. KnowledgeStore failure behavior.
4. Retriever scoring determinism and boundary force-inclusion.
5. QuestionAssembler multi-line/scenario behavior.
6. Router precedence and test coverage.
7. PromptBuilder contract.
8. RealtimeClient separation.
9. AppCoordinator flow.
10. Diagnostics/privacy.
11. Test quality.
12. XcodeGen/project-resource wiring.
13. Build report.
14. Cleanup of old full-background implementation.

The reviewer should not start by tuning answer wording. Architecture and factual grounding come first.

---

# 28. Ready-to-Use Coding Model Prompt

Use the following prompt with the implementation model:

```
Read docs/INTERVIEW_ASSIST_DESIGN.md and docs/IMPLEMENTATION_PLAN.md completely before editing.

Implement Phases A-F exactly as specified in those documents.

Important:
- Preserve the proven ScreenCaptureKit, OpenAI Realtime, VAD, overlay, signing and run.sh paths.
- Do not change the realtime/transcription models, audio pipeline or VAD settings.
- Keep Option+Space as the production/manual fallback.
- Replace the temporary full Background.md/CandidateBackground runtime injection with:
  Matrix.md -> knowledge.json -> startup RAM KnowledgeStore -> deterministic local retrieval -> compact grounded prompt.
- Implement QuestionAssembler, rule-based QuestionRouter, KnowledgeRetriever, PromptBuilder, AppCoordinator integration, diagnostics and the mandatory tests.
- Populate knowledge.json only from verified facts already present in the repository Matrix/background source. Do not invent experience.
- Follow the exact schema, stable IDs, scoring rules, boundary triggers, assembler timing limits, router precedence and mandatory test vectors in IMPLEMENTATION_PLAN.md.
- Do not implement auto-question detection yet.
- Use logical commit checkpoints where practical.
- Run XcodeGen, build and tests where the environment permits.
- Perform the self-review checklist before finalizing.
- Do not claim live runtime success unless it was actually verified on macOS.
- At completion, report commits, changed files, protected-file diff status, build/test results, and remaining manual runtime checks.
```

---

# 29. Final Principle

During implementation, when there is a choice between:

- a cleverer architecture; and
- a smaller deterministic change that preserves the already working interview path,

choose the smaller deterministic change.

Correct grounding and interview reliability are more important than architectural novelty.
