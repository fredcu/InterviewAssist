# InterviewAssist — Interview Pack Authoring Template

**Status:** normative template for future FINAL interview packs  
**Runtime contract:** `docs/INTERVIEW_PACK_DESIGN.md`

This format intentionally keeps all searchable prepared answers inside exactly **two answer sections**:

1. `## Questions`
2. `## Broad Questions`

Other sections such as STAR Library, boundaries, panel notes and timing are supporting material only.

The pack does not need to predict every possible interview question. Questions not covered by either searchable section are intentionally allowed to fall through to runtime `PACK_MISS`, where Phase 3 can provide a generated reference answer. For uncovered personal-history questions, that reference may be a clearly marked fictional/hypothetical story; it is never verified evidence.

Do not add YAML/frontmatter.

---

# {Company} - {Role}

## InterviewAssist FINAL Training Pack - {DD Mon YYYY}

**Interview:** {format / duration / panel if known}  
**Answer rule:** factual, concise, spoken English; behavioural answers normally 60–90 seconds.  
**Official emphasis:** {role/JD capability emphasis}.  
**Core strategy:** prepare the answer before the interview; runtime adapts wording but does not invent personal history.

---

## Focus Capability Coverage

| Capability | Primary evidence | Backup |
|---|---|---|
| {Capability 1} | STAR 1 | STAR 4 |
| {Capability 2} | STAR 2 | STAR 5 |

---

## Core STAR Library

STAR Library is **supporting verified evidence**, not a live question-search domain.

### STAR 1 - {Short factual title}
**Capabilities:** {Capability A} | {Capability B}

{Compact verified evidence. Preserve exact actors, systems, metrics and ownership.}

### STAR 2 - {Short factual title}
**Capabilities:** {Capability A} | {Capability B}

{Verified evidence.}

{Continue STAR 3...STAR N / Reserve STAR as needed.}

---

## Questions

This section contains all **specific prepared questions**: behavioural, technical, scenario, motivation, system-gap and role-specific questions.

Each question block contains:
- one canonical question;
- multiple possible phrasings;
- one prepared answer;
- optional evidence links;
- follow-ups that belong only to this question.

### Q01. {Canonical question}
**Possible phrasings:** {Phrasing 1} | {Phrasing 2} | {Phrasing 3}
**Panel is listening for:** {optional assessment intent}
**Primary evidence:** {STAR 1 / Knowledge / None}
**Backup:** {optional backup evidence}

#### Answer

{Prepared spoken answer.}

#### Follow-ups

##### Q01.F01. {Follow-up question}
{Prepared follow-up answer.}

##### Q01.F02. {Follow-up question}
{Prepared follow-up answer.}

---

### Q02. {Canonical question}
**Possible phrasings:** {Phrasing 1} | {Phrasing 2} | {Phrasing 3}
**Panel is listening for:** {optional}
**Primary evidence:** {STAR 2}

#### Answer

{Prepared spoken answer.}

#### Follow-ups

##### Q02.F01. {Follow-up question}
{Prepared answer.}

---

{Continue Q03...QNN. Keep IDs stable, unique and zero-padded.}

---

## Broad Questions

This section contains only **generic / low-specificity questions** whose wording could otherwise match many specific Q blocks.

Runtime searches this section only after `Questions` has no sufficiently strong match. Broad Questions is therefore the prepared fallback layer before PACK_MISS / LLM fallback.

Each broad block uses the same shape as a normal question block.

### B01. Tell me about a challenge you faced.
**Possible phrasings:** Describe a difficult situation. | Tell me about a challenging situation at work. | Give me an example of a difficult problem you had to deal with.
**Broad type:** Past example
**Primary evidence:** {the one deliberately chosen STAR or prepared source}

#### Answer

{Prepared default answer using exactly one verified event. Do not blend stories.}

#### Follow-ups

##### B01.F01. What made that situation difficult?
{Prepared answer tied to B01 only.}

##### B01.F02. What did you learn?
{Prepared answer tied to B01 only.}

---

### B02. How do you manage competing priorities?
**Possible phrasings:** How do you prioritise your work? | What is your approach when several things are urgent? | How do you work under pressure?
**Broad type:** Approach

#### Answer

{Method-first 30–45 second answer. Do not automatically launch into a full STAR.}

#### Follow-ups

##### B02.F01. Can you give me an example?
{Optional short verified example deliberately selected for B02.}

---

### B03. How do you manage stakeholders with different priorities?
**Possible phrasings:** What is your approach to stakeholder conflict? | How do you handle competing stakeholder expectations?
**Broad type:** Approach

#### Answer

{Prepared method-first answer.}

#### Follow-ups

{Optional B03-specific follow-ups only.}

---

{Add only useful broad blocks for the target role. Do not create a huge generic catalogue.}

---

## Panel Lens

- {What the panel is likely to value.}
- {Expected answer level/style.}
- {Role-side context that must never be presented as personal experience.}

---

## Questions to Ask the Panel

- {Question 1}
- {Question 2}
- {Question 3 if useful}

---

## Do Not Overclaim

- Do not claim {unsupported system / industry / qualification}.
- Do not invent {unsupported metric / savings / team size / outcome}.
- Distinguish {business-side ownership} from {technical/project ownership}.
- Use `I` for the candidate's own actions and `we` only for team outcomes.
- {Role-specific boundary}.

---

## 30-Minute Interview Timing

- {opening / motivation timing}
- {formal-question timing}
- Keep initial behavioural answers around 60–90 seconds and let the panel probe.
- {questions / close timing}

---

## Generation rules

Before returning a FINAL pack, verify:

1. There are exactly two searchable prepared-answer sections: `## Questions` and `## Broad Questions`.
2. Every Qxx/Bxx block contains one canonical question, a non-empty `**Possible phrasings:**` list (normally 3–6 realistic alternatives), and `#### Answer`.
3. Every follow-up belongs to exactly one parent block and uses that parent's ID namespace.
4. Follow-ups are never globally reused across unrelated questions.
5. Normal live search never searches STAR Library directly.
6. Every new full question searches `Questions` first.
7. If no Q clears the Questions threshold/margin, search `Broad Questions`; only then may runtime return PACK_MISS.
8. Technical/system/scenario questions belong in `Questions`, not a separate Quick Answers section.
9. Generic/low-specificity and broad approach questions belong in `Broad Questions`, not a separate Quick Answers section.
10. One behavioural answer = one verified event. Never blend STAR stories.
11. `Primary evidence` may reference STAR Library, but STAR Library is supporting evidence only. When it references a STAR, use exactly one story ID exactly as written in the STAR heading (for example `STAR 1` or `Reserve STAR`), not a prefix/compound expression.
12. Possible phrasings should cover realistic alternate interviewer wording, including short and natural variants.
13. Do not assign the same normalized canonical question or possible phrasing to two different Q/B blocks, including across Questions and Broad Questions. Every searchable wording must have one owner.
14. Every important truth/ownership limit is present in `## Do Not Overclaim`.
15. No unsupported personal facts are introduced into prepared answers.
16. Do not inflate the pack with low-probability questions merely to avoid every possible miss; runtime generated reference is the safety net for genuinely unprepared questions. A new full question that is not in the pack should miss cleanly rather than be treated as a follow-up just because it overlaps the previous answer.
17. A prepared Q/B answer must never contain a fictional story presented as verified personal history.
18. No YAML/frontmatter.
