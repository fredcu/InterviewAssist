# InterviewAssist — Interview Pack First Design

**Status:** APPROVED TARGET DESIGN  
**Purpose:** implementation authority for Interview Pack First  
**Authoring template:** `INTERVIEW_PACK_AUTHORING_TEMPLATE.md`

---

## 1. Product model

InterviewAssist is a live execution layer over one pre-prepared Markdown interview pack.

Before an interview, ChatGPT prepares the likely questions, possible phrasings, answers and follow-ups. During the interview, the app should retrieve the prepared block and let the LLM adapt it naturally to the actual wording.

On a prepared Q/B hit, the LLM is an answer adapter, not a story-discovery engine. It must not invent, merge or reassign personal history.

On a true Pack miss, the runtime may ask the LLM to generate a **reference answer** so the user is not left without guidance. If the interviewer asks for past personal experience and no verified matching experience is available, the model may generate a **fictional/hypothetical reference story**, but it must be explicitly marked as unverified reference material rather than Fred's real history.

---

## 2. Two searchable answer sections

The Markdown contains exactly two searchable answer domains:

```text
## Questions
## Broad Questions
```

Everything else is supporting material.

### Questions

Contains specific prepared questions:
- motivation/opening;
- behavioural questions;
- technical/system questions;
- scenario/hypothetical questions;
- factual role questions;
- system-gap questions.

Each Q block contains:
- canonical question;
- possible phrasings;
- answer;
- optional panel intent;
- optional primary/backup evidence;
- follow-ups scoped only to that Q.

### Broad Questions

Contains deliberately prepared generic/low-specificity questions:
- Tell me about a challenge you faced.
- Describe a difficult situation.
- How do you manage priorities?
- How do you work under pressure?
- How do you manage stakeholders?
- How do you solve problems?

Each B block contains:
- canonical broad question;
- possible phrasings;
- answer;
- optional evidence;
- follow-ups scoped only to that B block.

Broad search never searches normal Q blocks or STAR Library.

---

## 3. Normative Markdown block format

### Specific question

```markdown
### Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
**Possible phrasings:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How did you manage several urgent demands?
**Panel is listening for:** Safety judgement, prioritisation, communication.
**Primary evidence:** STAR 1
**Backup:** STAR 8

#### Answer

...

#### Follow-ups

##### Q02.F01. How did you decide what to prioritise?
...

##### Q02.F02. Did anyone push back?
...
```

### Broad question

```markdown
### B01. Tell me about a challenge you faced.
**Possible phrasings:** Describe a difficult situation. | Give me an example of a challenging problem at work.
**Broad type:** Past example
**Primary evidence:** STAR 5

#### Answer

...

#### Follow-ups

##### B01.F01. What made that situation difficult?
...

##### B01.F02. What did you learn?
...
```

---

## 4. Supporting STAR Library

`## Core STAR Library` remains allowed as a verified evidence library.

It is **not a live retrieval domain**.

A Q/B block may reference:
- `STAR 1`
- `STAR 5`
- `Reserve STAR`

Runtime may attach the linked STAR as supporting truth after selecting the Q/B block.

Runtime must not search all STARs to decide which story to answer with.

This removes cross-story competition from the primary Pack path.

---

## 5. No separate Quick Answer search domain

Do not maintain a third searchable `Technical Quick Answers` section.

Specific technical/system questions are ordinary Q blocks under `## Questions`.

Examples:

```text
Q13. What ERP systems have you used? What about SAP?
Q14. How do you manage inventory accuracy?
Q15. What would you focus on in your first 90 days?
```

Generic method questions belong under `## Broad Questions`.

Examples:

```text
B02. How do you manage competing priorities?
B03. How do you manage stakeholders with different priorities?
B04. How do you solve operational problems?
```

---

## 6. Retrieval cascade

For each new interviewer turn:

