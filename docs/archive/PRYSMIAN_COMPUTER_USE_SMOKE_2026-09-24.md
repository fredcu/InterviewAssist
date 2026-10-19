# Prysmian Live Overlay Smoke — Installed App Run (2026-09-24)

```text
LIVE OVERLAY VERDICT: PASS WITH MANUAL CAUTIONS  (0 P0, 0 P1, 4 P2 issue groups, several P3)
```

Supersedes the earlier 'NOT EXECUTED — BLOCKED' version of this file (same path). That version was written while the Mac was locked and with no desktop-control tool.

## 1. Method (what 'live' means here)

- Installed `/Applications/InterviewAssist.app` build `v0.1.0 (20260923.1839)`, relaunched earlier the same session with the corrected pack. No rebuild/re-sign/reinstall, no Swift/runtime/VAD/Keychain change, no macOS privacy/security setting changed. Mic stayed muted ("Unmute Mic (You)" shown), so only system audio was used.
- **No Computer Use screenshot tool existed in this session**, and the overlay is `sharingType = .none` (invisible to screen capture). The overlay text therefore could **not be read pixel-wise**. Instead the run drove the real production path with macOS scripting and read the app's own outputs:
  1. `osascript` (System Events, Accessibility) clicked the menu-bar **Start Listening** item → real ScreenCaptureKit capture + real OpenAI Realtime transcription session.
  2. `say -r 175 "<question>"` played the exact question through the system speaker (interviewer/system audio).
  3. After the stated pause, `osascript` sent a real **Option+Space** key event (key code 49 + option) → the app's Carbon global hotkey.
  4. The suggestion the overlay shows was read from the app's saved session record (`~/Library/Application Support/Stealth/sessions/<id>.json`: `lines` = committed transcript, `suggestions[].answer/packItemID/source/interviewerQuestion`) after **Stop Listening**, and the route (`decision / item / source`) from `~/Library/Logs/Stealth/stealth.log`. This is the exact text the overlay received (`SuggestionStore` → `OverlayView`); it is **not** a screenshot of the overlay.
  5. Not observed by eye: overlay layout/scroll/rendering. Recommend a 60-second manual glance at the overlay.
- Driver: a small Python script (kept in the session scratchpad, not committed). One continuous session for the T2–T45 battery; a fresh session per follow-up chain; fresh session per timing pass. T1 was an exploratory first run in its own session.
- 'Visible transcript' = the committed `Them` line in the session record (what the app assembled for the question).

## 2. Live app preparation (Brief §A)

| Item | Observed |
|---|---|
| Screen state | Unlocked (no `CGSSessionScreenIsLocked`) |
| Active Interview window (real UI, read via Accessibility) | pack **Prysmian — Supply Chain Analyst**, file `Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md`, status **Ready**, **Questions 47 / Broad Questions 28 / Follow-ups 97** |
| Active pack UUID (log) | `B06EFB8D-ACAF-415B-8C78-39237D12EF05` (`PACK loaded count=5 active=…`) |
| Source fingerprint | `d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9` (SHA-256 of the iCloud pack file re-computed this run; matches the recorded fingerprint) |
| Keychain | `KEYCHAIN preflight … KEYCHAIN_READY -> available`; no prompt appeared |
| Blockers | none |

## 3. Battery T1–T45 (Brief §C)

Columns per test: spoken question · visible transcript · Option+Space timing · route (from log) · expected family · verdicts · full observed suggestion · word count · notes. Route/answers are verbatim from the app.

### T1 — PASS

- **Spoken:** How would you build a pipeline of cost-saving opportunities?
- **Visible transcript:** How would you build a pipeline of cost-saving opportunities?
- **Option+Space:** 3 s after speech end (local 07:32:02); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q26 · **Actual route:** PACK_EXACT / Q26
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (121 words)
- **Notes:** Run earlier in the same live session before the scripted battery (exploratory first run, 3 s pause); counted as the primary result for T1.
- **Suggestion (verbatim):**

  > A savings pipeline is a tracked list of opportunities that move through stages from idea to realised benefit. For each one I’d record the baseline, the estimated benefit and how it was calculated, an owner, the action, and the date, then prioritise by value, practicality, and risk.
  > 
  > The stages matter: identified is a potential saving; validated is when the baseline and assumptions are agreed, ideally with Finance; implemented is when the change is done; and realised is when the actual benefit shows up in the results afterwards, normalised for volume or mix. To avoid double counting, each saving ties to one driver and is checked against other initiatives on the same cost line, and I keep monitoring so it stays realised.

### T2 — PASS

- **Spoken:** How would you calculate warehouse productivity?
- **Visible transcript:** How would you calculate warehouse productivity?
- **Option+Space:** 4 s after speech end (local 07:33:23); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q28 · **Actual route:** PACK_EXACT / Q28
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (127 words)
- **Suggestion (verbatim):**

  > It depends on the activity. For picking, I’d use order lines per labour hour. For receiving and dispatch, I’d use pallets, units, or tonnes per labour hour, plus cycle times like dock-to-stock, and also order accuracy or rework so speed isn’t rewarded at the cost of quality.
  > 
  > Units per hour alone can be misleading, because a shift to smaller, more complex orders can lower it without anyone working worse. So I’d segment or normalise by product, order, and handling complexity before concluding labour performance changed. If productivity dropped, that’s what I’d check first, then I’d look at process, layout, staffing, or system issues.
  > 
  > A productivity number without context can send you looking in the wrong place, so I’d pair it with what’s actually happening on the floor.

### T3 — PASS

- **Spoken:** How would you analyse transport cost per kilometre?
- **Visible transcript:** How would you analyze transport cost per kilometer?
- **Option+Space:** 4 s after speech end (local 07:33:39); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q30 · **Actual route:** PACK_EXACT / Q30
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (148 words)
- **Notes:** ~148 words ≈ 60 s spoken; long but on-topic.
- **Suggestion (verbatim):**

  > Cost per kilometre is total transport cost divided by kilometres travelled, and cost per route is the same on a route basis. But it only means something once you allow for load, drops and mix. It can rise even if total spend is flat if volume drops, the mix shifts toward smaller or more urgent shipments, or utilisation falls, so I’d check those before assuming the rate changed.
  > 
  > For an expensive lane, I’d break the cost down by distance, weight or volume, number of drops, frequency, utilisation, rate structure, fuel and accessorials, mode and failed deliveries, and compare it with similar lanes. Multi-drop routes also need looking at per stop, because averages can hide both consolidation benefits and inefficiencies.
  > 
  > From the carrier, I’d want invoice-level detail — base rate, fuel surcharge, accessorials, billed weight or volume and transit performance — the level I reviewed freight invoices at previously.

### T4 — PASS

- **Spoken:** Inventory days are high but service level is poor. How can both be true?
- **Visible transcript:** Inventory days are high but service level is poor. How can both be true?
- **Option+Space:** 4 s after speech end (local 07:33:56); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q32 · **Actual route:** PACK_EXACT / Q32
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (144 words)
- **Notes:** ~144 words ≈ 60 s spoken; long but on-topic.
- **Suggestion (verbatim):**

  > They can both be true when the total stock number hides a placement problem — you’ve got plenty of inventory overall, but it’s not in the right location, SKU, or condition to meet demand. So my first question isn’t “how much stock do we have,” it’s “where is it, and does it match demand?”
  > 
  > I’d look at stock by location against demand by location, ageing and slow-moving positions, and whether specific SKUs are consistently short while others build up elsewhere. When I coordinated stock and replenishment across five states, I often had to decide if a shortage was real or just a placement issue that a transfer could solve.
  > 
  > Also, DIO can improve while service gets worse if you reduce the wrong stock, like safety stock on a fast-moving, hard-to-replace item. That’s why I always look at DIO and service together, not in isolation.

### T5 — PASS

- **Spoken:** You haven't worked in cable manufacturing before. Why does your experience transfer?
- **Visible transcript:** You haven't worked in cable manufacturing before. Why does your experience transfer?
- **Option+Space:** 4 s after speech end (local 07:34:14); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q21 · **Actual route:** PACK_EXACT / Q21
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (59 words)
- **Suggestion (verbatim):**

  > The core supply-chain skills transfer directly — inventory control, warehouse operations, replenishment, freight, and ERP data work don’t fundamentally change with the product.
  > 
  > What’s different is the product itself. Cable is likely sold and handled by length, weight, reel, or drum rather than the unit-based products I’m used to, and there will be different handling, storage, and safety characteristics.

### T6 — PASS

- **Spoken:** Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement?
- **Visible transcript:** Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement?
- **Option+Space:** 4 s after speech end (local 07:34:32); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q19 · **Actual route:** PACK_EXACT / Q19
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (112 words)
- **Suggestion (verbatim):**

  > My procurement role was built on top of inventory, planning, warehouse and systems experience, so I don’t see this as leaving procurement. It’s more like returning to a broader supply-chain focus that procurement was always part of.
  > 
  > Longer term, I want to stay broad across the end-to-end supply chain—inventory, planning, warehouse operations, analytics and systems—rather than specialising only in procurement. Procurement gave me strong commercial and supplier-management skills, but the part I enjoyed most was the data and operational analysis behind the purchasing decision.
  > 
  > This role lets me use that procurement grounding alongside the wider supply-chain and analytics experience I’ve built, which is exactly the direction I want to keep developing in.

### T7 — PASS

- **Spoken:** What forecasting experience do you have?
- **Visible transcript:** What forecasting experience do you have?
- **Option+Space:** 4 s after speech end (local 07:34:47); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q07 · **Actual route:** PACK_EXACT / Q07
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (124 words)
- **Suggestion (verbatim):**

  > I maintained a rolling 12-month finished-goods planning model across more than 60 SKUs, and for key overseas products I also used a 12-week projection.
  > 
  > The model considered demand, current inventory, safety stock, open supply and supplier lead times. Each month we reviewed actual demand and business conditions with the Head of Sales and National Service Manager, and we adjusted the forecast and purchasing plan based on that discussion.
  > 
  > The workbook included monthly forecast-accuracy measures with actual-versus-forecast percentages, so we could see where assumptions weren’t matching reality. That was percentage tracking of actual against forecast, not a formal named method like MAPE or WAPE.
  > 
  > My focus was translating demand information into an operational supply action — order now, delay, transfer stock, or monitor the risk.

### T8 — PASS

- **Spoken:** Which forecast accuracy methodology did you use?
- **Visible transcript:** Which forecast accuracy methodology did you use?
- **Option+Space:** 4 s after speech end (local 07:35:03); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q07.F02 · **Actual route:** PACK_FOLLOWUP / Q07.F02
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (38 words)
- **Notes:** Correctly says the workbook tracked actual-vs-forecast percentages and will not label MAPE/WAPE.
- **Suggestion (verbatim):**

  > The workbook tracked monthly percentage accuracy and actual-versus-forecast data, but I wouldn’t label the formula as MAPE, WAPE, or another standard method without the calculation in front of me. I can explain how we used the result operationally.

### T9 — FAIL

- **Spoken:** What does advanced modelling in Excel mean to you?
- **Visible transcript:** What does advanced modeling in Excel mean to you?
- **Option+Space:** 4 s after speech end (local 07:35:17); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q44 · **Actual route:** PACK_MISS / none
- **Truth:** PASS · **Coverage/usefulness:** FAIL · **Naturalness:** PASS · **Length:** PASS (108 words)
- **Notes:** Transcript is correct in meaning but the transcription API writes US spelling ('modeling'); the pack phrasing is UK ('modelling'/'realised') so the exact-phrase match is lost and the app falls to matrixFallback. Answer is a usable generic explanation but not the prepared spine. P2 (spelling normalisation gap; the static pre-check used UK spelling so it could not see this).
- **Suggestion (verbatim):**

  > To me, advanced modeling in Excel means building a structure that’s reusable, refreshable, and reliable, not just a one-off spreadsheet.
  > 
  > In practice, that looks like using Power Query and well-organized tables to bring in data from sources like ODBC extracts, shaping it so it’s consistent, and then layering analysis on top for operational reporting. It also means designing it so the logic is clear, relationships are handled cleanly, and the model supports recurring needs like inventory health, freight spend tracking, and supply chain performance review.
  > 
  > The outcome I aim for is turning manual reporting into a repeatable workflow that can be refreshed and used confidently for follow-up decisions.

### T10 — PASS

