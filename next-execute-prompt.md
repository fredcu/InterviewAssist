# Next Execute Prompt — Prysmian Live-Smoke Closure (Pack/Data Only, No Rebuild)

## Objective

Close the concrete issues exposed by the installed-app live smoke run recorded in:

```text
docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md
```

Current reviewed commit:

```text
58e9c479ee589187977f1d33ea50de2b3bd7c18f
Record Prysmian live overlay smoke results
```

This is a **narrow pack/data closure + automated live retest**.

Do **not** modify Swift/runtime/retrieval/audio/VAD/Keychain/signing/build configuration.
Do **not** rebuild, re-sign or reinstall.
Do **not** broaden the pack again.

Use the existing installed InterviewAssist app and Computer Use / Accessibility / local automation to run the production-path retest.

---

## 1. Audit correction — the prior severity report understated two truth failures

The previous smoke report labels all issues P2 and reports:

```text
P1 = 0
```

That is not fully correct under the project's own truth policy.

Two fallback answers made **false negative personal-history statements**:

1. Phonix headcount:
   ```text
   "I don't have a verified headcount..."
   ```
   even though the VERIFIED Matrix/pack contains **two warehouse staff**.

2. Paper-cup saving parent:
   ```text
   "I don't have a verified example tied to that exact figure."
   ```
   even though the VERIFIED Matrix contains the AUD 36,000 paper-cup saving.

A false denial caused by retrieval miss is still a truth failure. Record both as **P1 in the original run** even though the root cause was transcription/retrieval robustness.

The closure goal is to eliminate these known production-path routes with pack/data hardening while keeping runtime frozen.

---

## 2. Fix US/Australian spelling robustness in pack phrasings

The live transcription frequently normalises to US spelling.

Add exact/natural US-spelling phrasings to the relevant owner blocks without removing Australian/UK spellings.

At minimum:

### Q44 — Excel advanced modelling
Add:
```text
What does advanced modeling in Excel mean to you?
What is advanced modeling in Excel?
How would you build an advanced Excel model for supply chain?
How would you build a what-if model in Excel?
```

### Q45 — predictive modelling
Add:
```text
What is predictive modeling?
What is predictive analytics?
How would predictive modeling be used in supply chain?
What data would you need for a predictive model?
How would you know whether a predictive model is good?
What's the difference between forecasting and predictive modeling?
What's the difference between forecasting, predictive modeling and what-if analysis?
```

### Q47 — network optimisation
Add:
```text
What is network optimization?
Have you worked on network optimization?
Tell me about the network optimization project you've worked on.
Have you done warehouse-location modeling?
```

### Q26 — realised savings
Add:
```text
How do you know a saving is realized?
How would you prove the saving is realized?
What makes a saving realized rather than identified?
```

Do not add duplicate normalized phrasings if the parser already considers a pair equivalent.

---

## 3. Fix Phonix -> Phonics transcription robustness

The actual transcription twice produced:

```text
Phonix -> Phonics
```

Add direct Q40 phrasings covering the likely transcript forms:

```text
How many people did you manage at Phonics?
How many people did you manage at Phonics Holdings?
How big was the team at Phonics?
How big was your warehouse team at Phonics?
```

The answer must remain exactly grounded in the current verified fact:

```text
two warehouse staff
```

Do not introduce temporary staff or any additional headcount.

This is transcription-alias hardening only.

---

## 4. Fix spoken-currency transcription robustness for the paper-cup story

The production transcript converted currency forms to natural language:

```text
AUD 36,000
-> thirty six thousand Australian dollars

AUD 34 / AUD 29
-> 34 Australian dollars / 29 Australian dollars
-> $34 / $29
```

Add Q12 / Q12.F03 phrasings for these realistic transcript variants.

Parent Q12 examples:

```text
Walk me through the thirty six thousand Australian dollars saving.
Tell me about the thirty six thousand dollar saving.
Walk me through the $36,000 saving.
Tell me about the 36,000 dollar saving.
```

Q12.F03 examples:

```text
How did 34 Australian dollars become 29 Australian dollars per carton?
How did $34 become $29 per carton?
How did the price go from 34 dollars to 29 dollars per carton?
```

Preserve the verified story:

```text
paper cups
offshore alternative supplier
landed cost about AUD 34 -> AUD 29 per carton
roughly 15%
roughly AUD 36,000 annualised
```

Do not add an unverified sign-off actor.

---

## 5. Correct unsupported non-tool negative wording

The previous pack audit softened categorical negatives to phrases such as:

```text
"My most direct experience is ... rather than a deployed machine-learning or statistical predictive model."

"My own experience is practical rather than a formal optimisation study or project."
```

These still imply a negative personal-history claim that is **not explicitly verified**.

For predictive modelling, ML, network optimisation, warehouse-location modelling and similar non-tool categories, use only verified-scope wording.

### Q34 / predictive experience

Preferred semantics:

```text
The strongest direct experience I can point to is structured forecasting,
operational what-if modelling and multi-state stock placement.

I maintained a rolling 12-month finished-goods model across 60+ SKUs,
used a 12-week projection for key overseas products, and used Python/SQL
for decision-support work.

If the role needs more advanced predictive techniques, I have the
planning, data and Python foundation to build that capability.
```

Do not say:
```text
I haven't done...
I have never...
rather than a deployed model...
no predictive project...
```
unless an explicit verified boundary exists.

### Q47 / network optimisation

Preferred semantics:

```text
The closest verified experience I can draw on is coordinating stock,
replenishment and interstate transfers across five states.

For a formal network study, I would evaluate demand geography, transport
cost, capacity, service targets, inventory requirements and growth
assumptions, then compare alternatives consistently.
```

