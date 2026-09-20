# InterviewAssist — Detailed Design & Development Specification

**Repository:** `fredcu/InterviewAssist`  
**Platform:** macOS 14+  
**Language/UI:** Swift + SwiftUI/AppKit  
**Baseline:** `vortechron/stealth` native macOS implementation  
**Primary milestone:** Stable personal interview assistant for live interviews  
**Status:** Design baseline for implementation and staged debugging

---

## 1. Product Goal

InterviewAssist is a private, native macOS interview copilot for Fred.

The app listens to the **interviewer/system audio**, transcribes the interviewer, reconstructs the current interview question, retrieves only relevant verified personal evidence from Fred's Matrix, and generates a complete spoken-English answer that Fred can read and say naturally.

The core rule is:

> **Always answer the interview question, but never invent Fred's experience.**

The app is not intended to answer from generic resume-like assumptions. Personal-experience claims must be grounded in verified Matrix evidence.

The MVP must optimize for:

1. Reliability in a real interview.
2. Low latency.
3. Correct question understanding.
4. Strong personal-evidence grounding.
5. Minimal code changes to the proven Stealth audio/realtime/overlay path.
6. Manual fallback at all times.

---

## 2. Fixed Design Decisions

The following decisions are considered locked for the MVP unless a runtime defect forces a change.

### 2.1 Native macOS

Use Swift/SwiftUI/AppKit.

Do not replace the current app with Electron, React Native, Python GUI, or a browser extension.

### 2.2 Standard Mode system audio is authoritative

The interviewer channel is:

```
Meeting/YouTube/System Audio
    -> ScreenCaptureKit
    -> OpenAI Realtime transcription
    -> interviewer transcript
```

Do not mix microphone audio into this channel.

Phone Mode is the narrow exception: the cellular call remains on the iPhone with speakerphone enabled, ScreenCaptureKit is not started, and the existing Mac microphone path is treated as mixed conversational context that may contain both voices. A narrow latest mic chunk is used only as a local routing/retrieval hint. It does not claim speaker identity.

### 2.3 User microphone transcription is optional in Standard Mode

Fred's own answer does not need transcription for the MVP.

The existing microphone path may remain in the codebase, but:

- it should be disabled by default;
- the app must work fully with system audio only;
- Standard Mode answer generation must not depend on the microphone;
- Phone Mode requires the microphone and uses bounded new mic lines as mixed context.

### 2.4 Reuse the existing working realtime path

Keep the currently working:

- ScreenCaptureKit capture;
- 24 kHz PCM conversion;
- OpenAI Realtime WebSocket client;
- server VAD;
- transcript streaming/completion callbacks;
- suggestion streaming;
- stealth overlay;
- `run.sh` build/sign/install workflow.

Do not migrate models or rewrite audio capture during the first implementation pass.

### 2.5 Manual hotkey is mandatory fallback

`Option + Space` remains the guaranteed manual answer trigger.

Auto-question detection may be added, but it must never remove or block the manual trigger.

### 2.6 Markdown is the human source of truth

Fred's personal Matrix remains human-maintainable Markdown.

Runtime should not send the full Markdown document to the model for every question.

### 2.7 Structured local knowledge at runtime

The runtime architecture is:

```
Matrix Markdown
    -> structured JSON / KnowledgeItem records
    -> parse once at startup
    -> resident in RAM
    -> local lexical/tag/topic scoring
    -> retrieve only top relevant evidence + boundaries
    -> send retrieved context + reconstructed interviewer turn
    -> Realtime answer
```

No vector database, embeddings, Redis, cloud RAG, external backend, or remote knowledge service for the MVP.

---

## 3. Non-Goals for the MVP

The following are explicitly out of scope for the first stable build:

- commercial multi-user product;
- authentication/subscription;
- Windows support;
- cloud knowledge backend;
- vector embeddings;
- semantic database;
- automatic resume/JD scraping;
- automatic calendar integration;
- transcript storage backend;
- changing to a different audio engine;
- replacing ScreenCaptureKit;
- changing the current Realtime model unless necessary;
- true word-by-word live transcription migration;
- automatic answer submission;
- hidden browser automation;
- self-modifying knowledge.

