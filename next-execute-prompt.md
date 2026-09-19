# Next Execute Prompt — Answer Policy, Model/Transcription Upgrade, and Knowledge Manager Hardening

## Objective

Implement the next InterviewAssist runtime upgrade exactly as specified in:

- `docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md`
- keep `docs/MATRIX_GENERATOR_DESIGN.md` as the Knowledge Manager architecture baseline

Work from current `main`.

Do not redesign the product. Do not introduce a second LLM call. Do not replace the working Realtime/WebSocket architecture.

The priority order is:

```text
reliability
> factual/boundary compliance
> live usability
> first-token latency
> cost
```

Cost is not an optimisation target.

---

## Required outcomes

### 1. Compact generic Answer Policy

Refactor the current answer-generation instructions so they no longer depend on adding topic-specific rules for WHS, stakeholders, 90-day plans, leadership, conflict, etc.

Preserve these semantics:

- personal past/present claims require VERIFIED EVIDENCE;
- explicit BOUNDARIES override everything;
- absence of retrieved evidence does NOT mean Fred has never done something;
- never say “I haven’t done X” merely because retrieval returned nothing;
- broad verified responsibilities may be expanded using normal professional methods as “my approach”, “I normally”, or “I would”;
- do not turn professional reasoning into an invented past event;
- general competency, hypothetical, scenario, and future-role questions may use professional reasoning without an exact Matrix match;
- specific past examples must come from verified evidence only;
- never invent employers, systems, incidents, metrics, authority, certifications, achievements, or employer-specific/current facts;
- output natural, easy-to-say spoken English only.

Keep the system instructions compact.

Do not add a separate rule for every possible interview topic.

### 2. No-retrieval profile fallback

When normal retrieval has no useful match, deterministically inject a very small verified profile/core fallback rather than sending zero personal context.

Do not inject the entire knowledge base.

Do not add another model call for classification/retrieval.

Preserve all existing explicit boundary-trigger behaviour.

### 3. Upgrade answer model

Change the primary Realtime answer model from:

```text
gpt-realtime
```

to:

```text
gpt-realtime-2.1
```

Initial reasoning effort:

```text
low
```

Before coding the reasoning field, verify the exact current OpenAI Realtime API schema from official docs. Do not guess request-field names.

Keep text-only output.

Preserve:

- long-lived WebSocket;
- manual Option+Space response generation;
- create_response=false;
- transcript flow;
- overlay streaming;
- consumed-question protection.

### 4. Upgrade transcription model

Change input-audio transcription from:

```text
gpt-4o-transcribe
```

to:

```text
gpt-transcribe
```

Verify the exact current OpenAI Realtime transcription schema before coding.

Where supported by the current official schema, add a compact domain context / keyword-hint set containing terms such as:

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

Do not add hundreds of hints.

Do not switch the default to gpt-live-transcribe in this task.

### 5. Do not change audio/VAD behaviour

Keep unchanged:

- PCM16 mono 24 kHz;
- VAD silence 700 ms;
- current per-speaker VAD thresholds;
- prefix padding 500 ms;
- create_response=false;
- current audio capture;
- microphone capture.

---

## Knowledge Manager review fixes

The previous Knowledge Manager implementation commit is:

```text
13372c83946af9fc534b7f7e549aec53b5493b17
```

The overall architecture is acceptable, but fix the following review findings.

### A. Delete persistence bug — REQUIRED

Current flow is broken:

```text
select fact
-> Delete
-> deleteFact calls addFact
-> draft becomes empty
-> canGenerate == false
-> Generate JSON disabled
```

Therefore deletion cannot be directly persisted.

Fix so a user can:

```text
select fact -> Delete -> confirm -> persist/generate
```

without creating or editing another fact.

Use either:

- a Matrix-level dirty state that allows Generate with no current draft; or
- an immediate validated compile/persist/reload transaction on deletion.

Add a regression test proving:

```text
delete
-> persisted matrix
-> generated knowledge
-> KnowledgeStore reload
-> deleted fact no longer retrievable
```

### B. Validate EditableMatrixDocument schemaVersion — REQUIRED

`MatrixCompiler.compile` currently accepts any Matrix schema version.

Add an explicit unsupported-schema compiler error and unit test.

### C. Two-file persistence consistency — REQUIRED

Current Generate sequence:

```text
save matrix.json
write knowledge.json
reload KnowledgeStore
```

is only individually atomic, not transaction-safe as a pair.

Fix so a reported successful generation guarantees:

```text
matrix.json
knowledge.json
in-memory Matrix
active KnowledgeStore
```

all describe the same generation.

Minimum requirements:

- encode and validate both outputs before replacing live files;
- stage both outputs;
- preserve previous valid runtime knowledge if replacement fails;
- never leave corrupt/half-written knowledge.json;
- add failure-injection coverage for failure between file replacements.