```text
current parent follow-up?
    -> current parent block only

otherwise:
    search Questions
        -> strong Q match: use Q
        -> no strong Q match:
             search Broad Questions
                 -> strong B match: use B
                 -> no strong B match:
                      PACK_MISS
                      -> Phase 3 fallback stack
```

There is no specific-vs-broad classifier before retrieval. `Questions` is the primary prepared-answer layer; `Broad Questions` is the second prepared-answer fallback layer.

Broad Questions still never search STAR Library directly. STAR remains supporting evidence only.

---

## 7. Follow-up ownership

Follow-ups belong to exactly one parent question.

Examples:

```text
Q06
  Q06.F01
  Q06.F02
  Q06.F03

B02
  B02.F01
  B02.F02
```

Rules:

1. If Q06 is current, follow-up matching searches only Q06 follow-ups.
2. If B02 is current, follow-up matching searches only B02 follow-ups.
3. Generic contextual turns such as `Why?`, `What happened next?`, `What did you learn?` stay inside the current parent block.
4. Follow-ups are not globally searched across unrelated parent questions.
5. With no current parent, a low-information follow-up such as `Why?` is not enough to infer a parent and should miss.
6. A clearly new full question breaks continuity and is classified/searchable normally.
7. If a self-contained new full question does **not** match the prepared section strongly enough, return `PACK_MISS`. Do not keep the old parent merely because the new question shares words with the previous answer.

This last rule is essential because `PACK_MISS` is the gateway to the Matrix / generated-reference safety net. A genuinely unprepared question must not be swallowed by stale follow-up continuity.

This prevents a generic probe from jumping to the wrong story and prevents an unprepared new question from being answered as if it were a follow-up to the previous topic.

---

## 8. Possible phrasings

Every normative Q/B block must contain a non-empty `**Possible phrasings:**`.

This field is the main deterministic paraphrase index. It is required because runtime intentionally avoids open-ended semantic story selection. A Q/B block without possible phrasings is an authoring error, not merely an optional omission — the parser rejects it fatally (`missingPossiblePhrasings`). There is no legacy-format exception; the pre-two-section FINAL format is retired (Phase 6B) and is rejected up front with one `unsupportedLegacyFormat` diagnostic.

It should include realistic variants:
- formal panel wording;
- conversational wording;
- short natural wording;
- common synonym phrasing.

Example:

```markdown
### Q13. What ERP systems have you used? What about SAP?
**Possible phrasings:** Which ERP systems have you worked with? | Do you have SAP experience? | SAP? | What systems have you used?
```

The preparation model should deliberately cover likely interviewer wording so runtime does less semantic guessing.

Normalized canonical questions / possible phrasings must be unambiguous across the whole searchable pack. The same exact normalized wording must not belong to two different Q/B blocks, including across `Questions` and `Broad Questions`; otherwise section classification itself is ambiguous. Import should diagnose that conflict rather than silently preferring one section.

---

## 9. Runtime model

Suggested compiled model:

```swift
struct InterviewPack {
    var questions: [InterviewPackQuestion]
    var broadQuestions: [InterviewPackQuestion]
    var starStories: [InterviewPackStory]
    var globalBoundaries: [String]
    ...
}

struct InterviewPackQuestion {
    let id: String            // Q01 or B01
    var title: String
    var possiblePhrasings: [String]
    var answer: String
    var panelListeningFor: String?
    var primaryEvidence: String?
    var backupEvidence: String?
    var followUps: [InterviewPackFollowUp]
}

struct InterviewPackFollowUp {
    let id: String            // Q02.F01 or B02.F01
    var question: String
    var answer: String
}
```

Q and B may share one compiled question type; the section determines their search domain.

Runtime state:

```swift
enum InterviewPackFamilyRef {
    case question(String)     // Qxx
    case broad(String)        // Bxx
}

struct InterviewPackRuntimeState {
    var activePackID: UUID?
    var currentFamily: InterviewPackFamilyRef?
    var lastMatchedItemID: String?
    var lastMatchKind: InterviewPackMatchKind?
}
```