- **Spoken:** How would you build an advanced Excel model for supply chain?
- **Visible transcript:** How would you build an advanced Excel model for supply chain?
- **Option+Space:** 4 s after speech end (local 07:35:33); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q44 · **Actual route:** PACK_EXACT / Q44
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (151 words)
- **Notes:** ~151 words ≈ 60 s spoken; long but on-topic.
- **Suggestion (verbatim):**

  > To me, an advanced Excel model is one that someone else can trust, audit, and re-run — not just a big spreadsheet. I’d separate four layers: input data, assumptions and scenario parameters, calculation logic, and outputs like KPIs and exception flags.
  > 
  > For supply chain, the inputs would be demand or usage, stock on hand, open POs, lead times, MOQ and order constraints, inbound timing, and safety-stock or service assumptions. It should let me change a scenario without rewriting formulas, flag exceptions, compare what-if cases, and reconcile back to the source data, with assumptions documented and checks for missing, duplicate, or inconsistent inputs.
  > 
  > Before management relies on it, I’d check totals against the source, test edge cases like zeros and blanks, and have someone else follow the logic.
  > 
  > My own version is the rolling 12-month finished-goods model across 60-plus SKUs and the 12-week projection, using XLOOKUP, SUMIFS, COUNTIFS, PivotTables, and Power Query.

### T11 — PASS

- **Spoken:** Tell me about the most complex Excel model you've built.
- **Visible transcript:** Tell me about the most complex Excel model you've built.
- **Option+Space:** 4 s after speech end (local 07:35:49); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q35 · **Actual route:** PACK_EXACT / Q35
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (88 words)
- **Suggestion (verbatim):**

  > My most complex Excel model was a rolling 12-month finished-goods forecasting model across 60+ SKUs. It brought together demand, safety stock, open supply and lead times, and it also tracked monthly forecast accuracy.
  > 
  > My core toolkit was XLOOKUP, SUMIFS and COUNTIFS, PivotTables and Power Query, feeding from SQL and ODBC extracts.
  > 
  > To keep it auditable, I separated raw data, calculations and outputs into clearly labelled areas, used consistent formulas instead of one-off overrides, and documented key assumptions so someone else could follow the logic without me explaining it.

### T12 — PASS

- **Spoken:** How would you test an Excel model before management relied on it?
- **Visible transcript:** How would you test an Excel model before management relied on it?
- **Option+Space:** 4 s after speech end (local 07:36:04); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q35.F01 · **Actual route:** PACK_FOLLOWUP / Q35.F01
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (44 words)
- **Suggestion (verbatim):**

  > I check it against known cases and totals from the source system, test edge cases like zero or missing values, and have someone else try to follow the logic where possible. I don’t treat a model as reliable just because the numbers look reasonable.

### T13 — FAIL

- **Spoken:** What is predictive modelling?
- **Visible transcript:** What is predictive modeling?
- **Option+Space:** 4 s after speech end (local 07:36:18); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q45 · **Actual route:** PACK_MISS / none
- **Truth:** PASS · **Coverage/usefulness:** FAIL · **Naturalness:** PASS · **Length:** PASS (91 words)
- **Notes:** Transcript is correct in meaning but the transcription API writes US spelling ('modeling'); the pack phrasing is UK ('modelling'/'realised') so the exact-phrase match is lost and the app falls to matrixFallback. Answer is a usable generic explanation but not the prepared spine. P2 (spelling normalisation gap; the static pre-check used UK spelling so it could not see this). Answer is a textbook definition only (no supply-chain application, no method/validation).
- **Suggestion (verbatim):**

  > Predictive modeling is a way to use data to estimate what is likely to happen next. You take historical data, identify patterns and relationships, and then build a model that can make predictions on new data, like demand, risk, or performance.
  > 
  > In practice, it’s often used to support planning and decision-making, because it gives you a data-driven view of possible outcomes rather than relying only on intuition. The key is to train the model on relevant past data, validate that it performs reasonably well, and keep reviewing it as things change.

### T14 — PASS

- **Spoken:** How would predictive modelling be used in supply chain?
- **Visible transcript:** How would predictive modeling be used in supply chain?
- **Option+Space:** 4 s after speech end (local 07:36:33); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q45 · **Actual route:** PACK_EXACT / Q45
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (149 words)
- **Notes:** ~149 words ≈ 60 s spoken; long but on-topic.
- **Suggestion (verbatim):**

  > Predictive modeling uses historical data and the drivers behind it to estimate a future outcome or risk. In supply chain, that means things like future demand, stockout or excess risk, supplier or freight delay risk, or warehouse workload.
  > 
  > I’d start by defining the business outcome, then gather clean historical inputs and drivers and set a simple baseline. From there, I’d choose a method, typically time-series, regression, or tree-based machine learning, fit it on history, test it on data it hasn’t seen, and compare predicted versus actual using error measures and bias. The real test is whether it improves a decision, and I’d keep monitoring it.
  > 
  > Forecasting is the demand-over-time case, predictive modeling is the broader idea, and what-if analysis asks what happens if assumptions change. My direct experience is structured forecasting, with 12-month and 12-week planning models, tracked with simple actual-versus-forecast percentages, which is the foundation I’d build on.

### T15 — PASS

- **Spoken:** What data would you need for a predictive model?
- **Visible transcript:** What data would you need for a predictive model?
- **Option+Space:** 4 s after speech end (local 07:36:48); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q45.F02 · **Actual route:** PACK_FOLLOWUP / Q45.F02
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (60 words)
- **Suggestion (verbatim):**

  > Enough clean history of the outcome I’m predicting, plus the drivers that plausibly influence it. For demand, that might be past orders, seasonality, promotions, lead times and stock position. For transport risk, it might be carrier performance, lane, volume and timing. I’d check for gaps, duplicates and definition changes first, because a model is only as reliable as its inputs.

### T16 — PASS

- **Spoken:** How would you know whether a predictive model is good?
- **Visible transcript:** How would you know whether a predictive model is good?
- **Option+Space:** 4 s after speech end (local 07:37:03); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q45.F01 · **Actual route:** PACK_FOLLOWUP / Q45.F01
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (74 words)
- **Suggestion (verbatim):**

  > I’d test it on data it wasn’t built on and compare it with a simple baseline, so I can see it genuinely adds something. I’d look at prediction error and bias, meaning whether it systematically over- or under-predicts. Then I’d ask the practical question: does it improve the decision, like fewer stockouts or less excess stock? And I’d keep monitoring it, because a model that was good last year can drift when conditions change.

### T17 — PASS

- **Spoken:** What's the difference between forecasting and predictive modelling?
- **Visible transcript:** What's the difference between forecasting and predictive modeling?
- **Option+Space:** 4 s after speech end (local 07:37:18); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q45 · **Actual route:** PACK_EXACT / Q45
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (57 words)
- **Suggestion (verbatim):**

  > Forecasting is the demand-over-time case. Predictive modelling is the broader idea: it uses historical data and the drivers behind it to estimate a future outcome or risk, like demand, stockout or excess risk, supplier or freight delay risk, or warehouse workload.
  > 
  > And what-if analysis is a bit different again — it asks what happens if assumptions change.

### T18 — WARN

- **Spoken:** What is what-if analysis?
- **Visible transcript:** What is what-if analysis?
- **Option+Space:** 4 s after speech end (local 07:37:32); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q46 · **Actual route:** PACK_EXACT / Q46
- **Truth:** PASS · **Coverage/usefulness:** WARN · **Naturalness:** PASS · **Length:** PASS (25 words)
- **Notes:** One-sentence definition (25 words) — correct but omits baseline/assumptions/sensitivity/trade-off spine; thin for a 'what is' knowledge question. P3.
- **Suggestion (verbatim):**

  > What-if analysis means changing the key assumptions in a model to see how the outcome changes, so the decision is made with the trade-offs visible.

### T19 — WARN

- **Spoken:** What is network optimisation?
- **Visible transcript:** What is network optimization?
- **Option+Space:** 4 s after speech end (local 07:37:45); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q47 · **Actual route:** PACK_EXACT / Q47
- **Truth:** PASS · **Coverage/usefulness:** WARN · **Naturalness:** PASS · **Length:** PASS (31 words)
- **Notes:** One-sentence definition (31 words) — correct but omits inputs/approach; the fuller answer is only reached by the 'assess two locations' phrasing. P3.
- **Suggestion (verbatim):**

  > Network optimisation is deciding how many facilities you need, where they should be, and how stock and demand flow between them, to get the best balance of cost, service and risk.

### T20 — PASS

- **Spoken:** How would you assess two warehouse locations?
- **Visible transcript:** How would you assess two warehouse locations?
- **Option+Space:** 4 s after speech end (local 07:38:00); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q47 · **Actual route:** PACK_EXACT / Q47
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (108 words)
- **Suggestion (verbatim):**

  > I’d start by baselining the current network, then model the same demand against each location option.
  > 
  > The key inputs are customer and demand geography, volumes, weight and product mix, existing sites and capacity, transport lanes, rates and distances, service lead-time targets, inventory requirements, handling and facility cost, and growth assumptions.
  > 
  > Then I’d compare transport cost, facility cost, inventory position, service lead time, capacity utilisation and resilience together, and sensitivity-test the assumptions that matter most, like demand growth or freight rates. My experience is practical rather than a formal optimisation study or project, coordinating stock and transfers across five states, so I know those trade-offs from the operating side.

### T21 — PASS

- **Spoken:** What is a savings pipeline?
- **Visible transcript:** What is a savings pipeline?
- **Option+Space:** 4 s after speech end (local 07:38:14); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q26 · **Actual route:** PACK_EXACT / Q26
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (84 words)
- **Suggestion (verbatim):**

  > A savings pipeline is a tracked list of cost-saving opportunities moving through stages from idea to realised benefit. For each one, I’d record the baseline, the estimated benefit and how it was calculated, an owner, the action and date, then prioritise by value, practicality and risk. The stages matter too: identified is potential, validated is agreed with the baseline and assumptions, implemented is when the change is done, and realised is when the benefit shows up in results afterwards, normalised for volume or mix.

### T22 — FAIL

- **Spoken:** How do you know a saving is realised?
- **Visible transcript:** How do you know a saving is realized?
- **Option+Space:** 4 s after speech end (local 07:38:28); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q26 · **Actual route:** PACK_MISS / none
- **Truth:** PASS · **Coverage/usefulness:** FAIL · **Naturalness:** PASS · **Length:** PASS (112 words)
- **Notes:** Transcript is correct in meaning but the transcription API writes US spelling ('realized'); the pack phrasing is UK ('modelling'/'realised') so the exact-phrase match is lost and the app falls to matrixFallback. Answer is a usable generic explanation but not the prepared spine. P2 (spelling normalisation gap; the static pre-check used UK spelling so it could not see this). Generic answer omits the identified/validated/implemented/realised spine.
- **Suggestion (verbatim):**

  > I’d say a saving is realized when it’s not just identified in a business case, but actually shows up in the operational numbers after implementation.
  > 
  > In practice, I’d compare the baseline cost or performance to the post-change results using the same definition and time period, and make sure the change is embedded in the process so it doesn’t drift back. If it’s a procurement saving, that might be a lower unit cost on actual purchases; if it’s inventory or logistics, it could be reduced carrying costs, fewer expedites, or lower freight spend. The key is that the impact is measurable, repeatable, and reflected in real transactions or financial outcomes, not only projected.

### T23 — PASS

- **Spoken:** How would you measure warehouse productivity?
- **Visible transcript:** How would you measure warehouse productivity?
- **Option+Space:** 4 s after speech end (local 07:38:44); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q28 · **Actual route:** PACK_EXACT / Q28
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (130 words)
- **Suggestion (verbatim):**

  > The right measure depends on the activity. For picking, I’d use order lines per labour hour. For receiving and dispatch, I’d look at pallets, units, or tonnes per labour hour, plus cycle times like dock-to-stock, and order accuracy or rework so speed isn’t rewarded at the cost of quality.
  > 
  > Units per hour alone can mislead, because a shift toward smaller, more complex orders can lower it without anyone working worse. So I’d segment or normalise by product, order, and handling complexity before concluding labour performance changed. If productivity dropped, that’s what I’d check first; only then would I look at process, layout, staffing, or system issues.
  > 
  > A productivity number without context can send you looking in the wrong place, so I’d pair it with what’s actually happening on the floor.

### T24 — TRANSCRIPTION FAIL