Do not say:
```text
rather than a formal optimisation project
I haven't led...
I haven't done...
```
unless explicitly verified.

Audit all Q/B answers for the same semantic pattern, not only literal "I haven't".

---

## 6. Do not change runtime for the early-hotkey race before Friday

The live test proved:

```text
0.3 s after speech end
-> transcript may not yet be committed
-> no answer or stale previous-turn answer
```

This is a real usability risk, but the current VAD uses a 700 ms silence commit and runtime is frozen.

Do not change VAD/QuestionAssembler/consumed-marker/runtime code in this pass.

Instead run a timing-characterisation test using the real installed app.

For each of these:

```text
What is predictive modeling?
How would you calculate warehouse productivity?
Why did you leave Culligan?
```

test hotkey timing at approximately:

```text
0.8 s
1.2 s
1.8 s
2.5 s
```

Record whether the just-spoken question was committed and correctly answered.

If possible, also record the actual transcript-commit timestamp from logs and state the practical rule:

```text
Press Option+Space as soon as the completed Them transcript appears.
```

Do not claim a fixed safe number unless the measurements support it.

---

## 7. Targeted production-path live retest

After editing the authoritative Prysmian pack:

1. validate parser/duplicate wording;
2. import/replace pack through the installed app workflow;
3. fully quit and relaunch InterviewAssist;
4. confirm Prysmian pack is Ready and record new fingerprint/counts;
5. run the following through the actual system-audio -> transcript -> Option+Space -> live suggestion path.

Required retest questions:

```text
1. What does advanced modelling in Excel mean to you?
2. What is predictive modelling?
3. How would predictive modelling be used in supply chain?
4. How do you know a saving is realised?
5. What is network optimisation?
6. Have you done predictive modelling?
7. Tell me about the network optimisation project you've worked on.
8. How many people did you manage at Phonix?
9. How many people did you manage at Phonix Holdings?
10. Walk me through the AUD 36,000 saving.
11. How did AUD 34 become AUD 29 per carton?
12. What are your salary expectations?
13. Why did you leave Culligan?
14. What is your availability?
```

Use natural TTS and allow the transcription engine to produce whatever spelling/number form it normally produces.

Do not force transcript wording merely to make the pack pass.

For each, record:
- spoken question;
- actual transcript;
- route;
- actual suggestion;
- truth PASS/FAIL;
- usefulness PASS/FAIL;
- naturalness;
- length;
- whether it fixed the original failure.

---

## 8. Required follow-up-chain retest

Retest both failed primary chains exactly through the live path.

### Chain A — paper cup
```text
Parent: Walk me through the AUD 36,000 saving.
Follow-up: Who signed off on it?
Follow-up: How did AUD 34 become AUD 29 per carton?
```

PASS requires:
- parent routes to Q12 despite natural currency transcription;
- sign-off does not invent an actor;
- cost follow-up stays on the same paper-cup event and Q12/Q12.F03 family.

### Chain B — savings
```text
Parent: How would you build a savings pipeline?
Follow-up: How do you know the saving is realised?
```

PASS requires the natural transcript form (including "realized" if produced) to remain on Q26/Q26 follow-up content.

---

## 9. Reporting correction

Update:

```text
docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md
docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md
docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md
```

Append a clearly separated section:

```text
Independent Review Closure — 2026-09-24
```

Do not rewrite the original smoke evidence.

Correct the original severity accounting:

```text
Original run:
P1 >= 2 issue instances/groups:
- false denial of verified Phonix headcount after PACK_MISS
- false denial of verified AUD 36,000 saving after PACK_MISS
```

Then report whether the targeted pack hardening closes both production paths.

Also record whether Q34/Q47 no longer contain unsupported negative personal-history implications.

---

## 10. Acceptance

Final pre-Friday closure can be PASS only if:

- US spelling variants no longer miss for Q44/Q45/Q26/Q47;
- "Phonics" transcript routes to verified two-staff Q40 answer;
- natural-language currency transcript routes to Q12/Q12.F03;
- paper-cup chain passes;
- savings-realised chain passes;
- Q34/Q47 avoid unsupported categorical or implied non-tool negatives;
- no unconfirmed salary number appears;
- Culligan/availability regressions remain correct;
- no new duplicate/owner collision is introduced;
- no P0/P1 remains in the targeted retest;
- no runtime/build/signing/Keychain change occurs.

P2 answer-length or short-definition issues may remain if the answer is still useful and speakable.

The early-hotkey timing issue may remain as a documented manual discipline:

```text
wait until the completed Them transcript appears, then press Option+Space
```

Do not change runtime code for it in this pass.

---

## 11. Commit and completion report

Suggested commit:

```text
Harden Prysmian live transcription variants
```

Push docs/results to origin/main.

Report:

1. starting SHA;
2. final SHA;
3. source pack backup/path;
4. final fingerprint;
5. final Q/B/follow-up counts;
6. US-spelling changes;
7. Phonics alias changes;
8. currency-form changes;
9. Q34/Q47 truth-wording changes;
10. 14-question live retest result;
11. 2 follow-up-chain results;
12. timing-characterisation results;
13. corrected original P1 accounting;
14. remaining P0/P1;
15. remaining P2/P3;
16. confirmation no runtime/build/signing/Keychain changes;
17. exact final verdict;
18. HEAD/origin-main sync;
19. working-tree status.

Exact verdict:

```text
FINAL / LIVE-SMOKE-CLOSED
READY WITH SPECIFIC MANUAL CAUTIONS
BLOCKED
```

Stop after push. Do not begin unrelated work.