---

## 4. High-Level Architecture

```
                         +----------------------+
                         |   Matrix Markdown    |
                         | human source of truth|
                         +----------+-----------+
                                    |
                                    | build/update step
                                    v
                         +----------------------+
                         | knowledge.json       |
                         | [KnowledgeItem...]   |
                         +----------+-----------+
                                    |
                                    | startup parse once
                                    v
+----------------+       +----------------------+       +---------------------+
| ScreenCaptureKit|-----> | TranscriptStore      | ----> | QuestionAssembler   |
| system audio    |       | Them transcript      |       | current turn/scenario|
+----------------+       +----------------------+       +----------+----------+
                                                                      |
                                                                      v
                                                           +--------------------+
                                                           | QuestionRouter     |
                                                           | classify intent    |
                                                           +---------+----------+
                                                                     |
                                                                     v
                                                           +--------------------+
                                                           | KnowledgeRetriever |
                                                           | local RAM scoring  |
                                                           +---------+----------+
                                                                     |
                                                                     v
                                                           +--------------------+
                                                           | PromptBuilder      |
                                                           | question + evidence|
                                                           +---------+----------+
                                                                     |
                                                                     v
                                                           +--------------------+
                                                           | RealtimeClient     |
                                                           | response.create    |
                                                           +---------+----------+
                                                                     |
                                                                     v
                                                           +--------------------+
                                                           | SuggestionStore    |
                                                           | OverlayView        |
                                                           +--------------------+
```

---

## 5. Knowledge Architecture

### 5.1 Files

Recommended files:

```
StealthApp/
  Resources/
    Knowledge/
      Matrix.md
      knowledge.json
      README.md
  Sources/Stealth/
    Knowledge/
      KnowledgeItem.swift
      KnowledgeStore.swift
      KnowledgeRetriever.swift
      KnowledgeDiagnostics.swift
```

For the personal MVP, `Matrix.md` and `knowledge.json` may both be committed because the repository is private.

### 5.2 Source-of-truth rule

`Matrix.md` is the human-editable source.

`knowledge.json` is the runtime representation.

Do not maintain two unrelated fact sets.

Every structured knowledge item must be traceable to Matrix content.

### 5.3 KnowledgeItem schema

Recommended structure:

```json
{
  "id": "erp.systems.core",
  "title": "ERP systems and ERP transformation",
  "category": "erp",
  "questionTypes": [
    "personalExperience",
    "gapBridge"
  ],
  "topics": [
    "erp",
    "sap",
    "pronto",
    "ifs",
    "salesforce",
    "ufida",
    "uat",
    "migration"
  ],
  "aliases": [
    "enterprise resource planning",
    "business systems",
    "system implementation"
  ],
  "evidence": [
    "Worked extensively with Pronto 720 and later Pronto Xi.",
    "Worked with IFS.",
    "Validated Pronto and Salesforce integration from the Supply Chain business side.",
    "Earlier career included UFIDA/Yonyou ERP test automation."
  ],
  "outcomes": [
    "Supply Chain UAT design and business process validation.",
    "Tracked and validated 50+ implementation/hypercare issues."
  ],
  "boundaries": [
    "No hands-on SAP experience.",
    "No Oracle ERP experience.",
    "No Microsoft Dynamics experience.",
    "Do not claim technical migration/load ownership.",
    "Do not claim coding ERP fixes."
  ],
  "bridge": [
    "ERP migration, UAT, master data, process validation and training are directly transferable to learning a new ERP."
  ],
  "priority": 100
}
```

### 5.4 Minimum required fields

`KnowledgeItem`:

- `id: String`
- `title: String`
- `category: String`
- `questionTypes: [QuestionType]`
- `topics: [String]`
- `aliases: [String]`
- `evidence: [String]`
- `outcomes: [String]`
- `boundaries: [String]`
- `bridge: [String]`
- `priority: Int`

