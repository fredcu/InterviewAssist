# InterviewAssist — Interview Pack First Design

**Status:** APPROVED TARGET DESIGN  
**Purpose:** implementation authority for Interview Pack First  
**Authoring template:** `INTERVIEW_PACK_AUTHORING_TEMPLATE.md`

---

## 1. Product model

InterviewAssist is a live execution layer over one pre-prepared Markdown interview pack.

Before an interview, ChatGPT prepares the likely questions, possible phrasings, answers and follow-ups. During the interview, the app should retrieve the prepared block and let the LLM adapt it naturally to the actual wording.

The LLM is an answer adapter, not a story-discovery engine.

It must not invent, merge or reassign personal history.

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

## 6. Retrieval classification

For each new interviewer turn:

```text
current follow-up?
    -> current parent block only

otherwise classify:
    specific question
        -> search Questions only
    broad question
        -> search Broad Questions only
```

If the selected domain has no sufficiently strong match:

```text
PACK_MISS
-> Phase 3 fallback stack
```

There is no cross-domain rescue where a broad question searches all Qs/STARs.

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

This prevents a generic probe from jumping to the wrong story.

---

## 8. Possible phrasings

Every Q/B block must contain `**Possible phrasings:**`.

This field is the main deterministic paraphrase index.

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

---

## 10. Retrieval outcomes

Use:

```text
PACK_EXACT
PACK_FOLLOWUP
PACK_MISS
```

`PACK_BROAD` as a cross-Q candidate-selection mode is no longer part of the target design.

A broad question is not "ambiguous search across everything"; it is a normal lookup inside the dedicated Broad Questions section.

If no broad entry matches, return PACK_MISS.

---

## 11. Search priority

For an active parent:

1. strong new full-question detection;
2. explicit follow-up inside current parent;
3. generic contextual continuation inside current parent.

For a new full question:

1. classify specific vs broad;
2. search only that section;
3. title / exact possible phrasing;
4. strong phrase/paraphrase score;
5. require absolute score and top-vs-second margin;
6. otherwise PACK_MISS.

Do not:
- globally search follow-ups;
- search STAR Library as a primary source;
- search both Questions and Broad Questions and pick whichever scores highest;
- let document order choose an ambiguous match.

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

---

## 13. Pack miss fallback

Only after PACK_MISS:

- behavioural/personal -> VERIFIED Matrix fallback;
- scenario/hypothetical -> professional reasoning + boundaries;
- factual/general -> general knowledge where appropriate;
- named system/gap -> boundary-safe bridge.

Matrix remains the global verified truth store, not the first search domain.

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
- duplicate Q/B ID -> error;
- missing Answer -> error;
- malformed follow-up ID/parent -> error or strong warning;
- duplicate possible phrasing across two blocks in the same section -> warning;
- a Q ID inside Broad Questions or B ID inside Questions -> error;
- unknown searchable answer section -> warning.

Parser may keep compatibility with the old FINAL format during migration, but all newly generated packs must use the new template.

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
Parser/persistence/store — completed for legacy format baseline.

### Phase 2
Retriever/state — current implementation exists but must be hardened/migrated to this two-section contract before live integration.

### Phase 3
Wire Pack First into AppCoordinator/PromptBuilder.

### Phase 4
Active Interview UI.

### Phase 5
History/diagnostics.

### Phase 6
Remove legacy Interview Profile/JD analyzer/Profile-only tests and obsolete pack compatibility code after regression coverage exists.

---

## 17. Authoring authority

Future ChatGPT-generated FINAL interview packs must follow:

`docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`

Core rule:

> Preparation decides the answer block. Runtime retrieves and adapts it.

