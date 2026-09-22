# InterviewAssist — Interview Pack First Design

**Status:** APPROVED TARGET DESIGN  
**Purpose:** implementation authority for the next InterviewAssist refactor  
**Current code status:** legacy Interview Profile / Focus-Support runtime still exists and must be migrated in phases  
**Source format:** the existing human-readable FINAL interview Markdown style

---

## 1. Product decision

InterviewAssist should act as a **live execution layer over a deeply prepared interview document**, not as a second interview-preparation engine.

The real workflow is:

1. Before an interview, ChatGPT prepares one FINAL Markdown file.
2. The file already contains likely questions, variants, spoken answers, verified STAR evidence links, likely follow-ups with answers, technical quick answers, boundaries, and timing guidance.
3. The user imports that Markdown file into InterviewAssist and activates it.
4. During the interview, the active Markdown pack is the **default and primary search scope**.
5. Only when the active pack does not contain a sufficiently strong answer source should runtime fall back to the verified Matrix or general professional reasoning.

Target runtime:

```text
Audio / transcript
    -> current interviewer turn
    -> Active Interview Pack retrieval
         -> strong pack match
              -> selected prepared item
              -> relevant hard boundaries
              -> PromptBuilder
              -> LLM spoken adaptation
         -> pack miss / weak match
              -> QuestionRouter
                   -> behavioural/personal history -> VERIFIED Matrix fallback
                   -> scenario/hypothetical -> professional reasoning + boundaries
                   -> factual/general -> stable general knowledge + boundaries
                   -> named system/gap -> existing boundary-safe bridge
```

The LLM still formulates the final answer. On a pack hit its role is primarily:

- interpret the interviewer's actual wording;
- adapt the prepared answer;
- shorten/reorder naturally;
- answer the exact follow-up;
- preserve natural spoken English.

It must not rediscover, merge, or invent Fred's personal history when the pack already contains the prepared material.

---

## 2. Markdown source-format contract

Do **not** require YAML/frontmatter or a new authoring schema.

Future packs use the same structure as the existing FINAL documents.

Primary question:

```markdown
## Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
**Likely variants:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How do you prioritise multiple urgent demands?
**Panel is listening for:** Resilience, courage, safety judgement, prioritisation, clear communication.
**Primary evidence:** STAR 1
**Backup:** STAR 8

### Spoken answer

...

### Likely follow-ups

**How did you decide what to prioritise?**
...

**Did anyone push back on your decision?**
...

**What changed after that incident?**
...
```

Technical answers:

```markdown
## Technical Quick Answers
### ERP / WMS / SAP
...
### Forecasting / Reporting
...
```

Global truth guard:

```markdown
## Do Not Overclaim
- Do not claim direct SAP experience.
- ...
```

Timing:

```markdown
## 30-Minute Interview Timing
- ...
```

Markdown is the user-facing source of truth. InterviewAssist may compile it to internal Codable/JSON for fast deterministic runtime lookup.

### Broad-question authoring policy

Do **not** create a second duplicated answer library just for generic/broad questions.

Prepare broad questions through the existing source format:

1. **Broad past-example wording** belongs in `**Likely variants:**` of exactly one deliberately chosen primary Q whenever the preparation model can decide the best default story in advance.
   - Example: `Tell me about a challenge you faced.` may be added to the Likely variants of the one Q/story selected as the best general challenge example for that role.
   - The same generic variant must not be copied into several Q sections; that would manufacture ambiguity.
2. **Broad approach/method questions** belong under `## Technical Quick Answers` as short method-first prepared answers.
   - Examples: `Prioritisation Approach`, `Stakeholder Management Approach`, `Problem-Solving Approach`, `People Leadership Approach`.
   - These should answer the method directly in roughly 30–45 seconds and may briefly reference one verified example only if useful.
3. `PACK_BROAD` is the runtime fallback for broad wording that was **not** deliberately mapped during preparation or remains genuinely ambiguous.
4. On unresolved `PACK_BROAD`, the LLM may choose exactly one from at most three bounded prepared candidates in Phase 3. It must not synthesize a new personal event or blend stories.

This keeps interview strategy in the prepared Markdown while avoiding duplicated STAR answers and unnecessary live model discretion.

The normative generation skeleton is `INTERVIEW_PACK_AUTHORING_TEMPLATE.md`. Future ChatGPT-generated interview packs should follow that template unless a role genuinely requires an additional section supported by the parser.