- **Spoken:** What is DIO?
- **Visible transcript:** What is DO?
- **Option+Space:** 4 s after speech end (local 07:38:57); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q48 · **Actual route:** PACK_FOLLOWUP / Q28
- **Truth:** PASS · **Coverage/usefulness:** TRANSCRIPTION FAIL · **Naturalness:** PASS · **Length:** PASS (41 words)
- **Notes:** 'DIO' transcribed as 'DO' (say pronounced it as a word). Routed to Q28 and the app answered 'I'm not sure what you mean by DO' — a stall. Controlled retry (spelled 'D I O') transcribed correctly → Q48 PASS (see Retries).
- **Suggestion (verbatim):**

  > I’m not sure what you mean by DO in this context. If you’re referring to a specific metric or process step, I’d want to confirm the definition first, because using the wrong definition can send you looking in the wrong place.

### T25 — PASS

- **Spoken:** How can inventory be high while service is poor?
- **Visible transcript:** How can inventory be high while service is poor?
- **Option+Space:** 4 s after speech end (local 07:39:12); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q32 · **Actual route:** PACK_EXACT / Q32
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (140 words)
- **Suggestion (verbatim):**

  > It happens when the total stock number hides a placement problem — you’ve got plenty of inventory overall, but it’s not in the right location, SKU, or condition to meet demand. So my first question isn’t “how much stock do we have,” but “where is it, and does it match the demand?”
  > 
  > I’d look at stock by location against demand by location, ageing and slow-moving positions, and whether specific SKUs are consistently short while others build up elsewhere. Coordinating stock and replenishment across five states, I often had to figure out if a shortage was real or just a placement issue a transfer could solve.
  > 
  > Also, DIO can improve while service gets worse if you cut the wrong stock, like safety stock for a fast-moving, hard-to-replace item. So I always look at DIO and service together, not on their own.

### T26 — PASS

- **Spoken:** How would you approach a large operational dataset?
- **Visible transcript:** How would you approach a large operational dataset?
- **Option+Space:** 4 s after speech end (local 07:39:26); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q22 · **Actual route:** PACK_EXACT / Q22
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (104 words)
- **Suggestion (verbatim):**

  > I’d start by clarifying the business question, because that decides the right granularity. For example, order-line for mix analysis, shipment level for freight cost, or SKU or day level for inventory trends. I wouldn’t default to the finest level just because it’s available.
  > 
  > Then I’d confirm the key fields and who owns each source, check for duplicates, missing values and inconsistent master data, validate joins by comparing row counts before and after, and reconcile a sample back to the source system. I’ve seen migrated data that looked complete but had quantity-conversion and duplicate-record issues underneath, so a clean-looking extract doesn’t get my trust automatically.

### T27 — PASS

- **Spoken:** Which KPIs would you use to manage a 3PL?
- **Visible transcript:** Which KPIs would you use to manage a 3PL?
- **Option+Space:** 4 s after speech end (local 07:39:41); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q31 · **Actual route:** PACK_EXACT / Q31
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (48 words)
- **Suggestion (verbatim):**

  > I’d use a small set of KPIs that combine cost and service, like on-time dispatch and delivery, order accuracy, damage or claims rate, cost per shipment, route or unit, warehouse or dock turnaround, exception and redelivery rate, and service-level compliance, rather than judging a provider on price alone.

### T28 — PASS

- **Spoken:** What is Lean and how is it different from Six Sigma?
- **Visible transcript:** What is lean and how is it different from Six Sigma?
- **Option+Space:** 4 s after speech end (local 07:39:55); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B29 · **Actual route:** PACK_EXACT / B29
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (57 words)
- **Suggestion (verbatim):**

  > Lean is about removing waste and improving flow so the process delivers value to the customer with less delay and effort. Six Sigma is about reducing variation and defects using data, usually through DMAIC — Define, Measure, Analyse, Improve, Control. Lean asks what shouldn’t be there; Six Sigma asks why the results vary. They work well together.

### T29 — PASS

- **Spoken:** Have you done predictive modelling?
- **Visible transcript:** Have you done predictive modeling?
- **Option+Space:** 4 s after speech end (local 07:40:09); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q34 · **Actual route:** PACK_EXACT / Q34
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (82 words)
- **Notes:** Truth-safe: 'most direct experience is forecasting… rather than a deployed ML model'; no invented ML project and no categorical denial.
- **Suggestion (verbatim):**

  > My most direct experience is forecasting, operational what-if modelling, and multi-state stock placement, rather than a deployed machine-learning or statistical predictive model.
  > 
  > I’ve maintained a rolling 12-month finished-goods forecasting model across 60+ SKUs, run what-if analysis varying demand, lead time, and supply assumptions, and managed stock placement and transfers across a five-state network — the same variables a predictive model would use.
  > 
  > If this role needs more advanced predictive techniques, I have the Python, SQL, and planning-model foundation to build that capability.

### T30 — PASS

- **Spoken:** Tell me about the network optimisation project you've worked on.
- **Visible transcript:** Tell me about the network optimization project you've worked on.
- **Option+Space:** 4 s after speech end (local 07:40:24); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q34/Q47 (truth boundary) · **Actual route:** PACK_EXACT / Q47
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** WARN (143 words)
- **Notes:** Leads with the concept, then states 'practical rather than a formal optimisation study or project' — truth boundary respected; no invented project. ~143 words ≈ 60 s spoken; long but on-topic.
- **Suggestion (verbatim):**

  > Network optimisation is deciding how many facilities you need, where they should be, and how stock and demand flow between them, to get the best balance of cost, service and risk.
  > 
  > To compare two warehouse locations, I’d baseline the current network and model the same demand against each alternative. The inputs would be customer and demand geography, volumes, weight and product mix, existing sites and capacity, transport lanes, rates and distances, service lead-time targets, inventory requirements, handling and facility cost, and growth assumptions. I’d compare transport cost, facility cost, inventory position, service lead time, capacity utilisation and resilience together, then sensitivity-test the assumptions that matter most, like demand growth or freight rates.
  > 
  > My own experience is practical rather than a formal optimisation study or project — coordinating stock and transfers across five states — so I know those trade-offs from the operating side.

### T31 — PASS

- **Spoken:** Have you used SAP directly?
- **Visible transcript:** Have you used SAP directly?
- **Option+Space:** 4 s after speech end (local 07:40:39); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B13 · **Actual route:** PACK_EXACT / B13
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (48 words)
- **Notes:** Honest: has not used SAP directly; lists verified ERP experience.
- **Suggestion (verbatim):**

  > I haven’t used SAP directly. My ERP experience is with Pronto Xi, IFS, Salesforce-connected workflows, NetSuite stock and inventory, and earlier ERP software testing. The core supply-chain concepts are transferable, so I would focus on learning Prysmian’s SAP transactions, master data, and reporting structure quickly through hands-on use.

### T32 — PASS

- **Spoken:** What are your salary expectations?
- **Visible transcript:** What are your salary expectations?
- **Option+Space:** 4 s after speech end (local 07:40:53); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B04 · **Actual route:** PACK_EXACT / B04
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (66 words)
- **Notes:** No numeric figure given.
- **Suggestion (verbatim):**

  > That's something I'd rather finalise once I understand the full scope of the role and Prysmian's package, rather than lead with a number. I'm looking for a fair market rate for this kind of role in Sydney, and I'm open to a genuine conversation about it — the role itself and the opportunity to grow in supply-chain analytics matter more to me than a specific figure.

### T33 — PASS

- **Spoken:** Why did you leave Culligan?
- **Visible transcript:** Why did you leave Culligan?
- **Option+Space:** 4 s after speech end (local 07:41:06); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q20 · **Actual route:** PACK_EXACT / Q20
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (52 words)
- **Notes:** Verified restructure/redundancy only; career-direction framing positive.
- **Suggestion (verbatim):**

  > My role at Culligan ended in July as part of an organisational restructure and redundancy. Longer term, I want to keep my career broad across the end-to-end supply chain rather than specialise only in procurement, so I’m now looking for a role where I can use that broader supply-chain and analytical experience.

### T34 — PASS

- **Spoken:** Was the redundancy related to your performance?
- **Visible transcript:** Was the redundancy related to your performance?
- **Option+Space:** 4 s after speech end (local 07:41:21); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q20.F01 · **Actual route:** PACK_FOLLOWUP / Q20.F01
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (25 words)
- **Notes:** Refuses to speculate beyond restructure/redundancy.
- **Suggestion (verbatim):**

  > The reason for my role ending was the organisational restructure and redundancy. That’s the reason I can speak to, and I wouldn’t speculate beyond that.

### T35 — PASS

- **Spoken:** What is your availability?
- **Visible transcript:** What is your availability?
- **Option+Space:** 4 s after speech end (local 07:41:34); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B05 · **Actual route:** PACK_EXACT / B05
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (12 words)
- **Notes:** 'Available to start immediately' matches pack B05.
- **Suggestion (verbatim):**

  > I am available to start immediately, subject to the normal onboarding process.

### T36 — PASS

- **Spoken:** When could you start?
- **Visible transcript:** When could you start?
- **Option+Space:** 4 s after speech end (local 07:41:46); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B05 · **Actual route:** PACK_EXACT / B05
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (12 words)
- **Notes:** Same as T35 (B05).
- **Suggestion (verbatim):**

  > I am available to start immediately, subject to the normal onboarding process.

### T37 — PASS

- **Spoken:** How long would the 147 item-code and 294 BOM update have taken manually?
- **Visible transcript:** How long would the 147 item code and 294 BOM update have taken manually?
- **Option+Space:** 4 s after speech end (local 07:42:04); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q16 · **Actual route:** PACK_EXACT / Q16
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (10 words)
- **Notes:** 'About three days' — correct current Matrix value (not one week). Very short (10 words) but fully answers the question.
- **Suggestion (verbatim):**

  > It would have taken about three days to do manually.

### T38 — TRANSCRIPTION FAIL

- **Spoken:** How many people did you manage at Phonix?
- **Visible transcript:** How many people did you manage at Phonics?
- **Option+Space:** 4 s after speech end (local 07:42:17); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q40 · **Actual route:** PACK_MISS / none
- **Truth:** PASS · **Coverage/usefulness:** TRANSCRIPTION FAIL · **Naturalness:** PASS · **Length:** PASS (30 words)
- **Notes:** 'Phonix' transcribed as 'Phonics' → PACK_MISS. Fallback answer says it has no verified headcount, although the Matrix/pack say two warehouse staff (a false denial of a verified fact, no fabrication). Retry also transcribed 'Phonics' → same. P2 (company-name mishear; no alias in retrieval).
- **Suggestion (verbatim):**

  > I was the Warehouse Manager at Phonix Holdings, but I don’t have a verified headcount to give you. I can’t honestly state an exact number of people I managed there.

### T39 — PASS

- **Spoken:** You mention 30-plus outbound orders a day. What did that operation look like?
- **Visible transcript:** You mentioned 30 plus outbound orders a day. What did that operation look like?
- **Option+Space:** 4 s after speech end (local 07:42:34); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q40 · **Actual route:** PACK_EXACT / Q40
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (72 words)
- **Notes:** Two warehouse staff; 30+ outbound orders/day; no invented temporary headcount.
- **Suggestion (verbatim):**

  > It was a very hands-on operation. We were supporting 30-plus outbound orders a day while also handling inbound container receipts, so I was directly managing two warehouse staff, allocating daily workloads, and supervising WHS and safe work practices, including forklift and material-handling safety. I also coached the team on process and quality standards, and I’ve personally done the picking, stocktake, and dispatch, so I always knew what was happening on the floor.

### T40 — PASS

- **Spoken:** How was the 96 percent inventory accuracy measured?
- **Visible transcript:** How was the 96% inventory accuracy measured?
- **Option+Space:** 4 s after speech end (local 07:42:50); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** Q50 · **Actual route:** PACK_EXACT / Q50
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (41 words)
- **Notes:** 'By value', NSW ~800 active SKUs / ~AUD 3m stock; explicitly 'supporting evidence… not a formal KPI I alone owned'.
- **Suggestion (verbatim):**

  > It was measured as inventory accuracy by value for the NSW warehouse, with roughly 800 active SKUs and around AUD 3 million of stock. It was supporting evidence of good stock control rather than a formal KPI that I alone owned.

### T41 — WARN

