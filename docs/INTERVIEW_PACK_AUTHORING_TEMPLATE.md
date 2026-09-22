# InterviewAssist — Interview Pack Authoring Template

**Status:** normative authoring template for future FINAL interview Markdown packs  
**Audience:** ChatGPT or another preparation model generating the finished interview pack  
**Runtime contract:** compatible with `docs/INTERVIEW_PACK_DESIGN.md`

This template intentionally uses only the human-readable Markdown structure supported by InterviewAssist. Do not add YAML/frontmatter.

## Authoring rules

1. Use verified user evidence only. Never invent employers, systems, metrics, ownership, savings, team sizes or results.
2. One behavioural answer = one verified event. Do not blend STAR stories.
3. Keep the primary spoken answer normally around 60–90 seconds.
4. Keep prepared follow-up answers concise, usually 15–40 seconds.
5. Technical/approach Quick Answers should normally be 30–45 seconds.
6. Every primary Q must contain `### Spoken answer`.
7. Every explicit follow-up is a bold question followed by its prepared answer.
8. `**Primary evidence:**` should point to the one preferred STAR where applicable.
9. `**Backup:**` is optional and must not be blended into the primary answer.
10. Every negative/ownership boundary that matters live belongs in `## Do Not Overclaim`.
11. Do not add the same generic broad Likely variant to several Q sections.
12. Broad past-example questions should be deliberately mapped to one preferred Q/story during preparation when possible.
13. Broad method/approach questions should be prepared as Technical Quick Answers rather than forcing a STAR answer.
14. Leave genuinely ambiguous broad questions to PACK_BROAD; do not create duplicate answers merely to cover every wording.
15. Preserve the section names and heading levels shown below.

## Broad-question preparation rule

Use the existing structure rather than adding a separate "Broad Questions" answer library.

For a generic past-example question such as:

- Tell me about a challenge you faced.
- Describe a difficult situation.
- Tell me about a time you worked under pressure.
- Tell me about a time you improved something.

choose the best role-relevant prepared story in advance and add that generic wording to that Q's `**Likely variants:**`.

Example:

```markdown
## Q06. Tell us about a difficult operational problem you identified and solved.
**Likely variants:** Describe a stock discrepancy you investigated. | Give an example of root-cause analysis. | Tell me about a challenge you faced. | Describe a difficult situation.
```

Do not add those same two generic variants to Q02, Q04 and Q06 at the same time.

For broad approach questions such as:

- How do you manage competing priorities?
- What is your approach to stakeholder management?
- How do you solve operational problems?
- How do you manage an underperforming team member?

prepare method-first Quick Answers:

```markdown
### Prioritisation Approach
I start with safety and non-negotiable controls, then look at operational/customer impact, urgency and available resources. I make the trade-offs visible early, assign clear ownership and communicate any delay before it becomes a surprise. If useful, I can then give a specific example.
```

PACK_BROAD remains the fallback for unmapped or genuinely ambiguous broad wording.

---

# {Company} - {Role}

## InterviewAssist FINAL Training Pack - {DD Mon YYYY}

**Interview:** {format, duration, panel if known}  
**Answer rule:** factual, concise, usually 60–90 seconds; use one verified STAR for behavioural questions.  
**Official emphasis:** {key capability / role emphasis from JD or interview information}.  
**Core strategy:** learn the opening sentence, 3–5 anchor points and the result; do not memorise every word.

---

## Focus Capability Coverage

| Focus capability | Primary evidence | Backup |
|---|---|---|
| {Capability 1} | STAR 1 | STAR 4 |
| {Capability 2} | STAR 2 | STAR 6 |
| {Capability 3} | STAR 3 | Reserve STAR |

### KPI memory framework

**{short memory framework if useful}**

{Optional one-line role-specific prioritisation note.}

---

## Core STAR Library

### STAR 1 - {Short factual title}
**Capabilities:** {Capability A} | {Capability B} | {Capability C}

{Compact verified story evidence. Preserve exact actors, systems, numbers and ownership. This is supporting truth, not a rewritten fictional STAR.}

### STAR 2 - {Short factual title}
**Capabilities:** {Capability A} | {Capability B}

{Verified story evidence.}

### STAR 3 - {Short factual title}
**Capabilities:** {Capability A} | {Capability B}

{Verified story evidence.}

{Continue STAR 4...STAR N as needed.}

### Reserve STAR - {Specialist / automation / secondary story}
**Capabilities:** {Capability A} | {Capability B}