---

## 3. Storage

On import, copy the source file into Application Support rather than permanently depending on the original external URL.

Suggested layout:

```text
~/Library/Application Support/InterviewAssist/
    InterviewPacks/
        <UUID>/
            source.md
            pack.json
```

- `source.md`: exact imported Markdown.
- `pack.json`: deterministic compiled representation.
- Replacing a pack replaces/copies source and recompiles JSON.
- Active selection persists across restart.
- Changing active pack resets follow-up family state.
- User never edits JSON.

---

## 4. Runtime model

Suggested structures:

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
    let id: String              // Q01...
    var title: String
    var likelyVariants: [String]
    var panelListeningFor: String?
    var primaryEvidence: String?
    var backupEvidence: String?
    var spokenAnswer: String
    var followUps: [InterviewPackFollowUp]
}

struct InterviewPackFollowUp: Codable, Identifiable {
    let id: String              // Q02.F01...
    var question: String
    var spokenAnswer: String
}

struct InterviewPackQuickAnswer: Codable, Identifiable {
    let id: String
    var title: String
    var spokenAnswer: String
}

struct InterviewPackStory: Codable, Identifiable {
    let id: String              // STAR 1 / Reserve STAR...
    var title: String
    var capabilities: [String]
    var evidenceText: String
    var followUps: [InterviewPackFollowUp]
}
```

A pack match must record at least:

- match kind: primary / follow-up / quick answer;
- parent primary-question ID where applicable;
- item ID;
- score;
- top-vs-second margin;
- diagnostic match reason.

---

## 5. Deterministic parser

Add an `InterviewPack/` module containing model, parser, persistence, store, retriever, runtime state and UI.

No LLM parsing.

### Primary questions

Recognise headings shaped like:

```text
## Q01. ...
## Q12. ...
```

Parse inline metadata:

- `**Likely variants:**` — split on `|`;
- `**Panel is listening for:**`;
- `**Primary evidence:**`;
- `**Backup:**`.

### Spoken answer

Text after `### Spoken answer` until `### Likely follow-ups` or the next `##` belongs to the primary prepared answer. Preserve paragraph boundaries.

### Likely follow-ups

After `### Likely follow-ups`, every bold question starts a new first-class follow-up:

```markdown
**How did you decide what to prioritise?**
prepared answer...
```

Collect until the next bold question / subsection / top-level question.

Follow-ups are not opaque parent text. They must be individually indexed and independently retrievable.

### STAR library

Parse `## Core STAR Library`, `### STAR N - ...`, and Reserve STAR. The STAR is supporting verified evidence. Parse any explicit STAR-specific follow-ups.

### Technical Quick Answers

Under `## Technical Quick Answers`, every child `###` heading becomes a first-class searchable quick-answer item.

### Boundaries

Parse bullets from `## Do Not Overclaim` into pack-level global boundaries. These apply to every live route.

### Timing

Parse `## 30-Minute Interview Timing` as guidance. Do not invent a more complex authoring schema.

### Failure behaviour

Return deterministic warnings/errors for duplicate Q IDs, missing answers or malformed sections. Never fabricate missing structure.

---

## 6. Retrieval hierarchy

Search candidates, in order of importance:

1. explicit follow-ups under the current active family;
2. current-family generic follow-up continuation;
3. globally searchable explicit follow-ups;
4. primary question title + Likely variants;
5. Technical Quick Answer titles;
6. direct STAR-library fallback for behavioural/personal questions that are not strongly covered by prepared Q sections;
7. pack miss -> fallback stack.

Primary evidence STAR content normally supports an already selected question and must not compete against a strong Q/follow-up/Quick Answer match.

However, the STAR library is still part of the Active Interview Pack. A STAR may become a direct prepared answer source when the interviewer asks for a behavioural example that is not strongly covered by a Q section. This is especially important for Reserve STAR material that exists specifically for questions such as automation/innovation and may have its own prepared follow-ups.

Direct STAR retrieval rules:

- search STARs only after no strong Q / explicit follow-up / Quick Answer match;
- use title, capabilities, evidence text and STAR follow-up questions as local retrieval signals;
- require adequate score/margin; do not force a story;
- a selected STAR is one prepared event only — never blend STARs;
- STAR-specific follow-ups remain in the same STAR family;
- direct STAR selection still counts as a Pack hit and therefore does not reopen unrestricted Matrix story competition.

Do not use vector DB or cloud retrieval.