Optional future fields:

- `companies`
- `systems`
- `metrics`
- `starSituation`
- `starTask`
- `starAction`
- `starResult`

Do not over-model the first version.

---

## 6. Initial Knowledge Domains

At minimum, create structured records for:

1. ERP systems / SAP gap.
2. ERP migration / UAT.
3. Serial truncation defect.
4. Negative-stock defect.
5. Stocktake P0 incident.
6. BOM / kit Python automation.
7. Demand / supply planning.
8. 12-month forecast and monthly review.
9. Forecast Accuracy boundaries.
10. Procurement scale and PO execution.
11. Supplier exit / payment-term example.
12. Paper-cup saving example.
13. Inventory control / stocktake / variance.
14. WMS operational experience.
15. Freight / logistics / air freight reduction.
16. SQL / ODBC / Power Query / Power BI.
17. Replenishment application.
18. Leadership / UFIDA test automation.
19. No-direct-experience boundaries.
20. General profile / tell-me-about-yourself facts.

---

## 7. Hard Evidence Boundaries

The runtime knowledge must explicitly preserve negative constraints.

The answer model must never claim:

- hands-on SAP;
- Oracle ERP;
- Microsoft Dynamics;
- SAP IBP/APO;
- formal S&OP or IBP ownership;
- factory/production scheduling ownership;
- named MAPE/WAPE/Bias methodology without formula confirmation;
- strategic category ownership;
- formal tender/RFT/RFP leadership;
- contract award authority;
- public-sector procurement governance depth;
- technical ERP migration/load ownership;
- coding ERP defect fixes;
- database administration;
- enterprise software-development ownership;
- formal people management of the Culligan planning team;
- a WMS product name unless confirmed;
- WMS administration/configuration/technical implementation;
- technical supplier/product approval authority.

These boundaries are not merely prompt text. They must exist as structured knowledge and be retrievable when the question touches those areas.

---

## 8. Knowledge Loading

### 8.1 Startup behavior

At app startup:

1. Locate bundled `knowledge.json`.
2. Read once.
3. Decode with `JSONDecoder`.
4. Normalize strings.
5. Build in-memory indexes.
6. Log only:
   - item count;
   - category count;
   - load duration;
   - parse failures.

Do not log the full knowledge content by default.

### 8.2 Failure behavior

If knowledge loading fails:

- app must still start;
- transcription must still work;
- answer generation must enter a safe mode;
- safe mode must instruct the model not to invent personal experience;
- overlay/status should expose a small warning;
- log a clear failure reason.

Do not silently answer personal-experience questions as if the knowledge base were loaded.

---

## 9. In-Memory Indexing

No embeddings.

Build simple indexes at startup:

```swift
struct KnowledgeIndex {
    var byID: [String: KnowledgeItem]
    var topicToIDs: [String: Set<String>]
    var categoryToIDs: [String: Set<String>]
    var tokenToIDs: [String: Set<String>]
}
```

Normalization:

- lowercase;
- punctuation stripping;
- preserve meaningful acronyms;
- basic tokenization;
- small stop-word list;
- simple stemming is optional and not required for MVP.

Important aliases should be explicit rather than relying on linguistic stemming.

Examples:

- `sap` -> ERP record
- `enterprise resource planning` -> ERP record
- `forecast`, `forecasting`, `demand plan` -> planning record
- `warehouse system`, `wms` -> WMS record
- `uat`, `testing`, `migration`, `go live` -> ERP/UAT records

---

## 10. Retrieval Scoring

### 10.1 Goal

Given the reconstructed current interviewer turn, select a small evidence pack.

Target: typically 3-6 `KnowledgeItem` records.

### 10.2 Suggested deterministic scoring

For each item:

```
score =
    exactTopicMatch * 12
  + aliasMatch * 10
  + titleTokenMatch * 6
  + evidenceTokenMatch * 2
  + categoryMatch * 5
  + questionTypeMatch * 8
  + boundaryTriggerMatch * 10
  + priorityBoost
```

Example priority boost:

```
priority / 20
```

### 10.3 Boundary boosting

If the question contains:

- SAP;
- Oracle;
- Dynamics;
- S&OP;
- production scheduling;
- tender;
- contract;
- WMS implementation;

then the matching boundary record must be force-included even if its normal lexical score is lower.

### 10.4 Diversity

Avoid retrieving six nearly identical planning items.

Recommended selection:

- highest-scoring core item;
- up to 2 supporting evidence items;
- all relevant boundary items;
- one transferable/bridge item if needed.

### 10.5 Retrieval output

Return a compact structure:

```swift
struct RetrievedKnowledge {
    let itemIDs: [String]
    let evidence: [String]
    let outcomes: [String]
    let boundaries: [String]
    let bridges: [String]
}
```

The final prompt should not include raw JSON.

---

## 11. Transcript Model

### 11.1 Preserve current transcript behavior

Keep `TranscriptStore` as the source for completed and partial lines.

Do not alter audio transcription initially.

### 11.2 Problem to solve

Realtime VAD may split one interviewer turn into multiple completed lines.

Example:

```
Them: What ERP systems have you used?
Them: What about SAP?
```

These two lines are one interviewer turn.

Likewise, a case question may be:

```
Them: Imagine one of your major suppliers tells you...
Them: You have customer orders due next week...
Them: Inventory is already low...
Them: What would you do?
```

The last line alone is meaningless.

---

## 12. QuestionAssembler

Create a lightweight `QuestionAssembler`.

Responsibilities:

1. Track recent consecutive `Them` chunks.
2. Preserve a scenario buffer.
3. Reconstruct the likely current interviewer turn.
4. Provide the text used for retrieval and answering.
5. Never depend only on the final transcript line.

### 12.1 Turn assembly heuristic

For manual `Option+Space`:

- take recent consecutive `Them` lines;
- stop at:
  - a `You` line;
  - a long time gap;
  - a previous clearly closed question/answer boundary;
- default maximum time window around 45-60 seconds;
- preserve up to a safe character/token limit.

### 12.2 Scenario buffer

If recent interviewer content contains scenario cues such as:

- imagine;
- suppose;
- let's say;
- scenario;
- situation;
- customer;
- supplier;
- shortage;
- deadline;
- conflict;
- what would you do;
- how would you handle;

retain the full scenario until the answer trigger.

### 12.3 Multi-part question handling

If one interviewer turn contains multiple linked questions:

```
What ERP systems have you used? What about SAP?
```

the reconstructed turn must contain both.

The prompt must instruct the model to answer every part in order.

---

## 13. Question Routing

Define:

```swift
enum QuestionType: String, Codable {
    case personalExperience
    case behavioural
    case gapBridge
    case hypothetical
    case scenario
    case openEnded
    case factualBackground
}
```

The router should remain simple and deterministic for the MVP.

### 13.1 Personal experience

Examples:

- What ERP systems have you used?
- Tell me about your forecasting experience.
- Have you used SAP?
- What is your WMS experience?

Behavior:

- retrieve verified evidence;
- retrieve boundaries;
- answer only from verified personal context.

### 13.2 Behavioural

Examples:

- Tell me about a time you solved a difficult inventory issue.
- Give me an example of a system problem you found.

Behavior:

- retrieve the strongest relevant STAR evidence;
- answer as natural prose;
- no visible STAR labels.

### 13.3 Gap bridge

Examples:

- Have you used SAP?
- Do you have formal S&OP experience?
- Have you worked in manufacturing scheduling?

Behavior:

1. state the gap naturally;
2. identify closest verified experience;
3. explain transferability;
4. never imply the missing experience occurred.

### 13.4 Hypothetical

Examples:

- How would you deal with a supplier delay?
- What would you do if forecast accuracy suddenly dropped?

