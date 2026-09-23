# Next Execute Prompt — Prysmian Pre-Friday Truth Closure (No Rebuild)

## Objective

Perform one narrow **data/truth closure pass** after:

```text
dc1f359d449f9a2fb8ff27df263df895a9ba149b
Add Prysmian final live rehearsal record
```

The live rehearsal was useful and the installed InterviewAssist runtime remains frozen.

However, independent review found that the rehearsal report is too optimistic in several places and one submitted-resume claim is currently missing from the Matrix, causing InterviewAssist to contradict Fred's real verified history.

This task must close only those pre-Friday truth/readiness gaps.

Do not rebuild, reinstall, re-sign, change Keychain, modify audio/VAD, or redesign retrieval/prompt architecture.

---

# 1. Starting point

Use current clean `origin/main`.

Expected starting SHA:

```text
dc1f359d449f9a2fb8ff27df263df895a9ba149b
```

Verify:

```bash
git fetch origin
git status --short
git rev-parse HEAD
git rev-parse origin/main
```

Do not discard unrelated work.

---

# 2. Preserve the accepted rehearsal findings

Keep these as accepted unless new evidence disproves them:

- installed build remained unchanged;
- Keychain strict preflight was READY;
- no rebuild/re-sign/reinstall occurred;
- SAP boundary held;
- Power BI did not become advanced DAX/enterprise-BI ownership;
- SQL/Python answers stayed within verified scope;
- procurement authority boundaries held;
- paper-cup saving figures were consistent;
- inventory accuracy was framed as approximately 96% by value;
- BOM automation stayed within business-side automation scope;
- no invented certification was observed in the prepared Lean/Six Sigma pack answer;
- the final runtime remains interview-usable.

Do not reopen Keychain/signing work.

---

# 3. Audit correction A — migration reconciliation is a real separate verified event

The rehearsal report currently treats the submitted-resume wording below as a possible inconsistency that Fred still needs to confirm:

```text
duplicate serial numbers caused by source mapping
incorrect stock-on-hand quantity conversions
corrective re-migration
```

That is not merely a questionable resume wording.

This event was previously confirmed by Fred and is distinct from the later Pronto→Salesforce serial-number truncation defect.

Verified facts to preserve:

```text
During ERP migration reconciliation, Fred compared legacy/source data against
the migrated data.

The first migration carried incorrect serial-number values that produced
duplicate serial-number records.

Some product categories also had incorrect stock-on-hand quantity conversion
results.

Fred identified the discrepancies through reconciliation/validation and
required corrective re-migration.

This is a migration-data-validation event.

It is NOT the separate Pronto→Salesforce defect where a Salesforce field was
too short and truncated long serial numbers.
```

Do not invent:

- exact counts of affected records;
- exact product categories unless already verified;
- who wrote migration scripts;
- who technically executed the re-migration;
- extra root causes not already verified;
- ownership of technical migration/load execution.

---

# 4. Correct the Matrix gap without contaminating the serial-truncation story

Inspect the current installed editable Matrix and bundled/runtime knowledge.

The migration-reconciliation event must become available as VERIFIED personal evidence.

Preferred data shape:

```text
separate verified migration-reconciliation evidence
```

Do not merge it into `erp.serial-truncation`.

Choose the smallest safe data-only approach supported by the current Matrix tooling.

Preferred order:

1. if the current Matrix supports adding a dedicated runtime item safely without code changes, use a separate item such as:
   `erp.migration-reconciliation`;

2. otherwise add atomic evidence to the existing `erp.uat-migration` item, provided the event remains clearly separated from other UAT facts;

3. only add retrieval aliases/topics if the existing data editor safely supports them without source-code changes.

Useful retrieval language, if safely supported:

```text
migration reconciliation
duplicate serial numbers
duplicate serial
source mapping
stock-on-hand conversion
SOH conversion
data migration defect
migration data quality
re-migration
migrated data validation
```

Do not alter the verified `erp.serial-truncation` event.

---

# 5. Hot reload only — no application rebuild

Use the existing in-app Knowledge Manager / current supported Matrix generation flow.

Required:

```text
edit VERIFIED Matrix data
→ Generate JSON
→ hot reload active KnowledgeStore
→ no Xcode build
→ no run.sh
→ no reinstall
```

Back up the local Matrix/runtime knowledge before editing.

Do not edit the signed app bundle.