For normal specific questions, section selection remains deterministic and local. A narrow exception exists for genuinely broad/ambiguous behavioural questions: after deterministic retrieval has reduced the pack to a small bounded candidate set, the LLM may choose **exactly one** prepared candidate. It must never search the unrestricted Matrix at that stage, invent a new event, or blend candidates.

A wrong STAR is worse than a miss. Require both adequate absolute score and adequate top-vs-second margin.

### Broad / ambiguous questions

Broad questions need a separate runtime decision because their wording may legitimately fit several prepared answers.

Examples:

- `Tell me about a challenge you faced.`
- `Tell me about a difficult situation.`
- `How do you manage priorities?`
- `Tell me about a time you improved something.`
- `How do you deal with pressure?`

Use four retrieval outcomes:

```text
PACK_EXACT
PACK_FOLLOWUP
PACK_BROAD
PACK_MISS
```

Rules:

1. Follow-up continuity has priority. If the turn is a generic continuation of the current question family, do not invoke broad selection.
2. A strong title / Likely variant / explicit follow-up / Quick Answer match remains `PACK_EXACT`.
3. `PACK_BROAD` applies only when the question is genuinely low-specificity and multiple prepared pack items are plausible.
4. Local deterministic retrieval first narrows the set to at most **3** prepared candidates.
5. If one candidate clearly wins, select it deterministically.
6. If the top candidates remain materially ambiguous, the LLM may choose **exactly one** from the bounded candidate set.
7. The LLM selection prompt must prohibit:
   - inventing another event;
   - merging two STARs;
   - using unrestricted Matrix search merely because the pack question was broad;
   - changing verified facts, metrics, actors, systems or ownership.
8. If none of the prepared candidates meaningfully fits, return `PACK_MISS` and use the normal fallback stack.

Broad behavioural wording and broad approach wording are different:

- `Tell me about a time...`, `Give me an example...`, `Describe a situation...` -> one prepared past event.
- `How do you...`, `What is your approach...`, `How would you normally...` -> explain the method first; optionally use one short prepared verified example when it materially helps.

For an approach-style broad question, do not replay a full STAR by default.

Suggested provenance for diagnostics/history:

```text
packBroad
```

When `packBroad` uses an LLM tie-break, diagnostics should record the bounded candidate IDs and the one selected ID. The spoken answer must not expose that machinery.

---

## 7. Follow-up handling

This is a core design requirement.

Maintain runtime state around a current **family**, because a live answer can be grounded either in a prepared Q section or directly in a STAR (for example a Reserve automation STAR).

```swift
enum InterviewPackFamilyRef: Codable, Equatable {
    case question(String)   // Q01...
    case story(String)      // STAR 1 / Reserve STAR...
}

struct InterviewPackRuntimeState {
    var activePackID: UUID?
    var currentFamily: InterviewPackFamilyRef?
    var lastMatchedItemID: String?
    var lastMatchKind: InterviewPackMatchKind?
}
```

Do not model continuity only as `currentPrimaryQuestionID`; that would lose STAR-specific follow-up continuity when a STAR is selected directly.

### A. Explicit follow-up in current family

If Q08 is active and interviewer asks `How much did you save?`, match the prepared Q08 follow-up directly.

Do not rerun global Matrix story selection. Do not invent a savings figure.

### B. Generic contextual follow-up

Turns such as:

- Why?
- What happened next?
- What did you personally do?
- What was the result?
- What was the biggest risk?
- What did you learn?
- Would you do anything differently?
- Can you explain that?

contain little independent topic information.

If a primary question family is active, stay inside that family and linked primary STAR. The LLM may answer from the parent answer, explicit follow-ups and linked verified story, but must not switch to another STAR.

### C. Clear topic change

Continuity is a bonus, not a lock.

If Q02 safety is active and the next turn is `What ERP systems have you used?`, switch to the ERP/WMS/SAP quick answer.

If Q06 is active and next turn asks warehouse KPIs, switch to Q10.

Short questions containing a strong new topic, e.g. `SAP?`, `First 90 days?`, `Inventory accuracy?`, must be allowed to break continuity.

### D. Explicit follow-up asked as the first question

All explicit follow-ups must also be searchable globally.

If the panel starts with `Why Sydney Trains?`, it can match Q01's prepared follow-up and set Q01 as the current family.

### E. Scenario -> real-example transition