Behavior:

- general professional reasoning is allowed;
- personal evidence may support the answer;
- do not convert hypothetical reasoning into false past experience.

### 13.5 Scenario/case

Preserve all scenario facts and constraints.

Answer specifically to the scenario rather than giving a generic framework.

### 13.6 Open-ended

Examples:

- Why are you interested in this role?
- What are you looking for next?
- Tell me about yourself.

Use profile/JD/interview-prep context when available.

---

## 14. QuestionRouter Implementation

The first version should be rule-based.

Example signals:

```
personalExperience:
  "have you"
  "what systems"
  "what experience"
  "tell me about your experience"
  "worked with"

behavioural:
  "tell me about a time"
  "give me an example"
  "describe a situation"
  "when did you"

hypothetical/scenario:
  "what would you do"
  "how would you handle"
  "imagine"
  "suppose"
  "let's say"

openEnded:
  "tell me about yourself"
  "why"
  "what are you looking for"
```

A question can have both:

- `gapBridge` + `personalExperience`;
- `scenario` + `hypothetical`.

Return primary + secondary tags if useful.

---

## 15. PromptBuilder

Prompt construction must be centralized.

Recommended inputs:

```swift
struct AnswerRequestContext {
    let interviewerTurn: String
    let questionType: QuestionType
    let retrieved: RetrievedKnowledge
    let recentTranscript: String
}
```

### 15.1 System/instruction principles

The answer model must follow:

1. Answer the exact interviewer question.
2. If there are multiple linked questions, answer each one.
3. Use retrieved evidence for personal claims.
4. Respect all retrieved boundaries.
5. Never invent personal experience.
6. For a gap, state it naturally and bridge.
7. For hypothetical questions, general reasoning is permitted.
8. For scenarios, preserve scenario facts.
9. Natural spoken English.
10. Usually 25-45 seconds.
11. Short, easy-to-say sentences.
12. No headings.
13. No bullet points.
14. No STAR labels.
15. No explanation outside the spoken answer.

### 15.2 Prompt payload shape

Example:

```
CURRENT INTERVIEWER TURN
---
What ERP systems have you used? What about SAP?
---

QUESTION TYPE
personalExperience + gapBridge

VERIFIED RELEVANT EVIDENCE
- Worked extensively with Pronto Xi and IFS.
- Salesforce integration validation.
- Earlier UFIDA/Yonyou ERP testing experience.
- Supply Chain UAT design and execution across purchasing, inventory, warehouse, and BOMs.
- ERP migration, master data, user training.

BOUNDARIES
- No hands-on SAP.
- No Oracle ERP.
- No Microsoft Dynamics.

TRANSFERABLE BRIDGE
- Strong ERP/UAT/process knowledge supports rapid onboarding to a new ERP.

TASK
Give the exact spoken answer.
```

Do not send the entire Matrix.

---

## 16. RealtimeClient Changes

The existing client should remain responsible for transport only.

Do not put retrieval logic directly into `RealtimeClient`.

Preferred call:

```swift
func requestSuggestion(
    request: AnswerRequest
)
```

Where `AnswerRequest` already contains the final prepared prompt/instructions.

### 16.1 Separation of responsibilities

`RealtimeClient`:

- websocket;
- session configuration;
- send audio;
- receive transcript;
- send response.create;
- stream answer delta;
- errors.

`AppCoordinator` / answer pipeline:

- assemble interviewer turn;
- route question;
- retrieve knowledge;
- build prompt;
- call RealtimeClient.

---

## 17. AppCoordinator Answer Pipeline

Manual answer flow:

```
Option+Space
  -> QuestionAssembler.currentTurn()
  -> QuestionRouter.classify()
  -> KnowledgeRetriever.retrieve()
  -> PromptBuilder.build()
  -> SuggestionStore.begin()
  -> RealtimeClient.requestSuggestion()
```

Diagnostics should be emitted before `response.create`.

---

## 18. Auto Question Detection

