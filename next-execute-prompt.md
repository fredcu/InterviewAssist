# Next Execute Prompt — Prysmian Coverage Audit Closure (No Rebuild)

## Objective

Audit and close the remaining gaps after commit f57cdffdfdfc69abbeea6db7f13897f128d33d1c.

The expanded pack is promising, but FINAL / COVERAGE-COMPLETE is not yet independently supportable. This is a narrow pack/data audit, not another app-development pass.

Do not rebuild, re-sign, reinstall, change Keychain, or modify Swift/runtime/retrieval/audio code. You may edit the authoritative Prysmian Markdown pack, re-import/replace it in the installed app, run parser/retriever validation, quit/relaunch the installed app, and update documentation.

## 1. Re-verify the real official JD

Use the live official Prysmian Workday requisition R-35763 directly. Current official URL:
https://prysmiangroup.wd3.myworkdayjobs.com/it-IT/Careers/job/Supply-Chain-Data-Analytics-Specialist_R-35763-2

Verify Liverpool, AU and compare the pack against the actual live JD text. The prior report incorrectly said the live JD could not be fetched. Update the source-basis section with what is actually verified.

## 2. Critical truth-policy audit — non-tool negative claims

The prior report says that statements such as “I haven't led a network-optimisation or predictive model project” are FULL correct boundaries. That is not automatically true.

The current named-system/tool exception may support conservative no-direct-use wording for SAP, R, Tableau and TMS. It does not automatically apply to non-tool experience categories such as predictive modelling, network optimisation, warehouse-location modelling or ML demand prediction.

Inspect every prepared answer/follow-up covering predictive modelling, predictive analytics, ML, network optimisation/design and warehouse-location modelling. Search for categorical negatives such as “I haven't”, “I have not”, “I never”, “I didn't”, “I haven't led”, “I haven't done”, “no experience”, and “not worked on”.

Keep a categorical negative only if an explicit VERIFIED Matrix boundary supports that exact negative. Otherwise rewrite naturally around verified scope: strongest direct experience, what Fred would not overstate, and how he would approach the role requirement. Do not invent either positive ownership or negative history.

Re-test: Have you done predictive modelling? / Tell me about the network optimisation project you've worked on. / What ML algorithms have you used for demand prediction? / Have you done warehouse-location modelling?

## 3. Salary block audit

The previous report simultaneously says salary is a manual-preference item and that B04 contains an existing numeric salary figure. That is internally inconsistent.

Inspect the actual salary owner block. If a numeric salary/package figure exists, prove Fred explicitly confirmed that exact Prysmian figure. If no Prysmian-specific confirmation exists, remove the number and use a neutral non-numeric answer or keep salary as a manual-preference gap. Do not infer a number from market estimates, other applications or old pack text.

Re-test: What are your salary expectations? / What package are you looking for? Record the exact prepared answer and whether a number remains.

## 4. Close the predictable follow-up misses

Fred explicitly asked not to leave predictable holes. The following must not remain ACCEPTABLE PACK_MISS:

- Paper-cup saving: Who signed off on it? / Who approved the change? / Who made final approval? Add a parent-scoped Q12 follow-up. Do not invent an approver. Safe semantics: Fred was not final approval authority; his role was sourcing/comparison/cost analysis within approval controls.
- Transport: What data would you ask the carrier for? / What information would you want from the carrier? Add a Q30 follow-up using hypothetical professional reasoning only.
- Savings pipeline: How do you know it's realised? / How would you prove the saving actually happened? Add a Q26 follow-up covering baseline, volume/mix normalisation, actual post-change cost/metric, persistence and Finance validation where appropriate, without claiming historical P&L ownership.

All three must re-test as PACK_FOLLOWUP or appropriate PACK_EXACT in context.

## 5. Power BI depth probe

Ensure the Power BI owner directly covers: Have you owned enterprise dashboards? / Have you administered scheduled refresh? / How much DAX have you used? / Would you call yourself an advanced Power BI developer?

Preserve verified boundaries: models/relationships/supporting visuals; mainly ad-hoc/selected reusable analysis; no DAX expertise claim; no enterprise dashboard ownership; no scheduled refresh administration; no advanced BI-engineering ownership.

## 6. Full retrieval manifests — no aggregate-only 43/45 claim

Update docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md with one row for every must-hit test: test number, exact wording, expected owner, actual result, actual ID, PASS/FAIL, notes.

Add a second full table for every follow-up chain: parent wording/result/ID, exact follow-up wording/result/ID, PASS/FAIL, truth note.

Do not leave the previous ambiguous paragraph that conflates unrelated PACK_MISS cases. Every high-probability miss must be individually visible and fixed.

