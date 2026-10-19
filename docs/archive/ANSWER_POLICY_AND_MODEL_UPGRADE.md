# InterviewAssist — Answer Policy and Model Upgrade Design

Status: implementation specification for the next runtime upgrade.

This document defines the next change set after the in-app Knowledge Manager. The goals are:

1. make answers reliable for interview questions that are not explicitly represented in the knowledge base;
2. keep the prompt compact instead of adding topic-specific rules forever;
3. upgrade the answer model and transcription model for reliability-first personal use;
4. preserve the existing low-latency, single-request architecture;
5. fix the remaining Knowledge Manager reliability issues identified in review.

The priority order for this private-use application is:

```text
answer reliability
> factual / boundary compliance
> live usability
> first-token latency
> API cost
```

API cost is not an optimisation target.

---

## 1. Core product principle

InterviewAssist must not try to predict every possible interview topic.

Do not add one prompt rule per topic such as:

```text
WHS rule
stakeholder rule
90-day rule
leadership rule
conflict rule
rail-specific rule
...
```

That approach does not scale and makes the instruction set harder to follow.

The architecture is instead:

```text
Matrix / Knowledge Store
    = verified personal facts and explicit boundaries

QuestionRouter
    = local intent classification

KnowledgeRetriever
    = relevant verified context

Answer Policy
    = small, generic permission / grounding rules

Model
    = natural language + professional reasoning
```

The model may use general professional knowledge and reasoning, but personal-history claims remain grounded.

---

## 2. Absence of evidence is not evidence of absence

This is a hard semantic rule.

If retrieval returns no matching personal evidence, that does **not** mean Fred has never done the activity.

Therefore, when no relevant evidence is retrieved:

- do not invent personal experience;
- do not infer that Fred has no experience;
- do not say “I haven’t done X” unless an explicit verified boundary supports that statement;
- answer with professional reasoning and any verified broad background that is relevant;
- do not convert general professional reasoning into a claimed past event.

Example:

Question:

```text
How would you manage fatigue risk in a rail environment?
```

If there is no Matrix fact for rail fatigue, a valid answer can explain a safe professional approach using future/approach language.

It must not invent:

```text
In my previous role I managed rail fatigue by...
```

and it must not infer:

```text
I have never managed fatigue risk.
```

unless that negative fact is explicitly verified.

---

## 3. Generic answer policy

Replace growing topic-specific prompt rules with a compact generic policy.

The final wording may be tuned, but the semantics must remain:

```text
Answer the current interviewer question directly and naturally.

Claims about Fred's past or present personal experience must come from VERIFIED EVIDENCE.

Explicit BOUNDARIES override everything.

If verified evidence establishes a broad area of responsibility, you may explain
normal professional methods using "my approach", "I normally", or "I would",
but do not turn general professional knowledge into an unverified past event.

For general competency, hypothetical, scenario, and future-role questions,
professional reasoning is allowed even when there is no exact knowledge match.

If no relevant evidence is retrieved, do not infer either that Fred did or did
not do something. Give the most useful non-fabricated answer using professional
reasoning and any relevant verified background.

If the interviewer asks for a specific past example, use only a verified example.
Never invent an incident, employer, system, metric, authority, certification,
achievement, or specific past event.

Do not invent employer-specific or current external facts that were not supplied.

Use natural spoken English that Fred can say aloud. Output only the answer.
```

Do not add separate WHS, stakeholder-management, first-90-days, leadership, or conflict rules unless a genuinely safety-critical exception cannot be represented by these generic principles.

### Grounding Fidelity

Natural spoken paraphrasing is allowed, but it must preserve the truth conditions of each verified personal claim. In particular, answers must preserve:

- agency and ownership strength;
- actor attribution and decision authority;
- causality, motive, and purpose;
- sequence, scope, and qualifiers;
- metrics, dates, systems, locations, roles, and other named entities.

Recommendation, support, participation, coordination, validation, approval, and ownership are not interchangeable. If verified evidence does not name the actor behind an event, the answer leaves the actor unspecified. An outcome must not become an unsupported reason for an earlier action, and a narrow sequence such as `Before arranging the transfer` must not become a broader claim such as `Before doing anything`.

Every factual clause about Fred's past or present work must be directly supported. Plausible routine preparation, communications, actors, controls, motives, or intermediate steps are not personal evidence. Causal connectors such as `to protect`, `to avoid`, or `to ensure` may express a relationship only when the retrieved facts establish it.

Explicit boundaries override all other context. A specific past example remains isolated to one verified candidate/event, and previous spoken answers or role/JD context remain context rather than personal evidence.

Normal precise retrieval preserves its ordered selected items separately from grouped fallback candidates. For a precise behavioural question, PromptBuilder exposes only the highest-ranked selected event as `PRIMARY VERIFIED EXAMPLE`; other selected events remain available to diagnostics and other consumers but cannot become answer evidence. Follow-ups retain that primary event ID plus applicable hard-boundary IDs.

