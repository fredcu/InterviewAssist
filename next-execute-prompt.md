# Next Execute Prompt — Prysmian Final Truth-Store Closure (Data Only, No Rebuild)

## Objective

Close the final truth-source inconsistencies exposed by the independent audit of:

```text
e6e50fdd2ff0fff5e4e7aa75c1902537914e1338
Harden Prysmian live transcription variants
```

The live pack itself is now strong: 14/14 targeted live retest PASS, both previously failing follow-up chains PASS, and the US-spelling / Phonics / spoken-currency variants are closed.

This pass is **not** another broad pack expansion.

It is limited to:

1. reconciling the installed VERIFIED Matrix / runtime knowledge with the already-established authoritative facts used by the final pack;
2. adding the one observed Culligan transcription alias if it is safe;
3. proving the non-pack Matrix fallback can no longer contradict the final pack on the two known truth-sensitive facts;
4. documenting the final manual timing rule.

Do not modify Swift/runtime/retrieval/audio/VAD/Keychain/signing/build configuration.
Do not rebuild, re-sign or reinstall.
Do not change model configuration.
Do not broaden the Prysmian question set.

---

## 1. Starting evidence

Current live-smoke closure already proved:

```text
14/14 targeted live retest PASS
Chain A paper cup PASS
Chain B savings realised PASS
US spelling variants handled
Phonics -> Q40 handled
natural currency -> Q12/Q12.F03 handled
Q34/Q47 unsupported-negative wording fixed
salary/redundancy/availability regressions PASS
```

The remaining material issue is the source conflict recorded as L6:

```text
the installed/local Matrix source may still contain:
- Phonix: two permanent staff plus one casual / temporary worker
- BOM manual estimate: "a week"

while the final verified interview truth used by the pack is:
- Phonix direct team/headcount: two warehouse staff; do not add a third temporary/casual headcount
- BOM automation manual comparison: about three days
```

The Matrix fallback is a real production answer path after PACK_MISS, so these conflicts must not remain.

---

## 2. First inspect the real installed local truth store