If full filesystem multi-file atomicity is impossible, implement explicit rollback/recovery and test it.

### D. Bootstrap ordering invariant

Current bootstrap content is preserved, but boundary-array order changes in three items.

Do not introduce regressions in payloads that PromptBuilder truncates.

Tests must verify exact source order is preserved for:

- evidence
- outcomes
- bridges

Boundaries must remain complete.

### E. Settings window title

Change visible Settings window title to:

```text
InterviewAssist Settings
```

Do not alter internal compatibility identifiers.

---

## Existing runtime behaviour that must remain green

Do not break:

- ERP/SAP grounding;
- supplier-delay scenario;
- behavioural serial-defect example;
- production-scheduling boundary;
- WMS boundary;
- tender/RFP boundary;
- S&OP/IBP boundary;
- MAPE/WAPE/Bias boundary;
- consumed interviewer-turn marker;
- duplicate Option+Space prevention;
- question isolation;
- local KnowledgeStore hot reload;
- overlay sharing exclusion.

Internal compatibility must remain:

```text
target/module = Stealth
executable = Stealth
bundle ID = com.stealth.app
Keychain service = com.stealth.app
signing identity = Stealth Local Signing
```

Do not change `run.sh`, signing setup, entitlements, or overlay screen-sharing behaviour.

---

## Expected files to inspect/change

Likely:

```text
StealthApp/Sources/Stealth/Support/Config.swift
StealthApp/Sources/Stealth/Realtime/RealtimeClient.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
StealthApp/Sources/Stealth/Knowledge/MatrixCompiler.swift
StealthApp/Sources/Stealth/Knowledge/MatrixPersistence.swift
StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift
StealthApp/Sources/Stealth/StealthApp.swift
StealthApp/Tests/StealthTests/*
README.md
docs/ARCHITECTURE.md
```

Keep changes focused.

Do not modify audio capture files unless required only to compile, and if so explain exactly why.

---

## Tests to add

At minimum add tests for:

### Answer policy / retrieval

- empty retrieval receives compact profile fallback;
- explicit boundary retrieval still wins;
- unknown topic does not generate an automatic negative-experience instruction;
- behavioural/specific-past-example path still requires evidence;
- hypothetical/scenario path allows professional reasoning;
- prompt remains compact and does not embed large topic-specific rule blocks.

### Knowledge Manager

- unsupported Matrix schema rejected;
- delete can be persisted directly;
- deletion hot reload removes fact from retrieval;
- pair-persistence failure preserves previous valid runtime knowledge;
- failure between staged replacements recovers consistently;
- exact evidence/outcome/bridge ordering survives bootstrap/compile;
- boundaries remain complete.

### Regression

Run the complete existing Swift test suite.

Do not weaken/delete existing tests.

---

## Model/transcription verification

Before claiming completion:

1. confirm a Realtime session successfully connects using `gpt-realtime-2.1`;
2. confirm the accepted session configuration reports the intended model/config;
3. confirm `gpt-transcribe` produces completed interviewer transcripts;
4. verify configured domain hints do not cause API schema errors;
5. verify Option+Space still streams text answers;
6. record first-token latency for at least several representative questions;
7. do not access/modify/clear the macOS Keychain except normal existing app API-key use;
8. if a live API/manual step requires user interaction, report it instead of silently changing security settings.

---

## Benchmark set

Use a compact representative set including:

```text
ERP / SAP
MAPE / WAPE / Bias
WMS
formal tender / RFP
specific behavioural example
WHS / hazards
stakeholder management
conflict / competing priorities
first 90 days
first six months
unknown rail-domain scenario
unknown general competency
specific past-example request without matching evidence
multi-part interviewer question
```

Do not fabricate benchmark facts.

---

## Build validation

Run:

- complete Swift tests;
- Debug build;
- Release build.

Do not modify `run.sh`.

---

## Commit

After all code/tests/builds that can be completed non-interactively pass:

```text
Upgrade answer policy and realtime models
```

Push to `main`.

---

## Completion report

Report exactly:

1. commit SHA;
2. changed files;
3. Answer Policy changes;
4. no-retrieval fallback behaviour;
5. answer model and reasoning configuration;
6. transcription model and hint configuration;
7. delete-persistence fix;
8. Matrix schema validation fix;
9. two-file persistence/rollback strategy;
10. ordering invariant tests;
11. total tests / failures;
12. Debug build result;
13. Release build result;
14. Realtime connection result;
15. transcription live result;
16. Option+Space live result;
17. first-token latency observations;
18. any manual/live verification still requiring the user;
19. protected file status;
20. bundle/Keychain/signing identifier status;
21. HEAD/origin-main sync status.

If anything fails, report it clearly. Do not weaken grounding or existing runtime safety to get green.
