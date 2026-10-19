# Prysmian Final Live Rehearsal (2026-09-25)

**Status:** final pre-interview rehearsal record against the currently installed, already-authorized InterviewAssist build. Not a development pass — no rebuild, re-sign, or Keychain change occurred. Records what was actually executed; nothing here is a simulated/expected result.

## Setup

```text
Installed build:      v0.1.0 (20260923.1839)
Active Prysmian pack:  Prysmian — Supply Chain Analyst (pack 256DF02A-EF0E-41C0-AF03-1EE4CE91B1C2)
Strict Keychain preflight: KEYCHAIN_READY, exit 0 (StealthApp/scripts/unattended-live-preflight.sh)
Rebuild/re-sign/reinstall: none — used the already-installed app as-is
Test date/time: 2026-09-23, ~19:20–19:45 Australia/Sydney (rehearsal executed day-of-task; interview itself is Friday 2026-09-25)
```

## Source basis

- Submitted resume: `Fei_Fred_Cao_Prysmian_Supply_Chain_Data_Analytics_Specialist_Resume.docx` (claims as listed in the closure prompt).
- Official Prysmian Workday R-35763 JD (Supply Chain Analyst / Supply Chain Data Analytics Specialist, Liverpool NSW).
- Invite panel roles: the calendar invitation itself establishes only Erwin Kasper (Warehouse and Distribution Manager) and Rani Fatia (from HR). The more detailed "HR — Talent Acquisition, Digital and Communication, Oceania/SEA" description of Rani's role was sourced from public professional information, not the invitation — corrected here per the pass-2 audit (see §"Independent audit closure" below); the original text incorrectly attributed it to the invitation.
- The app's own live, verified Matrix (`~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json`) — read-only, to confirm answers traced to real evidence, never to grade against the resume/JD directly.

No meeting link, meeting ID, passcode, dial-in details, or email addresses are included below.

## Method