Retrieved fact text remains the source passed to the answer model. PromptBuilder does not create a rewritten intermediate fact set; the model may phrase verified facts naturally only within these fidelity rules.

---

## 4. Expected behaviour by information need

The system should reason about what kind of evidence the answer requires, not about an exhaustive list of topics.

### Past experience / behavioural

Examples:

```text
Tell me about a time...
Give me an example...
What experience do you have with...
Have you used...
```

Rules:

- personal claims require verified evidence;
- specific past examples must be verified;
- explicit negative claims require an explicit boundary;
- use the closest verified example when it genuinely answers the question;
- do not fabricate a story to satisfy STAR.

### General competency / approach

Examples:

```text
How do you manage different stakeholders?
How do you prioritise work?
How do you manage hazards?
How do you build trust with a team?
```

Rules:

- professional reasoning is allowed;
- combine verified broad background where useful;
- a broad verified responsibility may anchor the answer;
- standard professional methods may be described as an approach;
- do not invent a specific incident.

### Hypothetical / scenario / future role

Examples:

```text
What would you do if...
How would you handle...
What would you focus on in your first three months?
What would you aim to achieve in six months?
```

Rules:

- professional reasoning is fully allowed;
- preserve constraints from the interviewer’s premise;
- use future/conditional language;
- relevant verified background may personalise the answer;
- do not invent employer-specific systems, KPIs, incidents, or commitments.

### Factual / domain knowledge

Examples:

```text
What do you know about WHS risk controls?
What is cycle counting?
What do you know about this organisation?
```

Rules:

- general professional knowledge can be explained;
- personal-history claims still require verified evidence;
- company-specific or current external facts must not be invented when not supplied.

---

## 5. Broad responsibility expansion

A Matrix fact can establish a broad responsibility without enumerating every normal action inside that responsibility.

Example verified fact:

```text
WHS and hazard management were part of day-to-day warehouse management responsibilities.
```

A response may then explain normal risk-management practice as an approach:

```text
identify hazards
assess risk
apply controls
communicate expectations
monitor compliance
escalate / make safe when required
```

The model must not transform those generic methods into an invented past incident, injury, near miss, investigation, regulator interaction, metric, or certification.

The same principle applies to stakeholder management, warehouse leadership, inventory control, planning, procurement, systems UAT, and other broad verified responsibilities.

---

## 6. Retrieval fallback for unknown questions

Current retrieval can return an empty result when no item clears the relevance threshold.

That must not leave the answer model with zero personal context.

Implement a small deterministic fallback:

```text
normal strong match
    -> existing retrieval result

no useful match
    -> small profile/core fallback
```

The fallback should contain only a compact set of stable verified background facts, for example from `profile.core` or another deliberately small baseline item.

Do **not** inject the entire knowledge base.

Do **not** add another LLM call to classify or retrieve.

Explicit boundary-trigger retrieval must continue to override/follow existing safety behaviour.

The fallback exists to make unknown-question answers sound relevant to Fred’s actual background while still allowing professional reasoning.

---

## 7. No second model call

Do not add this architecture:

```text
question
 -> LLM classification
 -> retrieval
 -> LLM answer
```

The live path must remain:

```text
interviewer question
 -> local QuestionRouter
 -> local KnowledgeRetriever
 -> ONE answer-model request
 -> streamed answer
```

Local routing/retrieval should remain millisecond-scale.

---

## 8. Answer model upgrade

### Primary model

Upgrade the current answer model from:

```text
gpt-realtime
```

to:

```text
gpt-realtime-2.1
```

Reason: reliability and instruction-following are more important than API cost, and the application benefits from stronger constrained reasoning on unknown questions.

Official model reference:

```text
https://developers.openai.com/api/docs/models/gpt-realtime-2.1
```

### Reasoning effort

Initial production setting:

```text
low
```

Do not default to high/xhigh.

Higher reasoning effort can increase latency. The live interview use case needs enough reasoning to obey evidence/boundary constraints without delaying the first visible token unnecessarily.

After implementation, benchmark:

```text
low
vs
medium
```

using the same interview question set.

Only move to medium if it materially improves reliability without unacceptable latency.

### Output

Keep:

```text
text output only
```

The application does not need model-generated audio.

### Existing Realtime architecture

Preserve:

- long-lived WebSocket architecture;
- manual `Option+Space` answer request;
- `create_response: false`;
- current transcript/session flow;
- current overlay streaming;
- current consumed-question protection.

Do not replace the working Realtime pipeline with a new provider abstraction in this pre-interview change.

---

## 9. Transcription model upgrade

### Primary transcription model

Upgrade from:

```text
gpt-4o-transcribe
```

to:

```text
gpt-transcribe
```

Official model reference:

```text
https://developers.openai.com/api/docs/models/gpt-transcribe
```

The selection is accuracy-first. `gpt-transcribe` is the high-accuracy transcription model and supports committed turns in Realtime sessions.

### Domain hints

Use supported context / keyword hints where compatible with the current Realtime transcription schema.

Initial domain-term hints should be compact and interview-relevant, for example:

```text
Sydney Trains
Transport for NSW
TfNSW
WHS
hazard
Pronto
IFS
Salesforce
WMS
SKU
UAT
S&OP
IBP
SAP
RFP
RFT
BOM
Power BI
Power Query
```

Do not put hundreds of terms into the transcription configuration.

Verify the exact current OpenAI API schema before implementation rather than guessing field names.

### Low-latency alternative

`gpt-live-transcribe` remains an A/B candidate, not the default for this reliability-first build.

Official reference:

```text
https://developers.openai.com/api/docs/models/gpt-live-transcribe
```

Its low-latency streaming behaviour is attractive, but the primary requirement is accurate final committed interviewer turns.

### VAD / audio

Do not change as part of this task:

- PCM16 mono 24 kHz;
- `silence_duration_ms = 700`;
- current per-speaker VAD thresholds;
- `prefix_padding_ms = 500`;
- `create_response = false`;
- current system-audio and microphone capture implementation.

Transcription-model changes must be isolated from audio-capture tuning.

---

## 10. Reliability benchmark

Do not judge the new models only by model reputation.

Use a fixed local interview benchmark covering at least:

```text
Direct verified experience
ERP / SAP boundary
MAPE / WAPE / Bias boundary
WMS
formal tender / RFP boundary
specific behavioural example
WHS / hazards
stakeholder management
conflict / competing priorities
first 90 days
first six months
unknown rail-domain scenario
unknown general competency
specific past-example request with no matching verified case
multi-part interviewer question
```

For answer generation record:

- first-token latency;
- answer completion latency;
- question fidelity;
- verified-evidence correctness;
- boundary violations;
- false negative claims caused by missing retrieval;
- invented personal events/metrics/systems;
- spoken-English usefulness.

For transcription record:

- final transcript accuracy;
- domain-term accuracy;
- turn completion latency;
- fragmentation / missed-word behaviour.

The current working models remain the rollback baseline until the new configuration passes live tests.

---

## 11. Knowledge Manager review fixes required before runtime freeze

Review of commit `13372c83946af9fc534b7f7e549aec53b5493b17` found the overall architecture sound, but the following items must be corrected.

### 11.1 Delete cannot currently be persisted directly

Current behaviour:

1. Delete removes the selected fact from the in-memory Matrix.
2. `deleteFact` clears the draft through `addFact()`.
3. `canGenerate` becomes false because the draft has no text/item selection.
4. Generate JSON is disabled.

Therefore a user cannot simply:

```text
select fact -> Delete -> confirm -> Generate JSON
```

Fix this.

A deletion must be persistable without requiring the user to edit/create another fact.

Acceptable designs include:

- a Matrix-level dirty state that allows Generate with no draft; or
- deletion immediately performs the same validated compile/persist/reload transaction.

Add a regression test for delete -> persisted Matrix -> generated knowledge -> hot reload.

### 11.2 Matrix schema version must be validated

`MatrixCompiler.compile` currently does not reject an unsupported `EditableMatrixDocument.schemaVersion`.

Add an explicit schema-version error and test.

### 11.3 Matrix + knowledge persistence needs transaction-safe behaviour

Current Generate sequence is:

```text
save matrix.json
write knowledge.json
reload KnowledgeStore
```

Each individual file write is atomic, but the pair is not transactional.

If the first write succeeds and the second fails, disk state can contain a newer Matrix with an older runtime knowledge file while the in-memory Matrix remains old.

Implement a safer two-file commit strategy.

Minimum requirement:

- encode and validate both outputs before replacing either live file;
- stage both temporary files;
- preserve/restore the previous valid runtime knowledge if replacement fails;
- never leave a corrupt or half-written `knowledge.json`;
- after a reported successful Generate, matrix.json, knowledge.json, in-memory Matrix, and active KnowledgeStore must describe the same generation.

Add a failure-injection test covering failure between the two file replacements.

### 11.4 Bootstrap ordering

Bootstrap/compile currently preserves content, but exact payload-array order changes in three boundary arrays.

Current observed ordering differences are limited to:

- `planning.forecast-boundaries.boundaries`;
- `boundaries.planning.boundaries`;
- `boundaries.procurement.boundaries`.

All boundary content survives, and current PromptBuilder includes all retrieved boundaries.

For reliability:

- preserve exact source order for evidence, outcomes, and bridges because PromptBuilder caps those arrays;
- boundaries must remain complete;
- do not introduce new ordering regressions in capped payloads.

Keep a regression test for this invariant.

### 11.5 Settings title

The Settings window should use the user-facing title:

```text
InterviewAssist Settings
```

Do not alter the internal bundle identifier, target/module, Keychain service, or signing identity.

---

## 12. Protected runtime areas

Unless required solely for the model/transcription configuration described above, do not modify:

```text
AudioCaptureManager.swift
MicCaptureManager.swift
OverlayWindow.swift
run.sh
setup-signing.sh
Stealth.entitlements
```

Changes to `RealtimeClient.swift`, `Config.swift`, `PromptBuilder.swift`, `KnowledgeRetriever.swift`, and Knowledge Manager persistence are expected but must remain focused.

Keep unchanged:

```text
bundle ID = com.stealth.app
Keychain service = com.stealth.app
signing identity = Stealth Local Signing
24 kHz PCM16
Option+Space manual answer trigger
overlay sharingType = .none
```

---

## 13. Implementation acceptance

The next implementation is complete only when all of the following hold:

1. compact generic Answer Policy replaces topic-rule growth;
2. no-retrieval does not become an automatic negative experience claim;
3. broad verified responsibilities can be expanded with professional approach language;
4. specific past examples still require verified evidence;
5. hypothetical/future/general-competency questions can use professional reasoning;
6. empty retrieval gets a compact verified profile fallback;
7. no second LLM call is introduced;
8. answer model is `gpt-realtime-2.1`;
9. reasoning effort starts at `low`;
10. transcription model is `gpt-transcribe`;
11. domain transcription hints are configured only through documented supported fields;
12. existing VAD/audio settings remain unchanged;
13. Knowledge Manager deletion can be persisted directly;
14. Matrix schema version is validated;
15. Matrix/knowledge generation is transaction-safe;
16. capped payload ordering does not regress;
17. Settings window says `InterviewAssist Settings`;
18. all existing tests pass;
19. new tests cover the new answer policy and Knowledge Manager fixes;
20. Debug and Release builds pass;
21. existing ERP/SAP, WMS, MAPE/WAPE/Bias, tender/RFP, S&OP/IBP, supplier-delay, consumed-question, and multi-question regressions remain green.

---

## 14. Rollback policy

Reliability comes before novelty.

Keep the previous stable configuration easy to restore during implementation/testing:

```text
answer baseline: gpt-realtime
transcription baseline: gpt-4o-transcribe
```

Do not delete working code paths merely to make the upgrade cleaner.

After the new configuration passes the live benchmark, the new models become the default.

---

## 15. Behavioural-primary confidence vs. retrieval precision

Added after a live defect (2026-09-22): `KnowledgeRetriever.isPreciseMatch` and
`BehaviouralPrimarySelector` answer two different questions and must stay separate.

- **`isPreciseMatch`** — "is this item a strong enough retrieval candidate?" Stays broad
  on purpose: a single exact topic/alias phrase (even a one-word topic like `inventory`)
  is sufficient. Used for retrieval provenance, Reference eligibility, and broad-fallback
  suppression. Unchanged by this hardening pass.
- **`BehaviouralPrimarySelector`** — "does this one verified item describe the specific
  past event the question asked about?" Stricter by design, and abstains when unsure.
  Interview scaffolding ("tell me about a time") is ignored; a token is discriminative
  only if exactly one candidate in the pool has it; a candidate must pass an event gate
  (strong specific phrase, or enough overlap with discriminative tokens) and then clearly
  beat **every** other eligible candidate, otherwise `primaryBehaviouralItemID` is nil.
  Only decides `primaryBehaviouralItemID`; never reorders `itemIDs`, never changes
  retrieval candidacy, and never sets `hasPreciseVerifiedMatch`. Release evidence is
  `BehaviouralPrimaryProductionBenchmarkTests` on the real bundled knowledge.

Root cause of the live defect: a broad responsibility item (`inventory.core`) satisfied
`isPreciseMatch` via a single generic topic word and was then used, unchanged, to decide
behavioural-primary identity too — letting a responsibility area outrank the actual
verified incident (`erp.stocktake-p0`) as "the" story. The fix does not touch
`isPreciseMatch`; it adds the stricter selector as the only thing allowed to set
`primaryBehaviouralItemID`.

When no candidate clears the selector's gate, `primaryBehaviouralItemID` stays `nil` —
this must never be read as "Fred lacks the experience." `KnowledgeRetriever` exposes the
eligible behavioural-capable items as separated `exampleCandidates` (never flattened,
never merged) and `PromptBuilder` adds an explicit `NO HIGH-CONFIDENCE PRIMARY EXAMPLE`
instruction block prohibiting unsupported negative claims and internal-system wording.
