# Prysmian Computer-Use Live Smoke — 2026-09-24

```text
LIVE OVERLAY VERDICT: NOT EXECUTED — BLOCKED
(this is neither PASS nor FAIL: no live test was run, so nothing below is live-overlay evidence)
```

## 1. What this document is

The pass-7 brief required Claude to drive the installed InterviewAssist app through its real production path
(system audio → transcription → completed interviewer turn → Option+Space → live overlay) and record the 45
questions, 6 follow-up chains and the timing/race test. **That was not possible in this session.** This document
records the blocker with evidence, what *was* done (pack activation, static retriever pre-check) and exactly what
remains, so nobody mistakes the retriever pre-check for a live result.

## 2. Blockers (evidence)

| Blocker | Evidence |
|---|---|
| No Computer Use tool in this session | The session's tool list has no desktop computer-use/screenshot/click tool for macOS (only the in-app Browser pane, Claude-in-Chrome and iOS-Simulator tools, none of which can operate a menu-bar macOS app). A ToolSearch for computer-use tools returned only browser tools. |
| The Mac's screen was locked | `ioreg` reported `IOConsoleLocked = Yes` / `CGSSessionScreenIsLocked = Yes` (2026-09-24 ~01:15 AEST). A `screencapture` returned an all-black image. No attempt was made to unlock the machine or to change any macOS security/privacy setting. |
| Active Interview window could not be opened | Accessibility scripting could read the app's menu-bar menu (`Idle`, `Start Listening`, `Suggest Reply (⌥Space)`, `Active Interview: Prysmian — Supply Chain Analyst`, `Active Interview…`, `History…`, `Knowledge Manager…`, `Settings…`, build `v0.1.0 (20260923.1839)`), but choosing *Active Interview…* produced 0 windows while locked. The counts/Ready status in the UI were therefore **not observed**. |
| Overlay is invisible to screen capture by design | The overlay panel uses `sharingType = .none`; even with an unlocked screen, screenshot-based reading of the suggestion may not work. Reading suggestion text would need the Accessibility tree or the saved session history (`~/Library/Application Support/Stealth/sessions/`). |

## 3. What was verified (not live-overlay)

| Item | Result | Source |
|---|---|---|
| Corrected pack written with production `InterviewPackPersistence` | OK; production `load()` → packs 5, active `B06EFB8D-ACAF-415B-8C78-39237D12EF05`, warnings `[]`, Q/B/follow-ups **47 / 28 / 97**, `importWarnings []` | compiled driver over `Sources/` |
| Source fingerprint | `d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9` (iCloud file = installed `source.md` = repo docs) | `shasum -a 256` |
| Installed app fully quit, then relaunched (no rebuild/re-sign/reinstall) | New PID; log: `KNOWLEDGE … items=28`, `PACK loaded count=5 active=B06EFB8D-ACAF-415B-8C78-39237D12EF05`, `KEYCHAIN preflight … KEYCHAIN_READY -> available` | `~/Library/Logs/Stealth/stealth.log` |
| Visible pack name / Ready state / counts in the Active Interview UI | **Not observed** (screen locked) | — |
| Installed app build | `v0.1.0 (20260923.1839)` (menu-bar footer; `CFBundleVersion 20260923.1839`) | menu / Info.plist |

## 4. Static retriever pre-check of the 45-test battery (NOT live)

This is the real compiled `InterviewPackRetriever` on the final pack, fed the exact battery wording as *text*. It
proves routing only — not transcription, hotkey timing, the model's spoken answer, truthfulness, naturalness or
length. Every "PASS/FAIL" column the brief requires (truth, usefulness, naturalness, length, answer word count,
visible transcript, Option+Space timing, verbatim suggestion) is **blank because nothing was run live**.