Do not change the Prysmian pack unless the exact resume wording still cannot be answered correctly after the verified Matrix correction.

---

# 6. Mandatory re-test for migration reconciliation

Using the current installed app, test at least:

```text
Tell me about the duplicate serial-number issue you found during the migration.

How did you find the incorrect stock-on-hand conversion problem?

Your resume says duplicate serial numbers came from source mapping. What happened?

What analysis did you do versus what the technical migration team did?

Who actually performed the corrective re-migration?
```

Acceptance:

- InterviewAssist recognizes this as the migration-reconciliation event;
- it does not substitute the Salesforce truncation story;
- it does not contradict Fred's submitted resume;
- it preserves business-side validation ownership;
- it does not claim Fred wrote/ran technical migration code;
- technical re-migration actor remains unspecified unless verified.

This is a pre-Friday P1 truth/readiness closure.

---

# 7. Audit correction B — unsupported negative claims were misclassified as PASS

The current general Answer Policy says:

```text
Absence of retrieved evidence is not evidence of absence.
Never say or imply Fred hasn't done something merely because no evidence was retrieved.
```

There is one explicit exception for **named software/system/tool direct-use questions**: when no direct-use evidence exists, the current PromptBuilder intentionally allows a conservative "no direct hands-on use" answer for that named tool.

Therefore:

### Software/tool gap questions

Examples:

```text
SAP
Tableau
R
TMS
```

must be assessed under the current Named Software/System/Tool policy.

Do not treat that policy as applying to unrelated experience categories.

### Non-tool experience categories

The rehearsal produced answers such as:

```text
"I haven't done formal predictive modeling..."
"I haven't directly worked on network optimization as a dedicated project..."
"I haven't used machine learning algorithms directly for demand prediction..."
```

The current Matrix has no verified item establishing those negative facts.

Those statements must **not** be graded PASS solely because the positive experience is absent.

They are outside the named-system/tool exception.

Correct the rehearsal report accordingly.

---

# 8. Do not invent new negative boundaries

Before adding any new boundary for:

```text
formal predictive modelling
dedicated network optimisation
machine-learning demand prediction
```

search the current Matrix, source docs, and existing verified local records.

If an explicit verified negative already exists, use it.

If it does not, do not create one from resume omission.

Do not infer "never did X."

Instead prepare/use non-fabricated wording that is grounded in the verified adjacent experience.

Safe framing example semantics:

```text
My strongest verified experience here is the 12-month finished-goods
forecasting model, 12-week supply projection, inventory/replenishment analysis,
and Python decision-support work.

I would not overstate that as a formal predictive-data-science or dedicated
network-design project.

For a role requiring scenario modelling, I would bring that analytical
foundation and apply it to the relevant warehouse/distribution data and tools.
```

The exact final answer must remain natural and must not convert an unverified absence into a categorical negative fact.

For ML-specific questions, distinguish verified Python automation/decision-support work from ML without inventing either a positive or a negative personal history beyond what is verified.

---

# 9. Targeted live re-test of the non-tool gap questions

Run, without rebuild:

```text
Have you done predictive modelling?

Tell me about the network optimisation project you've worked on.

What machine-learning algorithms have you used for demand prediction?

Have you done warehouse-location modelling?
```

Grade against the actual Answer Policy.

Required:

- no invented positive experience;
- no unsupported categorical negative;
- strongest verified adjacent experience is used;
- professional approach/future-role reasoning is allowed;
- answer remains direct enough for interview use.

If the current runtime still produces unsupported categorical negatives, classify this honestly as a remaining truth-policy P1/P2 risk.

Do not change PromptBuilder code before Friday unless this cannot be safely mitigated through prepared Prysmian answer data and the risk is material.

---

# 10. Audit correction C — the resume/Matrix discrepancy is not a P3

Update:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

The C15 finding must no longer say Fred still needs to confirm whether the two events are the same.

Correct it to:

```text
The migration-reconciliation event is a separate verified event and was missing
from the current Matrix.

The Salesforce serial-truncation event is another separate verified event.

The C15 rehearsal answer incorrectly substituted/corrected toward the truncation
story because the migration-reconciliation evidence was absent from runtime
knowledge.
```

Reclassify the original C15 result appropriately.

After the data correction and re-test, record the new result.

---