STAR is not a current family because STAR is not independently selected in normal Pack retrieval.

The intended operating model is one fixed Active Interview Pack for the duration of a live interview session. Conversational Q/B family state is reset when the interview session stops/starts again, and it is also reset when a different pack/source is observed before a later Reply. The design does not require extra lifecycle observers for deactivate/reactivate or mid-stream pack switching because those are outside the intended live-interview workflow.

---

## 10. Retrieval outcomes

Use:

```text
PACK_EXACT
PACK_FOLLOWUP
PACK_MISS
```

`PACK_BROAD` as a cross-Q candidate-selection mode is no longer part of the target design.

A broad question is not "ambiguous search across everything". It reaches the dedicated `Broad Questions` section only after no sufficiently strong Q match exists.

If no Broad Questions entry matches, return PACK_MISS.

---

## 11. Search priority

For an active parent:

1. first resolve a genuine parent-scoped explicit follow-up or generic contextual probe;
2. otherwise treat the turn as a new question;
3. search `Questions` first;
4. if no sufficiently strong Q match exists, search `Broad Questions`;
5. if no sufficiently strong B match exists, return `PACK_MISS` so Phase 3 can generate the correct fallback/reference.

Lexical overlap with the current answer alone is not sufficient to turn a self-contained new question into a follow-up.

For each new-question search layer:

1. canonical title / exact possible phrasing;
2. strong phrase/paraphrase score;
3. require absolute score and top-vs-second margin;
4. otherwise continue to the next layer.

Do not:
- globally search follow-ups;
- search STAR Library as a primary source;
- compare Q and B candidates in one common ranking;
- let document order choose an ambiguous match.

The order is deliberate:

```text
Questions -> Broad Questions -> PACK_MISS
```

A weak Q candidate must not block a strong Broad Questions match. Only a Q result that independently clears the Questions threshold/margin ends the cascade.

---

## 12. Prompt construction

On Q/B hit send:

```text
CURRENT INTERVIEWER QUESTION

ACTIVE INTERVIEW PACK MATCH
Parent: Q06 or B02

PREPARED ANSWER
...

PARENT FOLLOW-UPS
... only if useful for context

LINKED VERIFIED STAR
... only the explicitly linked primary evidence when useful

GLOBAL BOUNDARIES
...
```

Instruction to LLM:
- answer the exact wording;
- preserve the prepared answer's facts;
- natural shortening/reordering allowed;
- no new personal facts;
- no cross-story merge;
- no changed metrics/actors/ownership;
- do not select another Q/B/STAR.

For standard interview mode, a prepared-pack hit should not inject the rolling recent transcript into the pack prompt. The selected Q/B block and parent-scoped follow-up state already provide the needed answer context, and omitting unrelated recent speech prevents accidental provenance mixing. Phone mode may include the bounded mixed conversation needed to identify the current interviewer prompt, but it must be labelled as conversational context only and never as personal evidence.

---

## 13. Pack miss fallback and generated reference

A Pack miss is expected and must not leave the user with a blank response.

After `PACK_MISS`:

```text
PACK_MISS
    -> classify the uncovered question
    -> personal / behavioural past experience
         -> try VERIFIED Matrix for a relevant real example
         -> if no suitable verified example exists:
              generate UNVERIFIED REFERENCE STORY
    -> scenario / hypothetical
         -> generate professional reference answer
    -> factual / general
         -> generate reference answer from stable model knowledge
    -> named system / gap
         -> use boundary-safe bridge / reference answer
```

### Unverified reference story

For an uncovered question such as `Tell me about a time you...` where no prepared Q/B block and no suitable VERIFIED Matrix event exists, the LLM may create a plausible sample story purely to help the user avoid freezing.

Requirements:

- UI/provenance must label it clearly as `AI REFERENCE — UNVERIFIED` or equivalent;
- it is guidance, not a claim that the event happened;
- it must not be inserted into the Matrix, STAR Library or Interview Pack automatically;
- it must not become evidence for later turns merely because it was generated once;
- it must not contradict known hard boundaries;
- if the uncovered personal-history question itself triggers an explicit verified hard boundary or gap-bridge condition (for example a confirmed no-direct-experience area), do **not** generate a fictional past-event story; return a boundary-safe verified/bridge answer instead;
- avoid unnecessary invented employer names, exact metrics, named systems, authority or ownership;
- prefer a concise, realistic example structure the user can adapt to facts they actually know;
- the user decides whether and how to use it.

A generated reference story may be written in a ready-to-speak style because the overlay is private, but its source/provenance must remain visibly unverified.

### Generated reference answer

For scenario, approach, factual or general questions, the LLM may generate a direct professional answer without pretending it is past personal experience.

Examples:

- `What would you do if a supplier failed at the last minute?`
- `How would you approach a warehouse KPI review?`
- `What is cycle counting?`

These can be answered from professional reasoning/general knowledge plus applicable boundaries.

### Fallback priority

For personal-history questions:

1. prepared Questions answer;
2. prepared Broad Questions answer;
3. relevant VERIFIED Matrix example;
4. unverified AI reference story.

For non-personal questions:

1. prepared Questions answer;
2. prepared Broad Questions answer;
3. generated professional/general reference answer where appropriate.

Matrix remains the global verified truth store, not the first search domain. Generated reference content is a separate provenance class and never silently becomes verified truth.

For standard mode, generated AI-reference prompts should contain only the current turn, target-role context if needed, and applicable boundaries. Do not feed the rolling recent transcript into the fictional sample generator. Phone mode may retain the bounded mixed conversation solely to identify the current prompt.

When a Q/B block links `Primary evidence` to the STAR Library, runtime must resolve that story by exact normalized story ID, not by string prefix. `STAR 1` must never accidentally resolve `STAR 10`, and vice versa.

---

## 14. Parser requirements

The parser must recognise:

```text
## Questions
### Q01...
**Possible phrasings:** ...
#### Answer
#### Follow-ups
##### Q01.F01...

## Broad Questions
### B01...
**Possible phrasings:** ...
#### Answer
#### Follow-ups
##### B01.F01...
```

Diagnostics:
- both `## Questions` and `## Broad Questions` headings must be present, even if one section has no blocks yet -> error (`missingRequiredSection`);
- duplicate Q/B ID -> error;
- missing or empty Possible phrasings on a normative Q/B block -> error;
- missing Answer -> error;
- malformed follow-up ID/parent -> error or strong warning;
- the same normalized canonical/possible wording owned by two different Q/B blocks anywhere in the searchable pack, including across sections -> error;
- a Q ID inside Broad Questions or B ID inside Questions -> error;
- unknown searchable answer section -> warning.

The pre-two-section FINAL format is retired. Recognisable legacy syntax is rejected with a fatal `unsupportedLegacyFormat` diagnostic; it is never imported or migrated at runtime.

---

## 15. UI

Active Interview UI should show at least:

```text
Company
Role
Markdown filename
N specific questions
N broad questions
N follow-ups
Ready
```

Import/Replace/Deactivate/Recent Packs remain as previously designed.

---

## 16. Migration phases

### Phase 1
Parser/persistence/store — completed.

### Phase 2
Retriever/state — current implementation exists but must be hardened/migrated to this two-section contract before live integration.

### Phase 3
Wire Pack First into AppCoordinator/PromptBuilder.

### Phase 4
Active Interview UI.

### Phase 5
History/diagnostics.

### Phase 6
Remove legacy Interview Profile/JD analyzer/Profile-only tests (Phase 6A, completed) and retire pre-two-section FINAL Markdown pack compatibility (Phase 6B, completed) after regression coverage exists.

---

## 17. Authoring authority

Future ChatGPT-generated FINAL interview packs must follow:

`docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`

Core rule:

> Preparation decides the answer block. Runtime retrieves and adapts it.

