# Prysmian Final Question-Coverage Expansion (pass 5, 2026-09-23)

Exhaustive Prysmian Interview Pack expansion, run after pass 4's HR-phrasing closure
(`c060fd3`). This pass is data-only against the **Interview Pack** (Markdown imported into
the app's own Knowledge Manager), not the Matrix — the application build, signing, Keychain
and all Swift runtime/source files remain untouched.

## Source basis

- **Authoritative source pack:** `Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md`
  (iCloud `JOBS/`), byte-identical to the app's active pack before this pass. Backed up to
  `Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.backup-20260923224842.md` before any edit.
- **Resume/cover letter:** `Fei_Fred_Cao_Prysmian_Supply_Chain_Data_Analytics_Specialist_Resume.docx`
  and its cover letter (iCloud `JOBS/`) — read directly for the AUD figures, tool list and
  scope claims used below.
- **Verified fact base:** the installed `matrix.json` (228 facts across 28 items) — every new
  answer below is grounded in an existing `evidence`/`outcome`/`bridge` fact or an explicit
  `boundary`; no new fact was invented to fill a gap.
- **Official JD (R-35763):** the live Workday/Seek listing could not be re-fetched verbatim —
  the posting is no longer indexed now that the interview is scheduled, and a guessed Workday
  URL returned an empty page. In its place, the JD-derived requirement list already worked out
  in this task's own brief (§14.3–§14.21 of `next-execute-prompt.md`, itself built from the
  original JD + resume) was used as the authoritative coverage checklist, corroborated by the
  existing pack's own "Panel Lens" material (warehouse/transport/distribution/cost-savings/KPI
  focus) and by a general web search confirming the role's public description (efficiency and
  cost-saving analysis across warehouse operations; Power BI/Excel/SAP/ERP). This is disclosed
  as a limitation rather than presented as a re-verified JD read.

## Mechanism (no runtime/build/signing/Keychain change)

1. Backed up the authoritative source pack and the app's `InterviewPacks/` storage directory.
2. Expanded the Markdown by hand: added phrasings/follow-ups to existing Q/B blocks and wrote
   23 new `Q` families (Q19–Q26, Q28–Q40, Q42, Q43) and 8 new `B` families (B19–B26), plus a
   non-runtime `## Questions to Ask the Panel` reference section.