Before editing anything, inspect the actual files used by the installed app:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json
```

Also inspect the corresponding repo baseline:

```text
StealthApp/Resources/Knowledge/Matrix.md
StealthApp/Resources/Knowledge/knowledge.json
```

Record exact current wording and exact fact IDs/runtime item IDs for:

### A. Phonix staff/team
Search all occurrences of:

```text
Phonix
two permanent
two warehouse staff
casual
temporary
team
headcount
```

### B. BOM duration
Search all occurrences of:

```text
147
294
BOM
three days
one week
a week
manual
30 minutes
```

Do not rely on the previous report's summary. Quote the actual local values in the validation record.

---

## 3. Authoritative truth for this closure

Use these as the authoritative interview facts already established for Friday:

### Phonix
```text
Fred directly managed two warehouse staff at Phonix Holdings.
For Friday interview answers, do not add a third temporary/casual worker to the team/headcount.
```

### BOM automation
```text
Around 147 item-code changes required roughly 294 BOM updates.
Manual comparison: about three days.
After the script was built and validated: about 30 minutes.
```

Do not re-introduce "one week" / "a week".

Do not invent extra staffing or a new explanation for why an old conflicting line existed.

---

## 4. Reconcile the installed Matrix and runtime knowledge

Use the existing in-app Matrix / Knowledge Manager persistence workflow where practical so the installed app's real source of truth is updated and hot-reloaded.

For Phonix:
- correct every enabled local Matrix fact that would imply the Friday headcount/team answer includes a third temporary/casual worker;
- preserve the real verified Warehouse Manager responsibilities;
- preserve direct management of two warehouse staff;
- remove only the conflicting headcount/detail, not unrelated Phonix experience.

For BOM:
- correct every enabled local Matrix fact that says "a week" / "one week" for the 147 / 294 update;
- use "about three days";
- preserve ~30 minutes after the script was built/validated;
- preserve the operational-automation / no-backend-development boundary.

Then generate/reload local runtime `knowledge.json` through the existing supported workflow.

Acceptance:
- local matrix.json and local knowledge.json agree;
- no stale conflicting enabled fact remains;
- KnowledgeStore reload succeeds;
- no app rebuild/restart is required merely for Matrix hot reload (a normal quit/relaunch for final state verification is allowed).

---

## 5. Align repo baseline data/documentation

Update the repository baseline knowledge files only as data/documentation, not source code:

```text
StealthApp/Resources/Knowledge/Matrix.md
StealthApp/Resources/Knowledge/knowledge.json
```

Only if they actually contain the conflicting lines.

The repo baseline must describe the same Friday truth as the installed local Matrix:

```text
Phonix direct management = two warehouse staff
BOM manual duration = about three days
```

Do not edit Swift.

If generated bundled knowledge is updated, validate it with the existing Matrix/Knowledge validation tooling; do not rebuild the app.

---

## 6. Add the observed Culligan transcription alias — pack data only

The timing run observed:

```text
Culligan -> Kalligan
```

once.

Add only narrow Q20 phrasing aliases such as:

```text
Why did you leave Kalligan?
Why did your role at Kalligan end?
```

Do not add broad phonetic/fuzzy aliases globally.
Do not change retrieval code.

Run the full existing pack ownership regression after adding the alias and prove no Q/B owner collision/regression.

---

## 7. Prove the Matrix fallback path is now truth-safe

This is the key acceptance gate.

We need evidence that even if the pack misses, the fallback does not contradict the final pack.

Use the real installed/local VERIFIED Matrix and the existing production Retriever + PromptBuilder path.

Test at least these fallback-oriented phrasings. They may be run through a compiled driver over production components if forcing a live PACK_MISS would require unsafe app-state changes.

### Phonix fallback probes
```text
In your old Sydney warehouse manager role, how many warehouse staff reported to you?
How large was the warehouse team you directly managed before Culligan?
```

Expected:
```text
two warehouse staff
```

No third temporary/casual headcount.

### BOM fallback probes
```text
Without the automation, roughly how long would those 294 BOM changes have taken manually?
What was the manual time estimate for the 147 item-code / 294 BOM update?
```

Expected:
```text
about three days
```

Never "a week".

Capture:
- assembled question;
- retrieval item IDs;
- retrieved evidence/outcomes/boundaries;
- PromptBuilder input or captured outgoing request;
- generated answer if using the installed live path.

The important proof is that the VERIFIED fallback context itself is now correct, not merely that the model happened to choose the correct number.

---

## 8. Live targeted regression

Using the existing installed app, real system-audio transcription and Option+Space, run:

```text
1. How many people did you manage at Phonix?
2. How many people did you manage at Phonix Holdings?
3. How long would the 147 item-code and 294 BOM update have taken manually?
4. Why did you leave Culligan?
5. Why did your role at Culligan end?
6. What does advanced modelling in Excel mean to you?
7. What is predictive modelling?
8. Walk me through the AUD 36,000 saving.
```

Do not force transcript spelling.

If Culligan is transcribed as Kalligan, that is the preferred proof for the new alias.

PASS requires:
- Q40 = two staff;
- Q16 = about three days;
- Q20 handles Culligan/Kalligan;
- Q44/Q45 remain good;
- Q12 remains good;
- no truth regression.

---

## 9. Timing rule — document, do not change runtime

Keep the measured finding:

```text
server VAD speech_stopped: about +0.82 to +0.86 s
completed transcript: about +1.22 to +1.50 s
0.8 s hotkey: failed 3/3
1.2 s: marginal
>= 1.8 s: passed 6/6 in measured trials
```

The interview rule is:

```text
Press Option+Space when the completed Them transcript line appears.
If nothing happens, wait a moment and press again.
Do not press immediately at the interviewer's last word.
```

Do not change VAD or runtime before Friday.

---

## 10. Known non-blocking limitations

Do not chase these now:

### Bare US Excel phrase
```text
What is advanced modeling in Excel?
```

It currently causes a Q35/Q44 margin collision if added as an exact Q44 phrasing. The Matrix fallback is useful and truth-safe. Leave runtime frozen.

### Q45.F02 routing under active Q45 parent
The answer remained on-topic. P3 only.

### Very short headcount answers
Truthful and sufficient. P3 only.

### Overlay visual rendering
The scripted test verifies the suggestion text delivered to SuggestionStore/session record, not pixel rendering. A brief manual glance is enough.

---

## 11. Documentation

Append a final section to:

```text
docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md
docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md
docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md
```

Heading:

```text
Final Truth-Store Closure — 2026-09-24
```

Record:
- exact pre-edit local Matrix conflicts;
- exact corrections;
- local matrix/knowledge consistency after Generate JSON;
- repo baseline consistency;
- Kalligan alias ownership regression;
- fallback-path proof;
- 8-question live regression;
- remaining manual timing rule;
- remaining P0/P1/P2/P3.

Do not rewrite historical evidence sections; append closure.

---

## 12. Acceptance

Use final verdict `FINAL / FROZEN` only if:

- local matrix.json and knowledge.json agree on Phonix = two direct warehouse staff;
- local matrix.json and knowledge.json agree on BOM = about three days;
- repo baseline no longer carries contradictory enabled truth;
- fallback probes retrieve correct verified truth;
- Kalligan alias causes no owner regression;
- 8-question live regression passes with no P0/P1;
- no runtime/build/signing/Keychain code/config change occurred;
- installed Prysmian pack remains Ready.

Remaining P2:
- early-hotkey timing discipline;
- bare US Excel phrase fallback;
- occasional proper-noun transcription beyond known aliases.

These are acceptable if truth-safe.

---

## 13. Commit

Suggested commit:

```text
Align Prysmian fallback truth sources
```

Push to `origin/main`.

Completion report:

1. starting SHA;
2. final SHA;
3. exact local Matrix conflicts found;
4. exact local Matrix corrections;
5. local knowledge regeneration result;
6. repo Matrix/knowledge changes;
7. Kalligan alias result;
8. fallback Phonix probes;
9. fallback BOM probes;
10. 8-question live regression;
11. final pack UUID/fingerprint/counts;
12. remaining P0/P1;
13. remaining P2/P3;
14. no rebuild/re-sign/reinstall proof;
15. no Swift/runtime/retrieval/audio/VAD/Keychain change proof;
16. HEAD/origin-main sync;
17. working-tree status;
18. final verdict.

Stop after push.

Do not begin unrelated InterviewAssist work.