Do not make auto-detection a prerequisite for the first stable build.

Implement it only after the manual pipeline is solid.

### 18.1 Requirements

- never remove `Option+Space`;
- do not auto-trigger on every transcript chunk;
- detect likely end-of-question;
- avoid duplicate triggers;
- allow cooldown;
- expose enable/disable setting.

### 18.2 Possible heuristic

On completed `Them` transcript:

- append to QuestionAssembler;
- if line contains question mark or interrogative pattern;
- wait for short quiet period;
- ensure no recent answer request for same assembled turn;
- auto-trigger if enabled.

Scenario questions require the full buffer before trigger.

---

## 19. Partial Transcript Use

The Realtime API already surfaces transcription deltas.

The current UI may show partial text.

Potential later optimization:

- run lightweight pre-retrieval against `partialThem`;
- cache candidate item IDs;
- when final turn commits, run authoritative retrieval.

This is an optimization only.

Do not make answer correctness depend on incomplete partial transcript.

---

## 20. Latency Budget

Target manual path after question completion:

- question assembly: < 5 ms;
- routing: < 5 ms;
- local retrieval: < 20 ms;
- prompt build: < 5 ms;
- websocket request send: immediate;
- first response token: target around existing ~1 second behavior.

Knowledge retrieval must not make a network call.

---

## 21. Diagnostics

Create lightweight diagnostics.

Required log events:

```
KNOWLEDGE loaded items=XX categories=YY duration_ms=Z

QUESTION assembled:
  chars=...
  lines=...
  hash=...

QUESTION routed:
  primary=personalExperience
  secondary=gapBridge

RETRIEVAL:
  items=[erp.systems.core, erp.uat.core]
  boundaries=[no-sap, no-oracle, no-dynamics]
  duration_ms=...

ANSWER REQUEST:
  mode=reply
  context_chars=...
  knowledge_items=...
  request_timestamp=...

ANSWER FIRST TOKEN:
  latency_ms=...
```

Do not log:

- API key;
- authorization header;
- secrets;
- full user credentials.

For privacy, full transcript logging should remain limited/debug-only.

---

## 22. UI / Overlay

Keep the current stealth overlay.

Do not redesign before the answer pipeline is stable.

Preserve:

- `NSPanel`;
- floating behavior;
- all Spaces;
- drag/resize;
- `sharingType = .none`;
- streaming suggestion output.

Potential small additions only:

- knowledge warning indicator if loading failed;
- optional question-type badge in debug mode;
- no extra visual clutter during interview.

---

## 23. Settings

MVP settings:

- OpenAI API key;
- tone;
- hotkeys;
- microphone enabled/disabled;
- optional auto-answer enable/disable later;
- debug diagnostics toggle later.

Default:

- mic disabled for Fred's use case;
- manual answer hotkey enabled;
- professional tone.

---

## 24. Matrix Conversion Strategy

The detailed Matrix should not be manually copied into Swift constants.

Preferred development flow:

1. Maintain `Matrix.md`.
2. Convert to structured `knowledge.json`.
3. Validate JSON schema.
4. Bundle `knowledge.json`.
5. Parse once at app startup.

For the initial personal MVP, the JSON may be hand-curated from the authoritative Matrix because correctness matters more than building a general-purpose parser.

A parser/generator script can be added later.

The current `Background.md` and `CandidateBackground.swift` implementation are temporary grounding experiments and should be replaced by the structured design above.

---

## 25. Suggested Code Layout

```
Sources/Stealth/
  Audio/
    existing files

  Realtime/
    RealtimeClient.swift

  Knowledge/
    KnowledgeItem.swift
    KnowledgeStore.swift
    KnowledgeRetriever.swift

  Interview/
    QuestionType.swift
    QuestionAssembler.swift
    QuestionRouter.swift
    PromptBuilder.swift
    AnswerRequest.swift

  Stores/
    AppCoordinator.swift
    TranscriptStore.swift
    SuggestionStore.swift
    existing stores

  Diagnostics/
    InterviewDiagnostics.swift

  Overlay/
    existing files

  Support/
    existing config/keychain/log files
```