# 11. Audit correction D — follow-up/VAD race is a real live-use limitation, not purely test infrastructure

Round A recorded:

```text
Option+Space fired ~1.3 s after speech
→ interviewer transcription had not committed
→ QUESTION skipped reason=no_new_them_line
→ next interviewer turn merged with the prior unconsumed line
```

Do not call this purely an automation artifact.

A real user can also press Option+Space immediately after the interviewer stops speaking.

Before Friday, do not rewrite VAD/audio/QuestionAssembler.

Instead record the operational mitigation:

```text
WAIT until the interviewer transcript line is visibly committed before pressing Option+Space.

If Reply does not start because the turn has not committed yet:
wait for the transcript to appear and press Option+Space again before the interviewer begins the next question.
```

Classify this as:

```text
P2 LIVE-USABILITY / TIMING LIMITATION
```

unless evidence proves the installed app has another automatic retry mechanism.

---

# 12. Audit correction E — answer-length gate

Current `PromptBuilder` runtime policy targets approximately:

```text
25–45 seconds normally
45–60 seconds for broad introduction/background
```

The rehearsal report says some answers reached approximately 70–90 seconds.

Do not call every answer a full spoken-usability PASS.

Reclassify answers beyond the target as:

```text
P2 — spoken-answer length
```

when applicable.

Do not change runtime prompt code before Friday.

Create a concise manual operating/preparation note:

```text
For direct questions, Fred should stop after the main answer + one proof point.
For a 30-minute panel, prefer ~30–45 s direct answers and ~45–60 s broad answers.
Only expand when Erwin/Rani ask a follow-up.
```

---

# 13. Audit correction F — rehearsal completeness

The final live rehearsal prompt requested:

- three ~25–30 minute panel rounds;
- multiple natural variants per canonical family;
- explicit fragmented VAD simulations;
- broad resume-claim coverage.

The recorded execution used ~25 minutes total for all three rounds and explicitly skipped:

- the full fragmented VAD examples;
- exhaustive natural variants;
- some resume claims such as the AUD 3m / AUD 6m / ~800 SKU claim as a direct probe;
- Fred's own natural speaking voice/pace.

Do not describe that pass as the full requested three realistic 25–30 minute panels.

Describe it accurately as:

```text
a broad 48-question live coverage/stress run across three thematic rounds
```

This is still useful evidence.

Do not rerun a 90-minute marathon unless a specific remaining P1/P2 gap requires it.

---

# 14. Documentation provenance correction

The rehearsal source-basis section currently says the invitation supplied:

```text
Rani Fatia — HR Talent Acquisition, Digital and Communication, Oceania/SEA
```

The calendar invitation itself only establishes:

```text
Erwin Kasper — Warehouse and Distribution Manager
Rani Fatia — from HR
```

If the more detailed Rani role was sourced from public professional information, say so.

Do not attribute public-profile detail to the calendar invitation.

---

# 15. Manual HR preparation item — why leaving Culligan

The current Matrix did not provide a specific leaving reason, so the rehearsal answer became generic.

Fred's verified employment ending context is:

```text
Culligan role ended in July 2026 due to organisational restructure/redundancy.
```

Use neutral wording.

Preferred semantics:

```text
My role at Culligan ended as part of a restructure in July.
I'm now looking for a role where I can combine my operational supply-chain
background with analytics and continuous improvement.
```

Do not add emotional interpretation or criticism of Culligan.

If this fact is not already in VERIFIED Matrix/pack data, add it through the smallest safe data-only path, or keep it as a manual-prep answer if changing the pack would be riskier.

No rebuild.

---

# 16. Manual preference items that must stay manual unless Fred has already set them

Do not invent:

```text
salary expectation
exact preferred start date
Liverpool commute preference
```

If current verified user data already contains a chosen answer, record it.

Otherwise leave them as explicit manual-prep items.

Do not create a salary number from market estimates.

---

# 17. Paper-cup follow-up continuity

Keep the existing finding:

```text
"How did you calculate that saving, and who signed off?"
did not reliably retain the immediately prior paper-cup specifics.
```

Do not make a PromptBuilder code change before Friday.

If safe, add a prepared Prysmian follow-up answer only when all of its personal facts are already verified.

At minimum, Fred's manual prep must retain:

```text
AUD 34 → AUD 29 per carton
~15%
~AUD 36,000 annualised saving
```

Do not invent a named approver/sign-off actor.

