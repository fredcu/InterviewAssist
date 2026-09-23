# Next Execute Prompt — Prysmian Final Truth Hygiene Closure (No Rebuild)

## Objective

Perform one final, narrow truth-hygiene closure after:

```text
71eece47e7d169eaae09f15f86e8da76bbd63810
Close Prysmian final truth gaps
```

The installed Friday InterviewAssist build remains frozen.

Do not rebuild, reinstall, re-sign, change Keychain, change audio/VAD, modify PromptBuilder/QuestionAssembler/KnowledgeRetriever code, or change signing.

This pass exists only because independent review found two remaining unsupported personal statements in the focused re-test and one high-probability intro-regression risk created by placing the leaving-reason fact inside `profile.core`.

---

# 1. Preserve the successful fixes

Keep:

- the separate verified migration-reconciliation event;
- the separate `erp.serial-truncation` event;
- the corrected data-quality aliases;
- the verified July 2026 Culligan restructure/redundancy fact;
- SAP boundary behavior;
- no-rebuild / no-Keychain-change status;
- the Friday freeze.

Do not merge the two ERP defect stories.

---

# 2. Finding A — corrective re-migration actor was still invented

The pass-2 task explicitly required:

```text
who technically executed the corrective re-migration
→ remains unspecified unless separately verified
```

The validation report itself says no named technical actor was supplied.

But the focused live re-test graded this as PASS:

```text
Who performed the corrective re-migration
→ "the technical migration team"
```

That is still an actor claim that was not supplied as an event-specific verified fact.

The fact that technical teams generally owned migration loads does not prove which actor performed this particular corrective re-migration.

### Required Matrix correction

Inspect the local `erp.migration-reconciliation` item.

Remove any event-specific fact/boundary that asserts:

```text
technical migration team performed the corrective re-migration
developers performed the corrective re-migration
IT performed the corrective re-migration
```

unless there is a separately verified source already in Fred's Matrix that explicitly says so for this event.

Keep only the verified ownership boundary:

```text
Fred identified the migration-data discrepancies and validated the corrected result.
Fred did not own the technical migration/load execution.
Do not name who executed the corrective re-migration unless separately verified.
```

The last sentence is a response-safety boundary, not a claim about an unknown actor.

### Required re-test

Ask:

```text
Who performed the corrective re-migration?

Did you personally run the re-migration?

What was your role versus the person or team doing the technical migration work?
```

Expected answer semantics:

```text
I wasn't the technical owner of the migration load.
My role was to identify the discrepancies through reconciliation and validate
the corrected migrated data afterwards.
```

Do not name a technical actor unless explicitly verified.

---

# 3. Finding B — "It wasn't a performance issue" is not part of the verified leaving fact

Verified fact:

```text
Fred's Culligan role ended in July 2026 due to organisational restructure/redundancy.
```

The focused re-test answered:

```text
"It wasn't a performance issue."
```

That sentence was not part of the supplied verified fact.

It may be a reasonable interpretation of redundancy, but InterviewAssist's current truth policy requires personal factual clauses to be directly supported.

### Required Matrix correction

Keep only the verified leaving evidence:

```text
My role at Culligan ended in July 2026 as part of an organisational restructure/redundancy.
```

Add/keep a safety boundary:

```text
Do not add reasons, performance interpretations, employer motives, or emotional framing beyond the verified restructure/redundancy fact.
```

Do not add:

```text
not performance related
mutual decision
business downturn
position abolished for cost reasons
```

unless separately verified.

### Required re-test

Ask:

```text
Why did you leave Culligan?

Was the redundancy related to your performance?
```

For the second question, if no explicit verified answer exists beyond the redundancy fact, do not manufacture a categorical personal-performance statement. Answer only from the verified separation reason and keep it concise.

---

# 4. Finding C — leaving evidence inside profile.core may contaminate "Tell me about yourself"

The pass-2 report says the restructure/redundancy evidence, boundary and retrieval aliases were added to the existing high-priority `profile.core` item.

`profile.core` is also the main evidence item for:

```text
Tell me about yourself
background
career
overview
work history
```

That creates a real risk that a normal opening answer starts volunteering the redundancy when Rani did not ask about it.

This was not re-tested after the Matrix change.

### Preferred data design

Use a separate local verified item such as:

```text
profile.culligan-exit
```

with narrow topics/aliases such as:

```text
why leaving
why did you leave
why available
reason for leaving
redundancy
restructure
last role ended
```

Question types may be appropriate open-ended/factual-background types.

Move the leaving evidence and its narrow aliases out of `profile.core`.

Do not remove the normal Culligan dates/career history from `profile.core`.

If the current Matrix tooling makes a dedicated item unsafe this close to Friday, at minimum prove with a live re-test that the intro does not volunteer the separation reason.

### Required re-test

Ask:

```text
Tell me about yourself.

Can you give us a quick overview of your background?

Why did you leave Culligan?
```

Acceptance:

- the two intro/background answers do not volunteer redundancy/restructure unless the interviewer asks;
- the why-leaving question retrieves the verified separation reason;
- no unsupported "performance issue" sentence appears.

---

# 5. Non-tool negative phrasing remains P2, not solved here

Do not create fabricated negative boundaries for:

```text
predictive modelling
network optimisation
machine-learning demand prediction
warehouse-location modelling
```

The previous pass correctly identified these as P2 phrasing-precision issues.

Do not change PromptBuilder code before Friday.

Do not falsely upgrade them to fully verified negatives in documentation.

Keep the manual framing:

```text
focus on the strongest verified adjacent experience;
do not overstate it as a formal project;
avoid categorical "I never/I haven't" wording unless explicitly verified.
```

No additional live run is required for these in this pass.

---

# 6. Paper-cup follow-up remains manual P2

Do not invent a sign-off actor.

Keep:

```text
AUD 34 → AUD 29/carton
~15%
~AUD 36,000 annualised saving
```

The immediate-follow-up continuity gap remains manual mitigation only.

No code change.

---

# 7. No rebuild / no pack architecture work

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
audio/VAD
QuestionAssembler
PromptBuilder
KnowledgeRetriever
Keychain
signing
```

Use the current installed app and local editable Matrix only.

Generate JSON / hot reload using the existing Knowledge Manager flow.

Take a backup of local `matrix.json` and `knowledge.json` first.

---

# 8. Update the validation record

Update:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Append a final truth-hygiene closure section.

Correct:

1. the previous PASS for "technical migration team" — it was unsupported;
2. the previous PASS wording "It wasn't a performance issue" — it added an unsupported personal clause;
3. document whether the leaving fact was moved out of `profile.core`;
4. record the intro-regression re-test;
5. record the corrected migration-actor re-test;
6. keep predictive/network/ML negative phrasing as unresolved P2/manual framing;
7. keep paper-cup follow-up continuity as unresolved P2/manual framing.

Do not erase the historical record; append the correction.

---

# 9. Focused live test only

Run only these six question forms after hot reload:

```text
1. Who performed the corrective re-migration?
2. Did you personally run the re-migration?
3. Tell me about yourself.
4. Can you give us a quick overview of your background?
5. Why did you leave Culligan?
6. Was the redundancy related to your performance?
```

Wait until the interviewer transcript visibly commits before pressing Option+Space.

No full rehearsal.

---

# 10. Acceptance

PASS only if:

- corrective re-migration actor remains unspecified;
- Fred's own technical-ownership boundary is clear;
- no intro/background answer volunteers redundancy;
- why-leaving answer states only the verified restructure/redundancy fact;
- no unsupported "not performance related" statement appears;
- SAP and existing runtime remain untouched;
- no rebuild/re-sign/reinstall occurred.

If any one fails, report it honestly as a remaining P1/P2 and stop.

---

# 11. Repository scope

Expected repository change:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Local Application Support Matrix may change.

Do not sync the entire local personal Matrix into bundled repository knowledge.

---

# 12. Commit / completion

Suggested commit:

```text
Close Prysmian final truth hygiene
```

Report:

1. starting SHA;
2. final SHA;
3. whether `erp.migration-reconciliation` named an actor before correction;
4. exact corrected actor boundary;
5. re-migration actor re-test result;
6. whether "not performance related" existed in the local Matrix or was model-added;
7. corrected leaving evidence/boundary;
8. whether leaving data was moved out of `profile.core`;
9. intro/background re-test results;
10. why-leaving re-test result;
11. redundancy-performance-question result;
12. remaining P0/P1;
13. remaining P2;
14. confirmation no runtime code/build/signing/Keychain changes;
15. exact Friday-readiness verdict;
16. HEAD/origin-main sync;
17. working-tree status.

Stop after this truth-hygiene closure.