Avoid unnecessary classes.

Where two tiny components can remain in one file without hurting clarity, prefer fewer files.

---

## 26. Implementation Phases

### Phase A — Stabilize structured grounding

1. Add `KnowledgeItem`.
2. Create curated `knowledge.json`.
3. Add `KnowledgeStore`.
4. Add deterministic `KnowledgeRetriever`.
5. Add unit tests for ERP/SAP retrieval.
6. Remove runtime dependence on full `Background.md`.
7. Keep Markdown as source of truth.

Acceptance:

Question:
`What ERP systems have you used? What about SAP?`

Retrieved knowledge must include:

- Pronto Xi;
- IFS;
- Salesforce integration;
- UFIDA/Yonyou;
- no hands-on SAP;
- no Oracle;
- no Dynamics.

### Phase B — Question assembly

1. Add `QuestionAssembler`.
2. Reconstruct consecutive `Them` chunks.
3. Preserve scenario buffer.
4. Add tests.

Acceptance:

Input:

```
What ERP systems have you used?
What about SAP?
```

Output must preserve both.

Scenario ending:

```
What would you do?
```

must retain preceding scenario facts.

### Phase C — Routing

Add `QuestionRouter`.

Test:

- ERP/SAP -> personalExperience + gapBridge;
- tell me about a time -> behavioural;
- what would you do -> hypothetical/scenario;
- tell me about yourself -> openEnded.

### Phase D — Prompt building

Build compact prompt from:

- reconstructed turn;
- question type;
- retrieved knowledge;
- boundaries;
- bridges.

Do not send full Matrix.

### Phase E — Wire into AppCoordinator

Replace direct:

```
transcript.recentContext()
 -> RealtimeClient
```

with:

```
Assembler -> Router -> Retriever -> PromptBuilder -> RealtimeClient
```

### Phase F — Diagnostics and tests

Add:

- knowledge load count;
- retrieval IDs;
- assembled turn;
- route;
- request/first-token timing.

### Phase G — Auto question detection

Only after manual path passes all acceptance tests.

---

## 27. Required Test Cases

### 27.1 ERP / SAP

Input:

`What ERP systems have you used? What about SAP?`

Expected evidence:

- Pronto Xi;
- IFS;
- Salesforce integration;
- UFIDA/Yonyou;
- ERP migration/UAT;
- explicit no SAP.

Forbidden:

- Oracle;
- Microsoft Dynamics;
- SAP module experience;
- "no ERP systems directly."

### 27.2 Demand planning

Input:

`Tell me about your demand planning experience.`

Expected:

- rolling 12-month FG model;
- 60+ SKUs;
- monthly review with Head of Sales and National Service Manager;
- supply/purchasing translation;
- forecast accuracy review.

Forbidden:

- formal S&OP ownership;
- MAPE/WAPE/Bias labels;
- sole demand forecast ownership.

### 27.3 Supplier delay hypothetical

Input:

`What would you do if a key supplier delayed an important shipment?`

Expected:

- practical hypothetical reasoning;
- may reference verified supplier/lead-time/air-freight/reallocation experience;
- should not fabricate a specific past event unless retrieved evidence supports it.

### 27.4 Behavioural system defect

Input:

`Tell me about a system issue you identified and resolved.`

Expected:

Prefer:

- serial truncation; or
- negative stock.

Should explain:

- problem;
- analysis;
- collaboration;
- validation;
- outcome.

### 27.5 WMS

Input:

`What WMS have you used?`

Expected:

- hands-on WMS operational experience;
- cannot name product unless confirmed.

Forbidden:

- invented WMS brand;
- WMS administration/implementation ownership.

### 27.6 Production scheduling gap

Input:

`Do you have production scheduling experience?`

Expected:

- do not claim factory scheduling;
- bridge to supply planning/refurbishment requirement planning.