{Verified reserve story evidence.}

### Likely follow-ups for the Reserve STAR

**{Specific reserve-story follow-up question?}**  
{Prepared answer.}

**{Another reserve-story follow-up question?}**  
{Prepared answer.}

---

## High-Probability Panel Questions

## Q01. {Opening / motivation question}
**Likely variants:** {Variant 1} | {Variant 2} | {Variant 3}
**Panel is listening for:** {what the panel is likely assessing}
**Primary evidence:** Opening - no STAR required

### Spoken answer

{Prepared spoken answer.}

### Likely follow-ups

**{Follow-up question?}**  
{Prepared answer.}

**{Follow-up question?}**  
{Prepared answer.}

---

## Q02. {Behavioural question}
**Likely variants:** {specific paraphrase} | {specific paraphrase} | {optional deliberately assigned generic broad wording}
**Panel is listening for:** {capabilities}
**Primary evidence:** STAR 1
**Backup:** STAR 4

### Spoken answer

{60–90 second spoken STAR answer based on STAR 1 only.}

### Likely follow-ups

**{Probe about decision/action/result?}**  
{Prepared answer grounded in STAR 1.}

**{Probe about pushback/learning/risk?}**  
{Prepared answer grounded in STAR 1.}

---

## Q03. {Behavioural / competency question}
**Likely variants:** {Variant 1} | {Variant 2}
**Panel is listening for:** {capabilities}
**Primary evidence:** STAR 2

### Spoken answer

{Prepared answer.}

### Likely follow-ups

**{Follow-up?}**  
{Prepared answer.}

---

{Continue sequentially as Q04, Q05 ... QNN. Keep IDs stable and zero-padded.}

---

## Technical Quick Answers

### ERP / WMS / SAP
{Short factual answer. State unsupported system gaps explicitly where relevant.}

### Forecasting / Reporting
{Short factual answer.}

### Inventory Accuracy
{Short factual answer.}

### First 90 Days
{Short role-specific plan without pretending prior experience in the target organisation.}

### Prioritisation Approach
{30–45 second method-first answer. Safety/compliance first where relevant, then impact, urgency, resources, communication and follow-through. Do not automatically launch into a full STAR.}

### Stakeholder Management Approach
{30–45 second method-first answer: clarify objectives/constraints, make trade-offs visible, use objective criteria, communicate decisions, follow up. Optional brief verified example only if useful.}

### Problem-Solving Approach
{30–45 second method-first answer: confirm issue, contain risk, analyse evidence/root cause, involve correct owners, test/validate fix, close the loop. Distinguish business-side analysis from technical ownership.}

### People Leadership / Underperformance Approach
{Include only if relevant to the role. Method-first answer covering expectations, root cause, coaching/training, measurement and follow-up.}

{Add other role-specific Quick Answers only when likely and useful. Avoid a huge generic catalogue.}

---

## Panel Lens

- {What the panel is likely to value most.}
- {What style/level of answer is likely appropriate.}
- {Any role-side context that must not be presented as personal experience.}

---

## Questions to Ask the Panel

- {Question 1}
- {Question 2}
- {Question 3 if useful}

---

## Do Not Overclaim

- Do not claim {unsupported system / industry / qualification}.
- Do not invent {unsupported metric / savings / team size / outcome}.
- Distinguish {business-side ownership} from {technical / project / managerial ownership}.
- Use `I` for the candidate's own actions and `we` only for team outcomes.
- {Role-specific truth boundary.}

---

## 30-Minute Interview Timing

- {opening / motivation timing}
- {formal-question timing}
- Keep initial STAR answer around 60–90 sec and let the panel probe.
- {candidate questions / close timing}

---

## Generation checklist

Before returning a FINAL pack, the preparation model must verify:

- Q IDs are sequential and unique.
- Every Q has one `### Spoken answer`.
- Every behavioural Q links to one primary verified STAR where applicable.
- No answer blends two past events.
- Likely variants include realistic paraphrases, not keyword spam.
- Common generic past-example questions are deliberately assigned to one Q where useful.
- Broad approach questions have method-first Quick Answers where useful.
- Explicit follow-ups cover likely probing questions about action, reasoning, result, ownership, risk and learning.
- Reserve STAR follow-ups use the supported sibling heading format.
- Technical Quick Answers cover named-system gaps and likely role-specific methods.
- Do Not Overclaim contains every important hard boundary.
- No unsupported facts were introduced.
- The document uses only supported headings/metadata and no YAML/frontmatter.
