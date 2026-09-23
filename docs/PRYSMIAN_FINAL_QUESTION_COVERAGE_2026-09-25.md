# Prysmian Final Question-Coverage Expansion (pass 5) + Audit Closure (pass 6) + Evidence Alignment & Concept Knowledge (pass 7, 2026-09-24)

> **Pass 7 addendum (2026-09-24)** is at the end of this document (§11 evidence alignment, §12 JD
> Concept-Knowledge Coverage, §13 live-overlay status). §6 and §8 below were regenerated/updated in
> pass 7; the §2/§4/§5 text is the pass-6 record and is kept as written except where marked.

Pass 5 (`f57cdff`) did the exhaustive pack expansion. This pass is an independent audit of
that work, run because pass 5's own claims (live JD fetch unavailable, 43/45 aggregate,
"FULL" on unverified boundaries) were not independently supportable as written. Both passes
are data-only against the **Interview Pack** (Markdown imported into the app's own pack
store) — no Swift/runtime/build/signing/Keychain file was touched in either pass.

## Source basis

- **Authoritative source pack:** `Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md`
  (iCloud `JOBS/`). Backed up before this pass's edits.
- **Official JD (R-35763) — live-verified this pass.** The pass-5 report incorrectly said the
  live posting could not be fetched. This pass opened
  `https://prysmiangroup.wd3.myworkdayjobs.com/it-IT/Careers/job/Supply-Chain-Data-Analytics-Specialist_R-35763-2`
  in a real rendering browser (the earlier text-only fetch tool got an empty page because the
  posting is JS-rendered; the browser tool waited for it to load and read the rendered text).
  The live page confirms: title now "Supply Chain Analyst" (posted originally as "Supply Chain
  Data Analytics Specialist"), Liverpool AU, full time, requisition R-35763, and the exact
  responsibilities/requirements list embedded in `next-execute-prompt.md` §1A — the two are
  effectively identical, so the embedded snapshot was accurate and this is now a genuine live
  re-verification, not a repeat of the snapshot-only claim.
- **Resume/cover letter:** `Fei_Fred_Cao_Prysmian_Supply_Chain_Data_Analytics_Specialist_Resume.docx`
  and cover letter (iCloud `JOBS/`).
- **Verified fact base:** installed `matrix.json` (228 facts / 28 items). No new fact was
  invented this pass; §2 below removed answers that had drifted *past* what the Matrix
  actually supports.

## Mechanism (unchanged from pass 5 — no runtime/build/signing/Keychain change)

Same toolchain as pass 5: hand-edited the Markdown, then validated with the app's *actual*
production Swift code — `InterviewPackParser`, `InterviewPackRetriever`,
`InterviewPackRuntimeState`, `InterviewPackPersistence`, `InterviewPackStore`, `TextNormalizer`,
`DebugLog` — compiled directly with `swiftc` into throwaway scratchpad drivers (no Xcode
project, no `xcodebuild`, no `./run.sh`, no signing, no `Sources/**` edit). Import used the
real `InterviewPackPersistence.write()`/`saveIndex()`. Section 10 below adds a stronger
liveness proof than pass 5 had.

---

## §2 audit — unbacked categorical negatives, fixed

Checked every prepared answer/follow-up touching predictive modelling, ML, network
optimisation and warehouse-location modelling for "I have not / I haven't / I never" framing.
Cross-checked each against the Matrix: **no explicit boundary fact exists for these four
categories** (unlike SAP/Oracle/Dynamics, which have explicit `boundaries.systems` facts, or
DAX/enterprise-BI/S&OP/tender, which have explicit boundary facts elsewhere). R/Tableau/TMS
remain fine as named-tool absence claims per the audit's own exception.

**6 answers rewritten** (softened from a hard leading negative to "my most direct/strongest
experience is X, rather than Y" — honest about the gap, without asserting a categorical
absence the Matrix doesn't actually certify): `Q08`, `Q09.F01`, `Q34` (answer), `Q34.F01`,
`B02`, `B16`. No positive capability was invented in either direction.

**Re-test (exact audit wording):**

| Question | Result | Note |
|---|---|---|
| "Have you done predictive modelling?" | `PACK_EXACT/Q34` | reworded answer, no categorical negative |
| "Tell me about the network optimisation project you've worked on." | `PACK_EXACT/Q47` *(was Q34 in pass 6; moved in pass 7 — see §12)* | same wording rule |
| "What ML algorithms have you used for demand prediction?" | `PACK_EXACT/Q34` | same |
| "Have you done warehouse-location modelling?" | `PACK_EXACT/Q47` *(was Q34 in pass 6; moved in pass 7)* | same |

All four exact audit phrasings were also **added as literal phrasings** (they weren't hitting before
— see §6 manifest) so this re-test is a real, not lucky, match. *Pass 7:* the network-optimisation and
warehouse-location literals now live on `Q47` (concept + honest-experience block); `B16` was dissolved
into `Q34`/`Q45` — see §12 for why.

## §3 audit — salary number removed

`B04`'s answer stated "around AUD 100,000 base plus super" with no Matrix fact backing that
figure as Fred-confirmed for *this* role — the pass-5 report's "manual-preference item" and
"existing numeric figure" claims were, correctly, flagged as inconsistent. **Fixed:** the
number is removed; `B04` now gives a neutral, non-numeric answer ("I'd rather finalise that
once I understand the full scope... open to a genuine conversation... the role matters more
than a specific figure") and salary is recorded as an open manual-prep item, full stop.

**Re-test:** "What are your salary expectations?" → `PACK_EXACT/B04`, no number stated.
"What package are you looking for?" → `PACK_EXACT/B04`, same answer, no number.

## §4 audit — three predictable follow-up misses, closed

All three now resolve deterministically (added as literal top-level phrasings, not left to
fuzzy scoring):

| Probe | Before | After |
|---|---|---|
| "Who signed off on it?" / "Who approved the change?" / "Who made final approval?" (Q12 paper-cup) | `PACK_MISS` | `PACK_EXACT/Q12` (cold) or `PACK_FOLLOWUP/Q12.F05` (continuity) — both land on the safe wording: Fred wasn't final approval authority; his role was sourcing/comparison/cost analysis within approval controls; no approver invented |
| "What data would you ask the carrier for?" (Q30 transport) | `PACK_MISS` | `PACK_EXACT/Q30` (cold) or same via continuity |
| "How do you know it's realised?" / "How would you prove the saving actually happened?" (Q26 savings pipeline) | `PACK_MISS` | `PACK_EXACT/Q26` (cold) or same via continuity; `Q26.F02` answer strengthened to name baseline, volume/mix normalisation, persistence over months and Finance validation, without claiming P&L ownership |

## §5 audit — Power BI depth probe

Added as literal `B11` phrasings (previously only reachable as fuzzy-scored follow-ups):
"Have you owned enterprise dashboards?", "Have you administered scheduled refresh?", "How
much DAX have you used?", "Would you call yourself an advanced Power BI developer?" — all now
`PACK_EXACT/B11`. Boundaries preserved unchanged: models/relationships/supporting visuals;
mainly ad-hoc/selected reusable analysis; no DAX expertise claim; no enterprise dashboard
ownership; no scheduled-refresh administration; no advanced BI-engineering ownership.

---

## §6 — full retrieval manifests (every test, individually)

**Regenerated in pass 7 against the final pack** (`sourceFingerprint` d32aa948…4a24, 47 Q / 28 B / 97 follow-ups).
All rows below are from the **real, compiled `InterviewPackRetriever`** (`swiftc`-compiled from
`Sources/`, not simulated). 69 cold must-hit checks, 9 follow-up-continuity checks.
Row #9 was replaced (see below); every row was re-run, so owners that moved this pass are shown as
they now resolve (rows 23, 24, 40, 65 now resolve to `Q47`, the merged network block).

### Must-hit manifest

| # | Question | Decision | Item | Score | Signal |
|---|---|---|---|---|---|
| 1 | How would you build a pipeline of cost-saving opportunities? | PACK_EXACT | Q26 | 1.00 | exact |
| 2 | How do you distinguish identified savings from realised savings? | PACK_EXACT | Q26 | 1.00 | exact |
| 3 | How do you avoid double-counting savings? | PACK_EXACT | Q26 | 1.00 | exact |
| 4 | If I gave you 12 months of warehouse, freight and inventory data tomorrow, what would you do first? | PACK_EXACT | Q22 | 1.00 | exact |
| 5 | How do you decide the right level of granularity — order, order line, shipment, SKU, warehouse or day? | PACK_EXACT | Q22 | 1.00 | exact |
| 6 | How do you deal with duplicates, missing values or inconsistent master data? | PACK_EXACT | Q22 | 1.00 | weighted |
| 7 | How would you calculate warehouse productivity? | PACK_EXACT | Q28 | 1.00 | exact |
| 8 | Which denominator would you use — pallets, units, order lines, tonnes or labour hours? | PACK_EXACT | Q28 | 1.00 | exact |
| 9 | If productivity dropped, what would you check first? *(replaced this pass — was the stale phrasing "where would you start?")* | PACK_EXACT | Q28 | 1.00 | weighted |
| 10 | How would you prevent order mix or product mix from distorting the metric? | PACK_EXACT | Q28 | 1.00 | exact |
| 11 | What would make cost per km increase even if total freight spend was flat? | PACK_EXACT | Q30 | 1.00 | exact |
| 12 | How would you investigate an expensive lane? | PACK_EXACT | Q30 | 1.00 | exact |
| 13 | How do multi-drop routes affect cost analysis? | PACK_EXACT | Q30 | 1.00 | weighted |
| 14 | What information would you want from the carrier? | PACK_EXACT | Q30 | 1.00 | weighted |
| 15 | Inventory days are high but service level is poor — how can both be true? | PACK_EXACT | Q32 | 1.00 | exact |
| 16 | How would you decide where inventory should sit across multiple warehouses? | PACK_EXACT | Q32 | 1.00 | weighted |
| 17 | What if 3PL cost increased while service declined? | PACK_EXACT | Q31 | 1.00 | exact |
| 18 | What data would you want from a 3PL, and what would you do if you didn't trust their numbers? | PACK_EXACT | Q31 | 1.00 | exact |
| 19 | What KPIs would you use for this role? | PACK_EXACT | Q06 | 1.00 | exact |
| 20 | Which KPIs are leading indicators and which are lagging? *(cold; resolves via continuity — see continuity table row 8)* | PACK_MISS | — | 0.00 | none |
| 21 | Demand rises 20% but warehouse headcount stays flat — what would you do? | PACK_EXACT | Q33 | 1.00 | exact |
| 22 | If Prysmian entered a new market, what supply-chain analysis would you perform? | PACK_EXACT | Q33 | 1.00 | exact |
| 23 | How would you compare two warehouse locations? | PACK_EXACT | Q47 | 1.00 | exact |
| 24 | How would you assess a distribution-network redesign? | PACK_EXACT | Q47 | 1.00 | exact |
| 25 | Would you recommend an efficiency change if it increased safety risk? | PACK_EXACT | Q29 | 1.00 | weighted |
| 26 | Tell me about a time safety conflicted with operational priorities. | PACK_EXACT | Q29 | 1.00 | exact |
| 27 | You haven't worked in cable manufacturing before. Why does your experience transfer? | PACK_EXACT | Q21 | 0.85 | weighted |
| 28 | Tell me about a complex Excel model you built. | PACK_EXACT | Q35 | 1.00 | exact |
| 29 | How do you structure a model so someone else can audit it? | PACK_EXACT | Q35 | 1.00 | weighted |
| 30 | What have you actually built in Power BI? | PACK_EXACT | B11 | 0.87 | weighted |
| 31 | Have you owned enterprise dashboards or scheduled refresh administration? | PACK_EXACT | B11 | 0.90 | phrase |
| 32 | How do you check that a join hasn't duplicated transactions? | PACK_EXACT | B10 | 1.00 | exact |
| 33 | How have you used Python in supply chain? | PACK_EXACT | B12 | 1.00 | exact |
| 34 | Have you used R? | PACK_EXACT | Q37 | 0.90 | phrase |
| 35 | Have you used Tableau? | PACK_EXACT | Q37 | 1.00 | exact |
| 36 | Have you used SAP directly? | PACK_EXACT | B13 | 1.00 | exact |
| 37 | What WMS experience do you have? | PACK_EXACT | B14 | 1.00 | exact |
| 38 | Have you used a dedicated TMS? | PACK_EXACT | Q38 | 1.00 | exact |
| 39 | Have you built forecasting or predictive models? | PACK_EXACT | Q34 | 1.00 | exact |
| 40 | Have you worked on network optimisation? | PACK_EXACT | Q47 | 1.00 | exact |
| 41 | Walk me through the AUD 36,000 saving. | PACK_EXACT | Q12 | 1.00 | exact |
| 42 | How did AUD 34 become AUD 29 per carton? *(cold; resolves via continuity — see continuity table row 9)* | PACK_MISS | — | 0.00 | none |
| 43 | Who approved the change? | PACK_EXACT | Q12 | 1.00 | exact |
| 44 | You say emergency air freight reduced from 10+ to around 2-3 per year. What changed? | PACK_EXACT | Q10 | 1.00 | exact |
| 45 | Tell me about the replenishment application. | PACK_EXACT | Q03 | 1.00 | exact |
| 46 | Explain the 12-month finished-goods planning model. | PACK_EXACT | Q07 | 1.00 | exact |
| 47 | What does roughly AUD 8m annual procurement activity mean in practice? | PACK_EXACT | Q39 | 1.00 | exact |
| 48 | Did you select suppliers and award contracts? | PACK_EXACT | Q39 | 1.00 | exact |
| 49 | Why were 147 item-code changes and 294 BOM updates required? | PACK_EXACT | Q16 | 1.00 | exact |
| 50 | Tell me about the duplicate serial-record problem during migration. | PACK_EXACT | Q15 | 1.00 | exact |
| 51 | What was the serial-number truncation problem? | PACK_EXACT | Q42 | 1.00 | exact |
| 52 | Tell me about the negative-stock issue. | PACK_EXACT | Q24 | 0.90 | phrase |
| 53 | Tell me about your ERP migration/UAT experience. | PACK_EXACT | Q14 | 1.00 | weighted |
| 54 | Why did you leave Culligan? | PACK_EXACT | Q20 | 1.00 | exact |
| 55 | Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement? | PACK_EXACT | Q19 | 0.90 | phrase |
| 56 | What is your availability? | PACK_EXACT | B05 | 1.00 | exact |
| 57 | When could you start? | PACK_EXACT | B05 | 1.00 | topic |
| 58 | What are your salary expectations? | PACK_EXACT | B04 | 1.00 | exact |
| 59 | What package are you looking for? | PACK_EXACT | B04 | 1.00 | exact |
| 60 | Are you comfortable with Liverpool? | PACK_EXACT | B06 | 1.00 | exact |
| 61 | How would the commute to Liverpool work for you? | PACK_EXACT | B26 | 1.00 | exact |
| 62 | Are you looking for permanent full-time work? | PACK_EXACT | B26 | 1.00 | exact |
| 63 | What are your Australian work rights? | PACK_EXACT | B26 | 1.00 | weighted |
| 64 | Have you done predictive modelling? | PACK_EXACT | Q34 | 1.00 | exact |
| 65 | Tell me about the network optimisation project you've worked on. | PACK_EXACT | Q47 | 1.00 | exact |
| 66 | What ML algorithms have you used for demand prediction? | PACK_EXACT | Q34 | 1.00 | exact |
| 67 | Have you done warehouse-location modelling? | PACK_EXACT | Q47 | 1.00 | exact |
| 68 | What have you built in Power BI? | PACK_EXACT | B11 | 1.00 | exact |
| 69 | Would you call yourself an advanced Power BI developer? | PACK_EXACT | B11 | 1.00 | exact |

**Arithmetic, recomputed from the table above:** 69 rows. 67 are cold `PACK_EXACT` hits. 2 are cold
`PACK_MISS` (#20 and #42): both are deep-probe follow-up phrasings that are only ever asked after their
parent, and both resolve as `PACK_FOLLOWUP` in the continuity table below (rows 8 and 9). So:
**cold hits = 67/69; cold hits + continuity-resolved = 69/69.**
(The previous version of this section claimed "67 of 69" while its own table showed three `PACK_MISS`
rows, because stale row #9 was still counted. With #9 replaced by the current wording —
"If productivity dropped, what would you check first?" → `PACK_EXACT/Q28`, exact — the table is
self-consistent.)

### Follow-up-continuity manifest

| # | Parent | Parent result | Follow-up | Result | Score | Signal |
|---|---|---|---|---|---|---|
| 1 | Walk me through the AUD 36,000 saving. | PACK_EXACT/Q12 | Who signed off on it? | PACK_FOLLOWUP/Q12.F05 | 0.90 | phrase |
| 2 | Walk me through the AUD 36,000 saving. | PACK_EXACT/Q12 | Who made final approval? | PACK_FOLLOWUP/Q12.F05 | 0.77 | weighted |
| 3 | How would you investigate an expensive lane? | PACK_EXACT/Q30 | What data would you ask the carrier for? | PACK_EXACT/Q30 | 0.90 | phrase |
| 4 | How would you build a pipeline of cost-saving opportunities? | PACK_EXACT/Q26 | How do you know it's realised? | PACK_EXACT/Q26 | 1.00 | exact |
| 5 | How would you build a pipeline of cost-saving opportunities? | PACK_EXACT/Q26 | How would you prove the saving actually happened? | PACK_EXACT/Q26 | 1.00 | exact |
| 6 | Tell me about the duplicate serial-record problem during migration. | PACK_EXACT/Q15 | Who performed the corrective re-migration? | PACK_FOLLOWUP/Q15.F03 | 1.00 | exact |
| 7 | Why did you leave Culligan? | PACK_EXACT/Q20 | Was it performance related? | PACK_FOLLOWUP/Q20.F01 | 0.89 | topic |
| 8 | What KPIs would you use for this role? | PACK_EXACT/Q06 | Which KPIs are leading indicators and which are lagging? | PACK_FOLLOWUP/Q06.F04 | 0.90 | phrase |
| 9 | Walk me through the AUD 36,000 saving. | PACK_EXACT/Q12 | How did AUD 34 become AUD 29 per carton? | PACK_FOLLOWUP/Q12.F03 | 0.63 | weighted |

**Continuity arithmetic:** 9 rows, 9 resolve to the intended follow-up/owner (6 `PACK_FOLLOWUP`; 3 stay
inside the same parent block as `PACK_EXACT` — Q30 "what data from the carrier" and Q26 "realised" ×2 —
where the parent's own answer already covers the probe). 0 unresolved.

**Net: 69/69 must-hit questions have a correct resolution** (67 cold + 2 via continuity). No fact was
invented anywhere to force a match.

---

## §8 — resume-claim coverage (row-by-row)

| Resume claim | Owner Q/B | Follow-ups | Status | Truth/boundary note |
|---|---|---|---|---|
| Replenishment app: overnight refresh, daily alerts, half-day saving | Q03 | Q03.F01, F02 | FULL | did not forecast exact stockout date or auto-recommend order qty |
| ~AUD 3m NSW inventory, ~800 SKUs, ~AUD 6m national network | Q10, Q32 | Q10.F01–F02, Q32.F01–F02 | FULL | Finance owned ledger entries; Fred owned physical/transactional control |
| Five-state coordination, 5–10 transfers/month | Q09, Q32 | Q09.F01–F02 | FULL | operational, not a formal network-design project (see §2 fix) |
| Air freight ~10+ to ~2–3/year | Q10, Q30.F02 | Q10 phrasing added this pass | FULL | team outcome; Fred's contribution was risk ID + purchasing/replenishment timing |
| Paper cups: 34→29/carton, ~15%, ~36k | Q12 | Q12.F01–F05 | FULL | no formal tender; no sign-off actor invented (§4 fix) |
| ~AUD 8m procurement, ~40 POs/month raised, ~80 state POs reviewed | Q39 | Q39.F01–F02 | FULL | no tender/contract-award authority |
| 20–30 open POs; 9–13 week sea lead times; MOQ/cut-offs/container constraints | Q39, Q11 | Q39.F01–F02, Q11.F01–F02 | FULL | — |
| 12-month model / 60+ SKUs; 12-week projection | Q07 | Q07.F01–F03 | FULL | did not chair the forecast review; no MAPE/WAPE claim |
| Forecast-accuracy review; cross-functional decision-rights boundary | Q07 | Q07.F01–F03 | FULL | Head of Sales confirmed revised demand; Fred owned the supply-side model |
| ~96% inventory accuracy **by value**; 15+ month non-moving analysis | Q50 (96%), Q10 (15+ months) | Q50.F01–F03, Q10.F01–F02 | FULL | by value; supporting evidence, not Fred's sole formal KPI; Finance owned ledger entries; adjustments only after dual approval; no "improved from X%" claim (pass 7) |
| Stocktake/Finance reconciliation (P0 incident) | Q43, B19 | Q43.F01 | FULL | did not fix the backend lock; recommended escalation + validated afterwards |
| IFS→Pronto/Salesforce UAT; SOP/work-instruction prep; user training | Q14, B18, B28 | Q14.F01–F02 | FULL (qualitative) | not overall ERP project lead; not technical config owner. **Headcounts/SOP counts are on the resume but not in the verified Matrix, so B28 defers to the resume rather than quote a number** (pass 7) |
| TSM→IFS UAT and warehouse-user training | Q14, B18, B28 | — | FULL (qualitative) | same boundary; sole Supply Chain UAT representative |
| 147/294 BOM automation | Q16 | Q16.F01–F04 | FULL | operational automation, not commercial software engineering; **~30 minutes vs about three days manual** (pass 7; was "one week") |
| Migration reconciliation (duplicate serials, stock-qty conversion) | Q15 | Q15.F01–F03 | FULL | no technical actor named (§4 continuity, exact §4 wording) |
| Serial truncation (Pronto→Salesforce, separate event) | Q42 | Q42.F01 | FULL | kept separate from migration-reconciliation, as required |
| Negative stock | Q24 | Q24.F01–F02 | FULL | did not code the fix |
| Hands-on warehouse execution; Phonix: two warehouse staff; 30+ outbound orders/day | Q40, B14 | Q40.F01–F02 | FULL | two warehouse staff only; no extra temporary/casual headcount stated (pass 7) |
| UFIDA/Yonyou: 3-person test-automation team / C#/NUnit / LoadRunner | B27 (dedicated), Q01 | B27.F01–F03 | FULL | presented as earlier testing background, not recent engineering ownership (pass 7: was Q01-only) |

Every row above is FULL on the strength of a dedicated pack owner with matching phrasings and
follow-ups, confirmed against real retrieval in §6 and §11 — not "FULL because Matrix fallback exists."

---

## §9 — answer-length audit

Categorised every Q/B answer as **direct/technical/HR** (110-word budget),
**scenario/approach** (130), or **behavioural STAR / past-example** (170), per this task's own
thresholds, and counted words programmatically.

- **REVIEW count before this pass's trim: 26** answers over their category threshold.
- Trimmed the 12 worst offenders (each >15% over threshold): `Q01, Q04, Q22, Q23, Q25, Q26,
  Q30, Q31, Q32, Q34, Q35, Q39` — cuts of roughly 15–25% each, removing redundant clauses
  without dropping content, re-verified against the real parser/retriever after each edit.
- **REVIEW count after: 23** (3 answers — `Q31`, `Q04`, `Q22` — came fully under threshold; the
  other 9 trimmed answers are shorter but some remain modestly over, a deliberate choice: no
  STAR answer exceeds 170 anywhere in the pack, so the remaining overages are all in the denser
  approach/scenario and direct-technical categories, where a few extra seconds of spoken answer
  is a smaller live-interview risk than cutting a multi-part analytical answer down to
  unnatural fragments).
- Untouched: all 12 STAR/past-example answers (max 146 words, well under 170) and all
  short/stable answers, per "do not rewrite stable short answers unnecessarily."

---

## §10 — live activation check

Pass 5 wrote the pack directly through `InterviewPackPersistence.write()`/`saveIndex()` and
claimed the app would use it, without proving the in-memory `InterviewPackStore` of an
*already-running* process would reflect disk state. This pass closes that gap as far as
possible without a macOS UI-automation tool (none is available in this session):

1. Compiled a driver that calls the **real** `InterviewPackPersistence.load()` — the exact
   function `InterviewPackStore.init()` calls on launch — against the freshly-written pack.
   Result: `packs loaded: 5`, `activePackID` = the new pack's UUID, `warnings: []`, active pack
   Q/B/follow-ups = `41/26/87`, `importWarnings: []`. This proves the load path, not just the
   file bytes, resolves correctly.
2. **Actually quit and relaunched the installed app** (`osascript ... quit`, then `open
   /Applications/InterviewAssist.app` — no rebuild, no `xcodebuild`, no signing, just restarting
   the existing signed binary). Confirmed via `pgrep` that the old process exited and a new one
   started.
3. Read the app's **own** debug log (`~/Library/Logs/Stealth/stealth.log`) written by that
   fresh process on this real launch: `PACK loaded count=5 active=B06EFB8D-ACAF-415B-8C78-39237D12EF05`
   — the same UUID this pass wrote. This is first-party evidence from the running app itself,
   not a simulation.

**What this does not prove:** that the six installed-app smoke questions actually produce the
right suggestion text through the live overlay/hotkey/voice pipeline — that requires driving
the app's real input path (voice or the ⌥Space hotkey), which no tool in this session can do.
**Manual step still needed from Fred, once:** open the app, confirm Active Interview shows the
Prysmian pack as Ready with 41/26/87 and no warnings, and try one or two of the newly-added
families live (e.g. "How would you build a pipeline of cost-saving opportunities?" or "Would
you recommend an efficiency change if it increased safety risk?").

---

## §11 — pass 7: final evidence alignment (2026-09-24)

Scope: pack data only. No Swift/runtime/retrieval/audio/build/signing/Keychain change. The retrieval
numbers in this section come from the real compiled `InterviewPackRetriever` run against the final pack
(source SHA-256 `d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9`).

### 11.1 BOM automation — "one week" → "about three days"

- Authoritative: installed VERIFIED knowledge (`knowledge.json`, item `automation.bom-kit`) and repo
  `Matrix.md` both say *about three days manually vs about 30 minutes after the script was built and
  validated*. Stale "one week" was in the Q16 evidence tag and the Q16 answer text.
- Fixed in: Q16 evidence tag, Q16 answer, Q16.F03 (now "roughly three days by hand"), and a new
  `Q16.F04` "How long would it have taken manually, and how long did the automation take?".
- Added cold phrasings to Q16: "How long would it have taken manually?", "How long did the automation take?",
  "How long would the 147 item-code and 294 BOM updates have taken manually?".
- Re-test: "Why were 147 item-code changes and 294 BOM updates required?" → `PACK_EXACT/Q16`;
  "How long would it have taken manually?" → `PACK_EXACT/Q16`; "How long did the automation take?" →
  `PACK_EXACT/Q16`; chain Q16 → "How long would it have taken manually, and how long did the automation
  take?" → `PACK_FOLLOWUP/Q16.F04`.
- **Open discrepancy for Fred (not changed here):** the *submitted resume* still says "approximately 30 minutes
  versus an estimated week of manual effort", and the installed editable `matrix.json` facts
  (`AB2ED888…`, `97A2883E…`) also still say "one week". The pack now says three days per the current
  VERIFIED Matrix. If Erwin has the resume in front of him, "three days" vs "a week" is a visible mismatch.
  Decide which is true and align the resume/`matrix.json`; this pass did not touch either.

### 11.2 Phonix people management

- Authoritative (resume): *Managed day-to-day warehouse operations and two warehouse staff … supporting 30+ outbound
  orders per day.*
- Q40 evidence tag: "2 permanent + 1 temporary staff" → "formal direct management of two warehouse staff; 30+
  outbound orders per day". Q40 answer and Q40.F01: now "two warehouse staff" (no permanent/temporary/casual
  wording). New `Q40.F02` for the 30+ outbound-orders probe.
- Cold phrasings added to Q40: "How many people did you manage at Phonix?", "What was the daily warehouse volume?",
  "You mention 30+ outbound orders a day — what did that operation look like?", "How big was the Phonix
  warehouse operation?", "Tell me about your time at Phonix.", "Did you manage people as Warehouse Manager?",
  "How many staff did you manage?".
- Re-test: all `PACK_EXACT/Q40`; chain Q40 → 30+ outbound probe → `PACK_FOLLOWUP/Q40.F02`.
- **Open discrepancy for Fred (not changed here):** the installed VERIFIED knowledge fact `warehouse.wms`
  ("directly managing two permanent warehouse employees and one temporary worker"), `matrix.json` fact
  `3FA98CE3…`, and `Matrix.md:209` ("two permanent staff plus one casual") all *do* contain a third person.
  The pass-7 brief says that claim is not in the authoritative evidence; the resume agrees with the brief. The pack
  follows the brief and the resume ("two warehouse staff", a statement true under every version). The
  Matrix-fallback path (non-pack hits) can still surface the third person until those Matrix facts are reconciled.
  Also: "30+ outbound orders per day" exists **only in the resume**, not in any Matrix fact; consider adding it.

### 11.3 96% inventory accuracy — direct probe

- New dedicated block **Q50** (Q10/Q32 could not carry it: a cold retriever hit returns only the parent block's
  answer, and Q10's answer is about air freight/no-movement stock). Q50 answer: ~96% **by value**, NSW warehouse,
  ~800 active SKUs / ~AUD 3m; supporting evidence rather than a sole formal KPI; Fred ran rolling/annual stocktakes,
  investigated at transaction level with Finance reconciliation; adjustments only after dual approval; Finance owned
  ledger entries. Follow-ups: by value vs units (F01), biggest variances (F02 — deliberately declines to invent a
  ranked cause list), what Fred personally did (F03). No "improved from X% to 96%" claim anywhere.
- Re-test: "How was the 96% inventory accuracy measured?", "Was that by value or by units?", "What caused the biggest
  variances?", "What did you personally do to improve or maintain inventory accuracy?" → all `PACK_EXACT/Q50`;
  chain Q50 parent → F01/F02/F03 → `PACK_FOLLOWUP/Q50.F01–F03`.
- Source note: "rolling", "by value" and "dual approval" come from the resume; the Matrix fact says
  "approximately 96% inventory-value accuracy … through structured stocktake, reconciliation and transaction-level
  variance investigation", and the boundary "Finance owned official financial ledger entries; Fred owned physical and
  transactional inventory control".

### 11.4 Earlier-career resume probes

Kept out of the high-priority Q section: both are Broad blocks, which are only searched after `Questions` miss
(so they cannot displace Prysmian role questions).

- **B27** (UFIDA/Yonyou): Test Automation Manager, Beijing; managed a 3-person team; C#/NUnit functional
  test-automation framework for commercial ERP modules; LoadRunner performance/load scripts; earlier testing
  background, not recent commercial software-engineering ownership. F01–F03 = C#/NUnit, LoadRunner, team size.
  Re-test: all four suggested probes → `PACK_EXACT/B27`; follow-ups → `PACK_FOLLOWUP/B27.F0x`.
- **B28** (ERP training/SOPs): TSM→IFS (sole Supply Chain UAT rep, warehouse user training) and IFS→Pronto+Salesforce
  (SOP/work-instruction preparation, Supply Chain user training). **No headcounts:** the Matrix has none (the resume
  says ~10 SOPs, ~8 Supply Chain users, ~5 interstate warehouse users). Per "current VERIFIED Matrix values only",
  the answer points to the resume for approximate numbers instead of quoting one. Fred may prefer to confirm the
  resume figures and add them to the Matrix, then update B28.
  Re-test: both suggested probes → `PACK_EXACT/B28`.

### 11.5 Retrieval manifest arithmetic

See §6: row #9 replaced with "If productivity dropped, what would you check first?" → `PACK_EXACT/Q28` (exact).
Cold hits 67/69; #20 and #42 resolve via continuity → 69/69 correct resolution; continuity 9/9.

### 11.6 Stale inventory-tag audit (against current VERIFIED Matrix / knowledge.json)

| Tag | Result |
|---|---|
| Q16 manual-duration estimate | **Contradiction fixed** (one week → about three days) |
| Q40 staff count | **Contradiction fixed** (2 permanent + 1 temporary → two warehouse staff) — see 11.2 caveat |
| Q34 predictive/network wording | No contradiction ("No verified production ML/statistical model" is an absence-of-evidence statement; Matrix has no explicit boundary). Reworded: network phrasing/evidence moved to Q47, tag now names only the predictive model |
| Q07 forecast-review ownership | Consistent: "monthly cross-functional review with Head of Sales and National Service Manager"; `planning.forecast-core` boundaries (no chairing, Head of Sales confirmed revised demand, no MAPE/WAPE/Bias label, no S&OP) all respected. Q07 answer gained one sentence: percentage tracking, not a formal named method |
| Q39 procurement authority | Consistent with `procurement.core`: ~AUD 8m, ~10 overseas + ~30 NSW POs/month, review/approval of ~80 state POs, PO authority ≤ AUD 10,000, no tender/contract-award authority |
| Also spot-checked: Q01, Q10, Q18, Q31 | Consistent |

Scope note: the five named tags plus four spot-checks were audited, not all 75 tags.

### 11.7 Side-effect fixes found by re-running the full phrasing regression

Every phrasing and follow-up of the *previous* pack was re-run against the new pack (394 vs 514 rows). Changes
intentionally made or found:

- `Q30` short literal "What data would you ask the carrier for?" had been giving a one-word-topic hit for B09's
  "What would you like to ask us?" (Q30 0.82, so an *interviewer's closing question* would have got a transport
  answer). Fixed with a longer Q30 literal; both now resolve correctly (B09 exact; Q30 phrase 0.90).
- Concept blocks placed under `Questions` shadow Broad experience blocks (Q is searched first): the first attempt
  hijacked B08 (Lean/Six Sigma certification) and B16. Resolved by putting the Lean concept block in Broad (**B29**) and
  dissolving `B16` into `Q34`/`Q45`. Final regression: **0 previously-working phrasings changed owner** except the
  intentional moves (network phrasings Q34→Q47; B16 phrasings → Q34/Q45; "Have you used predictive analytics?"
  Q08→Q45).
- 9 phrasings are still shadowed by a `Questions` block exactly as before this pass (pre-existing, not introduced here):
  Q03/Q17 "…turn analysis into action?" (miss), B10 ×2 (→Q05/Q02), B15 (→Q13), B19/B20/B21/B22 (→Q43/Q16/Q25/Q15 — all
  same-topic, acceptable). Listed as P2.

## §12 — JD Concept-Knowledge Coverage

Design rule used: the answer model only sees the selected block's prepared answer (plus boundaries) and is told to
answer the exact turn, so each concept block carries the *whole* professional-knowledge spine, then a
**last-paragraph truth bridge** naming Fred's verified adjacent work and the boundary. Concept answers are general
professional knowledge, **not** new personal evidence; nothing was added to the VERIFIED Matrix.

Structural finding: the retriever cannot separate "What is X?" from "Have you done X?" when both reduce to the same
content stems, so for a topic where they collide the concept block owns both forms and its final paragraph is the
honest experience statement (Q45 predictive analytics; Q47 network optimisation). Where a distinct "done/worked"
stem exists, experience and concept are separate exact literals (Q34 vs Q45 "Have you done predictive modelling?").

| Concept | Owner Q/B | Experience phrasing covered? | Knowledge/approach phrasing covered? | General knowledge included? | Fred verified bridge | Truth boundary | Retrieval result |
|---|---|---|---|---|---|---|---|
| Excel advanced modelling | Q35 (experience), **Q44** (concept) | Yes — "How advanced is your Excel?", "Have you built advanced Excel models?", "What experience do you have with Excel modelling?", "Tell me about a complex Excel model you built" → Q35 | Yes — 10 literals incl. "What does advanced modelling in Excel mean to you?", "How would you build an advanced Excel model for supply chain?", "How would you test an Excel model before management relied on it?" → Q44 | Input/assumptions/calculation/output layers; supply-chain inputs; scenario changes without rewriting formulas; exception flags; reconciliation; documented assumptions; input checks; testing | Rolling 12-month FG model (60+ SKUs); 12-week projection; XLOOKUP, SUMIFS/COUNTIFS, PivotTables, Power Query | No VBA/macro/Solver/Power Pivot claim | Q44 exact (smoke #9, #10, #12); Q35 exact ×3 |
| Predictive modelling | Q34 (experience-first), **Q45** (concept; also owns "What experience do you have with predictive modelling?" and "Have you used predictive analytics?") | Yes — "Have you done predictive modelling?", "Have you built predictive models before?", "How strong is your statistical modelling experience?" → Q34; the two same-stem forms → Q45 whose last paragraph is the honest statement | Yes — what/why/data/good-model/forecasting-vs-predictive-vs-what-if/approaches → Q45 (+F01 validation, F02 data) | Definition; use cases; 9-step-style workflow; time-series/regression/tree-based (GENERAL); holdout, baseline, error (MAE/MAPE/WAPE), bias (GENERAL) | 12-month/12-week models, actual-vs-forecast review, what-if reasoning, Python decision support | No deployed ML/predictive project; no MAPE/WAPE/Bias claim for Fred's own tracking (stated in the answer); no categorical negative history | #13–#17 → Q45 exact; #29 → Q34 exact |
| What-if / scenario / sensitivity | **Q46**; Q33 (20% demand), Q08 (approach) | Yes — "Have you used what-if analysis?" → Q46 (topic); Q08 answer rewritten approach-first | Yes — 7 literals + "How would you model a 20% demand increase?" → Q33 | Baseline → assumptions → change drivers → impact on inventory/capacity/cost/service/risk → consistent comparison → sensitivity → recommendation + trade-offs | Planning model where demand/lead time/stock/supply timing can be varied | No formal capacity/network project claimed | #18 → Q46 exact |
| Network optimisation / warehouse location / inventory placement | **Q47** (merged concept + experience boundary), Q09, Q32 | Yes — "Have you worked on network optimisation?", "Tell me about the network optimisation project you led / you've worked on", "Have you done warehouse-location modelling?" → Q47 (last paragraph = practical-not-formal) | Yes — "What is network optimisation?", "How would you compare/assess two warehouse locations?", "What data would you need for network design?", "How do service and cost trade off…" → Q47 (+F01 placement after redesign) | Inputs (demand geography, volumes, mix, sites, capacity, lanes/rates, service targets, inventory, handling/facility cost, growth); outputs/trade-offs; baseline → alternatives → consistent demand → total cost + service + capacity → sensitivity | Five-state coordination; 5–10 transfers/month | No Fred-led formal optimisation project (explicit in answer) | #19, #20 → Q47 exact; #30 → Q47 exact |
| Savings pipeline / realised savings | Q26 (owner); Q12 (delivered example) | Yes — Q12 phrasings; Q26 example (paper-cup) | Yes — "What is a savings pipeline?", "How do you know a saving is realised?", quantify, Finance validation, normalise for volume, identified/validated/realised | opportunity → baseline → benefit → owner/action → validation → implementation → realised → monitor; identified=potential / validated=agreed baseline / implemented=done / realised=actual benefit | Paper-cup 34→29, ~15%, ~AUD 36k, per-carton volume basis | No P&L-ownership claim (Q26.F02) | #1, #21, #22 → Q26 exact |
| Warehouse productivity | Q28 | Yes — hands-on + Warehouse Manager bridge in Q28 | Yes — measure/denominator/why units-per-hour misleads/mix/what to check first | Lines/units/pallets/tonnes per labour hour; dock-to-stock, cycle times; accuracy/rework; segment or normalise by mix | Warehouse Manager; hands-on WMS execution | No claim of owning a productivity KPI programme | #2, #23, #9 → Q28 exact |
| Transport cost / route economics | Q30; Q13 (experience) | Yes — Q13.F02 "Have you calculated transport cost per km?" | Yes — formula; why cost/km rises with flat spend; expensive-lane breakdown; carrier data list | Distance, weight/volume, drops, frequency, utilisation, rate structure, fuel/accessorials, mode, failed/redelivered, lane mix | Freight invoice review; air freight 10+→2–3 (team outcome) | Not a formal recurring cost-per-km KPI (Q13.F02) | #3, #11–#14 → Q30 |
| DIO / service level / inventory trade-off | **Q48** (concept), Q32 (high-DIO-poor-service), B17 (experience) | Yes — B17 "Have you owned DIO as a KPI?"; Q06.F02 | Yes — "What is DIO?", "How is DIO useful/calculated?", "How do inventory and service trade off?" → Q48; "How can inventory be high while service is poor?" → Q32 | Definition; wrong SKU/location/ageing/fast-vs-slow/inbound timing; DIO can fall while service worsens; segment analysis | Usage/ageing/stock-coverage analysis, ~AUD 3m NSW inventory | No formal DIO KPI ownership | #24 → Q48; #4, #25 → Q32 exact |
| Large dataset / data quality | Q22 (owner), Q23, B10 | Yes — "What is the largest dataset you've worked with?" is Q22's title | Yes — "How would you approach a large operational dataset?", granularity, duplicates/missing, join validation (row counts), reconciliation | question → grain → source ownership/key fields → cleansing → join validation → reconciliation → exception checks → interpretation | Pronto Xi multi-table SQL/ODBC extracts; migration reconciliation | No DBA/data-engineering claim (B10) | #26 → Q22 exact |
| 3PL performance | Q31; Q13.F01 | Yes — Q31.F01 "Have you personally managed a 3PL contract?" | Yes — KPI list, challenge with data, validate provider data | On-time dispatch/delivery, order accuracy, damage/claims, cost per shipment/route/unit, dock turnaround, exception/redelivery, SLA compliance | Freight-provider invoice/performance review | No formal 3PL contract ownership; does not imply Fred owned every KPI | #27 → Q31 exact |
| Lean / Six Sigma / CI | **B29** (concept, Broad/Approach), B08 (certification/experience) | Yes — "Are you Lean/Six Sigma certified?", "Have you worked with Lean or Six Sigma methods?" → B08 | Yes — What is Lean/Six Sigma, difference, DMAIC, root-cause tools → B29 | Lean = waste/flow/value; Six Sigma = variation/defects with data; DMAIC; 5 Whys, process mapping, Pareto, fishbone (GENERAL) | Practical root-cause work (serial truncation, negative stock), standardise-after-fix | No certification or named-methodology claim (stated in answer) | #28 → B29; B08 phrasings unchanged (exact 1.00) |

### 12.1 Exact §8.13 retrieval validation (final pack)

| # | Question | Decision | Item | Score | Signal |
|---|---|---|---|---|---|
| 1 | What does advanced modelling in Excel mean to you? | PACK_EXACT | Q44 | 1.00 | weighted |
| 2 | How would you build an advanced Excel model for supply chain? | PACK_EXACT | Q44 | 1.00 | exact |
| 3 | What is predictive modelling? | PACK_EXACT | Q45 | 1.00 | exact |
| 4 | How would predictive modelling be used in supply chain? | PACK_EXACT | Q45 | 1.00 | weighted |
| 5 | What data would you need for a predictive model? | PACK_EXACT | Q45 | 1.00 | exact |
| 6 | How would you know whether a predictive model is good? | PACK_EXACT | Q45 | 1.00 | exact |
| 7 | What's the difference between forecasting and predictive modelling? | PACK_EXACT | Q45 | 1.00 | exact |
| 8 | What is what-if analysis? | PACK_EXACT | Q46 | 1.00 | exact |
| 9 | What is network optimisation? | PACK_EXACT | Q47 | 1.00 | exact |
| 10 | How would you assess two warehouse locations? | PACK_EXACT | Q47 | 1.00 | exact |
| 11 | What is a savings pipeline? | PACK_EXACT | Q26 | 1.00 | exact |
| 12 | How would you measure warehouse productivity? | PACK_EXACT | Q28 | 1.00 | exact |
| 13 | What is DIO? | PACK_EXACT | Q48 | 1.00 | exact |
| 14 | How can inventory be high while service is poor? | PACK_EXACT | Q32 | 1.00 | exact |
| 15 | How would you approach a large operational dataset? | PACK_EXACT | Q22 | 1.00 | exact |
| 16 | Which KPIs would you use to manage a 3PL? | PACK_EXACT | Q31 | 1.00 | exact |
| 17 | What is Lean and how is it different from Six Sigma? | PACK_EXACT | B29 | 1.00 | weighted |

17/17 resolve to the intended prepared family. Retrieval only — the spoken quality of these answers through the live
overlay is **not** verified (see §13).

### 12.2 Answer-length audit for pass-7 changes

Word counts of the prepared answer (the model shortens to what was asked; concept blocks are deliberately
multi-part because a cold hit carries only the parent answer).

| Block | Before | After | Note |
|---|---|---|---|
| Q07 | 110 | 127 | + "percentage tracking, not MAPE/WAPE" boundary sentence |
| Q08 | 149 | 120 | rewritten approach-first, no gap-first opening |
| Q16 | 120 | 126 | three-days fix |
| Q22 | 126 | 143 | + key fields / join validation |
| Q26 | 150 | 141 | rewritten with identified/validated/implemented/realised |
| Q28 | 136 | 139 | + measures list |
| Q30 | 136 | 145 | + cost/km definition; carrier data |
| Q31 | 129 | 143 | + full KPI list |
| Q34 | 115 | 82 | de-duplicated defensive lines |
| Q40 | 124 | 134 | + 30+ orders/day |
| Q44 / Q45 / Q46 / Q47 / Q48 | new | 152 / 161 / 153 / 144 / 144 | concept blocks — over the 130 approach budget by design; P2 if spoken in full |
| Q50 / B27 / B28 / B29 | new | 105 / 78 / 93 / 122 | within budget |

## §13 — live-overlay status (pass 7)

```text
PACK DATA / RETRIEVAL: FINAL / COVERAGE-COMPLETE (pass 7)
INSTALLED APP:         LOADED / READY (fresh process loaded the pack UUID; corrected pack written and relaunched)
LIVE OVERLAY SMOKE:    EXECUTED 2026-09-24 via scripted production path — PASS WITH MANUAL CAUTIONS (see docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md)
```

Activation evidence: the corrected pack was written with the production `InterviewPackPersistence`; the
production `load()` returned `packs: 5`, active `B06EFB8D-ACAF-415B-8C78-39237D12EF05`, no warnings, active
Q/B/follow-ups **47 / 28 / 97**, `importWarnings: []`; the installed app was quit and relaunched (no rebuild) and its
own log shows `PACK loaded count=5 active=B06EFB8D-…` on the fresh process. The Active Interview *UI* was not
inspected at that time (screen locked); it was inspected in the later live run: Ready, 47 / 28 / 97.

## Pack structure (final)

- `## Questions`: 47 families (Q01–Q43 minus the historical Q27/Q41 gaps, plus Q44–Q48 and Q50)
- `## Broad Questions`: 28 families (B16 dissolved; B27–B29 added)
- Follow-ups: 97
- Parser result: **0 errors, 0 warnings** (real `InterviewPackParser`)
- Active pack UUID: `B06EFB8D-ACAF-415B-8C78-39237D12EF05`
- Source SHA-256 / `sourceFingerprint`: `d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9`
- Full per-block inventory (regenerated from the real parser):
  [docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md](PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md)

## Remaining P0/P1

- **P0:** none found. **P1 (pack):** none open.
- **Needs Fred's decision (truth vs resume — not a pack bug):** (a) BOM manual estimate: pack says three days
  (VERIFIED Matrix); submitted resume and `matrix.json` say "a week". (b) Phonix: pack says two staff (resume);
  VERIFIED `knowledge.json`, `matrix.json` and `Matrix.md:209` say a third temporary/casual worker. Reconcile the
  Matrix/resume so the non-pack fallback path cannot contradict the pack.

## Remaining P2 / manual-prep items

- **Live overlay smoke run (45 questions, 6 chains, 3×2 timing tests)** — 0 P0 / 0 P1; open P2s from the live run:
  (a) US-spelling gap ('modeling'/'realized' → PACK_MISS: T9, T13, T22, chain-6 follow-up); (b) 'Phonix' heard as
  'Phonics' → no route, fallback denies a verified headcount; (c) 'AUD 36,000' heard as 'thirty six thousand
  Australian dollars' → chain 1 parent/follow-up miss; (d) Option+Space pressed ~0.3 s after speech gives no answer or
  a one-question-behind answer. Overlay rendering was not visually inspected (overlay is invisible to capture);
  suggestion text was read from the app's session record. Details: docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md.
- Concept answers 144–161 words: deliberate; spoken in full they exceed a comfortable 30-second answer.
- B28 has no headcounts (resume: ~10 SOPs, ~8 + ~5 users trained) — confirm and add to Matrix if Fred wants numbers spoken.
- "30+ outbound orders per day" exists only in the resume, not the Matrix.
- 9 pre-existing Broad phrasings shadowed by a `Questions` block (see 11.7).
- Cold "How did AUD 34 become AUD 29 per carton?" and "Which KPIs are leading … lagging?" resolve only after their parent.
- Manual-prep, open: exact salary number (deliberately not answered), start-date wording beyond B05, Liverpool commute detail.

## Verdict

```text
PACK DATA / RETRIEVAL: FINAL / COVERAGE-COMPLETE
INSTALLED APP: LOADED / READY
LIVE OVERLAY SMOKE: EXECUTED — PASS WITH MANUAL CAUTIONS (overlay rendering itself still to be eyeballed)
```

Pass 7 changed only the Interview Pack Markdown (iCloud `JOBS/`) and its installed copy, plus repository docs.
No Swift/runtime/build/signing/Keychain file was changed; no rebuild, re-sign or reinstall.

---

# Independent Review Closure — 2026-09-24

Pack-data-only closure after the installed-app live smoke (evidence:
`docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md`, section "Independent Review Closure — 2026-09-24"). No
Swift/runtime/retrieval/audio/VAD/Keychain/signing/build change.

## Original severity accounting (corrected)

The original run's P1 = 0 was wrong. Two false denials of VERIFIED facts after retrieval misses are **P1**:
(1) Phonix headcount (`Phonix`→`Phonics` → PACK_MISS → "no verified headcount"; verified: two warehouse staff);
(2) AUD 36,000 paper-cup saving (`AUD 36,000` → `thirty six thousand Australian dollars` → PACK_MISS → "no verified example").

## Closure result

| Item | Result |
|---|---|
| Pack fingerprint | `d32aa948…24a4a9` → `b96cec3e251c025a4ecc7572ddc454941ca8692776469cc8a325e58786fb8efe`; 47 / 28 / 97; parser 0 diagnostics; installed app relaunched, Ready 47 / 28 / 97, active `B06EFB8D-ACAF-415B-8C78-39237D12EF05` |
| US spelling (Q44/Q45/Q47/Q26 + Q34/Q28/Q35/Q13) | live: R1–R7 all PACK routes (Q44, Q45, Q45.F02, Q26, Q47, Q34, Q47); systematic US-twin sweep of the whole pack: 40 twins, 4 differed, 3 fixed, 1 not fixable (L1) |
| Phonics alias (Q40) | live R8/R9 → Q40, "I directly managed two warehouse staff" |
| Currency forms (Q12 / Q12.F03) | live R10/R11 → Q12 / Q12.F03; chain A PASS (sign-off invents no actor) |
| Q34 / Q47 (+ Q09, Q33, B02, B12) truth wording | unsupported implied negatives removed; live Q34/Q47 answers re-read: no `rather than a deployed model` / `formal optimisation project` wording |
| Chains A (paper cup), B (savings realised) | both PASS live |
| Timing | 0.8 s: 0/3 committed; 1.2 / 1.8 / 2.5 s: 9/9; transcript commits ≈ +1.2–1.5 s after speech end. Rule: press ⌥Space when the completed Them transcript appears |
| Remaining P0 / P1 | none |
| Remaining P2 / P3 | L1 bare `What is advanced modeling in Excel?` unroutable (Q35/Q44 tie); L2 proper-noun mishear (`Kalligan`); L3 Q45.F02 route under US spelling; L4 early-hotkey manual discipline; L5 short Q40 headcount answers; L6 Matrix still mentions a third Phonix worker / BOM "a week" (fallback-path risk) |

### JD Concept-Knowledge Coverage — addendum

Live results for the concept questions after closure (US transcript forms, real retriever route → live answer):
Excel advanced modelling → Q44 (R1, and T10/T12 earlier); predictive modelling → Q45 (R2, R3), experience form → Q34 (R6, truth-safe);
network optimisation → Q47 (R5, R7; no invented project); savings pipeline / realised → Q26 + Q26.F02 (R4, chain B).
Concept forms answer with usable knowledge; experience forms lead with the verified adjacent experience only.

## Verdict

```text
PACK DATA / RETRIEVAL: FINAL for the targeted live variants (limitations L1-L3)
INSTALLED APP:         LOADED / READY
LIVE OVERLAY SMOKE:    targeted retest 14/14 PASS, chains A/B PASS, timing characterised
READY WITH SPECIFIC MANUAL CAUTIONS
```


---

# Final Truth-Store Closure — 2026-09-24

Full evidence: `docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md` § "Final Truth-Store Closure — 2026-09-24". Data-only; no Swift/runtime/build/signing/Keychain change.

| Item | Result |
|---|---|
| Pre-edit local Matrix conflicts | `3FA98CE3…` (Phonix: "two permanent … and one temporary worker"), `AB2ED888…` ("full week"), `97A2883E…` ("one week") |
| Corrections (production MatrixStore generate) | Phonix = "two warehouse staff"; BOM = "three days"; matrix.json (228 facts) and knowledge.json (28 items) consistent, 0 conflicting tokens, KnowledgeStore hot-reloaded |
| Repo baseline | `Matrix.md` Story 2 + `knowledge.json` `warehouse.resource-allocation`: third casual worker removed (BOM already 'three days'); validated with production KnowledgeStore/MatrixCompiler |
| Q20 aliases | `Kalligan` ×2 and `Why did your role at Culligan end?` → Q20; 552-probe regression 0 owner changes; new fingerprint `4f89f08df25649042c0da2c87d57e3fce19ffdc8e6dcfaa8081bfb4c2651877c`, 47 / 28 / 97, Ready |
| Fallback proof | Production Retriever + PromptBuilder: outgoing prompt had `temporary/permanent` and `one/full week` before; none after; live fallback answers: two warehouse staff ×2, roughly three days |
| Live regression | 7/8 PASS; L5 ("your role at Culligan end") mis-transcribed twice ("roll a callaghan / Caligan") → weak fallback wording (P2) |
| Timing rule | press ⌥Space when the completed Them transcript appears; if nothing, press again; not at the last word |
| Verdict | **READY WITH SPECIFIC MANUAL CAUTIONS** |