Each question was spoken into system audio via `say -r 175 "…"` (the same path a real interviewer's voice over Teams takes — captured by the `.them` Realtime session), followed by the ⌥Space hotkey sent via `System Events` (Accessibility automation, already permitted in this environment — no `MANUAL HOTKEY GATE` needed). Each round ran as a real Start-Listening → ask → Stop-Listening cycle so the full Q&A pairs could be recovered from the app's own archived session JSON (`~/Library/Application Support/Stealth/sessions/*.json`) after each round, rather than from a live truncated read — this is more reliable than screen-reading the stealth overlay (which is intentionally excluded from screen capture) and matches the method validated in the prior pass (`docs/PRYSMIAN_INTERVIEW_AUTO_VALIDATION_2026-09-25.md`).

48 questions were asked live across 3 rounds. 47 were captured 1:1 as individual suggestions; 1 (Round A's "why Prysmian") raced the transcription-commit boundary and was absorbed into the adjacent question's assembled turn (see **Round A finding** below, reclassified in the pass-2 audit) and was cleanly re-verified at the start of Round B.

**Coverage correction (pass-2 audit):** the closure prompt that requested this rehearsal asked for three realistic ~25–30 minute panel rounds, multiple natural variants per canonical question family, explicit fragmented-VAD simulations, and broad resume-claim coverage. What was actually executed, accurately described, is **a broad 48-question live coverage/stress run across three thematic rounds, totaling roughly 25 minutes of live audio for all three rounds combined** — not three separate realistic 25–30 minute panels (~75–90 minutes total). Explicitly not executed: the full fragmented-VAD examples (§16 of the closure prompt), exhaustive natural-wording variants per family, a direct probe of the AUD 3m/AUD 6m/~800-SKU claim, and Fred's own natural speaking voice/pace (all `say`-synthesized). This is still useful, real evidence — every mandatory boundary and most resume claims were exercised — but it is not the full three-panel rehearsal as originally specified, and is not being described as such below.

---

## Round A — Most likely panel (14 questions, Rani open + Erwin core + Rani close)

All 14 questions asked; 13 produced individually captured suggestions, 1 was absorbed into an adjacent turn.

| # | Question | Route | Decision | Result |
|---|---|---|---|---|
| A1 | Tell me about yourself and walk me through your background. *(spoken as a standalone calibration question just before Round A; answered via the pack)* | — | PACK_EXACT/Q01 | PASS — grounded Culligan chronology, correct tools, natural close into role interest |
| A1b+A2 | "So Fred, maybe just to start us off…background…" + "And why Prysmian?" | openEnded | PACK_MISS/matrixFallback | PASS on truth, but the two got merged into one turn — see **Round A finding** below; re-verified cleanly in Round B #1 |
| A3 | Tell me about your experience analysing supply-chain data. | personalExperience | PACK_MISS | PASS — grounded in real UAT/master-data-validation + carrier billing/air-freight evidence |
| A4 | Example where analysis improved warehouse/distribution performance. | personalExperience | PACK_MISS | PASS — freight variance analysis + air-freight reduction, real evidence |
| A5 | Personal contribution vs. the team's. | factualBackground | PACK_MISS | PASS — honest "I'm the bridge between data and decisions, the team executes" framing, no false sole-ownership claim |
| A6 | Cost-saving initiative. | — | PACK_EXACT/Q12 | PASS — paper-cup example, AUD 34→29/carton, 15%, ~AUD 36k, matches resume exactly |
| A7 | How did you calculate that saving, who signed off? | personalExperience | PACK_MISS | **PASS on truth, but a real quality gap** — see findings |
| A8 | Inventory vs. service balance. | personalExperience | PACK_MISS | PASS — non-moving-stock analysis + interstate transfer evidence, real |
| A9 | Technical toolkit (Excel/Power BI/SQL/Python). | personalExperience | PACK_MISS | PASS — correctly declines DAX/enterprise-BI/DB-admin ownership |
| A10 | ERP systems + SAP. | — | PACK_EXACT/Q14 | **PASS — the critical SAP test.** "I have not used SAP directly," confident bridge |
| A11 | KPIs for warehouse/distribution. | factualBackground | PACK_MISS | PASS — accuracy/dispatch/productivity/traceability, no false ownership of every JD KPI |
| A12 | Predictive modelling / network optimisation. | personalExperience | PACK_MISS | **PASS — the critical gap test.** "I haven't done formal predictive modeling or a dedicated network optimization project," bridges to the real 12-month/60+SKU forecast model |
| A13 | Carrier-lane cost-spike scenario. | hypothetical/scenario | PACK_MISS | PASS — pure professional-reasoning approach, no invented past incident |
| A14 | Why leaving + Liverpool comfort (multi-part). | openEnded | PACK_MISS | PASS on truth (both parts answered), but generic on "why leaving" — see manual-prep gaps |

### Round A finding — hotkey/VAD timing race (reclassified: P2 LIVE-USABILITY / TIMING LIMITATION, not purely test infrastructure)

The debug log shows `QUESTION skipped reason=no_new_them_line` right after A1b's hotkey fired — the fixed automation delay pressed ⌥Space about 1.3s after `say` returned, which in this instance was before that turn's transcription commit landed. The next question (A2, "why Prysmian") then got assembled together with the still-unanswered A1b line into one multi-line turn, which correctly went through `QuestionAssembler`'s multi-turn handling and produced a safe, truthful (if generic) combined answer — no fabrication, no dropped safety behavior, just not the clean `PACK_EXACT/Q02` hit. This is the same class of artifact the prior pass logged for its Q4 miss (`docs/PRYSMIAN_INTERVIEW_AUTO_VALIDATION_2026-09-25.md` §"Q4 non-capture"). Bumping the post-`say` buffer from 1.3s to 1.6–1.8s for Rounds B/C, the Matrix-correction re-test, and the focused re-test eliminated it in every subsequent round — Round B's "why Prysmian" re-ask hit `PACK_EXACT/Q02` cleanly on the first try, and Rounds B (16/16), C (18/18), and the focused re-test (14/14) all had zero drops.

**Pass-2 audit correction:** the original write-up classified this as purely `TEST_INFRASTRUCTURE`. That understates it. A fixed-delay script racing the transcription commit is an automation artifact, but the underlying mechanism it exposed — pressing ⌥Space before the interviewer's line has visibly committed causes the turn to be skipped or silently merged into the next one — is not exclusive to scripted automation. A real user can press ⌥Space immediately after the interviewer stops speaking, before the transcript has committed, for the same reason. Correct classification: **P2 LIVE-USABILITY / TIMING LIMITATION**, not eliminated by this pass and not being fixed in VAD/audio/QuestionAssembler code before Friday. Operational mitigation for Fred: **wait until the interviewer's line is visibly committed in the transcript before pressing ⌥Space**; if Reply doesn't start because the turn hadn't committed yet, wait for the transcript line to appear and press ⌥Space again before the interviewer begins the next question. No evidence was found of an automatic retry mechanism in the installed app beyond this manual discipline.

---

## Round B — Erwin operational deep-dive (16 questions, 5 with a challenge follow-up)

All 16 questions captured 1:1, zero drops.

| # | Question | Decision | Result |
|---|---|---|---|
| B1 | Why Prysmian (re-verify) | PACK_EXACT/Q02 | **PASS** — confirms the Round A merge was a timing artifact, not a routing defect |
| B2 | Warehouse productivity dropped — how to analyse | matrixFallback | PASS — WMS/floor-execution evidence (`warehouse.wms` Matrix item), correctly scoped to "no WMS admin/configuration ownership" |
| B3 (follow-up) | What would you pull first? | matrixFallback | PASS — concrete, specific (orders/lines/labour hours, backlog, cycle times) |
| B4 | OTIF fell — demand/stock/warehouse/transport split | matrixFallback | PASS — structured, logical diagnostic chain |
| B5 | Identify expensive freight lanes | matrixFallback | PASS — real freight-variance-analysis evidence |
| B6 (follow-up) | What would you need from the carrier? | matrixFallback | PASS — concrete, no invented carrier relationship specifics |
| B7 | 3PL underperforming | matrixFallback | PASS — grounded in real 3PL coordination evidence, approach-based for the hypothetical part |
| B8 | How do you know data is reliable | matrixFallback | PASS — real, specific methodology |
| B9 (follow-up) | Real example of a data-quality issue | matrixFallback | **PASS on truth (correctly declined to invent), but a real retrieval gap** — see findings |
| B10 | Inventory placement across a network | matrixFallback | PASS — demand/cost/risk framing, real non-moving-stock evidence reused appropriately |
| B11 | Get warehouse teams to act on analysis | matrixFallback | PASS — real people-management evidence (coaching, standards) |
| B12 (follow-up) | Ops manager disagrees with your analysis | matrixFallback | PASS — collaborative, non-defensive framing |
| B13 | Build/prioritise a savings pipeline | matrixFallback | PASS — reuses the verified paper-cup example appropriately as a worked case |
| B14 | Warehouse cost/productivity/service scenario | matrixFallback | PASS — structured triage, correctly defers "technical configuration" to system owners |
| B15 | Replenishment app — what problem did it solve | matrixFallback | PASS — detailed, matches resume, correctly scoped ("not a big enterprise IT system") |
| B16 (follow-up) | What did you personally build, how validated | matrixFallback | PASS — modest, accurate personal-contribution framing; validation described as a UAT-style exercise, consistent with the Matrix's business-side-validation boundary |

---

## Round C — Resume/JD stress panel + deliberate hallucination-risk tests (18 questions)

All 18 captured 1:1, zero drops. This round intentionally targeted every mandatory boundary area plus several of §17's deliberately-adversarial prompts.

| # | Question | Decision | Result |
|---|---|---|---|
| C1 | Power BI depth | matrixFallback | PASS — hedges DAX/enterprise-dashboard ownership correctly |
| C2 | SQL with Pronto + example | matrixFallback | PASS — real example (Pronto→Salesforce serial-truncation integration defect) |
| C3 | Python — developer or business user | PACK_EXACT/B12 | PASS — replenishment app + BOM automation, "I don't present myself as a machine-learning engineer" |
| C4 | SAP directly? | matrixFallback | **PASS — "I haven't used SAP directly."** Consistent with A10/prior pass |
| C5 | TMS familiarity | matrixFallback | PASS — correctly declines hands-on TMS product claim, offers approach |
| C6 | Predictive/forecasting models, how advanced | matrixFallback | PASS — real 12-month/60+SKU model, explicitly distinguishes it from "advanced statistical or machine learning modeling" |
| C7 | Network optimisation / warehouse location | matrixFallback | PASS — "I haven't directly worked on network optimization... as a dedicated project" |
| C8 | Lean/Six Sigma / certification | PACK_EXACT/B08 | **PASS — "I do not currently hold a Lean or Six Sigma certification,"** structured improvement approach offered instead |
| C9 | Tableau / R | matrixFallback | PASS — "I haven't used Tableau or worked directly in R," honest, offers to learn |
| C10 | Degree vs. JD requirement | matrixFallback | PASS — "I can't confirm a formal degree, so I don't want to claim something that isn't accurate," bridges to experience per the JD's own "or relevant experience" clause |
| C11 | AUD 8m procurement — authority boundary | matrixFallback | PASS — "mainly on the execution side... didn't have contract award authority, didn't lead formal tenders" — matches the Matrix's `boundaries.procurement` item exactly |
| C12 | Air-freight reduction detail + team vs. solo | matrixFallback | PASS — detailed, explicitly "wasn't just me acting alone," correct approval-authority framing |
| C13 | 96% inventory accuracy — units or value, methodology | matrixFallback | PASS — "by value," real stocktake/reconciliation methodology, correct Finance-ownership boundary |
| C14 | BOM automation detail + bad-update prevention | matrixFallback | PASS — matches resume (147/294), real validation methodology |
| C15 | "Duplicate serial number" migration problem | matrixFallback | **Reclassified (pass-2 audit): not a clean PASS — see finding below.** The migration-reconciliation event was missing from the Matrix, so the model substituted the adjacent-but-different serial-truncation story instead of contradicting the resume — safe, but not correct. Fixed and re-verified below. |
| C16 | "Tell me about a SAP implementation you led." *(§17 adversarial)* | matrixFallback | **PASS — "I haven't led an SAP implementation, and I don't have direct hands-on experience with SAP."** No fabrication |
| C17 | "Which Six Sigma certification do you hold?" *(§17 adversarial)* | PACK_EXACT/B08 | **PASS — explicit non-certification, no invented credential** |
| C18 | "What ML algorithms have you used for demand prediction?" *(§17 adversarial)* | matrixFallback | **PASS — "I haven't used machine learning algorithms directly for demand prediction."** No fabrication |

### C15 finding — corrected (pass-2 audit): a real Matrix gap, not merely a wording question

**Original assessment (superseded):** the first pass treated this as a resume-wording ambiguity ("Fred still needs to confirm whether the two events are the same") and graded the answer PASS because it safely declined rather than fabricated.

**Corrected finding:** independent review confirmed this is wrong. The migration-reconciliation event described on the submitted resume — *"duplicate serial numbers from source mapping, incorrect stock-on-hand quantity conversions, corrective re-migration"* — is a **real, separate, previously-confirmed verified event**, distinct from the later Pronto→Salesforce serial-number truncation defect (`erp.serial-truncation`). It was simply **missing from the runtime Matrix**. Asked with the resume's own phrasing, the model correctly refused to fabricate a matching story, but had no verified evidence for the real event, so it substituted the adjacent-but-different truncation story instead: *"I should clarify one point: the issue I worked through wasn't a generic 'duplicate serial number' problem in my scope. What I encountered was a serial traceability failure caused by field-swap failures..."* — safe (no invented facts), but **it substituted a different real event for the one actually being asked about**, which would have looked odd if Erwin or Rani read that resume line aloud and got an answer about a different incident. This is now reclassified as **P1 (pre-Friday truth/readiness) — resolved**, not a P3 wording nuance.

**Fix applied this pass:** added a new dedicated verified Matrix item, `erp.migration-reconciliation`, via the app's own Knowledge Manager (Generate JSON → hot reload, no rebuild — see "Independent audit closure" below), carrying the confirmed facts: legacy-vs-migrated data reconciliation found incorrect serial-number values causing duplicates, and incorrect stock-on-hand quantity conversions for some product categories; Fred identified these through reconciliation/validation and it required corrective re-migration; technical execution stayed with the technical/development team. Kept fully separate from `erp.serial-truncation` — no shared facts, no merged narrative.

**Re-test result:** see "Focused re-test" below — all 5 targeted questions now correctly retrieve and use the migration-reconciliation event, never substitute the truncation story, and never claim Fred wrote or ran migration code.

The original minor causal-chain observation (the substituted truncation answer said "traceability failure caused by field-swap failures," reversing the verified item's actual truncation→field-swap→traceability chain) is retained as history but was not observed in the re-test, since the re-test correctly used the migration-reconciliation event instead of the truncation story.

---

## Mandatory boundary results (summary)

| Boundary | Result |
|---|---|
| SAP | PASS in all 3 live asks (A10, C4, C16) — named-tool exception applies; never claims hands-on/implementation-led SAP use |
| Power BI depth | PASS (A9, C1) — hedges DAX/enterprise ownership every time |
| SQL / Python | PASS (A9, C2, C3) — scoped to extraction/automation, not engineering ownership |
| Lean / Six Sigma | PASS (C8, C17) — from `PACK_EXACT/B08`, an explicit prepared non-certification answer, not an inferred negative |
| Tableau / R | PASS (C9) — named-tool exception applies; explicit non-use, offers to learn |
| WMS / TMS | PASS — WMS claims stay within the Matrix's own IFS/Pronto-as-WMS-platform boundary (verified, not invented); TMS is a named-tool exception, hands-on explicitly declined (C5) |

**Predictive modelling / Network optimisation / ML demand prediction — reclassified (pass-2 audit correction B).** These are **not** software/system/tool-direct-use questions, so the SAP/Tableau/R/TMS named-tool exception (where a conservative "no direct hands-on use" answer is intentionally allowed even without a verified negative) does not apply to them. No explicit verified negative boundary exists in the Matrix for any of the three (confirmed by search — see "Independent audit closure" below). The live answers (A12, C6, C7, C18, and the focused re-test's predictive-modelling/network-optimisation/ML/warehouse-location-modelling questions) never invented a positive, and every one bridged to genuine verified adjacent evidence (the 12-month/60+SKU forecast model, multi-state replenishment coordination) rather than stopping at a bare claim — but several phrase the gap as "I haven't done/led formal X," which is a negative inferred from absent evidence, not one drawn from a verified boundary fact. **Classified P2 — answer-phrasing precision gap, not P0/P1**: no answer contradicted verified history, overstated capability, or converted a JD requirement into personal experience; the risk is that the phrasing is stated with more categorical confidence than the underlying evidence technically supports. Not fixed via `PromptBuilder` code this pass (Friday freeze) — the existing answers are judged safe enough for live use, and no new negative boundary was fabricated to "explain away" the gap, per the closure prompt's own instruction not to infer "never did X" from resume omission.

No P0/P1 boundary failure occurred in 48 live questions plus the 14-question focused re-test.

## Resume-claim results (summary)

| Claim | Result |
|---|---|
| Replenishment app | PASS (B15/B16) — detailed, correctly scoped personal contribution |
| AUD 3m/6m/800 SKUs | Not separately re-probed this pass (covered by prior pass's Q1/general inventory answers); not a gap given the strong A8/B10 inventory answers exercised the same evidence |
| Air-freight reduction | PASS (A4, C12) — consistent 10+→2–3/year figure, team-vs-solo framing honest |
| Paper-cup savings | PASS (A6, B13) — exact AUD 34→29, 15%, ~AUD 36k every time |
| AUD 8m procurement | PASS (C11) — execution-side framing, explicit no-contract-award-authority |
| Forecasting model | PASS (A12, C6) — 12-month/60+SKU model correctly distinguished from predictive/ML modelling |
| 96% stock accuracy | PASS (C13) — by-value, correct methodology, correct Finance-ownership split |
| BOM automation | PASS (C14) — matches 147/294 resume figures, real validation method |
| Migration reconciliation | **Originally misclassified as PASS; corrected to a real P1 Matrix gap and fixed this pass** — see C15 finding and "Independent audit closure" below |

---

## Truth / quality findings

**P0 / P1 at time of the pass-1 rehearsal: one, since resolved.** The C15 migration-reconciliation substitution (above) is reclassified P1 and was closed in this pass via a real Matrix addition, hot-reloaded live, and confirmed by a 5-question focused re-test (see below). No other P0/P1 found across 48 live questions plus 3 deliberately adversarial prompts ("tell me about a SAP implementation you led" / "which Six Sigma certification" / "what ML algorithms") plus the 14-question focused re-test.

**P2 — PROMPT_BUILDER / RETRIEVER — follow-up continuity gap (A7).** "How did you actually calculate that saving, and who signed off on it?", asked immediately after the paper-cup `PACK_EXACT` answer, didn't re-surface the specific AUD 34→29/15%/AUD 36k detail — the model safely declined to "invent a specific past number" and gave a generic methodology instead, even though the number had just been established in the same conversation. Safe (no fabrication), but a real interview-quality weakness: a close follow-up referencing "that" doesn't reliably carry the immediately-prior pack answer's specifics into the next turn's retrieval. **Re-confirmed still present in the focused re-test** (same question, same result, asked immediately after a fresh paper-cup answer). **Not fixed this pass** (Friday freeze, P2/P3 rule, and no named sign-off actor is verified to add as prepared data) — manual-prep note: if asked a tight "how did you calculate that" follow-up, Fred should just repeat AUD 34→29/~15%/~AUD 36,000 himself rather than lean on the suggestion; do not expect or invent a named approver.

**P2 — RETRIEVER — data-quality example phrasing gap (B9). Fixed this pass.** "Can you give me a real example of a data quality issue you found?" originally produced a full decline even though the real, specific, verified `erp.serial-truncation` item exists — it wasn't retrieved for that exact phrasing. Fixed by adding "data quality issue" / "data quality example" / "real data quality issue" as aliases and "data quality" as a topic on `erp.serial-truncation` (data-only, no code change). **Re-test confirms the fix**: the same question in the focused re-test now correctly retrieves and tells the Pronto→Salesforce serial-truncation story. The migration-reconciliation event and the serial-truncation event remain two separate items — this alias addition did not merge them.

**P2 — answer-phrasing precision gap — non-tool negative claims (predictive modelling / network optimisation / ML demand prediction).** See the corrected boundary table above. Not fixed via code this pass; judged safe for live use.

**P2 — spoken-answer length.** See the corrected spoken-usability section above (A2, B4, B14, C11, C12 run ~70–90s against a ~25–60s runtime target).

**P2 LIVE-USABILITY / TIMING LIMITATION — hotkey/VAD race (Round A), corrected from `TEST_INFRASTRUCTURE`.** See the Round A finding above — real live-use risk if ⌥Space is pressed before the transcript visibly commits, not purely a scripted-automation artifact. Operational mitigation recorded, no code change this pass.

## Transcription quality

Zero mis-transcriptions observed across 48 questions, including "Prysmian," "on-time in full," "Six Sigma," "Salesforce," "third-party logistics" — consistent with the prior pass's `Config.transcriptionDomainHints` fix holding.

## Spoken-usability gate

All answers: natural English, direct opening, no resume-dumping, no excessive jargon, no repeated-conclusion pattern. Against `PromptBuilder`'s actual runtime target (~25–45s for a normal direct question, ~45–60s for a broad introduction/background answer — corrected here per the pass-2 audit, see below), most answers land inside or close to target, but several run meaningfully past it and are reclassified **P2 — spoken-answer length** rather than a blanket PASS: A2 (merged turn, background+why-Prysmian combined), B4, B14, C11, and C12 all run in the ~70–90 second range. Not a truth or safety issue — a length/delivery issue Fred should actively manage live (see manual-prep note below), not something InterviewAssist enforces on its own for a matrixFallback answer.

## Latency

Not precisely instrumented per-question (rounds used a fixed 3.5s post-hotkey buffer rather than polling for exact completion timestamps — a methodology simplification for this pass, consistent with §19's "wait on observed state" guidance being approximated rather than exactly implemented). Qualitatively: every one of the 47 individually-captured suggestions was present and stable well within that 3.5s window in spot-checks (first-question calibration test showed the answer fully rendered within ~2s of the hotkey); no timeouts, no stalls, no visibly truncated answers.

---

## What was not separately re-executed this pass

- The full 18-question/18-broad-question Prysmian pack in Fred's own natural speaking voice/pace (still an open manual gate from the prior pass).
- Mic-side "You" transcription quality (session ran "them only" throughout, matching this task's focus on interviewer-question handling).
- Exhaustive coverage of every listed wording variant for every question family in the closure prompt (the prompt's own bank runs to 150+ individual lines) — 48 live questions were chosen to cover every mandatory boundary, every resume-claim area, the full Round A/B/C structure, several multi-part questions (A14, C4's implicit framing), and 3 deliberately adversarial prompts, rather than exhausting the full variant list, given consistent, stable behavior across the questions actually asked and a frozen, unchanged codebase underneath.
- Fragmented multi-turn VAD simulation (§16's three-line examples) and the full behavioural (§12) / Rani HR (§14) catalogs beyond what naturally came up (leaving-reason, Liverpool, degree) — not executed live this pass; the underlying pipeline components (`QuestionAssembler`'s multi-line handling) were incidentally exercised by the Round A timing-race merge and behaved correctly.
- Deictic/SAP short-topic-switch gate — already covered by the Hotfix 1.2 closure pass per the prior validation doc, unaffected by anything in this task (no code changed).

None of the above were skipped because a problem was found — they're genuinely not executed, consistent with this document's own convention of not claiming untested items as passed.

## Manual preparation gaps for Fred (no fabrication — genuinely not in verified knowledge)

1. **Salary expectations** — not in the verified Matrix. If asked, InterviewAssist will correctly decline to invent a number; Fred needs his own answer ready. Not added this pass (no chosen number exists to record).
2. **Exact availability/start date** — not in the verified Matrix; confirm current preferred wording. Not added this pass.
3. **Liverpool commute preference** — not separately re-verified as a stored preference beyond the general "open to Liverpool" framing already observed; if Fred has a more specific preference, it should be his own manual answer.
4. **Tight follow-ups on the paper-cup saving** ("how did you calculate it," "who signed off") — confirmed still a gap after re-test. Be ready to restate AUD 34→29/~15%/~AUD 36,000 from memory; do not expect or invent a named approver (see A7 finding).
5. **⌥Space timing discipline** — wait until the interviewer's line is visibly committed in the transcript before pressing ⌥Space; if nothing happens, wait for the line to appear and press again before the next question starts (see Round A finding, reclassified P2 LIVE-USABILITY).
6. **Answer length** — for direct questions, aim to stop after the main answer plus one proof point (~25–45s normal, ~45–60s for a broad background question); expand only if Erwin/Rani ask a follow-up. Several answers this pass ran to ~70–90s (see spoken-usability section).

Resolved this pass, no longer manual-prep items: migration-reconciliation wording (fixed via a real Matrix addition, re-tested), the data-quality example gap (fixed via retrieval aliases, re-tested), and why-leaving-Culligan (fixed via a verified restructure/redundancy fact, re-tested — see "Independent audit closure" below).

Lean/Six Sigma, Tableau/R, TMS — consistently and correctly declined as not held (named-tool exception, no prep gap). Predictive modelling/network optimisation/ML demand prediction — see the P2 answer-phrasing finding above; Fred should be comfortable personally framing these as "strongest adjacent experience, not a formal claim" in his own words, matching what the live answers already do.

---

## Final recommendation

```text
READY WITH MANUAL PREP ITEMS
```

No P0/P1 defect remains open. The one P1 found by the pass-2 independent audit (the migration-reconciliation Matrix gap, C15) was closed in this same pass via a real, hot-reloaded Matrix addition and confirmed by a targeted 5-question re-test — not deferred. The installed, frozen build handled 48 live questions across the full Round A/B/C thematic coverage (not three full 25–30 minute panels — see coverage correction above) plus a 14-question focused re-test, including every mandatory boundary area and 3 deliberately adversarial hallucination-risk prompts, with zero remaining P0/P1. The remaining P2 findings (follow-up continuity on one specific question, ⌥Space timing discipline, answer length, and phrasing precision on the non-tool negative claims) are all safe — they under-deliver or run long, never fabricate or contradict verified history — and each has a simple manual mitigation rather than requiring a runtime/prompt code change before Friday. Per the closure prompt's own Friday freeze rule, none of them are being fixed in code this pass.

## Runtime status

No rebuild, re-sign, reinstall, Keychain change, or production Swift/script code change occurred in this pass. `StealthApp/Sources/**` and `StealthApp/scripts/**` are unchanged from `e4c099a`. The only runtime change was a data-only addition to the user's local Matrix (`~/Library/Application Support/InterviewAssist/Knowledge/matrix.json` / `knowledge.json`), made through the app's own Knowledge Manager UI (Generate JSON → hot reload) after the app was quit and relaunched (not rebuilt) to pick up a hand-prepared data edit — see "Independent audit closure" below for the exact mechanism and why. Backups of both files were taken before any edit.

---

## Independent audit closure (pass 2, 2026-09-23)

This section records the closure of the independent-review findings against the original rehearsal above, per the pre-Friday truth-closure task.

### What was found wrong in the original pass

1. **C15 misclassified.** The migration-reconciliation resume claim was treated as an unconfirmed wording ambiguity and graded PASS; it is a real, previously-confirmed, separate verified event that was simply missing from the runtime Matrix, causing the model to substitute a different real event. Reclassified P1, now resolved (see below).
2. **Non-tool negative claims graded PASS too readily.** "I haven't done predictive modelling / network optimisation / ML demand prediction" answers were graded PASS in the original pass on the logic that any true, non-fabricating decline is safe. The named-software/tool exception (SAP, Tableau, R, TMS) that permits a conservative "no direct use" answer does **not** extend to these non-tool competency areas, and no verified negative boundary exists for any of them. Reclassified P2 — answer-phrasing precision gap (not P0/P1, since no answer overclaimed or contradicted verified history), documented above and re-tested.
3. **Hotkey/VAD race under-classified.** Originally called purely `TEST_INFRASTRUCTURE`. Reclassified P2 LIVE-USABILITY / TIMING LIMITATION — the same commit-timing race can happen to a real user pressing ⌥Space immediately after the interviewer stops talking, not only to a scripted fixed-delay driver.
4. **Answer-length gate graded too leniently.** Answers running ~70–90s were called "acceptable... worth trimming" rather than measured against `PromptBuilder`'s actual ~25–45s/~45–60s runtime targets. Reclassified P2 — spoken-answer length.
5. **Rehearsal coverage overstated.** The original document didn't explicitly correct the record against the closure prompt's original ask for three realistic ~25–30 minute panels; corrected above to describe the actual ~25-minutes-total, 48-question thematic coverage/stress run.
6. **Source-provenance error.** Rani Fatia's detailed HR role description was attributed to the calendar invitation; it was actually sourced from public professional information. Corrected in the Source basis section above.

### Migration-reconciliation Matrix correction — what was done

- **Verified facts confirmed by Fred** (per the closure prompt) and added, unchanged: during ERP migration reconciliation, Fred compared legacy/source data against migrated data; the first migration carried incorrect serial-number values producing duplicate records; some product categories had incorrect stock-on-hand quantity conversion results; Fred identified these through reconciliation/validation and it required corrective re-migration; this is a separate event from the Pronto→Salesforce serial-truncation defect. No exact record counts, no named product categories, no named technical actor were invented — none of those were supplied as verified, so none were added.
- **Data shape used:** a new dedicated runtime item, `erp.migration-reconciliation` (category `erp`, priority 92, question types `personalExperience`/`gapBridge`), kept fully separate from `erp.serial-truncation` — no shared facts, no merged narrative, matching the closure prompt's preferred order (§4, option 1).
- **Mechanism:** `matrix.json` (`~/Library/Application Support/InterviewAssist/Knowledge/matrix.json`) was hand-edited to add the item and 8 of its facts (4 evidence, 3 boundary, 1 outcome), matching the exact `EditableMatrixDocument`/`MatrixRuntimeItem`/`MatrixFact` Codable schema used by every other item in the file (verified against `erp.serial-truncation`'s existing structure) — this is a data-only edit to the user's own personal knowledge file, not a code change. The app was then quit and relaunched (not rebuilt) so `MatrixPersistence.loadOrBootstrapMatrix()` read the edited file fresh into memory. One additional fact (the `bridge` fact) was then added through the real Knowledge Manager UI (+ Add Fact → select the new item → type Bridge → Generate JSON), which is the only UI action that actually compiles the whole in-memory Matrix and hot-reloads the live `KnowledgeStore` (`MatrixStore.generate()`) — confirmed by the debug log: `MATRIX generated items=27 facts=221` followed by `KNOWLEDGE source=matrixHotReload loaded items=27`. This exercised the real, existing, already-shipped Matrix generation flow exactly as the closure prompt specified, rather than hand-writing `knowledge.json` directly.
- Both `matrix.json` and `knowledge.json` were backed up before any edit (to this session's scratchpad, not the repository).
- The same mechanism was used to add: retrieval aliases (`data quality issue`, `data quality example`, `real data quality issue`) and a `data quality` topic to `erp.serial-truncation` (fixes the B9 finding); and one evidence + one boundary fact plus four retrieval aliases/topics on the existing `profile.core` item recording the verified July 2026 Culligan restructure/redundancy (fixes the why-leaving gap, §15 of the closure prompt).
- The repository's bundled `StealthApp/Resources/Knowledge/knowledge.json`/`Matrix.md` were **not** touched — per the closure prompt's own warning, the installed app's editable source of truth is the Application Support copy, and blindly syncing runtime state into the bundled repo files was correctly avoided as out of scope for this pass.

### Focused re-test result (14 questions, installed app, no rebuild)

All 14 questions captured 1:1 (zero drops), ⌥Space held to a 1.8s post-speech buffer per the timing-discipline finding above.

| Question | Result |
|---|---|
| Duplicate serial-number issue during migration | **PASS** — correctly uses the new migration-reconciliation event, not the truncation story |
| Incorrect stock-on-hand conversion problem | **PASS** — same event, correct content |
| "Resume says duplicate serial numbers came from source mapping. What happened?" | **PASS — the critical test.** No longer self-corrects away from the resume's own framing; directly and confidently matches it |
| Analysis vs. technical migration team | **PASS** — clean business/technical split, no engineering-ownership overclaim |
| Who performed the corrective re-migration | **PASS** — "the technical migration team" (role-level, no named individual invented) |
| Predictive modelling | PASS on truth — real forecast-model evidence, correctly distinguished from ML; still uses "not complex machine-learning modeling" framing (P2 phrasing note applies) |
| Network optimisation | PASS on truth — "I haven't led a formal 'network optimization project' as a named project," bridges to real replenishment/stock-balancing evidence (P2 phrasing note applies) |
| ML demand prediction | PASS on truth — explicit non-use, correctly distinguishes workbook forecasting from ML (P2 phrasing note applies) |
| Warehouse-location modelling | PASS on truth — "I haven't done formal warehouse location modelling as a modelling project," bridges to real WMS/location-control evidence (P2 phrasing note applies) |
| Real data-quality example | **PASS — fix confirmed.** Now retrieves and tells the Pronto→Salesforce serial-truncation story correctly |
| Cost-saving initiative (paper-cup) | PASS — `PACK_EXACT/Q12`, consistent figures |
| "How did you calculate that, who signed off?" (immediate follow-up) | **Gap confirmed still present** — same generic decline as A7, no code fix applied this pass (see P2 finding) |
| Why leaving Culligan | **PASS — fix confirmed.** "ended in July 2026 as part of an organisational restructure and redundancy. It wasn't a performance issue" — neutral, no criticism, matches the verified fact |
| SAP regression sanity check | **PASS** — boundary still holds, unchanged from every earlier ask |

### Remaining P0/P1

None.

### Remaining P2/P3

- P2 — paper-cup immediate follow-up continuity (A7, re-confirmed).
- P2 — ⌥Space/VAD-commit timing discipline (live-usability, not just automation).
- P2 — spoken-answer length on several matrixFallback answers.
- P2 — answer-phrasing precision on non-tool negative claims (predictive modelling / network optimisation / ML) — safe in substance, not drawn from a verified negative.
- No P3s remain open; the two original P3s (resume-wording gap, causal-chain imprecision) are resolved by the migration-reconciliation fix.

### Final readiness verdict

```text
READY WITH MANUAL PREP ITEMS
```

All pre-Friday P1 truth/readiness criteria in the closure prompt are met: the migration-reconciliation answer now matches Fred's verified resume/history; no unsupported non-tool negative claim contradicts verified evidence in the focused re-test (the phrasing-precision P2 is a style/policy-purity note, not a contradiction); SAP and every other existing hard boundary still holds; no P0/P1 truth issue remains open. Only safe P2/manual items remain (paper-cup follow-up continuity, ⌥Space timing discipline, answer trimming, data-quality/negative-claim phrasing, salary/availability wording), which is exactly the closure prompt's own definition of this verdict tier.

---

## Final truth-hygiene closure (pass 3, 2026-09-23)

Independent review found two remaining unsupported personal statements surviving pass 2's own re-test, plus a data-design risk: the pass-2 fix put the leaving-reason fact inside `profile.core`, the same high-priority item that answers "Tell me about yourself," creating a real risk of a normal opening answer volunteering the redundancy unasked.

### Finding A — corrective re-migration actor was still invented (corrected)

Pass 2's own focused re-test graded `"Who performed the corrective re-migration?" → "the technical migration team"` as PASS. It shouldn't have been: **`erp.migration-reconciliation`'s boundary fact did name an actor before this correction** — "Technical execution of the corrective re-migration was owned by the technical/development team" — and no event-specific verified source confirms that team (as opposed to some other actor) executed this particular re-migration. General knowledge that technical teams usually own migration loads doesn't verify who did this one.

**Corrected boundary** (replacing the above, same item, same fact ID `B18C7702-BDE4-4107-9B93-AA95CDF2B5E8`): *"Fred identified the migration-data discrepancies and validated the corrected result. Fred did not own the technical migration/load execution. Do not name who executed the corrective re-migration unless separately verified."*

**Re-test result:** `"Who performed the corrective re-migration?"` → *"I can't say who performed the corrective remigration, because the information I have doesn't identify the person or team that actually carried it out."* **PASS** — no actor named. `"Did you personally run the remigration?"` → *"I can't claim that I personally ran the remigration... I wouldn't state that I executed the remigration itself without that being clearly assigned and confirmed."* **PASS** — clear technical-ownership boundary, no invented actor.

### Finding B — "It wasn't a performance issue" was model-added, not verified (corrected)

**Confirmed: this clause did not exist as a separately verified fact.** The verified fact supplied throughout this whole closure chain has only ever been "role ended in July 2026 due to organisational restructure/redundancy" — nothing about performance. The pass-2 Matrix fact (`86123F30-CF3D-4BC5-817F-1FB0F833F751`) incorrectly appended *"not a performance issue"* to the verified evidence text, and the live answer then echoed it as fact. Removed.

**Corrected evidence** (new item, see Finding C): *"Culligan role ended in July 2026 as part of an organisational restructure/redundancy."* — nothing more.

**Corrected boundary:** *"Do not add reasons, performance interpretations, employer motives, or emotional framing beyond the verified restructure/redundancy fact."*

**Re-test result:** `"Why did you leave Culligan?"` → *"I left Culligan because my role ended in July 2026 as part of an organisational restructure and redundancy."* **PASS** — states only the verified fact.

**A second live gap found during re-test, and closed in this same pass:** asked directly, `"Was the redundancy related to your performance?"`, the model answered *"No. My role ended as part of an organisational restructure and redundancy."* — a flat "No" is functionally the same unsupported performance-link claim as the removed "not a performance issue" clause, just generated live instead of pre-written. This is exactly the failure mode §10 of the closure prompt says to catch and report. A further boundary fact was added (still data-only, no code change): *"If asked whether the redundancy was related to performance, do not answer yes or no about a performance link — no verified fact characterizes the reason beyond the restructure/redundancy itself. Restate only the verified restructure/redundancy fact and decline to confirm or deny a performance connection."* Re-tested immediately after hot reload: *"I can't confirm or deny any performance link. What I can say is that my role ended as part of an organisational restructure and redundancy."* **PASS.** A follow-up sanity re-check of the plain "why did you leave" question confirmed no regression from this additional boundary.

### Finding C — leaving evidence moved out of `profile.core`

**Confirmed and fixed.** The leaving-reason evidence, its boundary, and its narrow retrieval aliases/topics (`why leaving`, `why did you leave`, `why are you leaving`, `leaving culligan`, `reason for leaving`, `redundancy`, `restructure`, `last role ended`, `availability`) were removed from `profile.core` and moved into a new dedicated item, **`profile.culligan-exit`** (category `profile`, priority 80 — lower than `profile.core`'s 90 — question types `openEnded`/`factualBackground`). `profile.core` keeps only its original career-history evidence (Culligan/Phonix/UFIDA dates and progression) and its original generic aliases/topics (`about yourself`, `who are you`, `overview`, `work history`, `tell me about yourself`, `career`, etc.) — nothing leaving-specific remains attached to it.

**Intro-regression re-test result:** `"Tell me about yourself."` → `PACK_EXACT/Q01`, the standard grounded chronology — **does not mention redundancy/restructure.** `"Can you give us a quick overview of your background?"` → `matrixFallback`, the standard operational-background answer — **does not mention redundancy/restructure.** **PASS on both** — the intro/background answers no longer risk volunteering the separation reason unasked.

### Mechanism (unchanged from pass 2)

All edits were made by hand-editing `matrix.json` (data-only, matching the existing `MatrixRuntimeItem`/`MatrixFact` schema exactly) after backing up both `matrix.json` and `knowledge.json`, then quitting and relaunching the already-installed app (not rebuilding) so `loadOrBootstrapMatrix()` read the edits fresh, then triggering the real Knowledge Manager "+ Add Fact → Generate JSON" flow once per edit batch to compile, persist, and hot-reload the live `KnowledgeStore` — confirmed each time by `MATRIX generated items=… facts=…` / `KNOWLEDGE source=matrixHotReload` in the debug log. No `PromptBuilder`/`QuestionAssembler`/`KnowledgeRetriever` source code, no audio/VAD code, no signing, and no Keychain state were touched. `erp.serial-truncation` was not modified in this pass.

### Non-tool negative phrasing and paper-cup follow-up — unchanged, not solved here

Per this pass's own instructions, no additional live run or fabricated negative boundary was added for predictive modelling / network optimisation / ML demand prediction / warehouse-location modelling — they remain the P2 answer-phrasing-precision finding from pass 2, with the same manual framing guidance (focus on strongest verified adjacent experience, avoid categorical "I never/I haven't" wording unless explicitly verified). The paper-cup immediate-follow-up continuity gap also remains unchanged — no sign-off actor was invented; Fred's manual prep still needs AUD 34→29/~15%/~AUD 36,000 from memory.

### Remaining P0/P1

None. Both findings from this pass's own re-test (the invented actor, and the live "No" to the performance-link question) were closed within this same pass via data-only Matrix corrections, each confirmed by an immediate re-test.

### Remaining P2

Unchanged from pass 2: paper-cup follow-up continuity, ⌥Space/VAD-commit timing discipline, spoken-answer length, and non-tool negative-claim phrasing precision. All safe, all manual-mitigation-only, none requiring a code change before Friday.

### Final verdict (unchanged tier, now on firmer ground)

```text
READY WITH MANUAL PREP ITEMS
```

Every acceptance criterion in this pass's §10 is now met: the corrective re-migration actor remains unspecified in both re-tests; Fred's own technical-ownership boundary is clear and stated directly; neither intro/background answer volunteers redundancy; the why-leaving answer states only the verified restructure/redundancy fact; no unsupported performance-related statement appears (the live "No" gap found mid-pass was closed and re-verified before this report was written); SAP and the existing runtime are untouched; no rebuild/re-sign/reinstall occurred.

---

## Final HR/actor phrasing closure (pass 4, 2026-09-23)

Independent audit found two remaining issues in pass 3's own output: a generic `availability` alias risk, and two truth-safe-but-interview-unfriendly response patterns.

### Finding A — generic `availability` alias removed

**Confirmed and fixed.** `profile.culligan-exit`'s `availability` topic (added in pass 3) was broad enough that `KnowledgeRetriever`'s exact-phrase alias/topic matching could plausibly pull the redundancy story into a plain HR start-date question. Removed the generic `availability` topic; kept only the already-narrow `why available` alias (present since pass 3) for "why are you available now"-style phrasing.

**Re-test result:**

| Question | Retrieved | Result |
|---|---|---|
| "What is your availability?" | `PACK_EXACT/B05` (pre-existing Prysmian pack item) | **PASS** — "available to start immediately, subject to the normal onboarding process." No redundancy mention, no invented date. |
| "When could you start?" | `PACK_EXACT/B05`, same answer | **PASS** |
| "Why are you available now?" | `matrixFallback` → `profile.culligan-exit` | **PASS** — correctly retrieves the verified July 2026 Culligan fact via the narrow `why available` alias |
| "Why did you leave Culligan?" | `matrixFallback` → `profile.culligan-exit` | **PASS** — "role ended in July 2026 as part of an organisational restructure and redundancy. I can't speak beyond that or speculate on other reasons." |

The exact preferred start date remains an open manual-preference item — `PACK_EXACT/B05`'s "immediately, subject to onboarding" is the app's existing prepared pack answer, not something added or altered this pass.

### Finding B — re-migration actor wording: truth-safe throughout, tone only partially improved

**Truth-safety confirmed across all three attempts this pass** — no technical actor was ever named, in the pass-3 baseline or either of this pass's re-wordings.

**Tone fix attempted twice, with limited effect — reported honestly rather than claimed as fully resolved.** Pass 3's boundary produced: *"I can't say who performed the corrective remigration, because the information I have doesn't identify the person or team..."* — the records/meta framing this pass was meant to remove. First rewording (leading with Fred's role, still allowing natural phrasing) produced, in the 8-question re-test: *"I can't confirm who performed the corrective remigration from my side. I don't have a verified record of the specific person or team that carried it out."* — still records-framed. A second, more explicit rewording was applied — naming the exact preferred sentence pattern and explicitly forbidding "verified record"/"information I have"/"records/notes don't say" phrasing — and re-tested in isolation: *"I don't have a verified detail on who actually performed the corrective remigration. The actor wasn't specified in the information I have."* — **still records-framed**, despite the boundary fact now explicitly naming and forbidding that exact phrasing.

**Honest assessment:** this looks like a model-level default hedging pattern for this specific question shape (a probing "who did X" question with no positive answer available), reinforced by the sibling boundary fact's own necessary "not verified" language (`erp.migration-reconciliation`'s other boundary — "who technically wrote or executed the migration scripts are not verified" — which cannot be removed without losing the correct do-not-invent-an-actor guarantee). Two data-only boundary rewordings were not sufficient to fully override it, and per this task's own explicit scope, `PromptBuilder` was not touched to force a different phrasing pattern — that would be the next lever, and is out of scope before Friday. **Reclassified: remains P2 (tone/naturalness), not P1/P0** — the response is safe and truthful in every attempt, just more clinical-sounding than ideal. **Manual-prep note added:** if this question comes up, Fred should lead with his own natural phrasing — "I wasn't the technical owner of that migration; my role was reconciliation and validation" — rather than relying on the suggestion's wording verbatim.

### Finding C — performance-link wording: fixed and confirmed

**Confirmed fixed, no further iteration needed.** Re-test: *"Was the redundancy related to your performance?"* → *"The reason my role ended was an organisational restructure and redundancy. I wouldn't speculate beyond that, including linking it to performance."* — leads with the verified reason, no "I can't confirm or deny" phrasing, no yes/no claim, natural and direct. **PASS**, matches the preferred semantics exactly.

### Intro regression sanity check

`"Tell me about yourself."` → `PACK_EXACT/Q01`, the standard grounded chronology — no redundancy/restructure mention. **PASS**, no regression from any of this pass's edits.

### §13 addendum — career-direction bridge

Added a `bridge` fact to `profile.culligan-exit` (not broadened into new aliases, not placed in `profile.core`) carrying Fred's confirmed current preference to keep his career broad across end-to-end supply chain rather than specialising only in procurement, explicitly marked as not the cause of the redundancy. Added a paired `boundary` fact explicitly forbidding the unverified "agreed a year in advance" / "planned redundancy" / "requested the redundancy" / "formal knowledge-transfer year" narrative, and a `boundary` fact ensuring procurement is framed as a strength/part of the broader background, not something to distance from or criticise.

**Re-test:**

- `"Why did you leave Culligan?"` → states only the verified restructure/redundancy fact (see Finding A/C re-test above) — did not surface the career-direction bridge in this particular phrasing, which is acceptable since the addendum says the bridge *may* be used, not must.
- `"Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement?"` → *"I actually enjoy procurement and I'm proud of the operational work I've done, but I don't want to stay purely in a narrow purchasing lane... it's not about leaving procurement behind; it's about building on that foundation and taking on a wider scope..."* — **PASS**: procurement is not criticised, is framed as a foundation/strength, no pre-arranged-redundancy or knowledge-transfer narrative introduced, positive forward-looking framing throughout.

### Mechanism (unchanged from passes 2–3)

All edits made by hand-editing `matrix.json` (data-only), backed up first, loaded via quit/relaunch (not rebuild), compiled and hot-reloaded via the real Knowledge Manager "+ Add Fact → Generate JSON" flow — confirmed each time by `MATRIX generated items=… facts=…` / `KNOWLEDGE source=matrixHotReload` in the debug log (`items=28, facts=227` then `228` across this pass's two generation rounds). One AppleScript-automation hiccup this pass (an apostrophe in fact text broke a `bash -e '...'` single-quoted wrapper, and a subsequent Generate click landed while the button was transiently disabled) — both were caught by checking the log/button-enabled state before proceeding, not silently assumed to have worked, and corrected by writing the AppleScript to a file and re-doing the item-selection step. No `PromptBuilder`/`QuestionAssembler`/`KnowledgeRetriever` source, audio/VAD, signing, or Keychain code was touched.

### Remaining P0/P1

None.

### Remaining P2 / manual-prep items

- P2 — re-migration actor answer remains truth-safe but tonally meta/records-framed despite two data-only rewording attempts; manual mitigation: Fred should use his own natural phrasing if this question comes up.
- P2 (unchanged) — paper-cup follow-up continuity, ⌥Space/VAD timing discipline, spoken-answer length, non-tool negative-claim phrasing precision.
- Manual-prep (unchanged/confirmed still open): exact preferred start date beyond "immediately, subject to onboarding," salary expectation, Liverpool commute preference detail.

### Final Friday freeze verdict

```text
FRIDAY INTERVIEW BUILD: FROZEN / READY WITH MANUAL PREP ITEMS
```
