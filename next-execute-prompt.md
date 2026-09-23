# Next Execute Prompt — Prysmian Final Evidence Alignment Closure (No Rebuild)

## Objective

Close the last independent-audit issues after:

```text
ec73cc3fff96743bdcd96fbce0c17480fb967696
Close Prysmian coverage audit gaps
```

Do not rebuild, re-sign, reinstall, change Keychain, modify Swift/runtime/retrieval/audio code, or expand the pack broadly again.

This pass is limited to **truth alignment + a few explicit resume probes + documentation arithmetic**.

---

## 1. BOM automation truth correction — current VERIFIED Matrix wins

The current VERIFIED Matrix says:

```text
147 kit item-code changes
294 BOM updates
about 30 minutes after the script was built/validated
manual comparison: about THREE DAYS
```

The final pack inventory still records Q16 with:

```text
Approx. 30 minutes vs estimated one week manual effort.
```

That is stale and conflicts with the current authoritative Matrix.

Required:

- inspect the real Q16 prepared answer, follow-ups, STAR/supporting evidence and any pack notes;
- replace every "one week" / equivalent old estimate with **about three days**;
- keep ~30 minutes;
- do not invent a different estimate;
- update the inventory/coverage docs accordingly.

Re-test:

```text
Why were 147 item-code changes and 294 BOM updates required?
How long would it have taken manually?
How long did the automation take?
```

---

## 2. Phonix people-management truth correction

Authoritative evidence:

```text
Phonix Holdings — Warehouse Manager
formal direct management of TWO warehouse staff
30+ outbound orders per day
```

The final inventory currently says:

```text
Warehouse Manager, 2 permanent + 1 temporary staff.
```

That extra temporary staff claim is not in the authoritative evidence and must not remain unless an explicit verified Matrix fact proves it.

Required:

- remove "2 permanent + 1 temporary" unless separately verified;
- use **managed two warehouse staff**;
- inspect Q40.F01 and any STAR/supporting answer text so no extra headcount remains;
- explicitly prepare the 30+ outbound-orders/day resume probe.

Add/re-test:

```text
How many people did you manage at Phonix?
What was the daily warehouse volume?
You mention 30+ outbound orders a day — what did that operation look like?
```

Expected:
- two warehouse staff;
- 30+ outbound orders/day;
- no invented temporary headcount.

---

## 3. 96% inventory-accuracy claim needs a direct resume probe

The submitted/authoritative evidence contains:

```text
approximately 96% inventory accuracy BY VALUE
across ~800 active NSW SKUs
```

The current resume-coverage table marks this FULL under Q10, but the final inventory does not show a direct phrasing/follow-up that would reliably catch a recruiter challenge such as:

```text
How was the 96% inventory accuracy measured?
Was that by value or by units?
What caused the biggest variances?
What did you personally do to improve or maintain it?
```

Add a direct Q10/Q32 parent phrasing or scoped follow-up for this claim.

Keep:
- **by value**;
- supporting evidence, not Fred's sole formal KPI;
- Finance/reconciliation/dual-approval boundaries where relevant.

Do not convert this into an unsupported "I personally improved accuracy from X to 96%" claim.

---

## 4. Earlier-career resume probes — make the FULL claim auditable

The coverage table currently marks the following FULL, but the explicit retrieval owner is weak/generic:

```text
Phonix: 2 staff / 30+ outbound orders/day
UFIDA/Yonyou: 3-person automation team / C#/NUnit / LoadRunner
TSM→IFS user training
IFS→Pronto/Salesforce SOP/work-instruction + Supply Chain user training
```

Add only the minimum scoped follow-ups needed so these resume claims are actually prepared.

Suggested probes:

```text
Tell me about your earlier ERP test-automation background.
What did you build with C#/NUnit?
What did you use LoadRunner for?
How large was the UFIDA automation team?

How many users did you train during the ERP transitions?
What documentation or SOPs did you prepare?
```

Use current VERIFIED Matrix values only.

Do not let these low-probability earlier-career probes displace the high-priority Prysmian role questions.

---

## 5. Retrieval-manifest arithmetic/documentation correction

The current §6 table visibly contains three PACK_MISS rows:

```text
#9 stale warehouse-productivity wording
#20 KPI leading/lagging cold probe
#42 paper-cup 34→29 cold probe
```

but the report says "67 of 69" cold rows resolve, which is arithmetically inconsistent if #9 remains in the denominator.

Fix this cleanly:

- replace stale row #9 with the CURRENT supported wording:
  `If productivity dropped, what would you check first?`
- run it against the real retriever;
- record its actual owner/result;
- recalculate the cold-hit and continuity totals from the table;
- do not keep a stale failed row and still claim 69/69.

Final manifest must be internally self-consistent.

---

## 6. Pack inventory evidence tags must not contradict Matrix truth

Audit every inventory evidence/boundary tag for obvious stale facts against the current VERIFIED Matrix, especially:

```text
Q16 manual-duration estimate
Q40 staff count
Q34 predictive/network wording
Q07 forecast-review ownership
Q39 procurement authority
```

The inventory is supposed to enable independent audit. It must not itself contain stale or stronger claims than the pack/Matrix.

Do not perform a broad rewrite; fix only verified contradictions.

---

## 7. Live-app status wording

The previous pass successfully proved:

```text
fresh app process loaded active pack UUID
41 / 26 / 87
no persistence warnings
```

That is strong activation evidence.

However, the six real live suggestion smokes were not executed through the actual overlay/hotkey path.

Do not call that part "proven".

Final status may be:

```text
PACK DATA / RETRIEVAL: FINAL / COVERAGE-COMPLETE
INSTALLED APP: LOADED / READY
LIVE OVERLAY SMOKE: MANUAL CHECK PENDING
```

unless the real six installed-app smokes are actually executed.

Do not rebuild to obtain them.

---

## 8. Validation and commit

Update:

```text
docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md
docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md
```

Re-import/replace the corrected source pack through the current installed-app persistence workflow, then quit/relaunch once so the in-memory store loads the corrected fingerprint.

No Swift/source changes.

Suggested commit:

```text
Align Prysmian final pack with verified evidence
```

Completion report:

1. starting SHA;
2. final SHA;
3. Q16 manual duration before/after;
4. Q40 staff count before/after;
5. Phonix 30+ outbound probe result;
6. 96% accuracy probe result;
7. UFIDA/C#/NUnit/LoadRunner probe result;
8. ERP training/SOP probe result;
9. corrected manifest row #9 result;
10. final cold-hit arithmetic;
11. final continuity arithmetic;
12. stale inventory-tag audit result;
13. final source fingerprint;
14. active pack UUID/counts after restart;
15. remaining P0/P1;
16. remaining P2/manual items;
17. confirmation no runtime/build/signing/Keychain changes;
18. exact final status;
19. HEAD/origin-main sync;
20. working-tree status.

Stop after this evidence-alignment closure.