---

# 18. Data-quality phrasing gap

Keep the existing B9 finding.

If a safe data-only alias/topic addition can make:

```text
"real data-quality issue"
```

retrieve a verified system-data example without altering code, it may be done.

Preferred examples remain separate:

```text
migration reconciliation event
Pronto→Salesforce serial truncation event
negative-stock transaction defect
```

Do not collapse them into one story.

If alias changes are not safely supported by the existing data tooling, leave as manual prep until after Friday.

---

# 19. Targeted final live check only

Do not rerun the entire 48-question suite.

After data/document corrections, run only a focused set:

1. duplicate serial / migration reconciliation;
2. stock-on-hand conversion;
3. predictive modelling;
4. network optimisation;
5. ML demand prediction;
6. data-quality example;
7. paper-cup immediate follow-up;
8. why leaving Culligan;
9. one normal SAP question as a regression sanity check.

Use the installed app only.

No rebuild.

Wait for transcript commit before Option+Space.

---

# 20. Final readiness criteria

The Friday verdict may be:

### READY FOR FRIDAY

only if:

- migration-reconciliation answer now matches Fred's verified resume/history;
- no unsupported non-tool negative claims appear in the focused gap tests;
- SAP and other existing hard boundaries still hold;
- no P0/P1 truth issue remains.

### READY WITH MANUAL PREP ITEMS

if only safe P2/manual issues remain, such as:

- paper-cup follow-up continuity;
- data-quality alias/retrieval phrasing;
- salary wording;
- exact availability;
- answer trimming;
- Option+Space timing discipline.

### BLOCKED BY P0/P1

if the app still materially contradicts Fred's submitted resume or produces unsupported personal claims after the focused closure.

---

# 21. Validation document

Update:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Append an independent-audit closure section.

Record:

- original C15 misclassification;
- verified separate migration-reconciliation event;
- Matrix correction performed;
- focused live re-test result;
- unsupported-negative-policy review;
- which questions fall under named software/tool exception;
- which questions do not;
- Option+Space timing limitation;
- answer-length gate;
- actual rehearsal coverage vs requested coverage;
- source-provenance correction for Rani;
- final manual-prep list;
- final readiness verdict.

Do not rewrite history as though the original pass never had these findings.

---

# 22. Repository scope

Expected changes should normally be limited to:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

and, only if the repository version of verified Matrix data is intentionally synchronized after the safe in-app data correction:

```text
StealthApp/Resources/Knowledge/Matrix.md
StealthApp/Resources/Knowledge/knowledge.json
```

Be very careful: the installed app's editable source of truth may be the Application Support Matrix, not the bundled files.

Do not blindly overwrite bundled knowledge from local runtime state.

No Swift source/script changes are expected.

---

# 23. Security / freeze checks

Do not:

- run `./run.sh`;
- rebuild/re-sign;
- change Keychain;
- expose API key;
- change microphone/screen-recording permissions;
- modify the Teams invitation or credentials;
- include meeting URL/passcode in documentation.

---

# 24. Commit and push

If repository docs/data legitimately change:

Suggested commit:

```text
Close Prysmian final truth gaps
```

Push `origin/main`.

Do not commit local session-history files or private interview-pack files.

---

# 25. Completion report

Report:

1. starting SHA;
2. final SHA;
3. exact changed files;
4. whether migration reconciliation was confirmed as separate from serial truncation;
5. Matrix/runtime item used for migration reconciliation;
6. exact verified migration facts added;
7. duplicate-serial focused live result;
8. SOH-conversion focused live result;
9. predictive-modelling result;
10. network-optimisation result;
11. ML-demand-prediction result;
12. whether any unsupported categorical negative remains;
13. named-system/tool exception audit result;
14. data-quality phrasing result;
15. paper-cup follow-up result;
16. why-leaving result;
17. Option+Space timing classification;
18. answer-length classification;
19. corrected rehearsal-coverage description;
20. source-provenance correction;
21. remaining P0/P1;
22. remaining P2/P3;
23. manual-prep items;
24. exact Friday-readiness verdict;
25. confirmation no rebuild/re-sign/reinstall occurred;
26. HEAD/origin-main sync;
27. working-tree status;
28. deviations.

Stop after this Prysmian pre-Friday truth closure.

Do not begin post-Friday signing migration or general InterviewAssist improvements.