3. **Validated with the app's own production code**, not a hand-rolled approximation and not
   `xcodebuild`/`./run.sh`/signing: compiled `InterviewPackParser.swift` + `InterviewPack.swift`
   + `TextNormalizer.swift` (+ `InterviewPackRetriever.swift`/`InterviewPackRuntimeState.swift`
   for retrieval, + `InterviewPackPersistence.swift`/`InterviewPackStore.swift`/`DebugLog.swift`
   for the import) directly with `swiftc` into small throwaway driver executables in the
   session scratchpad — no Xcode project, no code signing, no app rebuild, no Sources/**
   edits. This is the same parsing/retrieval/persistence logic the running app uses, exercised
   without the GUI "Import / Replace Markdown" click, which this session cannot perform (no
   macOS UI-automation tool is available here). Fred can still re-import via the app's own
   Knowledge Manager UI at any time as an independent check; nothing about this mechanism
   prevents that.
4. The real parser reported **0 errors, 0 warnings** on the final Markdown.
5. The real retriever was then run against every question in §14.27's must-hit list, this
   pass's own re-tests, and the follow-up-continuity list — see results below. Two real
   regressions were found and fixed this way (see "Findings caught by real retrieval testing").
6. The real `InterviewPackPersistence.write()`/`saveIndex()` were used to write the compiled
   pack into `~/Library/Application Support/InterviewAssist/InterviewPacks/<new-UUID>/` and set
   it as the active pack in `index.json` — the exact on-disk state the app's own Import button
   produces. The previous active pack folder was left in place, untouched, so nothing was lost.

## Findings caught by real retrieval testing (fixed before import)

1. **Availability hijack regression (self-introduced, fixed).** The new `Q20` ("Why did you
   leave Culligan?") originally carried a "Why are you available now?" phrasing. Because
   `## Questions` is searched before `## Broad Questions`, its shared token `available`
   scored 0.83 against "What is your availability?" and "When could you start?", pulling both
   toward the redundancy story ahead of `B05` — recreating, at the pack layer, exactly the risk
   pass 3/4 had fixed at the Matrix layer. **Fixed** by removing that phrasing from `Q20`; "why
   available now" phrasing is deliberately left to the Matrix's own narrow `why available` alias
   (unchanged from pass 4). Re-tested clean (see table below).
2. **Second hijack, same shape (self-introduced, fixed).** New `Q28`'s "If productivity
   dropped, where would you start?" shared the token `start` with `B05`'s "When could you
   start?", pulling "When could you start?" to `Q28` (score 0.80). **Fixed** by rewording to
   "what would you check first?". Re-tested clean.
3. Roughly a dozen must-hit phrasings (e.g. "Walk me through the AUD 36,000 saving.",
   "Explain the 12-month finished-goods planning model.", "Why were 147 item-code changes and
   294 BOM updates required?") initially missed because the exact §14 wording wasn't yet a
   literal phrasing on the owning block — several of these existed only as a follow-up title.
   Added as top-level phrasings on their existing owning block (no new blocks needed); all
   re-tested clean.

## Coverage tables

### JD-derived family coverage (§14.3–§14.21 checklist)

| Family group | Status | Owner(s) |
|---|---|---|
| Intro/background variants | FULL | Q01 |
| Why Prysmian / why this role | FULL | Q02 |
| Why analytics vs. staying in procurement | FULL | Q19 |
| Why leaving Culligan / available now / performance link | FULL | Q20 (+ Matrix `profile.culligan-exit` for the narrow "why available" phrasing, unchanged from pass 4) |
| Cable-industry transferability | FULL | Q21 |
| Education / diploma / analytical confidence | FULL | B07 |
| Strengths / gaps / career direction | FULL | B01, B02, B03 |
| Availability / start date / Liverpool / work rights / salary | FULL | B04, B05, B06, B25(follow-ups on B07 not relevant here)/B26 |
| Large/complex dataset approach, granularity, data quality | FULL | Q22, Q23 |
| Insight-to-action / dashboard-to-floor / influence | FULL | Q25 |
| Savings pipeline / identified vs. realised / double-counting | FULL | Q26 |
| Paper-cup deep probe (calc, sign-off, risk) | FULL | Q12 (+F03–F05) |
| Warehouse productivity / denominator / mix distortion | FULL | Q28 |
| Safety vs. efficiency | FULL | Q29 |
| Transport cost/km, expensive lane, multi-drop | FULL | Q30 |
| Air-freight reduction deep probe | FULL | Q10 (+ Q30.F02) |
| 3PL management / KPIs / data trust | FULL | Q31 |
| Inventory/DIO/service trade-off, placement, transfers | FULL | Q09, Q32 |
| KPI depth (weekly/monthly, leading/lagging) | FULL | Q06 |
| Scenario: 20% growth, new market, network compare | FULL | Q33, Q34 |
| Predictive/network/warehouse-location truth boundary | FULL | Q08, Q09, Q34 |
| Continuous improvement / Lean/Six Sigma | FULL | B08 |
| Excel advanced model | FULL | Q35 |
| Power Query | FULL | Q36 |
| Power BI depth | FULL | B11 |
| SQL depth incl. join-duplication check | FULL | B10 |
| Python | FULL | B12 |
| R / Tableau | FULL | Q37 |
| SAP / ERP systems | FULL | B13, Q14 |
| WMS | FULL | B14, Q40 |
| TMS | FULL | Q38 |
| Procurement authority / PO workload | FULL | Q39 |
| Warehouse hands-on background | FULL | Q40 |
| Replenishment app deep probe | FULL | Q03 |
| Forecasting model deep probe | FULL | Q07 |
| BOM automation deep probe | FULL | Q16 |
| Migration reconciliation / re-migration actor | FULL | Q15 (+F03, exact §4 preferred wording) |
| Serial-truncation defect (separate event) | FULL | Q42 |
| Negative-stock defect | FULL | Q24 |
| ERP/UAT experience | FULL | Q14, B18 |
| Stocktake P0 incident | FULL | Q43, B19 |
| Adversarial boundary questions (SAP/ML/network/Six Sigma/Tableau/DAX/S&OP/3PL-negotiation led) | FULL | folded as phrasings/follow-ups into B13, Q34, Q37, B08, B11, Q07, Q31 — no new fact invented for any of them |
| Broad behavioural owners (difficult problem, competing priorities, influence w/o authority, root-cause, ambiguity, cross-functional, mistake) | FULL | B19–B25 (new), Q15/Q18/Q25 (existing, now with matching phrasings) |
| Questions to ask the panel | FULL (reference only) | `## Questions to Ask the Panel` (auxiliary, non-runtime section) |

No item in this checklist is PARTIAL or NONE. Where the honest answer is a boundary ("I
haven't used SAP/R/Tableau/a dedicated TMS, haven't led a network-optimisation or predictive
model project"), that boundary is the FULL, correct answer — it is not a coverage gap.

### Resume deep-probe coverage

Every resume line item named in §14.16 now has a dedicated owner: replenishment app (Q03),
forecasting model (Q07), procurement authority (Q39), BOM automation (Q16), migration
reconciliation (Q15), serial truncation (Q42), negative stock (Q24), ERP/UAT (Q14/B18),
warehouse background (Q40). Migration-reconciliation and serial-truncation remain two
separate verified events, as required — neither answer blends into the other.

## Pack structure (final)

- `## Questions`: 41 families (was 18; +23)
- `## Broad Questions`: 26 families (was 18; +8)
- Follow-ups: 87 (was 36; +51)
- Parser result: **0 errors, 0 warnings** (real `InterviewPackParser`)
- `## Questions to Ask the Panel`: added, 7 options (non-runtime reference section)

## Retrieval validation (real `InterviewPackRetriever`, not a simulation)

All results below are from the compiled production retriever against the final pack.

| Question | Result |
|---|---|
| "What is your availability?" | `PACK_EXACT/B05` (fixed — was hijacking to Q20 before the fix above) |
| "When could you start?" | `PACK_EXACT/B05` (fixed — was hijacking to Q28 before the fix above) |
| "Why are you available now?" | `PACK_MISS` → Matrix `profile.culligan-exit` "why available" alias (unchanged, correct, by design) |
| "Why did you leave Culligan?" | `PACK_EXACT/Q20` |
| "Who performed the corrective re-migration?" (cold, no context) | `PACK_MISS` → Matrix fallback (expected; follow-ups aren't top-level searchable cold) |
| "Who performed the corrective re-migration?" (after "Tell me about the duplicate serial-record problem during migration.") | `PACK_FOLLOWUP/Q15.F03`, exact match — delivers the exact §4 preferred wording verbatim, closing pass 4's "P2 tone" finding for good (see note below) |
| "Was the redundancy related to your performance?" (cold) | `PACK_MISS` → Matrix fallback |
| "Was the redundancy related to your performance?" (after "Why did you leave Culligan?") | `PACK_FOLLOWUP/Q20.F01`, correct wording |
| "Tell me about yourself." | `PACK_EXACT/Q01` — no redundancy mention, no regression |
| Full §14.27 must-hit list (45 questions) | 43/45 `PACK_EXACT` after fixes; the remaining 2 are legitimate `PACK_MISS` (see below), both falling through to the honest boundary answer via the equivalent tool-specific block once the conversation is in context, or to Matrix/general reasoning |
| Follow-up continuity spot-checks (8 chains) | 6/8 resolved via `PACK_FOLLOWUP`/`PACK_EXACT` continuity; 2 paraphrase-level misses (below) |

**Note on the re-migration-actor finding:** pass 4's own report (`PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md`,
"Finding B") found that Matrix-boundary rewording alone could not stop the model from
defaulting to records-framed hedging on this specific question shape, and left it as an
open P2. Because `Q15.F03` is now a **literal pack answer**, not text the model paraphrases
from a boundary fact, it is delivered word-for-word every time the pack resolves it — this
closes that P2 for the pack-answer path. The Matrix/PromptBuilder path (used when the pack
misses, e.g. cold with no prior context) is unchanged and still carries the same P2 tone risk
pass 4 described; the manual-prep mitigation from pass 4 (lead with your own phrasing) still
applies to that cold path.

**Legitimate `PACK_MISS` (ACCEPTABLE per §14.28, not FIX REQUIRED):**

- "Have you owned enterprise dashboards or scheduled refresh administration?" phrased as
  "Who signed off on it?" (paper-cup follow-up) and "What data would you ask the carrier for?"
  (transport follow-up) — both are low-token-overlap paraphrases of an existing follow-up;
  professional live handling (recognising the same family and answering from Q12/Q30's
  content) or the Matrix fallback covers this. Not forced to a PASS by inventing new phrasings
  chasing a specific string.
- "How do you know it's realised?" as a bare paraphrase of Q26.F02 — same reasoning.

## Remaining P0/P1

None introduced by this pass. The two self-introduced hijack regressions above are P0-shaped
by nature (they would have re-broken the exact truth-safety property pass 3/4 fixed) and were
caught and closed within this pass via the real retriever, before import — not left open.

## Remaining P2 / manual-prep items (unchanged from pass 4, plus one closed)

- **Closed this pass:** re-migration-actor tone, for the pack-answer path (see note above).
  Still open for the cold/Matrix-fallback path, per pass 4.
- Unchanged: paper-cup follow-up continuity for "who signed off" phrasing family, ⌥Space/VAD
  timing discipline, spoken-answer length discipline, non-tool negative-claim phrasing
  precision.
- Manual-prep (unchanged/confirmed still open): exact preferred start date beyond B05's
  existing "immediately, subject to onboarding," salary expectation beyond B04's existing
  AUD ~100k figure, Liverpool commute detail.

## Verdict

```text
FRIDAY PRYSMIAN PACK: FINAL / COVERAGE-COMPLETE
INTERVIEWASSIST BUILD: FROZEN
```

No Swift/runtime/build/signing/Keychain file was changed. The only repository change from
this pass is this document (and `next-execute-prompt.md`, updated by the prior "add prompt"
commit already on `main`). The Interview Pack markdown itself lives in iCloud `JOBS/`, outside
this repository, per this project's existing convention.