---

## 28. Unit Testing

If practical, add an XCTest target for pure logic.

Highest-value tests:

- JSON decoding;
- exact topic retrieval;
- boundary force inclusion;
- ERP/SAP retrieval;
- demand-planning retrieval;
- scenario assembly;
- multi-line question assembly;
- route classification.

The audio and Realtime websocket do not need full automated integration tests for the MVP.

---

## 29. Manual Debugging Sequence

After implementation, debug in this exact order.

### Step 1 — Pull/build

```bash
git pull
cd StealthApp
./run.sh
```

### Step 2 — Knowledge load

Check:

```bash
tail -n 100 ~/Library/Logs/Stealth/stealth.log
```

Confirm:

- JSON loaded;
- item count > 0;
- no parse failure.

### Step 3 — Basic transcription

- mic off;
- YouTube/meeting audio;
- `Them` transcript appears.

### Step 4 — ERP/SAP question

Ask:

`What ERP systems have you used? What about SAP?`

Press `Option+Space`.

Confirm logs:

- assembled full turn;
- route includes personalExperience/gapBridge;
- retrieved ERP item IDs;
- SAP boundary included.

Confirm answer:

- Pronto Xi;
- IFS;
- Salesforce integration;
- UFIDA/Yonyou;
- no SAP;
- no fabricated Oracle/Dynamics.

### Step 5 — Multi-part question

Use a different two-part question.

Confirm every part is answered.

### Step 6 — Scenario

Use a 20-30 second case followed by:

`What would you do?`

Confirm the answer uses scenario details.

### Step 7 — Behavioural

Test serial-truncation or stocktake-type question.

### Step 8 — Latency

Measure:

- question completion -> transcript completion;
- hotkey -> first answer token.

### Step 9 — Overlay

Confirm:

- Fred can see overlay;
- standard screenshot/ScreenCaptureKit does not include it;
- resize/drag still works.

Only after these pass should auto-question detection be enabled.

---

## 30. Acceptance Criteria for the First Stable Interview Build

The build is ready for a live interview when all are true:

- system audio capture is stable;
- microphone can stay disabled;
- interviewer transcript works;
- `Option+Space` works every time;
- current interviewer turn is reconstructed across VAD chunks;
- scenario context is preserved;
- JSON knowledge loads at startup;
- local retrieval is sub-20 ms in normal use;
- ERP/SAP test retrieves correct facts;
- answers contain verified specifics rather than vague placeholders;
- no known fabricated personal experience;
- no Oracle/Dynamics/SAP false claims;
- behavioural answers select real examples;
- hypothetical answers remain hypothetical;
- answer length is normally 25-45 seconds;
- first token remains close to the existing low-latency behavior;
- stealth overlay behavior remains intact;
- `run.sh` build/sign/install still works.

---

## 31. Implementation Guardrails for the Coding Model

The coding model must:

1. Read this entire document before editing.
2. Read current `CLAUDE.md`, architecture docs and relevant source files.
3. Preserve the working audio/signing/realtime baseline.
4. Prefer small composable pure-Swift logic.
5. Avoid speculative refactors.
6. Do not change models/VAD/audio format in this pass.
7. Do not remove manual hotkey fallback.
8. Do not send the entire Matrix to every answer request.
9. Do not use embeddings/vector DB/cloud RAG.
10. Add tests for pure logic where practical.
11. Build/review before committing.
12. Do not claim runtime success without actual runtime verification.
13. Commit implementation coherently and leave the repo clean.

---

## 32. Immediate Development Target

The next code pass should implement **Phases A-F** in one coherent branch/commit sequence:

- structured knowledge;
- startup RAM store;
- deterministic retrieval;
- current-turn/scenario assembly;
- rule-based router;
- compact prompt builder;
- coordinator integration;
- diagnostics;
- tests.

Do **not** implement auto-question detection yet unless the rest is complete and tested.

Manual `Option+Space` remains the production path for the next debugging session.