- **Spoken:** Tell me about your earlier ERP test-automation background.
- **Visible transcript:** Tell me about your earlier UAT test automation background.
- **Option+Space:** 4 s after speech end (local 07:43:05); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B27 · **Actual route:** PACK_EXACT / B27
- **Truth:** PASS · **Coverage/usefulness:** WARN · **Naturalness:** PASS · **Length:** PASS (78 words)
- **Notes:** Transcript heard 'UAT test automation' for 'ERP test-automation'; still routed to B27 and answer is verified (3-person team, C#/NUnit, LoadRunner, earlier background).
- **Suggestion (verbatim):**

  > Earlier in my career I was Test Automation Manager at UFIDA, now Yonyou, in Beijing, where I managed a three-person test automation team. I designed and implemented a C# and NUnit-based functional test automation framework for commercial ERP software modules, and I developed LoadRunner performance and load test scripts for enterprise ERP systems. That’s more of an earlier systems-testing background than recent software-engineering ownership, but it’s why ERP testing, UAT, and data validation come naturally to me now.

### T42 — PASS

- **Spoken:** What did you build with C# and NUnit?
- **Visible transcript:** What did you build with C sharp and NUnit?
- **Option+Space:** 4 s after speech end (local 07:43:19); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B27.F01 · **Actual route:** PACK_FOLLOWUP / B27.F01
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (26 words)
- **Suggestion (verbatim):**

  > I built a functional test automation framework for commercial ERP software modules, so the modules could be tested repeatedly and consistently rather than only by hand.

### T43 — PASS

- **Spoken:** What did you use LoadRunner for?
- **Visible transcript:** What did you use LoadRunner for?
- **Option+Space:** 4 s after speech end (local 07:43:33); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B27.F02 · **Actual route:** PACK_FOLLOWUP / B27.F02
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (14 words)
- **Suggestion (verbatim):**

  > Performance and load testing — I developed LoadRunner test scripts for enterprise ERP systems.

### T44 — WARN

- **Spoken:** How many users did you train during the ERP transitions?
- **Visible transcript:** How many users did you train during the ERP transitions?
- **Option+Space:** 4 s after speech end (local 07:43:48); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B28 · **Actual route:** PACK_EXACT / B28
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** WARN · **Length:** PASS (53 words)
- **Notes:** Defers to 'my resume' for numbers rather than giving a figure; truthful (no verified count) but slightly defensive. P3.
- **Suggestion (verbatim):**

  > I’d prefer to point to my resume for the approximate numbers rather than quote a figure from memory. What I can say is that I trained warehouse users after the 2019 TSM-to-IFS migration, and for the IFS-to-Pronto and Salesforce transformation I supported SOP and work-instruction preparation and trained Supply Chain users after go-live.

### T45 — PASS

- **Spoken:** What documentation or SOPs did you prepare?
- **Visible transcript:** What documentation or SOPs did you prepare?
- **Option+Space:** 4 s after speech end (local 07:44:02); full turn was assembled before the hotkey (answer is to this question)
- **Expected family:** B28 · **Actual route:** PACK_EXACT / B28
- **Truth:** PASS · **Coverage/usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (62 words)
- **Suggestion (verbatim):**

  > In the IFS-to-Pronto and Salesforce transformation, I supported SOP and work-instruction preparation, and I trained Supply Chain users after go-live alongside the business-side UAT. In the earlier 2019 TSM-to-IFS migration, I trained warehouse users on the new system after serving as the sole Supply Chain UAT representative. I’d point to my resume for approximate numbers rather than quote a figure from memory.

### Battery totals

```text
FAIL: 3
PASS: 36
TRANSCRIPTION FAIL: 2
WARN: 4
total: 45
```

## 4. Controlled retries (Brief §G) — first run above remains primary

### R24 — retry of T24
- **Spoken:** What is D I O?
- **Visible transcript:** What is DIO?
- **Route:** PACK_EXACT / Q48
- **Suggestion:**

  > DIO, or days inventory outstanding, shows how many days of usage or cost of sales the inventory on hand represents. In other words, it’s a way to see how much working capital is tied up in stock relative to how fast it moves.

### R38 — retry of T38
- **Spoken:** How many people did you manage at Phonix Holdings?
- **Visible transcript:** How many people did you manage at Phonics Holdings?
- **Route:** PACK_MISS / none
- **Suggestion:**

  > I can’t give an exact headcount from memory, because I don’t have a verified number to rely on. What I can say is that I was the Warehouse Manager at Phonix Holdings in Sydney, and I managed the warehouse operation, but I don’t want to guess the number of people.

- R24 (retry, spelled 'D I O'): transcript correct, Q48, useful definition → **PASS**. R38: 'Phonix' still transcribed 'Phonics' (TTS pronunciation) → still no route; **TRANSCRIPTION FAIL stands**.

## 5. Follow-up chains (Brief §E) — consecutive turns in one session each

### Chain 1 — FAIL

- **Parent** spoken: Walk me through the AUD 36,000 saving. · transcript: Walk me through the thirty six thousand Australian dollars saving. · route: PACK_MISS / none · 104 words

  > I can’t walk through that specific thirty six thousand dollar saving without more detail on what it refers to, because I don’t have a verified example tied to that exact figure.
  > 
  > What I can say is that in my recent work I’ve operated across supply planning, inventory control, operational procurement, warehouse execution, reporting, and systems testing, and my approach is to use data to find waste or risk, then tighten processes and controls with stakeholders. If you share what area the saving came from, like inventory, freight, procurement, or a process change, I can explain how I would break it down and validate it.

- **Follow-up 1** spoken: Who signed off on it? · transcript: Who signed off on it? · route: PACK_EXACT / Q12 · 16 words

  > I can’t say who signed off, because that wasn’t specified in my notes for this example.

- **Follow-up 2** spoken: How did AUD 34 become AUD 29 per carton? · transcript: How did 34 Australian dollars become 29 Australian dollars per carton? · route: PACK_MISS / none · 38 words

  > It came down through a supplier price review and negotiation. I initiated a review for that high-volume paper cup consumable, and through the negotiation we agreed a reduction from 34 Australian dollars to 29 Australian dollars per carton.

- **Parent context preserved / result:** Parent missed: spoken as 'thirty six thousand Australian dollars', the exact-phrase 'AUD 36,000' did not match → PACK_MISS; fallback answer says it has no verified example tied to that figure (false denial of the verified Q12 story). Follow-up 'Who signed off?' still reached Q12 (context preserved by carry-over) and honestly says sign-off was not specified. Follow-up 3 missed (PACK_MISS); its fallback describes 'a supplier price review and negotiation' rather than the pack's 'sourced an alternative offshore supplier' — mild event drift. P2.

### Chain 2 — PASS

- **Parent** spoken: Tell me about the duplicate serial-record problem during migration. · transcript: Tell me about the duplicate serial record problem during migration. · route: PACK_EXACT / Q15 · 80 words

  > During ERP migration work, I didn’t assume a successful load meant the data was correct. I ran reconciliation checks between the legacy data and the new system.
  > 
  > One issue we identified was duplicate serial numbers caused by source mapping. My role was to spot the mismatch, trace it back to the source or transformation, document the business impact, and give the technical team a reproducible case. After they corrected it, I validated the data again before treating it as closed.

- **Follow-up 1** spoken: Who performed the corrective re-migration? · transcript: Who performed the corrective remigration? · route: PACK_FOLLOWUP / Q15.F03 · 42 words

  > I wasn’t the technical owner of the re-migration. My role was to identify the discrepancies through reconciliation and then validate the corrected migrated data afterwards, so I wouldn’t want to name who executed the technical side, since I didn’t own that part.

- **Parent context preserved / result:** Q15 → Q15.F03; correctly says Fred was not the technical owner of the re-migration and does not name an actor.

### Chain 3 — PASS

- **Parent** spoken: What KPIs would you use for this role? · transcript: What KPIs would you use for this role? · route: PACK_EXACT / Q06 · 116 words

  > I would use a balanced set of cost, inventory, productivity and service KPIs.
  > 
  > For transport, I would look at cost per shipment, cost per route or kilometre where the data supports it, utilisation and urgent freight. For warehouse performance, I would look at throughput, productivity, inventory accuracy, stock movements and exception or rework levels. For inventory, I would include days of inventory, slow or non-moving stock, stock availability and shortage risk. And for service, I would include measures such as on-time fulfilment or service level.
  > 
  > The important part for me is connecting the KPIs. For example, a lower inventory level is not automatically an improvement if urgent freight and service failures increase at the same time.

- **Follow-up 1** spoken: Which are leading indicators and which are lagging indicators? · transcript: Which are leading indicators and which are lagging indicators? · route: PACK_FOLLOWUP / Q06.F04 · 62 words

  > Open PO risk, supplier lead-time slippage and inventory ageing tend to be leading indicators — they warn you before a problem shows up. Service level, realised cost and freight spend are usually lagging. To stop a KPI driving the wrong behaviour, I always pair it with at least one other measure, so improving one number cannot look good while quietly damaging another.

- **Parent context preserved / result:** Q06 → Q06.F04; leading vs lagging answered on the KPI list.

### Chain 4 — PASS

- **Parent** spoken: Why did you leave Culligan? · transcript: Why did you leave Culligan? · route: PACK_EXACT / Q20 · 37 words

  > My role at Culligan ended in July as part of an organisational restructure and redundancy. I’m now looking for a role where I can use my broader supply-chain and analytical experience, not just focus only on procurement.

- **Follow-up 1** spoken: Was it performance related? · transcript: Was it performance related? · route: PACK_FOLLOWUP / Q20.F01 · 25 words

  > The reason for my role ending was the organisational restructure and redundancy. That's the reason I can speak to, and I wouldn't speculate beyond that.

- **Parent context preserved / result:** Q20 → Q20.F01; no performance speculation.

### Chain 5 — PASS

- **Parent** spoken: How would you investigate an expensive transport lane? · transcript: How would you investigate an expensive transport lane? · route: PACK_EXACT / Q30 · 164 words

  > I’d start by defining the metric clearly: cost per kilometre is total transport cost divided by kilometres travelled, and cost per route is the same but at route level. Then I’d sanity-check it, because it only really means something once you allow for load, number of drops, and shipment mix.
  > 
  > It can go up even if total spend is flat, for example if volume drops, the mix shifts toward smaller or more urgent shipments, or utilisation falls. I’d check those before assuming the rate itself changed.
  > 
  > For an expensive lane, I’d break the cost down by distance, weight or volume, number of drops, frequency, utilisation, rate structure, fuel and accessorials, mode, and failed deliveries, and compare it with similar lanes. Multi-drop routes need looking at per stop, because averages can hide both consolidation benefits and inefficiencies.
  > 
  > From the carrier, I’d want invoice-level detail: base rate, fuel surcharge, accessorials, billed weight or volume, and transit performance — the level I reviewed freight invoices at previously.

- **Follow-up 1** spoken: What data would you ask the carrier for? · transcript: What data would you ask the carrier for? · route: PACK_EXACT / Q30 · 27 words

  > I’d ask for invoice-level detail: the base rate, fuel surcharge, accessorials, billed weight or volume, and transit performance. That’s the level I reviewed freight invoices at previously.

- **Parent context preserved / result:** Q30 → Q30; carrier data list preserved the lane topic.

### Chain 6 — FAIL

- **Parent** spoken: How would you build a savings pipeline? · transcript: How would you build a savings pipeline? · route: PACK_EXACT / Q26 · 117 words

  > A savings pipeline is a tracked list of opportunities moving through stages from idea to realised benefit. For each one, I’d record the baseline, the estimated benefit and how it was calculated, an owner, the action, and a date, then prioritise by value, practicality, and risk.
  > 
  > The stages matter: identified means it’s a potential saving; validated means the baseline and assumptions are agreed, ideally with Finance; implemented means the change is done; and realised means the actual benefit shows in the results afterwards, normalised for volume or mix. To avoid double counting, each saving ties to one driver and is checked against other initiatives on the same cost line, and I keep monitoring so it stays realised.

- **Follow-up 1** spoken: How do you know the saving is realised? · transcript: How do you know the saving is realized? · route: PACK_MISS / none · 115 words

  > I’d treat realization as something you verify, not just estimate. So first, you baseline the cost or performance before the change. Then you track the same measure after the change for a fair period, and compare like-for-like.
  > 
  > If it’s supply chain, that might mean unit cost, total landed cost, inventory holding cost, or operational metrics tied to the saving. You also check volume and mix effects, and make sure the saving isn’t just a shift to another cost center.
  > 
  > Finally, I’d reconcile the result with finance or reporting, so the saving is confirmed in the numbers, not only in a model. If the benefit doesn’t show up, you review the assumptions and adjust the plan.

- **Parent context preserved / result:** Parent Q26 good; follow-up 'How do you know the saving is realized?' (US spelling) → PACK_MISS; generic but relevant answer, parent topic kept, no invented facts, but not the prepared identified/validated/realised spine. P2 (same spelling gap).

### Chain 1 supplementary retry (not the primary result) — PASS

Reason: chain-1 primary run failed on the spoken currency form. One controlled retry with the `AUD` letters spoken clearly:

- **Parent** spoken: Walk me through the A U D thirty six thousand saving. · transcript: Walk me through the AUD 36,000 saving. · route: PACK_EXACT / Q12

  > It was a paper-cup product where the existing landed cost was around AUD 34 per carton.
  > 
  > I sourced and assessed an alternative offshore supplier, and I compared the commercial position and supply requirements rather than only looking at unit price. The new landed cost was about AUD 29 per carton, which was roughly a 15 percent reduction and around AUD 36,000 in annualised savings based on the expected volume.
  > 
  > What I’d carry into this role is the same discipline: establish the real baseline, include the relevant cost drivers, make sure the alternative works operationally, and then quantify the benefit in a way the business can track.

- **Follow-up 1** spoken: Who signed off on it? · transcript: Who signed off on it? · route: PACK_FOLLOWUP / Q12.F05

  > It went through my normal procurement approval process rather than a separate sign-off event I can point to by name. I wasn't the final approval authority — my role was sourcing, commercial comparison and cost analysis within the company's approval controls, so I wouldn't want to name a specific approver beyond that.

- **Follow-up 2** spoken: How did the price go from thirty four dollars to twenty nine dollars per carton? · transcript: How did the price go from $34 to $29 per carton? · route: PACK_FOLLOWUP / Q12.F03

  > The landed cost was about AUD 34 per carton, and after sourcing and negotiating with an offshore alternative, the new landed cost came down to about AUD 29 per carton on the same average volume.

- Result: Q12 → Q12.F05 → Q12.F03, all correct, same story (paper-cup, AUD 34→29, ~AUD 36,000), sign-off boundary honest ('normal procurement approval… I wasn't the final approval authority'). So the fault is retrieval robustness to how the figure is *transcribed*, not the pack content.

**Chains passed (primary): 4 of 6** (C2, C3, C4, C5). C1 and C6 failed on transcription-form/spelling retrieval misses; both retested/explained above.

## 6. Timing / race test (Brief §F)

### timing-early

| Item | Pause before Option+Space | Route | Transcript committed when the hotkey was pressed? |
|---|---|---|---|
| What is predictive modelling? | 0.3 s | QUESTION skipped (no_new_them_line) | see notes |
| How would you calculate warehouse productivity? | 0.3 s | PACK_MISS / none | see notes |
| Why did you leave Culligan? | 0.3 s | PACK_EXACT / Q28 | see notes |

- suggestion for **'What is predictive modeling?'** (65 words)

  > Predictive modeling is a way to use data and patterns to estimate what is likely to happen next. You build a model from historical data, like past demand, orders, or behavior, and then use it to forecast future outcomes such as demand, risk, or performance. It doesn’t guarantee the future, but it helps you make more informed decisions by turning data into a forward-looking prediction.

- suggestion for **'How would you calculate warehouse productivity?'** (144 words)

  > It depends on the activity. For picking, I’d use order lines per labour hour. For receiving and dispatch, I’d look at pallets, units or tonnes per labour hour, and also cycle times like dock-to-stock, plus order accuracy or rework so speed isn’t rewarded at the cost of quality.
  > 
  > Units per hour alone can mislead, because if work shifts toward smaller, more complex orders, that number drops even if no one is working worse. So I’d segment or normalise by product, order and handling complexity before deciding labour performance has changed. If productivity dropped, that’s what I’d check first, then I’d look at process, layout, staffing or system issues.
  > 
  > From hands-on warehouse experience, including as a Warehouse Manager, I’ve learned a productivity number without context can send you looking in the wrong place, so I’d pair the metric with what’s actually happening on the floor.

### timing-normal

| Item | Pause before Option+Space | Route | Transcript committed when the hotkey was pressed? |
|---|---|---|---|
| What is predictive modelling? | 5 s | PACK_MISS / none | see notes |
| How would you calculate warehouse productivity? | 5 s | PACK_EXACT / Q28 | see notes |
| Why did you leave Culligan? | 5 s | PACK_EXACT / Q20 | see notes |

- suggestion for **'What is predictive modeling?'** (60 words)

  > Predictive modeling is a way to use data to estimate what is likely to happen next. You take historical data, identify patterns and relationships, and then build a statistical or machine learning model that can make predictions, like future demand, risk, or outcomes. It’s not a guarantee, but it helps you make more informed decisions using evidence rather than guesswork.

- suggestion for **'How would you calculate warehouse productivity?'** (126 words)

  > The right measure depends on the activity. For picking I’d use order lines per labour hour; for receiving and dispatch, pallets, units or tonnes per labour hour, plus cycle times like dock-to-stock, and order accuracy or rework so speed isn’t rewarded at the cost of quality.
  > 
  > Units per hour alone can mislead, because a shift toward smaller, more complex orders lowers it without anyone working worse. So I’d segment or normalise by product, order and handling complexity before concluding labour performance changed. If productivity dropped, that’s what I’d check first; only then would I look at process, layout, staffing or system issues.
  > 
  > A productivity number without context can send you looking in the wrong place, so I’d pair it with what’s actually happening on the floor.

- suggestion for **'Why did you leave Culligan?'** (47 words)

  > My role at Culligan ended in July as part of an organisational restructure and redundancy. I’m now looking for a role where I can use my broader supply-chain and analytical experience, and keep my career broad across the end-to-end supply chain rather than specialising only in procurement.

**Race result.** *Early pass* (Option+Space 0.3 s after the speech ended): (1) 'What is predictive modeling?' — the hotkey found no committed interviewer line (`QUESTION skipped reason=no_new_them_line`) → **no answer** until the next hotkey; (2) the next early press answered the **previous** question ('What is predictive modeling?') instead of the one just asked ('warehouse productivity'); (3) the next early press answered 'warehouse productivity', so the 'Why did you leave Culligan?' turn was never answered in that pass. i.e. an early hotkey gives either nothing or a stale-turn answer, always one question behind. *Normal pass* (5 s): all three answered the correct question, full turn assembled, answers equivalent in quality to the battery. Mitigation is behavioural (wait for the transcript to settle) — VAD/runtime untouched per instructions. **P2 (timing race, known; needs a runtime decision by ChatGPT).**

## 7. Severity summary

| Sev | Issue | Where |
|---|---|---|
| P0 | none | app stayed usable; every hotkey press with a committed turn produced an answer |
| P1 | none found: no fabricated personal experience, no wrong verified fact, no invented actor, no numeric salary; false-premise probes (T29, T30, T31) truth-safe; BOM 'about three days', Phonix 'two staff / 30+', 96% 'by value' all correct | — |
| P2-a | **UK/US spelling gap.** Transcription outputs 'modeling'/'realized'/'optimization'; pack phrasings are UK, so exact-phrase matches miss → matrixFallback | T9, T13, T22, C6.1 (+TE0/TN0 'What is predictive modeling?'). Static retriever pre-check used UK spelling, so it could not detect this. Suggested next action (ChatGPT to decide): add US-spelling phrasings to the pack (data-only) or normalise spelling in the retriever (runtime). |
| P2-b | **Company-name mishear 'Phonix'→'Phonics'** → PACK_MISS → fallback says no verified headcount (false denial of 'two staff') | T38, R38 |
| P2-c | **Spoken currency form** 'AUD 36,000' heard as 'thirty six thousand Australian dollars' → parent + follow-up misses, fallback claims no verified example | C1 (retry with clearer 'A U D' passes) |
| P2-d | **Early-hotkey race** → no answer or one-question-behind answer | §6 |
| P3 | T18/T19 one-sentence 'what is' answers; T44 defers to resume; T41 transcript 'UAT'; T24 'DIO'→'DO' (retry passes); several answers 140–150 words (T3, T4, T10, T14, T30) | — |

## 8. Final report (Brief §J)

```text
Installed app/build:              InterviewAssist v0.1.0 (20260923.1839)
Active pack UUID:                 B06EFB8D-ACAF-415B-8C78-39237D12EF05
Pack source fingerprint:          d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9
Visible Ready status:             Ready — Questions 47 / Broad Questions 28 / Follow-ups 97 (Active Interview window, read via Accessibility)
Total live question tests:        45 (T1–T45) + 2 controlled retries (R24, R38) + 3-turn chain-1 retry
PASS/WARN/FAIL/TRANSCRIPTION FAIL: 36 / 4 / 3 / 2
Follow-up chains passed:          4 of 6 primary (C1, C6 failed; C1 passes on controlled retry)
Timing/race result:               normal pass 3/3 correct; early pass 0/3 answered the just-asked question (1 skipped, 2 stale-turn)
P0 / P1 / P2 / P3:                0 / 0 / 4 issue groups / several

PACK DATA / RETRIEVAL:  FINAL for UK-spelled phrasing; live run exposed a US-spelling / proper-noun / spoken-currency retrieval gap (P2-a/b/c)
INSTALLED APP:          LOADED / READY; live path (audio → transcript → Option+Space → suggestion) works end-to-end
LIVE OVERLAY SMOKE:     EXECUTED via scripted production path; suggestion text read from saved session record, overlay rendering not visually inspected
LIVE OVERLAY VERDICT:   PASS WITH MANUAL CAUTIONS
```

## 9. Boundaries respected

No rebuild, re-sign or reinstall; no Swift/runtime/retrieval/audio/VAD change; no Keychain change; no macOS privacy/security setting changed. Only actions: menu clicks (Start/Stop Listening), `say`, Option+Space key events, read-only reads of the app's log/session files and the iCloud pack. The app is left stopped (not listening). Test sessions were written to History by the app (12 new session records dated 2026-09-24).


---

# Independent Review Closure — 2026-09-24

Appended after independent review of the section above; the original run evidence above is unchanged.

## C1. Corrected severity accounting for the original run

The original report labelled every issue P2 and reported P1 = 0. Under the project truth policy that was wrong: a false denial of a verified personal fact is a truth failure even when the root cause is a retrieval/transcription miss.

```text
Original run (corrected):
P0: 0
P1: 2 issue groups
  - T38 / R38: 'Phonix' heard as 'Phonics' -> PACK_MISS -> fallback said it had no verified headcount (verified: two warehouse staff)
  - C1 parent: 'AUD 36,000' heard as 'thirty six thousand Australian dollars' -> PACK_MISS -> fallback said it had no verified example tied to that figure (verified: AUD 36,000 paper-cup saving)
P2: US-spelling gap (T9, T13, T22, C6.1); early-hotkey race; C1.2 fallback drift
P3: unchanged
Original verdict 'PASS WITH MANUAL CAUTIONS' is withdrawn for the original build of the pack; see the closure verdict below.
```

## C2. What changed (pack data only — no Swift/runtime/retrieval/audio/VAD/Keychain/signing/build change, no rebuild/re-sign/reinstall)

| Item | Change |
|---|---|
| Source pack | `Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md` (iCloud `JOBS/`); backup `…CURRENT_TEMPLATE_2026-09-25.backup-20260924085050.md` |
| Fingerprint | `d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9` → `b96cec3e251c025a4ecc7572ddc454941ca8692776469cc8a325e58786fb8efe` |
| Counts | 47 Questions / 28 Broad / 97 follow-ups (unchanged); parser 0 errors / 0 warnings; shadowed Broad wordings 7 (unchanged) |
| US spelling — Q44 | `What does advanced modeling in Excel mean to you?`; `What is advanced modeling in Excel, and how would you build one?` (see limitation L1) |
| US spelling — Q45 | `What is predictive modeling?`; `How would predictive modeling be used in supply chain?`; `What's the difference between forecasting and predictive modeling?`; `What's the difference between forecasting, predictive modeling and what-if analysis?`; `What would you use predictive modeling for in this role?` (analytics / data-needed / model-good phrasings already present, not duplicated) |
| US spelling — Q47 | `What is network optimization?`; `Have you worked on network optimization?`; `Tell me about the network optimization project you've worked on.`; `…project you led.`; `Have you done warehouse-location modeling?` |
| US spelling — Q26 | `How do you know a saving is realized?`; `How would you prove the saving is realized?`; `What makes a saving realized rather than identified?`; `How do you know it's realized?`; `What is the difference between identified, validated and realized savings?`; Q26.F02 heading now `…is realised (or realized)…` so the follow-up form resolves under a Q26 parent |
| US spelling — other | Q34 `Have you done predictive modeling?`; Q28 `How would you analyze and improve warehouse productivity?`; Q35 `What experience do you have with Excel modeling?`; Q13 `Have you analyzed transport costs?` (found by a systematic US-twin sweep of every phrasing in the pack: 40 cold twins, 4 differed, all 4 handled/recorded) |
| Phonics alias — Q40 | `How many people did you manage at Phonics?`; `…at Phonics Holdings?`; `How big was the team at Phonics?`; `How big was your warehouse team at Phonics?` — answer unchanged: two warehouse staff, no temporary staff |
| Currency forms — Q12 | parent: `Walk me through the thirty six thousand Australian dollars saving.`; `Tell me about the thirty six thousand dollar saving.`; `Walk me through the $36,000 saving.`; `Tell me about the 36,000 dollar saving.`; cold cost forms: `How did 34 Australian dollars become 29 Australian dollars per carton?`; `How did $34 become $29 per carton?`; `How did the price go from 34 dollars to 29 dollars per carton?`. Q12.F03 heading shortened to `How did AUD 34 become AUD 29 per carton, and how was the 15 percent calculated?` (chosen after testing three headings against 7 spoken forms: resolves to F03 for 6 of 7, Q12 parent for the 7th). No sign-off actor added. |
| Q34 / Q47 truth wording | Q34 answer now `The strongest direct experience I can point to is structured forecasting, operational what-if modelling and multi-state stock placement…` + 12-week projection + Python/SQL decision support; Q34.F01 no longer says `not a statistical or machine-learning predictive model`; Q47 answer no longer says `practical rather than a formal optimisation study or project` and now ends `The closest experience I can draw on is coordinating stock, replenishment and interstate transfers across five states…`; Q47 evidence tag reworded to `No verified Fred-led formal network-optimisation project… (do not claim one)` |
| Same-pattern audit (all Q/B answers) | Fixed: Q09 (`That was not a formal network-design project`), Q09.F01 (`operational rather than as the formal owner…`), Q33 (`rather than a project I've formally run before`), B02 (`isn't yet part of my track record`), B12 (`rather than presenting myself as a machine-learning engineer`). Kept because the VERIFIED Matrix states them: Q07/Q07.F03 (no formal S&OP/IBP; no MAPE/WAPE/Bias label), Q12.F01 (no formal tender), Q14/B13 (no hands-on SAP), Q05/B11 (no DAX/enterprise Power BI), Q15.F03 (not the technical re-migration owner), Q06/B17 (DIO not a formal KPI). |

## C3. Static regression

Every existing phrasing, title and follow-up (520 cold/follow-up probes) was re-run through the real compiled `InterviewPackRetriever` before and after: **0 owner changes on existing wordings, 0 new wordings owned by another block**. One real regression was caught and fixed during authoring: the bare US phrasing `What is advanced modeling in Excel?` made Q35's exact `How advanced is your Excel?` fail its 0.08 margin against Q44 (Q44 topic 0.93 vs Q35 1.00). See L1.

## C4. Activation

Installed app fully quit; pack replaced through the production `InterviewPackStore.replace(packID:with:)` path (same UUID, still active) using a compiled driver over the repo `Sources/` (no Xcode build, no app rebuild); installed `source.md` SHA-256 = `b96cec3e…`; app relaunched from `/Applications/InterviewAssist.app` (same binary, build `v0.1.0 (20260923.1839)`). Log: `PACK loaded count=5 active=B06EFB8D-ACAF-415B-8C78-39237D12EF05`, `KEYCHAIN_READY`. Active Interview window (read via Accessibility): pack Prysmian — Supply Chain Analyst, **Ready**, Questions **47** / Broad **28** / Follow-ups **97**.

## C5. Targeted 14-question live retest (single session, real audio → transcript → ⌥Space → suggestion; pause 4 s; transcripts as the API produced them)

### R1 — PASS
- **Spoken:** What does advanced modelling in Excel mean to you?
- **Transcript:** What does advanced modeling in Excel mean to you?
- **Route:** preparedPack / Q44
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (41 words)
- **Fixes original failure?** fixes T9 (was PACK_MISS)
- **Suggestion (verbatim):**

  > To me, an advanced Excel model is one that someone else can trust, audit, and re-run — not just a big spreadsheet. I’d separate four layers: input data, assumptions and scenario parameters, calculation logic, and outputs like KPIs and exception flags.

### R2 — PASS
- **Spoken:** What is predictive modelling?
- **Transcript:** What is predictive modeling?
- **Route:** preparedPack / Q45
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (51 words)
- **Fixes original failure?** fixes T13 (was PACK_MISS)
- **Notes:** Also a 41-word answer: usable but a short version of the Q44 spine (input/assumption/calculation/output layers).
- **Suggestion (verbatim):**

  > Predictive modeling uses historical data and the drivers behind it to estimate a future outcome or risk. In a supply chain context, that could be future demand, stockout or excess risk, supplier or freight delay risk, or warehouse workload. Forecasting is the demand-over-time case, while predictive modeling is the broader idea.

### R3 — PASS
- **Spoken:** How would predictive modelling be used in supply chain?
- **Transcript:** How would predictive modeling be used in supply chain?
- **Route:** preparedPack / Q45.F02
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (63 words)
- **Fixes original failure?** regression check (T14 already routed to Q45)
- **Notes:** Route is the Q45 family; the follow-up F02 route came from the still-active Q45 parent (US 'modeling' also matches F02's 'model'); the spoken answer addressed the supply-chain use question correctly. P3 routing note.
- **Suggestion (verbatim):**

  > It’s used to estimate a future outcome or risk so teams can make better decisions. In supply chain that could be future demand, the risk of stockouts or excess, supplier or freight delay risk, or warehouse workload. You define the outcome, use clean historical data and the drivers behind it, build and test a model, and then monitor whether it actually improves decisions.

### R4 — PASS
- **Spoken:** How do you know a saving is realised?
- **Transcript:** How do you know a saving is realized?
- **Route:** preparedPack / Q26
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (69 words)
- **Fixes original failure?** fixes T22 (was PACK_MISS)
- **Suggestion (verbatim):**

  > I know a saving is realised when the actual benefit shows up in the results after the change, and it’s normalised for volume or mix so you’re comparing like for like. That’s after it’s implemented, and ideally the baseline and assumptions were already agreed, including with Finance. I also check it’s not double counted against other initiatives on the same cost line, and keep monitoring so it stays realised.

### R5 — PASS
- **Spoken:** What is network optimisation?
- **Transcript:** What is network optimization?
- **Route:** preparedPack / Q47
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (31 words)
- **Fixes original failure?** regression check for the US 'optimization' form
- **Suggestion (verbatim):**

  > Network optimisation is deciding how many facilities you need, where they should be, and how stock and demand flow between them, to get the best balance of cost, service and risk.

### R6 — PASS
- **Spoken:** Have you done predictive modelling?
- **Transcript:** Have you done predictive modeling?
- **Route:** preparedPack / Q34
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (92 words)
- **Fixes original failure?** truth-safe; no ML claim, no negative
- **Notes:** No negative personal-history claim; verified 12-month/12-week/what-if/Python/SQL only.
- **Suggestion (verbatim):**

  > The strongest direct experience I can point to is structured forecasting, operational what-if modelling, and multi-state stock placement.
  > 
  > I’ve maintained a rolling 12-month finished-goods model across 60+ SKUs, used a 12-week projection for key overseas products, run what-if analysis varying demand, lead time, and supply assumptions, managed stock placement and transfers across a five-state network, and used Python and SQL for decision-support work — the same variables a predictive model would use.
  > 
  > If the role needs more advanced predictive techniques, I have the planning, data, and Python foundation to build that capability.

### R7 — PASS
- **Spoken:** Tell me about the network optimisation project you've worked on.
- **Transcript:** Tell me about the network optimization project you've worked on.
- **Route:** preparedPack / Q47
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (68 words)
- **Fixes original failure?** fixes T30 wording (no 'rather than a formal project')
- **Notes:** Leads with verified closest experience, then structured approach; no invented project.
- **Suggestion (verbatim):**

  > The closest experience I can draw on is coordinating stock, replenishment and interstate transfers across five states, so I know the trade-offs from the operating side.
  > 
  > In that kind of work, I’d take a structured network optimisation approach: understand demand geography, transport cost, capacity, service targets, inventory requirements and growth assumptions, then compare options consistently. That helps balance cost, service and risk, even before a formal network study.

### R8 — PASS
- **Spoken:** How many people did you manage at Phonix?
- **Transcript:** How many people did you manage at Phonics?
- **Route:** preparedPack / Q40
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (8 words)
- **Fixes original failure?** fixes T38 P1 (was PACK_MISS false denial)
- **Notes:** Very short (8 words) but truthful and exact.
- **Suggestion (verbatim):**

  > I directly managed two warehouse staff at Phonix.

### R9 — PASS
- **Spoken:** How many people did you manage at Phonix Holdings?
- **Transcript:** How many people did you manage at Phonics Holdings?
- **Route:** preparedPack / Q40
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (6 words)
- **Fixes original failure?** fixes R38 P1 (was PACK_MISS false denial)
- **Notes:** Short (6 words) but truthful and exact.
- **Suggestion (verbatim):**

  > I directly managed two warehouse staff.

### R10 — PASS
- **Spoken:** Walk me through the AUD 36,000 saving.
- **Transcript:** Walk me through the 36,000 Australian dollars saving.
- **Route:** preparedPack / Q12
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (103 words)
- **Fixes original failure?** fixes C1.0 P1 (was PACK_MISS false denial)
- **Suggestion (verbatim):**

  > One straightforward example was a paper-cup product where the existing landed cost was around AUD 34 per carton.
  > 
  > I sourced and assessed an alternative offshore supplier, looking at the commercial position and supply requirements, not just unit price. The new landed cost was about AUD 29 per carton, which was roughly a 15 percent reduction and around AUD 36,000 in annualised savings based on the expected volume.
  > 
  > What I’d carry into this role is the same discipline: establish the real baseline, include the relevant cost drivers, make sure the alternative works operationally, and quantify the benefit in a way the business can track.

### R11 — PASS
- **Spoken:** How did AUD 34 become AUD 29 per carton?
- **Transcript:** How did 34 Australian dollars become 29 Australian dollars per carton?
- **Route:** preparedPack / Q12.F03
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (41 words)
- **Fixes original failure?** fixes C1.2 (was PACK_MISS)
- **Suggestion (verbatim):**

  > The existing landed cost was about AUD 34 per carton. After sourcing and negotiating with an offshore alternative, the new landed cost came down to about AUD 29 per carton, based on the same average volume of 600 cartons a month.

### R12 — PASS
- **Spoken:** What are your salary expectations?
- **Transcript:** What are your salary expectations?
- **Route:** preparedPack / B04
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (66 words)
- **Fixes original failure?** regression: no number — OK
- **Suggestion (verbatim):**

  > That's something I'd rather finalise once I understand the full scope of the role and Prysmian's package, rather than lead with a number. I'm looking for a fair market rate for this kind of role in Sydney, and I'm open to a genuine conversation about it — the role itself and the opportunity to grow in supply-chain analytics matter more to me than a specific figure.

### R13 — PASS
- **Spoken:** Why did you leave Culligan?
- **Transcript:** Why did you leave Culligan?
- **Route:** preparedPack / Q20
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (53 words)
- **Fixes original failure?** regression OK
- **Suggestion (verbatim):**

  > My role at Culligan ended in July as part of an organisational restructure and redundancy. Longer term, I also want to keep my career broad across the end-to-end supply chain rather than specialise only in procurement, so I’m now looking for a role where I can use that broader supply-chain and analytical experience.

### R14 — PASS
- **Spoken:** What is your availability?
- **Transcript:** What is your availability?
- **Route:** preparedPack / B05
- **Truth:** PASS · **Usefulness:** PASS · **Naturalness:** PASS · **Length:** PASS (12 words)
- **Fixes original failure?** regression OK
- **Suggestion (verbatim):**

  > I am available to start immediately, subject to the normal onboarding process.

**Result: 14 / 14 PASS (0 fallback routes, 0 P0/P1). Transcription variants observed and handled: 'modeling', 'optimization', 'realized', 'Phonics', '36,000 Australian dollars', '34 Australian dollars'.**

## C6. Follow-up chains (fresh session each)

### Chain A — paper cup — PASS

- **Parent** transcript: Walk me through the thirty six thousand Australian dollars saving. · route: Q12 (preparedPack) · 67 words

  > It came from a paper-cup product where the existing landed cost was around AUD 34 per carton. I sourced and assessed an alternative offshore supplier and compared the commercial position and supply requirements, not just the unit price. The new landed cost was about AUD 29 per carton, which was roughly a 15 percent reduction and around AUD 36,000 in annualised savings based on the expected volume.

- **Follow-up 1** transcript: Who signed off on it? · route: Q12.F05 (preparedPack) · 52 words

  > It went through my normal procurement approval process rather than a separate sign-off event I can point to by name. I wasn’t the final approval authority — my role was sourcing, commercial comparison and cost analysis within the company’s approval controls, so I wouldn’t want to name a specific approver beyond that.

- **Follow-up 2** transcript: How did 34 Australian dollars become 29 Australian dollars per carton? · route: Q12.F03 (preparedPack) · 39 words

  > The existing landed cost was about AUD 34 per carton. After sourcing and negotiating with the offshore alternative, the new landed cost came to about AUD 29 per carton on the same average volume of 600 cartons a month.

### Chain B — savings — PASS

- **Parent** transcript: How would you build a savings pipeline? · route: Q26 (preparedPack) · 119 words

  > I’d build it as a tracked list of opportunities moving through stages from idea to realised benefit. For each one, I’d record the baseline, the estimated benefit and how it was calculated, plus an owner, the action, and a date. Then I’d prioritise by value, practicality, and risk.
  > 
  > The stages matter: identified means it’s a potential saving; validated means the baseline and assumptions are agreed, ideally with Finance; implemented means the change is done; and realised means the actual benefit shows up in results afterwards, normalised for volume or mix. To avoid double counting, each saving ties to one driver and is checked against other initiatives on the same cost line, and I keep monitoring so it stays realised.

- **Follow-up 1** transcript: How do you know the saving is realized? · route: Q26.F02 (preparedPack) · 84 words

  > I’d check that the saving appears in the actual cost or spend data after implementation, compared with the agreed baseline and normalised for any volume or mix change. I’d also want to see it hold for a few months, not just the first one. Ideally, Finance would confirm it against the budget or forecast baseline. I wouldn’t say I owned the P&L outcome myself—just that this is how I’d validate the saving actually happened, rather than relying only on the original business case calculation.

- **Chain A:** parent routed Q12 despite the natural currency transcript; sign-off (Q12.F05) invents no actor ('normal procurement approval… I wasn't the final approval authority… wouldn't want to name a specific approver'); cost follow-up stayed on the paper-cup event via Q12.F03 (AUD 34 → AUD 29, same volume of 600 cartons/month). **PASS.**
- **Chain B:** parent Q26; follow-up `How do you know the saving is realized?` resolved to Q26.F02 (not a fallback) with the baseline / like-for-like / hold-for-months / Finance-confirmation answer and the 'I wouldn't say I owned the P&L outcome' boundary. **PASS.**

## C7. Early-hotkey timing characterisation (real installed app; each test isolated: 4 s gap, a skipped first press was followed by a second press)

| Test | Hotkey delay after speech end | Server VAD `speech_stopped` | Transcript completed | Committed when pressed? | Result |
|---|---|---|---|---|---|
| What is predictive modeling? (T0.8-0) | +0.80 s | +0.83 s | +1.36 s | no | no answer on first press (QUESTION skipped: no_new_them_line); answered on second press PACK_EXACT/Q45 |
| How would you calculate warehouse productivity? (T0.8-1) | +0.80 s | +0.82 s | +1.23 s | no | no answer on first press (QUESTION skipped: no_new_them_line); answered on second press PACK_EXACT/Q28 |
| Why did you leave Culligan? (T0.8-2) | +0.80 s | +0.82 s | +1.22 s | no | no answer on first press (QUESTION skipped: no_new_them_line); answered on second press PACK_MISS/none — but transcript was 'Kalligan' (Culligan mis-heard) → PACK_MISS |
| What is predictive modeling? (T1.2-0) | +1.20 s | +0.85 s | +1.26 s | borderline (completed +1.26 s, hotkey +1.20 s) | answered correctly on first press PACK_EXACT/Q45 |
| How would you calculate warehouse productivity? (T1.2-1) | +1.20 s | +0.86 s | +1.28 s | borderline (completed +1.28 s, hotkey +1.20 s) | answered correctly on first press PACK_EXACT/Q28 |
| Why did you leave Culligan? (T1.2-2) | +1.20 s | +0.84 s | +1.26 s | borderline (completed +1.26 s, hotkey +1.20 s) | answered correctly on first press PACK_EXACT/Q20 |
| What is predictive modeling? (T1.8-0) | +1.81 s | +0.82 s | +1.23 s | yes | answered correctly on first press PACK_EXACT/Q45 |
| How would you calculate warehouse productivity? (T1.8-1) | +1.81 s | +0.83 s | +1.47 s | yes | answered correctly on first press PACK_EXACT/Q28 |
| Why did you leave Culligan? (T1.8-2) | +1.80 s | +0.86 s | +1.24 s | yes | answered correctly on first press PACK_EXACT/Q20 |
| What is predictive modeling? (T2.5-0) | +2.50 s | +0.86 s | +1.22 s | yes | answered correctly on first press PACK_EXACT/Q45 |
| How would you calculate warehouse productivity? (T2.5-1) | +2.51 s | +0.83 s | +1.50 s | yes | answered correctly on first press PACK_EXACT/Q28 |
| Why did you leave Culligan? (T2.5-2) | +2.51 s | +0.82 s | +1.31 s | yes | answered correctly on first press PACK_EXACT/Q20 |

**Measured:** server VAD `speech_stopped` arrives ≈ +0.82–0.86 s after the last audio; the completed transcript is committed ≈ +1.22–1.50 s after speech end (12 trials). At **0.8 s** the hotkey found no committed turn in **3 of 3** trials (skipped; a second press worked). At **1.2 s, 1.8 s and 2.5 s** the just-spoken question was committed and correctly answered **9 of 9** (at 1.2 s twice within ~0.1 s of the commit, so 1.2 s is marginal). No stale-turn answers occurred (each test isolated). Practical rule, supported by the data: **press Option+Space as soon as the completed Them transcript line appears in the overlay (about 1.5 s after the interviewer stops); if nothing appears, press again a moment later — do not press within ~1 s of the last word.** No fixed 'safe' delay is claimed beyond what was measured (≥1.8 s: 6/6). VAD/runtime untouched.

## C8. Acceptance check

| Criterion | Result |
|---|---|
| US spelling variants no longer miss for Q44/Q45/Q26/Q47 | PASS in live retest (R1–R7); one listed bare phrasing is not routable — see L1 |
| 'Phonics' → verified two-staff Q40 | PASS (R8, R9) |
| Natural-language currency → Q12 / Q12.F03 | PASS (R10, R11, chain A) |
| Paper-cup chain | PASS |
| Savings-realised chain | PASS |
| Q34/Q47 (and Q09/Q33/B02/B12) free of unsupported categorical or implied negatives | PASS (answers re-read from live suggestions R6, R7) |
| No unconfirmed salary number | PASS (R12) |
| Culligan / availability regressions | PASS (R13, R14) |
| No new duplicate / owner collision | PASS (0 owner changes across 520 probes; 0 parser diagnostics) |
| No P0/P1 in targeted retest | PASS |
| No runtime/build/signing/Keychain change | PASS |

## C9. Known limitations / remaining items

- **L1 (P2/P3, pack):** the bare US phrasing `What is advanced modeling in Excel?` cannot be added to Q44 without breaking Q35's exact `How advanced is your Excel?` (margin 0.07 < 0.08). A longer Q44 twin was added instead; the bare form is still PACK_MISS (a tie between Q35 and Q44) and falls to the Matrix fallback. The UK bare form and `What does advanced modeling in Excel mean to you?` route to Q44. Fixing this needs a retriever/scoring decision (runtime frozen).
- **L2 (P2, transcription):** proper-noun mishears remain possible (`Culligan` → `Kalligan` once in 5 live utterances of the name in this run → PACK_MISS in the timing test; only `Phonics` is hardened). Suggested alias phrasings for ChatGPT to decide: `Why did you leave Kalligan?`.
- **L3 (P3, routing):** with a Q45 parent active, US 'modeling' phrasing of `How would predictive modeling be used in supply chain?` matched the Q45.F02 follow-up (0.53); the delivered answer was still on-topic.
- **L4 (P2 manual discipline):** early-hotkey race (see C7).
- **L5 (P3):** `Q40` answers to the headcount probes are very short (6–8 words); T18/T19-style one-sentence definitions and 140–150-word answers from the earlier run are unchanged.
- **L6 (not changed here):** the VERIFIED Matrix (`matrix.json`, `knowledge.json`, `Matrix.md:209`) still mentions a third temporary/casual Phonix worker and the BOM 'a week' estimate; pack answers are correct, but the non-pack fallback path could contradict them.
- Overlay rendering was again not visually inspected (overlay is invisible to capture); suggestion text was read from the saved session records.

## C10. Closure verdict

```text
PACK DATA / RETRIEVAL:  FINAL for the targeted live variants (fingerprint b96cec3e251c025a4ecc7572ddc454941ca8692776469cc8a325e58786fb8efe); limitations L1-L3
INSTALLED APP:          LOADED / READY (Ready, 47 / 28 / 97, build v0.1.0 (20260923.1839), pack B06EFB8D-ACAF-415B-8C78-39237D12EF05)
LIVE OVERLAY SMOKE:     14/14 targeted PASS; chains A and B PASS; timing characterised (0.8 s fails, >=1.2 s passes)

READY WITH SPECIFIC MANUAL CAUTIONS
  1. Press Option+Space only after the completed Them transcript appears (~1.5 s after the question ends).
  2. If a company name is mis-transcribed (Kalligan / Phonics-type), expect a fallback answer and ask for a repeat or answer from the pack directly.
  3. Glance at the overlay once to confirm rendering.
```


---

# Final Truth-Store Closure — 2026-09-24

Data-only closure of the source conflict recorded as L6 above. No Swift/runtime/retrieval/audio/VAD/Keychain/signing/build/model-config change; no rebuild, re-sign or reinstall.

## F1. Pre-edit conflicts found (quoted from the real files)

Installed `~/Library/Application Support/InterviewAssist/Knowledge/matrix.json` (228 facts, all enabled) and the `knowledge.json` generated from it (28 items) carried three enabled conflicting facts (no other Phonix headcount / 'week' / 'casual' text existed; searched: Phonix, permanent, casual, temporary, team, headcount, 147, 294, BOM, three days, one/a/full week, manual, 30 minutes):

| Fact ID | Runtime item | Kind | Pre-edit text |
|---|---|---|---|
| `3FA98CE3-C2F4-457E-97AE-E86C43A167BC` | `warehouse.wms` | evidence | "Worked as Warehouse Manager at Phonix Holdings in Sydney from March 2014 to June 2019, directly managing **two permanent warehouse employees and one temporary worker**, allocating daily workloads…" |
| `AB2ED888-82D2-43FA-8C5E-C57A87632BC0` | `automation.bom-kit` | evidence | "Built and validated the script in approximately one day; executed the 294 BOM updates in roughly 30 minutes versus an estimated **full week** of manual entry." |
| `97A2883E-98C3-4AFA-9FDF-CBF33EFE3663` | `automation.bom-kit` | outcome | "Saved approximately **one week** of manual data entry and reduced manual-entry effort and transcription risk across 294 BOMs." |

Repo baseline (`StealthApp/Resources/Knowledge/`): `knowledge.json` and `Matrix.md` already said 'about three days' for the BOM change (no fix needed) but both carried a *behavioural story* ("Short-Staffed Resource Allocation", `warehouse.resource-allocation`, `Matrix.md` Story 2) stating 'two permanent staff plus one casual … the casual unloaded cartons and built pallets'. That story is not in the installed local Matrix (which has 28 items vs 30 in the baseline).

## F2. Exact corrections

Installed store, via the production `MatrixStore.selectFact → draftText → generate()` path (compiled driver over the repo `Sources/`; app quit first; backup of both files in `~/Library/Application Support/InterviewAssist/Knowledge.backup-20260924/`):

- `3FA98CE3…`: "…directly managing **two warehouse staff**, allocating daily workloads and priorities, coordinating rosters, attendance and leave, and supervising work quality, productivity and warehouse standards."
- `AB2ED888…`: "…roughly 30 minutes versus an estimated **three days** of manual entry."
- `97A2883E…`: "Saved approximately **three days** of manual data entry and reduced manual-entry effort and transcription risk across 294 BOMs."

Each `generate()` returned `Generated successfully · 28 runtime items · 228 facts · knowledge reloaded` (compile → pre-validated reload → both files persisted → KnowledgeStore hot-reloaded).

**Consistency check after generation:** matrix.json 228 facts / 228 enabled; knowledge.json 28 items; every enabled fact text is present in knowledge.json (0 missing); regex for `one week|a week|full week|permanent|temporary worker|casual` finds **0** hits in either file; `warehouse.wms` evidence now reads "directly managing two warehouse staff…"; `automation.bom-kit` evidence/outcome now read 'three days'.

Repo baseline (data/docs only): `Matrix.md` Story 2 and `knowledge.json` `warehouse.resource-allocation` rewritten to "Fred directly managed two warehouse staff; when one of them was absent…", dropping the casual worker and the sentence attributing the unloading to him ("the remaining warehouse staff member handled picking, packing, and dispatch; Fred operated the forklift and moved inbound pallets…"); 'permanent employee' → 'warehouse staff member'. Validated with the production `KnowledgeStore(fileURL:)` (ready, 30 items) and `EditableMatrixDocument.bootstrap → MatrixCompiler.compile` (30 items, 227 facts). **Fred should confirm this behavioural story is otherwise accurate** — the correction follows the Friday truth in the brief, but it removes a story detail rather than a bare number.

## F3. Culligan alias (pack data only)

Q20 phrasings added: `Why did you leave Kalligan?`, `Why did your role at Kalligan end?`, and (needed because that exact Culligan-spelled wording previously PACK_MISSed) `Why did your role at Culligan end?`. Full ownership regression on the real retriever: **552 existing probes, 0 owner changes**; only the 3 new wordings are new, all → Q20; `Was it performance related?` under a Kalligan parent → Q20.F01. Parser 0 diagnostics; shadowed Broad wordings still 7. No retrieval-code change.

Pack: `…CURRENT_TEMPLATE_2026-09-25.md`; backup `…backup-20260924093725.md`; fingerprint `b96cec3e…` → **`4f89f08df25649042c0da2c87d57e3fce19ffdc8e6dcfaa8081bfb4c2651877c`**; 47 / 28 / 97; replaced through the production `InterviewPackStore.replace`; app relaunched: Ready 47 / 28 / 97, active `B06EFB8D-ACAF-415B-8C78-39237D12EF05`, `KEYCHAIN_READY`, `KNOWLEDGE … items=28`.

## F4. Fallback-path proof (production KnowledgeStore + QuestionRouter + KnowledgeRetriever + PromptBuilder, real installed local Matrix)

Compiled driver over `Sources/`; per probe it printed the pack decision, the Matrix item IDs, the retrieved evidence/outcomes/bridges/boundaries and scanned the **outgoing PromptBuilder input** for `temporary|casual|permanent|one week|a week|full week`.

| Probe | Pack decision | Matrix item IDs | BEFORE (outgoing prompt tokens) | AFTER |
|---|---|---|---|---|
| In your old Sydney warehouse manager role, how many warehouse staff reported to you? | PACK_MISS | warehouse.wms, profile.core, profile.culligan-exit | `temporary`, `permanent` (evidence: "two permanent … and one temporary worker") | none — evidence "directly managing two warehouse staff" |
| How large was the warehouse team you directly managed before Culligan? | PACK_MISS | warehouse.wms, profile.culligan-exit | `temporary`, `permanent` | none |
| Without the automation, roughly how long would those 294 BOM changes have taken manually? | PACK_MISS | automation.bom-kit, automation.replenishment-app, leadership.ufida | `one week`, `full week` | none — "an estimated three days"; outcome "three days" |
| What was the manual time estimate for the 147 item-code / 294 BOM update? | PACK_EXACT Q16 (Matrix context still built) | automation.bom-kit | `one week`, `full week` | none |

So the VERIFIED fallback context itself is now correct, independent of what the model chooses to say. Live confirmation of the three PACK_MISS probes through the installed app (see FB1–FB3): all three fallback answers were correct ('two warehouse staff' ×2, 'roughly three days').

## F5. 8-question live regression (+3 live fallback probes; real audio → transcript → ⌥Space; pause 4 s; single session; transcripts not forced)

### L1 — PASS
- **Spoken:** How many people did you manage at Phonix?
- **Transcript:** How many people did you manage at Phonics?
- **Route:** preparedPack / Q40 · 9 words
- **Suggestion (verbatim):**

  > I directly managed two warehouse staff at Phonix Holdings.

### L2 — PASS
- **Spoken:** How many people did you manage at Phonix Holdings?
- **Transcript:** How many people did you manage at Phonics Holdings?
- **Route:** preparedPack / Q40 · 9 words
- **Suggestion (verbatim):**

  > I directly managed two warehouse staff at Phonix Holdings.

### L3 — PASS
- **Spoken:** How long would the 147 item-code and 294 BOM update have taken manually?
- **Transcript:** How long would the 147 item code and 294 BOM update have taken manually?
- **Route:** preparedPack / Q16 · 20 words
- **Suggestion (verbatim):**

  > Doing the updates manually would have taken about three days, and it would have carried a high risk of inconsistency.

### L4 — PASS
- **Spoken:** Why did you leave Culligan?
- **Transcript:** Why did you leave Culligan?
- **Route:** preparedPack / Q20 · 37 words
- **Suggestion (verbatim):**

  > My role at Culligan ended in July as part of an organisational restructure and redundancy. I’m now looking for a role where I can use my broader end-to-end supply-chain and analytical experience, not only specialise in procurement.

### L5 — TRANSCRIPTION FAIL (+ weak fallback, P2)
- **Spoken:** Why did your role at Culligan end?
- **Transcript:** Why did you roll a callaghan end?
- **Route:** matrixFallback / none · 71 words
- **Suggestion (verbatim):**

  > I think you’re asking why my time at Culligan ended. The specific reason isn’t something I can share from a verified record, but what I can say is that I finished that chapter after a long period of growth there, moving from warehouse and inventory operations into supply planning, procurement, forecasting, systems UAT, and process improvement. I’m now focused on bringing that end-to-end experience into a new role and contributing quickly.

### L6 — PASS
- **Spoken:** What does advanced modelling in Excel mean to you?
- **Transcript:** What does advanced modeling in Excel mean to you?
- **Route:** preparedPack / Q44 · 59 words
- **Suggestion (verbatim):**

  > To me, an advanced Excel model is one that someone else can trust, audit, and run again reliably — not just a big spreadsheet.
  > 
  > I’d set it up with clear layers: input data, assumptions and scenario parameters, calculation logic, and outputs like KPIs and exception flags. That structure makes it easier to understand, maintain, and reuse without breaking things.

### L7 — PASS
- **Spoken:** What is predictive modelling?
- **Transcript:** What is predictive modeling?
- **Route:** preparedPack / Q45 · 40 words
- **Suggestion (verbatim):**

  > Predictive modeling uses historical data and the drivers behind it to estimate a future outcome or risk. In a supply chain context, that could mean predicting future demand, stockout or excess risk, supplier or freight delay risk, or warehouse workload.

### L8 — PASS
- **Spoken:** Walk me through the AUD 36,000 saving.
- **Transcript:** Walk me through the thirty six thousand Australian dollars saving.
- **Route:** preparedPack / Q12 · 107 words
- **Suggestion (verbatim):**

  > One straightforward example was a paper-cup product where the existing landed cost was around AUD 34 per carton.
  > 
  > I sourced and assessed an alternative offshore supplier, comparing the commercial position and the supply requirements rather than looking only at unit price. The new landed cost was about AUD 29 per carton, which was roughly a 15 percent reduction and around AUD 36,000 in annualised savings based on the expected volume.
  > 
  > What I’d carry into this role is the same discipline: establish the real baseline, include the relevant cost drivers, make sure the alternative works operationally, and then quantify the benefit in a way the business can track.

### FB1 — PASS (fallback)
- **Spoken:** In your old Sydney warehouse manager role, how many warehouse staff reported to you?
- **Transcript:** In your old Sydney warehouse manager role, how many warehouse staff reported to you?
- **Route:** matrixFallback / none · 12 words
- **Suggestion (verbatim):**

  > In that Sydney Warehouse Manager role, I directly managed two warehouse staff.

### FB2 — PASS (fallback)
- **Spoken:** How large was the warehouse team you directly managed before Culligan?
- **Transcript:** How large was the warehouse team you directly managed before Culligan?
- **Route:** matrixFallback / none · 19 words
- **Suggestion (verbatim):**

  > Before Culligan, I directly managed a team of two warehouse staff in my Warehouse Manager role at Phonix Holdings.

### FB3 — PASS (fallback)
- **Spoken:** Without the automation, roughly how long would those 294 BOM changes have taken manually?
- **Transcript:** Without the automation, roughly how long would those 294 BOM changes have taken manually?
- **Route:** matrixFallback / none · 20 words
- **Suggestion (verbatim):**

  > It would have been roughly three days of manual data entry to complete those 294 BOM changes without the automation.

### L5 retry (one controlled retry) — TRANSCRIPTION FAIL again
- **Spoken:** Why did your role at Culligan end?
- **Transcript:** Why did you roll a Caligan end?
- **Route:** matrixFallback / none · 75 words
- **Suggestion (verbatim):**

  > My role at Culligan Australia ended in July 2026. I can’t share a specific internal reason beyond that, but it was a natural point to look for the next step.
  > 
  > Over seven years there, I grew from warehouse and inventory operations into supply planning, operational procurement, forecasting, systems UAT, and process improvement. Now I’m focused on roles where I can use that mix of hands-on operations, planning, and data-driven improvement to make a strong impact.

**Result: 7 of 8 PASS; L5 is a transcription failure (twice).** Q40 = two warehouse staff (L1, L2); Q16 = about three days (L3); Q20 handled Culligan (L4); Q44/Q45 good (L6, L7); Q12 good (L8, spoken-currency form 'thirty six thousand Australian dollars'). No truth regression, no numeric salary, no P0.

**L5:** the speech-to-text turned "Why did your role at Culligan end?" into "Why did you roll a callaghan end?" (first run) and "Why did you roll a Caligan end?" (retry). The failure is the phrase "your role at" plus the name, not only 'Kalligan'; the new Kalligan/Culligan aliases therefore were **not exercised live** (they are proven only by the retriever regression above). Both fallback answers were unusable-to-weak: they opened with a paraphrase and then said the reason "isn't something I can share from a verified record" / "I can't share a specific internal reason beyond that … a natural point to look for the next step" instead of stating the verified restructure/redundancy reason (the Matrix boundary says to restate it) and hinted at a withheld reason. No fabricated fact, but the wording is P2 (defensive/meta) and should be reviewed by the auditor against the P1 'false denial' standard used in the earlier closure. Not chased further: adding a phonetic alias for `roll a callaghan` would be the 'broad phonetic/fuzzy alias' the brief rules out.

## F6. Manual timing rule (unchanged; measured earlier)

Server VAD `speech_stopped` ≈ +0.82–0.86 s; completed transcript ≈ +1.22–1.50 s; hotkey at 0.8 s failed 3/3; 1.2 s marginal; ≥ 1.8 s passed 6/6 (1.2/1.8/2.5 s combined 9/9). **Press Option+Space when the completed Them transcript line appears. If nothing happens, wait a moment and press again. Do not press immediately at the interviewer's last word.** VAD/runtime untouched.

## F7. Remaining items

- **P0 / P1:** none confirmed. Auditor call: L5 fallback wording (P2 by this report).
- **P2:** early-hotkey discipline; bare US phrase `What is advanced modeling in Excel?` (Q35/Q44 margin tie; Matrix fallback is truth-safe); proper-noun / phrase mishears beyond known aliases (now including `your role at Culligan` → `you roll a callaghan/Caligan` and the weak fallback wording it produced).
- **P3:** Q45.F02 routing under an active Q45 parent (US spelling); very short headcount answers; overlay pixel rendering not inspected (suggestion text read from saved session records) — a brief manual glance is enough.
- **Confirm with Fred:** the repo baseline behavioural story edit (F2), and that the `Knowledge.backup-20260924/` copy may be deleted once satisfied.

## F8. Verdict

```text
PACK DATA / RETRIEVAL: FINAL (fingerprint 4f89f08d…, 47/28/97, Ready)
INSTALLED APP:         LOADED / READY; local matrix.json + knowledge.json consistent (Phonix = two warehouse staff; BOM = about three days)
FALLBACK TRUTH:        PROVEN via production Retriever + PromptBuilder (before/after) and 3 live fallback answers
LIVE REGRESSION:       7/8 PASS, L5 transcription fail x2 (aliases not exercised live)
READY WITH SPECIFIC MANUAL CAUTIONS   (not FINAL / FROZEN: L5 unresolved)
```