For Q12, `Can you give a real example?` must use the prepared Q12 follow-up/STAR 1 example. The initial Q12 remains future/scenario language; the follow-up is the prepared real past example.

---

## 8. Primary evidence and backup

Use `**Primary evidence:** STAR N` as a direct supporting link.

On a Q/follow-up match:

- attach the linked primary STAR if useful;
- do not automatically attach backup;
- never blend primary and backup into one synthetic event.

Backup exists for deliberate source switching only if the question angle no longer fits the primary story.

---

## 9. Prompt construction

### Exact prepared follow-up

Send:

```text
CURRENT INTERVIEWER QUESTION

ACTIVE INTERVIEW PACK MATCH
Parent: Q08 ...
Type: prepared follow-up

PREPARED FOLLOW-UP ANSWER
...

PRIMARY EVIDENCE
STAR 7 (only if needed)

GLOBAL BOUNDARIES
...
```

The explicit prepared follow-up is primary.

### Generic contextual follow-up

Send the current family only:

```text
CURRENT INTERVIEWER QUESTION
CURRENT INTERVIEW FAMILY
PARENT PREPARED ANSWER
OTHER PREPARED FOLLOW-UPS IN THIS FAMILY
LINKED PRIMARY VERIFIED STORY
GLOBAL BOUNDARIES
```

Instruction: answer the exact follow-up; do not repeat the whole STAR unless asked; do not switch events.

### Primary/quick-answer match

Send only the selected prepared item, relevant linked evidence, and hard boundaries.

Core policy:

- answer the actual current turn;
- prepared pack content is the primary source;
- natural paraphrase/shortening/reordering is allowed;
- no new personal facts;
- no changed numbers, systems, employers, actors, authority or causality;
- no cross-STAR merge;
- scenario/general reasoning cannot be turned into an invented past event;
- global boundaries always override.

Output remains spoken answer text only.

---

## 10. Pack hit must bypass global story competition

On a sufficiently strong pack match:

```text
Pack match -> boundaries -> PromptBuilder -> LLM
```

Do **not** run:

- Interview Profile Focus/Support boosts;
- global behavioural-primary story competition;
- role-specific Matrix aliases to re-decide the event;
- arbitrary Matrix top-ups.

This is a central acceptance criterion.

---

## 11. Pack miss fallback

Only after a genuine pack miss:

### Behavioural / personal history
Use VERIFIED Matrix fallback. Select one verified event if available. If none exists, do not invent one.

### Scenario / hypothetical
Use professional reasoning plus role context/boundaries. Past personal claims still require verified support.

### Factual/general
Use stable general knowledge where appropriate.

### Named system / gap
Preserve existing verified boundary-safe logic.

Matrix remains the **global verified personal truth store**, but it is not the first live search domain when the active pack covers the question.

---

## 12. Boundary guard

Two sources remain authoritative:

1. active pack `Do Not Overclaim`;
2. global VERIFIED Matrix hard boundaries.

Do not send the entire Matrix on a pack hit. Use a narrow BoundaryGuard/relevant boundary retrieval.

Unverified Reference content stays outside the new primary live-answer path.

---

## 13. Active Interview UI

Replace the normal user-facing Profile workflow with a Markdown-pack workflow.

Menu:

```text
Active Interview:
Sydney Trains - Warehouse Manager TFLE...
```

Click opens an Active Interview window.

Suggested layout:

```text
CURRENT INTERVIEW
Company
Role
Markdown filename
12 prepared questions
N prepared follow-ups
N technical quick answers
Ready

[ Replace Markdown... ] [ Deactivate ]
[ Show in Finder ]

IMPORT INTERVIEW PACK
[ Drop Markdown here ]
[ Choose Markdown... ]

RECENT INTERVIEW PACKS
...
```

Do not expose Focus Items / Support Items / JD analyzer / manual aliases in the normal workflow.

Use `Import Markdown...`, not Upload.

After import show parser counts and warnings.

---

## 14. Persistence/store API

At minimum:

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

- active pack persists across restart;
- switching active pack updates runtime immediately;
- follow-up state resets on pack change;
- delete active pack safely deactivates it;
- import/replace recompiles internal JSON/index.

---

## 15. History and diagnostics

Track answer source:

- `packPrimary`;
- `packFollowUp`;
- `packQuickAnswer`;
- `packStory`;
- `packContextualFollowUp`;
- `packBroad`;
- `matrixFallback`;
- `scenarioReasoning`;
- `generalKnowledge`;
- `gapBridge`.