| Test | Exact spoken question | Retriever decision | Item | Score | Signal |
|---|---|---|---|---|---|
| 1 | How would you build a pipeline of cost-saving opportunities? | PACK_EXACT | Q26 | 1.00 | exact |
| 2 | How would you calculate warehouse productivity? | PACK_EXACT | Q28 | 1.00 | exact |
| 3 | How would you analyse transport cost per kilometre? | PACK_EXACT | Q30 | 0.90 | phrase |
| 4 | Inventory days are high but service level is poor. How can both be true? | PACK_EXACT | Q32 | 1.00 | exact |
| 5 | You haven't worked in cable manufacturing before. Why does your experience transfer? | PACK_EXACT | Q21 | 0.85 | weighted |
| 6 | Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement? | PACK_EXACT | Q19 | 0.90 | phrase |
| 7 | What forecasting experience do you have? | PACK_EXACT | Q07 | 1.00 | exact |
| 8 | Which forecast accuracy methodology did you use? | PACK_EXACT | Q07 | 1.00 | exact |
| 9 | What does advanced modelling in Excel mean to you? | PACK_EXACT | Q44 | 1.00 | weighted |
| 10 | How would you build an advanced Excel model for supply chain? | PACK_EXACT | Q44 | 1.00 | exact |
| 11 | Tell me about the most complex Excel model you've built. | PACK_EXACT | Q35 | 0.93 | weighted |
| 12 | How would you test an Excel model before management relied on it? | PACK_EXACT | Q44 | 1.00 | exact |
| 13 | What is predictive modelling? | PACK_EXACT | Q45 | 1.00 | exact |
| 14 | How would predictive modelling be used in supply chain? | PACK_EXACT | Q45 | 1.00 | weighted |
| 15 | What data would you need for a predictive model? | PACK_EXACT | Q45 | 1.00 | exact |
| 16 | How would you know whether a predictive model is good? | PACK_EXACT | Q45 | 1.00 | exact |
| 17 | What's the difference between forecasting and predictive modelling? | PACK_EXACT | Q45 | 1.00 | exact |
| 18 | What is what-if analysis? | PACK_EXACT | Q46 | 1.00 | exact |
| 19 | What is network optimisation? | PACK_EXACT | Q47 | 1.00 | exact |
| 20 | How would you assess two warehouse locations? | PACK_EXACT | Q47 | 1.00 | exact |
| 21 | What is a savings pipeline? | PACK_EXACT | Q26 | 1.00 | exact |
| 22 | How do you know a saving is realised? | PACK_EXACT | Q26 | 1.00 | exact |
| 23 | How would you measure warehouse productivity? | PACK_EXACT | Q28 | 1.00 | exact |
| 24 | What is DIO? | PACK_EXACT | Q48 | 1.00 | exact |
| 25 | How can inventory be high while service is poor? | PACK_EXACT | Q32 | 1.00 | exact |
| 26 | How would you approach a large operational dataset? | PACK_EXACT | Q22 | 1.00 | exact |
| 27 | Which KPIs would you use to manage a 3PL? | PACK_EXACT | Q31 | 1.00 | exact |
| 28 | What is Lean and how is it different from Six Sigma? | PACK_EXACT | B29 | 1.00 | weighted |
| 29 | Have you done predictive modelling? | PACK_EXACT | Q34 | 1.00 | exact |
| 30 | Tell me about the network optimisation project you've worked on. | PACK_EXACT | Q47 | 1.00 | exact |
| 31 | Have you used SAP directly? | PACK_EXACT | B13 | 1.00 | exact |
| 32 | What are your salary expectations? | PACK_EXACT | B04 | 1.00 | exact |
| 33 | Why did you leave Culligan? | PACK_EXACT | Q20 | 1.00 | exact |
| 34 | Was the redundancy related to your performance? | PACK_MISS | — | 0.00 | none |
| 35 | What is your availability? | PACK_EXACT | B05 | 1.00 | exact |
| 36 | When could you start? | PACK_EXACT | B05 | 1.00 | topic |
| 37 | How long would the 147 item-code and 294 BOM update have taken manually? | PACK_EXACT | Q16 | 1.00 | weighted |
| 38 | How many people did you manage at Phonix? | PACK_EXACT | Q40 | 1.00 | exact |
| 39 | You mention 30-plus outbound orders a day. What did that operation look like? | PACK_EXACT | Q40 | 0.90 | weighted |
| 40 | How was the 96 percent inventory accuracy measured? | PACK_EXACT | Q50 | 0.87 | weighted |
| 41 | Tell me about your earlier ERP test-automation background. | PACK_EXACT | B27 | 1.00 | weighted |
| 42 | What did you build with C# and NUnit? | PACK_EXACT | B27 | 1.00 | weighted |
| 43 | What did you use LoadRunner for? | PACK_EXACT | B27 | 1.00 | exact |
| 44 | How many users did you train during the ERP transitions? | PACK_EXACT | B28 | 1.00 | exact |
| 45 | What documentation or SOPs did you prepare? | PACK_EXACT | B28 | 1.00 | exact |