## 7. Complete pack inventory for independent audit

The pack lives in iCloud outside Git, so the current repo report cannot independently prove what was prepared.

Create docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md containing for every Q/B block: ID, canonical question, all Possible phrasings, follow-up IDs/titles, answer word count, and intended evidence/boundary source. Full answer text does not need to be copied into Git.

Also record source pack filename, SHA-256, compiled sourceFingerprint if available, active pack UUID, and final Q/B/follow-up counts.

## 8. Explicit submitted-resume claim coverage

Create a row-by-row resume coverage table, not only the nine examples previously listed. At minimum cover:

replenishment app / overnight refresh / daily alerts / half-day saving; AUD ~3m NSW inventory; ~800 SKUs; AUD ~6m national network; five-state coordination; 5–10 transfers/month; air freight ~10+ to ~2–3; paper cups 34 to 29 / ~15% / ~36k; ~8m procurement; ~40 personally raised POs; ~80 state POs reviewed/approved within controls; 20–30 open POs; 9–13 week sea lead times; MOQ/factory cut-offs/container constraints; 12-month model / 60+ SKUs; 12-week projection; forecast accuracy review; cross-functional forecast review and decision-right boundary; ~96% accuracy by value; 15+ month non-moving analysis; stocktake/Finance reconciliation; IFS→Pronto/Salesforce UAT; SOP/work-instruction preparation; Supply Chain user training; TSM→IFS UAT and warehouse-user training; 147/294 BOM automation; migration reconciliation; serial truncation; negative stock; hands-on warehouse execution; Phonix two staff / 30+ outbound orders/day; UFIDA three-person team / C#/NUnit / LoadRunner.

For every claim record owner Q/B, follow-ups, FULL/PARTIAL/NONE and truth/boundary note. Matrix fallback alone is not enough to mark FULL for a likely resume challenge.

## 9. Answer-length static audit

Count words in every prepared Q/B answer. Review direct/technical/HR answers over 110 words, scenario/approach over 130, and behavioural STAR over 170. Trim only where needed. Report REVIEW count before and after. Do not rewrite stable short answers unnecessarily.

## 10. Critical live activation check

The previous pass wrote pack files/index through InterviewPackPersistence directly. Production InterviewPackStore loads disk state in its initializer and keeps packs/activePackID in memory. Therefore persisted disk state does not prove an already-running app is using the new pack.

Without rebuilding: fully quit InterviewAssist, relaunch the same installed build, then verify the active pack in the real app is the expanded Prysmian pack with final Q/B/follow-up counts and Ready/no-warning state.

If UI automation is unavailable, obtain a one-time manual visual confirmation from Fred rather than claiming disk state equals live in-memory state.

After relaunch run installed-app smoke questions from newly added families: savings pipeline; warehouse productivity; transport cost per km; high DIO + poor service; cable-industry transferability; broader-than-procurement career direction. Confirm the new expanded pack is actually being used.

Correct the documentation wording: Persistence.write/saveIndex produced equivalent persisted disk state but bypassed InterviewPackStore's in-memory publish/activate mutations; process restart/live verification closes that distinction.

## 11. Final acceptance

Do not return FINAL / COVERAGE-COMPLETE until all are true: live JD verified; all material JD bullets FULL; full resume-claim table complete; unsupported non-tool negatives removed; no unconfirmed salary number remains; the three predictable follow-up misses are closed; Power BI depth probes are directly covered; complete must-hit/follow-up manifests exist; pack inventory exists; answer-length audit is done; installed app was quit/relaunched and proven to load the expanded pack; six installed-app smokes pass; no runtime/source/build/signing/Keychain changes occurred.

Allowed remaining manual items: exact chosen salary number if Fred has not set one; Liverpool commute preference detail; Option+Space timing discipline; and natural wording Fred may choose personally for non-tool gap questions.

## 12. Completion report

Report: starting/final SHA; official Workday verification; JD FULL/PARTIAL/NONE counts; resume FULL/PARTIAL/NONE counts; final Q/B/follow-up counts; source SHA/fingerprint; active pack UUID; non-tool-negative audit; salary result; three follow-up retrieval results; Power BI probe results; full retrieval test counts; remaining high-probability PACK_MISS; answer-length REVIEW before/after; installed-app restart proof; six installed-app smoke results; remaining P0/P1/P2; doc paths; confirmation no runtime/build/signing/Keychain change; verdict; HEAD/origin-main/working-tree status.

Exact verdict must be one of: FINAL / COVERAGE-COMPLETE; READY WITH SPECIFIC COVERAGE GAPS; BLOCKED.

Stop after this audit closure.