When pack-based, record pack ID, primary question ID and item ID.

Developer-only diagnostics may show `SOURCE: PACK FOLLOW-UP / Q02.F01`; never expose this metadata in spoken answers.

---

## 16. Migration phases

Do not big-bang rewrite.

### Phase 1 — Interview Pack core
Models, parser, persistence, store and tests. No production routing change yet.

### Phase 2 — Retriever and follow-up state
Deterministic retrieval, explicit nested follow-ups, global follow-up indexing, contextual continuation, topic switching, diagnostics and tests.

### Phase 3 — Runtime integration
If active pack exists, Pack First path takes precedence. Strong pack hits bypass Matrix story competition. Pack misses use existing fallback stack.

### Phase 4 — Active Interview UI
Replace primary Profile UI with Import/Activate/Replace/Deactivate/Recent Packs. Keep legacy Profile code temporarily for compatibility.

### Phase 5 — History/diagnostics
Record provenance.

### Phase 6 — Cleanup
Only after full regression/build pass, remove obsolete Focus/Support runtime/UI, JD analyzer wiring and interview-specific global aliases that exist only for the old approach.

---

## 17. Production acceptance corpus

Use the Sydney Trains FINAL pack style as the first production acceptance corpus.

Primary mappings:

- Q01 introduction/motivation;
- Q02 safety + competing priorities;
- Q03 stakeholder conflict;
- Q04 limited resources;
- Q05 process improvement;
- Q06 negative stock/root cause;
- Q07 ERP/process change;
- Q08 freight/financial corrective action;
- Q09 stocktake/audit integrity;
- Q10 warehouse KPIs;
- Q11 material shortage;
- Q12 safety vs production pressure.

Required follow-up cases include:

- Why Sydney Trains?
- You haven't worked in rail before. How would you manage that gap?
- How did you decide what to prioritise?
- Did anyone push back?
- How did you know it was not user error?
- What did you personally do?
- How much did you save?
- Which three KPIs would you prioritise?
- What if there is no stock anywhere in the network?
- What if Production says the deadline cannot move?
- Can you give a real example?

Test realistic paraphrases, not only exact strings.

Critical regressions:

1. Q08 -> `How much did you save?` returns prepared no-savings answer; Matrix story search is not run.
2. Q06 -> generic `What did you personally do?` stays Q06 / STAR 5.
3. Q06 -> `What ERP systems have you used?` switches to ERP quick answer.
4. No current family -> `Why Sydney Trains?` globally finds Q01 follow-up.
5. Q12 -> `Can you give a real example?` uses prepared NSW warehouse / STAR 1 example without inventing rail experience.
6. Q03 -> `Why?` continues Q03.
7. Q03 -> `SAP?` switches topic and applies no-direct-SAP boundary.

---

## 18. Test requirements

Add unit/integration coverage for:

- parser of Q01-Q12 style;
- Likely variants;
- Primary/Backup evidence;
- Spoken answer boundaries;
- explicit follow-ups as first-class items;
- Technical Quick Answers;
- STAR library;
- Do Not Overclaim;
- malformed/duplicate section diagnostics;
- import/copy/compile;
- active persistence;
- replace/delete/deactivate;
- primary retrieval;
- explicit follow-up retrieval;
- standalone follow-up retrieval;
- generic continuity;
- new-topic reset;
- short strong topic reset;
- ambiguous weak match -> miss;
- pack hit bypasses Matrix story competition;
- pack miss behavioural -> Matrix;
- pack miss scenario -> reasoning;
- global boundaries survive every route;
- no cross-STAR merge;
- scenario does not become invented past event;
- Q12 real-example transition.

---

## 19. Non-goals

Do not add:

- YAML/frontmatter requirement;
- vector database;
- embedding service;
- cloud DB;
- server-side pack storage;
- LLM Markdown parsing;
- LLM section selection;
- new Focus/Support concepts;
- automatic fabricated stories;
- complicated authoring UI.

The purpose of the refactor is **less complexity, faster live execution and higher truth reliability**.

---

## 20. Document authority

For this refactor:

1. this file is the approved target design;
2. `../next-execute-prompt.md` defines the current implementation slice and gates;
3. `ARCHITECTURE.md` documents the existing code baseline, not the target;
4. Matrix and boundary truth invariants remain authoritative;
5. removed Profile-first/original implementation-plan docs are historical only and must not be restored as design authority.