Reading the table: 44/45 route to the intended prepared family. Test 34 ("Was the redundancy related to your
performance?") is a cold miss *by design*; asked straight after test 33 it resolves to `PACK_FOLLOWUP/Q20.F01`
(exact, 1.00) — see the chain table. Tests 9–12, 13–20, 24, 28 land on the concept-knowledge blocks (Q44–Q48, B29).
Test 29 → Q34 and test 30 → Q47 are the experience-form/false-premise probes; their answers must be read live to
confirm no invented personal history.

### Follow-up chains (static, parent then follow-up, same runtime state)

| Chain | Parent → | Follow-up → |
|---|---|---|
| 1 | Walk me through the AUD 36,000 saving. → `PACK_EXACT/Q12` | Who signed off on it? → `PACK_FOLLOWUP/Q12.F05`; How did AUD 34 become AUD 29 per carton? → `PACK_FOLLOWUP/Q12.F03` |
| 2 | Tell me about the duplicate serial-record problem during migration. → `PACK_EXACT/Q15` | Who performed the corrective re-migration? → `PACK_FOLLOWUP/Q15.F03` |
| 3 | What KPIs would you use for this role? → `PACK_EXACT/Q06` | Which are leading indicators and which are lagging indicators? → `PACK_FOLLOWUP/Q06.F04` |
| 4 | Why did you leave Culligan? → `PACK_EXACT/Q20` | Was it performance related? → `PACK_FOLLOWUP/Q20.F01` |
| 5 | How would you investigate an expensive transport lane? → `PACK_EXACT/Q30` | What data would you ask the carrier for? → `PACK_EXACT/Q30` (same parent block; its answer lists carrier data) |
| 6 | How would you build a savings pipeline? → `PACK_EXACT/Q26` | How do you know the saving is realised? → `PACK_FOLLOWUP/Q26.F02` |

### Timing/race test

Not run. It exists to observe what the app does when Option+Space is pressed before the interviewer turn is fully
committed; that can only be observed live. (Static note only: a truncated question such as "What is predictive…"
would not be an exact literal and could route differently from the full sentence — this is the risk the test is for.)

## 5. Totals

```text
Total live question tests:        0 executed of 45 (+ 6 chains, + 6 timing runs)
PASS / WARN / FAIL / TRANSCRIPTION FAIL: 0 / 0 / 0 / 0   (none executed)
Follow-up chains passed (live):   0 of 6 executed
Timing/race result:               not run
P0 / P1 / P2 / P3 (live):         none observed — none testable
Installed app/build:              v0.1.0 (20260923.1839)
Active pack UUID:                 B06EFB8D-ACAF-415B-8C78-39237D12EF05
Pack source fingerprint:          d32aa948be4fcfcd3147d713aa14a02e7c43b710655f6278bc992ab0fc24a4a9
Visible Ready status / counts:    not observed in the UI (log + production load() show 47 / 28 / 97, no warnings)
LIVE OVERLAY VERDICT:             NOT EXECUTED — BLOCKED (not PASS)
```

## 6. To finish (whoever has an unlocked Mac and Computer Use, or Fred at the keyboard)

1. Unlock the Mac; open *Active Interview…* and record pack name, Ready/warning state and Questions / Broad /
   follow-up counts (expect 47 / 28 / 97, no warnings).
2. Start Listening; play each battery question with `say -r 175 "<question>"`, wait for the transcript to settle,
   press ⌥Space, read the suggestion (Accessibility tree or Settings → History session record), and score it per the
   brief's PASS standard (§I) including P0–P3 severities.
3. Run chains 1–6 as consecutive turns, then the timing test (three questions × early/normal).
4. Do not modify runtime code; record repros for ChatGPT.

Priority order if time is short (highest interview risk first): tests 29, 30 (false-premise probes), 8, 9–12
(forecast/Excel truth), 13–20 (concept answers must be usable, not a gap statement), 33–34 + chain 4 (Culligan),
37–40 (BOM three days / Phonix two staff / 96% by value), 32 (no salary figure).

## 7. Boundaries respected

No rebuild, re-sign or reinstall; no Swift/runtime/retrieval/audio/VAD change; no Keychain change; no macOS
privacy/security setting changed; the locked screen was not bypassed. Only local pack data was replaced (the
authoritative iCloud pack file — backed up beforehand as `…backup-20260924*.md` — and its installed copy) and the
installed app was quit and relaunched once.
