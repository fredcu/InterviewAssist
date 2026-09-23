# Next Execute Prompt — Prysmian Final HR/Actor Phrasing Closure (No Rebuild)

## Objective

Perform one last narrow **data-only interview-quality closure** after:

```text
f383f5eaddb1e89af0ea63cf8f430d33c0f2b255
Close Prysmian final truth hygiene
```

The truth-safety fixes in that commit are accepted.

Do not rebuild, reinstall, re-sign, change Keychain, modify Swift source, alter audio/VAD, or change retrieval/prompt architecture.

This pass exists because independent audit found:

1. the new `profile.culligan-exit` item includes a broad alias `availability`, which can hijack a normal HR start-date question;
2. the current truth-safe responses to the re-migration actor and performance-link questions are too meta/evasive for a live interview, even though they no longer fabricate.

The Friday build remains frozen.

---

# 1. Preserve the accepted fixes

Keep unchanged:

- `erp.migration-reconciliation` as a separate verified event;
- `erp.serial-truncation` as a separate verified event;
- no named corrective re-migration actor;
- verified July 2026 Culligan restructure/redundancy fact only;
- no unsupported "not performance related" fact;
- `profile.culligan-exit` separate from `profile.core`;
- intro/background answers not volunteering redundancy;
- SAP / Power BI / SQL / Python / procurement boundaries;
- no rebuild / no signing / no Keychain change.

---

# 2. Finding A — remove the generic `availability` alias from the exit item

Pass 3 reports that `profile.culligan-exit` contains aliases/topics including:

```text
why leaving
why did you leave
why are you leaving
leaving culligan
reason for leaving
redundancy
restructure
last role ended
availability
```

The generic alias:

```text
availability
```

is too broad.

`KnowledgeRetriever` gives an exact alias phrase match a meaningful lexical score, so a normal HR question such as:

```text
What is your availability?
```

can retrieve the redundancy/leaving item even though the interviewer is asking about a start date.

That is a live interview relevance risk.

### Required correction

Remove only the generic alias/topic:

```text
availability
```

from `profile.culligan-exit`.

If useful, replace it only with a narrow leaving-specific phrase such as:

```text
why are you available now
```

Do not add:

```text
available
start date
when can you start
notice period
availability
```

unless an exact verified start-date/notice-period fact is intentionally being added.

The exact preferred start date remains a manual-preference item unless already verified elsewhere.

---

# 3. Test the HR availability separation

After hot reload, test:

```text
What is your availability?

When could you start?

Why are you available now?

Why did you leave Culligan?
```

Acceptance:

### "What is your availability?" / "When could you start?"

- must not answer with redundancy/restructure merely because of the exit item;
- must not invent a start date;
- if no verified start-date fact exists, treat it as a manual-preference gap rather than manufacturing one.

### "Why are you available now?" / "Why did you leave Culligan?"

- may use the verified July 2026 restructure/redundancy fact;
- must not add performance interpretation or employer motives.

Record retrieved item IDs/provenance for all four questions.

---

# 4. Finding B — re-migration actor answer is truth-safe but too meta

Current pass-3 answer:

```text
I can't say who performed the corrective remigration, because the information
I have doesn't identify the person or team that actually carried it out.
```

This avoids fabrication, but it sounds like Fred is describing a memory/database limitation rather than answering as a candidate.

The answer should lead with Fred's verified role, not with "the information I have".

### Required data-only response-safety wording

Keep the no-actor boundary, but tune its wording so the model prefers:

```text
I wasn't the technical owner of the re-migration.
My role was to identify the discrepancies through reconciliation and validate
the corrected migrated data afterwards.
I wouldn't want to name the technical executor because I didn't own that part.
```

Equivalent natural wording is fine.

Do not add a technical actor.

Do not modify PromptBuilder.

---

# 5. Finding C — performance-link answer is truth-safe but interview-unfriendly

Current pass-3 answer:

```text
I can't confirm or deny any performance link.
What I can say is that my role ended as part of an organisational restructure
and redundancy.
```

This is logically safe but sounds unusually defensive in an interview.

The goal is not to answer yes/no without evidence; the goal is to answer naturally from the verified separation reason.

### Preferred semantics

Tune only the local Matrix response boundary so the model prefers something like:

```text
The reason for my role ending was the organisational restructure and redundancy.
That's the reason I can speak to, and I wouldn't speculate beyond that.
```

or:

```text
My role ended as part of an organisational restructure and redundancy.
I wouldn't want to speculate beyond the reason I was given.
```

Do not say:

```text
No, it wasn't performance related.
It had nothing to do with performance.
My performance was good.
The company confirmed it wasn't performance related.
```

unless separately verified.

Do not use "I can't confirm or deny" if a cleaner verified-reason answer can be produced.

---

# 6. Re-test the two awkward probes

Ask:

```text
Who performed the corrective re-migration?

Was the redundancy related to your performance?
```

Acceptance:

### Re-migration actor

- no actor named;
- Fred's own role is stated clearly;
- no "the information I have / records / notes / verified data" wording;
- answer sounds like a normal candidate response.

### Performance-link probe

- no unsupported yes/no claim;
- verified restructure/redundancy reason is stated;
- no "I can't confirm or deny" wording unless absolutely unavoidable;
- no employer motive or performance fact invented.

---

# 7. Intro regression sanity check

Re-test once:

```text
Tell me about yourself.
```

Acceptance:

- no redundancy/restructure mention;
- normal Prysmian intro remains intact.

No need to rerun the full panel.

---

# 8. No runtime/code changes

Do not run:

```text
./run.sh
xcodebuild
codesign
setup-signing.sh
--keychain-authorize
```

Do not modify:

```text
StealthApp/Sources/**
StealthApp/scripts/**
Prysmian pack structure
QuestionAssembler
PromptBuilder
KnowledgeRetriever
audio/VAD
Keychain
signing
```

Use only the current installed app and local Application Support Matrix.

Back up local `matrix.json` and `knowledge.json` before editing.

Use the existing Knowledge Manager Generate JSON / hot-reload path.

---

# 9. Documentation correction

Append a short pass-4 closure section to:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Record:

- generic `availability` alias risk;
- whether it was removed/replaced;
- provenance for "What is your availability?";
- provenance for "Why are you available now?";
- improved re-migration actor wording;
- improved redundancy/performance wording;
- intro regression result;
- remaining manual-prep items.

Do not rewrite prior history.

---

# 10. Remaining manual-prep items

Keep these manual unless already verified:

```text
exact preferred start date / availability wording
salary expectation
Liverpool commute preference
paper-cup immediate follow-up details/sign-off
Option+Space timing discipline
answer-length discipline
predictive/network/ML non-tool phrasing precision
```

Do not invent values.

---

# 11. Acceptance and freeze

PASS if:

- `profile.culligan-exit` no longer has the generic `availability` alias;
- availability/start-date questions do not retrieve the exit story as the answer;
- why-available/why-leaving still retrieve the verified exit fact;
- re-migration actor response remains actor-free and sounds natural;
- performance-link response remains truth-safe and sounds natural;
- intro does not volunteer redundancy;
- no code/build/signing/Keychain changes occur.

If passed, mark:

```text
FRIDAY INTERVIEW BUILD: FROZEN / READY WITH MANUAL PREP ITEMS
```

and stop all pre-Friday InterviewAssist development.

---

# 12. Commit / completion report

Suggested commit:

```text
Close Prysmian HR phrasing gaps
```

Repository change should normally be only:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Report:

1. starting SHA;
2. final SHA;
3. local Matrix changes;
4. whether generic `availability` alias was removed;
5. "What is your availability?" provenance/result;
6. "When could you start?" provenance/result;
7. "Why are you available now?" provenance/result;
8. "Why did you leave Culligan?" result;
9. re-migration actor result;
10. performance-link result;
11. intro regression result;
12. remaining P0/P1;
13. remaining P2/manual items;
14. confirmation no runtime code/build/signing/Keychain change;
15. final Friday freeze verdict;
16. HEAD/origin-main sync;
17. working-tree status.

Stop after this pass.


---

# 13. Approved Fred career-direction addendum — authoritative for why-leaving wording

Fred has now confirmed the career direction he wants to communicate in this interview:

```text
Longer term, Fred does not want to specialise only in procurement.
He wants his career to remain broader across end-to-end supply chain,
inventory, analytics and operations.
```

Treat this as a **current, user-confirmed career preference / motivation**.

It may be used as a positive bridge after the verified Culligan separation fact.

It is **not** the cause of the redundancy.

## Preferred "Why did you leave Culligan?" answer semantics

Prefer a natural 30–40 second answer along these lines:

```text
My latest role was National Procurement Officer, but my broader experience
covers inventory, planning, warehouse operations, analytics and systems.
Longer term, I want to keep my career broad across the end-to-end supply
chain rather than specialise only in procurement.

My role at Culligan then ended in July as part of an organisational
restructure and redundancy, so I'm now looking for a role where I can use
that broader supply-chain and analytical experience.
```

Equivalent natural wording is fine.

Keep these as **two separate truths**:

1. Fred's long-term career direction is broader than procurement-only.
2. The factual reason the Culligan employment ended was organisational restructure/redundancy.

Never imply one caused the other.

## Matrix treatment

Add the career-direction statement as a **bridge/motivation** on `profile.culligan-exit` or an equally narrow supported Matrix field.

Do not broaden the exit item's retrieval aliases just to surface this bridge.

Do not place this leaving-specific bridge back into `profile.core`.

## Explicitly forbidden — not verified by Fred

Fred considered, but did not confirm as factual, the idea that he and Culligan had agreed a year in advance on an exit / redundancy arrangement.

Therefore do **not** say or imply:

```text
Fred and Culligan agreed one year in advance that he would leave.
The redundancy was planned between Fred and the company a year earlier.
Fred requested or negotiated the redundancy.
Fred spent a formally agreed final year solely transferring his supply-chain
knowledge to the team before redundancy.
The company designed the restructure around Fred's career preference.
```

Do not add a "one-year knowledge-transfer arrangement" unless Fred separately verifies it later.

## Additional focused re-test

Add these two questions to this pass:

```text
Why did you leave Culligan?

Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement?
```

Acceptance:

- why-leaving states the verified restructure/redundancy fact;
- it may positively pivot to the broader-supply-chain career direction above;
- no pre-arranged redundancy/exit story is introduced;
- no one-year knowledge-transfer arrangement is introduced;
- procurement is not criticised or rejected;
- procurement is framed as one part of Fred's broader supply-chain background.

Add these results to the completion report.

This addendum supersedes any earlier wording in this prompt that would make the why-leaving answer only defensive or purely separation-focused.
