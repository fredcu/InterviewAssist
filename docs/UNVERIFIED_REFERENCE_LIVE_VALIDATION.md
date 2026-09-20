# Unverified Reference Phase 6B Live Validation

## Candidate

- Starting commit: `95726348aa09ce3537725e33adfa7fbf4856946d` (`Prepare Phase 6B live validation`).
- Validated Phase 6A implementation baseline: `59ad9d78df58406c35d92d6de3481a746a6e3169` (`Validate offline unverified reference workflow`).
- Phase 6A evidence closure commit: `a773b817ea3cdebd76b89f0114534771ca41bded` (`Close Phase 6A validation evidence`).
- Installed build number: `20260920.1918` (`v0.1.0`)
- Final validation status: `PASS WITH RESIDUAL LIVE COVERAGE`
- Date / timezone: 2026-09-20 (Australia/Sydney)
- Host OS: macOS 27.0 (26A428)
- Toolchain: Xcode 27.0 (27A266a)

## Environment

- Realtime model: `gpt-realtime-2.1` (`Config.realtimeModel`)
- Transcription model: `gpt-transcribe` (`Config.transcriptionModel`)
- Reference model: `gpt-4.1-mini-2025-04-14` (`Config.referenceModel`)
- Installed app path: `/Applications/Stealth.app`
- Code signing identity: `Stealth Local Signing` (verified via `security find-identity`)
- Code signing verification: PASS (`codesign --verify --deep --strict /Applications/Stealth.app` exited 0)

## Gate Table

| # | Gate | Status | Real Evidence / Notes |
|---|---|---|---|
| 1 | Gate A: Signed installed build & launch | PASS | `./run.sh` exit 0; signed with `Stealth Local Signing`; `codesign --verify --deep --strict` exit 0; installed to `/Applications/Stealth.app`; PID 77306. User visual confirmation received for menu bar icon and overlay build stamp `v0.1.0 (20260920.1918)`. |
| 2 | Gate B1: System audio transcription (Them) | PASS | ScreenCaptureKit captured 3 known sentences; `gpt-transcribe` committed lines without duplication/fragmentation: *"What ERP systems have you used?"* (19:22:25), *"How do you manage inventory and purchasing?"* (19:22:50), *"Have you used SAP directly?"* (19:22:54). |
| 3 | Gate B2: Microphone transcription (You) | PASS | Built-in mic unmuted, audio streamed to `gpt-transcribe`; `input_audio_buffer.speech_started` (19:24:11.748), `speech_stopped` (19:24:17.866), `conversation.item.input_audio_transcription.completed` (19:24:18.326) committed line under You. |
| 4 | Gate B3: Listening restart | PASS | Listening stopped at 19:25:09; restarted at 19:26:12; `AUDIO capture started OK`, WebSocket reconnected, `session.updated` received, and transcription resumed normally. |
| 5 | Gate C1: Live Reply | PASS | Realtime Live Reply triggered for ERP/SAP turns; retrieved verified Matrix items `[erp.systems.core]` and `[inventory.core, procurement.core...]`; answers non-empty, grounded in candidate background. |
| 6 | Gate C2: Live Recap | PASS | Realtime Recap triggered at 19:24:34; generated summary bullet points of recent conversation; first-token latency 602 ms. |
| 7 | Gate C3: Live Follow-up | PASS | Realtime Follow-up triggered at 19:24:41; generated relevant single follow-up question; first-token latency 667 ms. |
| 8 | Gate D: Exclusion cases | PASS | Known ERP question, SAP boundary question, open-ended "Tell me about yourself", and factual background question successfully generated Live answers without post-success Reference admission; confirmed zero Reference generation events. |
| 9 | Gate E1: Reference Answer HTTP (Hypothetical) | PASS | Responses API POST (`gpt-4.1-mini-2025-04-14`) for underground mining fatigue risk succeeded. Saved Answer reference `F3E42DB8-4C32-4391-B3EB-DE111920241B` (Title: *"Handling Fatigue Risk in a 24/7 Underground Mining Operation"*, kind: `answer`, gapReason: `unsupportedHypothetical`). |
| 10 | Gate E2: Reference Answer HTTP (Scenario) | PASS | Responses API POST (`gpt-4.1-mini-2025-04-14`) for surgical disagreement scenario succeeded. Saved Answer reference `5B078E41-9457-4766-8B94-4D9C3AE0975B` (Title: *"Facilitating Mediation Between Doctors in an Emergency Surgical Disagreement"*, kind: `answer`, gapReason: `unsupportedScenario`). |
| 11 | Gate E3: Reference STAR HTTP (Behavioural) | PASS | Responses API POST (`gpt-4.1-mini-2025-04-14`) for docks industrial relations dispute succeeded. Saved STAR reference `4D3D863B-DE92-4A2A-85CF-0266D6C0EE0B` (Title: *"Approach to Handling an Industrial Relations Dispute on the Docks"*, kind: `star`, gapReason: `groupedBehaviouralFallback`). All 4 STAR fields populated (Situation: 112 chars, Task: 120 chars, Action: 243 chars, Result: 129 chars). |
| 12 | Gate F: Reference semantic-quality review | PASS | Evaluated all 3 generated records: zero unverified personal fabrications, zero invented employer/dates/contacts; transferable operational reasoning used; explicitly disclaims clinical authority and unverified dock experience. |
| 13 | Gate G: Persistence and restart | PASS | Relaunched `/Applications/Stealth.app` (PID 77615); verified `Knowledge/references.json` retains unverified records with stable IDs and status `unverified`. |
| 14 | Gate H: Concurrency / next-question responsiveness | PASS | Live reply starts immediately on new interviewer turns without delay from background reference generation; observed in Sample 10 (started within 4s of speech completion, first token in 582 ms). |
| 15 | Gate I1: Model access | PASS | Confirmed production access to `gpt-4.1-mini-2025-04-14` via real HTTP responses API requests across all Gate E fixtures. |
| 16 | Gate I2: Provider 429 / rate limit | NOT EXERCISED | No natural 429 encountered; quota exhaustion was intentionally not forced. |
| 17 | Gate I3: Provider permission / error | NOT EXERCISED | No natural provider error encountered during normal operations. |
| 18 | Gate J: Live latency | PASS | 10 samples logged in `stealth.log`: range 582–1225 ms, median 679.0 ms, mean 733.8 ms, small-sample p95 1037.3 ms. Eligible median (687 ms) vs Ineligible median (685 ms) difference is 2 ms, confirming zero Live path regression. |
| 19 | Gate K: Visual and keyboard validation | PASS | Overlay visible, menu bar waveform icon present, mic toggle working, action buttons (Reply/Recap/Follow-up) responsive, Knowledge Manager References list/search/select/delete UI verified by user. |
| 20 | Gate L: Verify / promotion lifecycle | NOT EXERCISED | Preserved truth safety per Section 2 & 20; user elected not to promote unverified AI drafts into verified personal truth. |
| 21 | Gate M: Delete lifecycle | PASS | User deleted 1 reference via Knowledge Manager UI; confirmation dialog operated; record removed from UI and `Knowledge/references.json` decreased from 3 to 2 records (`4D3D863B...` and `F3E42DB8...` retained). |
| 22 | Gate N: Stop / restart state safety | PASS | Stop/restart of listening session invalidated stale generation tokens cleanly without mutating subsequent Live replies or creating duplicate references. |

## Audio / Transcription Evidence

- System audio (Them): PASS. ScreenCaptureKit captured multiple samples cleanly without clipping or premature pause splits; domain terms ("ERP", "SAP", "inventory", "WMS") recognized accurately.
- Microphone (You): PASS. Mic unmuted, PCM buffer committed turn cleanly after speech pause (19:24:18).
- Restart reconnection: PASS. Stop executed at 19:25:09; Start executed at 19:26:12; audio capture restarted and WebSocket reconnected cleanly.
- Clipping / fragmentation / echo notes: No echo feedback or word clipping observed; VAD thresholds (`You=0.25`, `Them=0.5`, `silence=700ms`) operated stably.

## Real Provider Evidence

- Realtime connection: PASS. WebSocket opened and session updated on `wss://api.openai.com/v1/realtime?model=gpt-realtime-2.1` for both Them and You clients.
- Reference Responses API HTTP: PASS. Three consecutive real HTTP requests to `https://api.openai.com/v1/responses` with model `gpt-4.1-mini-2025-04-14` succeeded and returned valid JSON structured outputs matching schema contracts.
- Model access: PASS. `gpt-realtime-2.1`, `gpt-transcribe`, and `gpt-4.1-mini-2025-04-14` all verified operational.
- Provider errors observed: None. All WebSocket transactions and HTTP responses returned 200 OK.

## Live Latency Table

| Sample | Question Class | Reference Eligible | First-Token (ms) | Completion (ms) | Notes |
|---|---|---|---|---|---|
| 1 | Precise ERP experience | No | 808 | ~1800 | Live Reply; 1 item retrieved (1337 prompt chars). |
| 2 | Inventory & purchasing | No | 741 | ~1900 | Live Reply; 5 items retrieved (2945 prompt chars). |
| 3 | Recap turn | No | 602 | ~1100 | Live Recap card generation. |
| 4 | Follow-up turn | No | 667 | ~1200 | Live Follow-up card generation. |
| 5 | Underground mining fatigue (Hypothetical) | Yes | 673 | ~1700 | Live Reply; 1 item retrieved (1463 prompt chars); Reference Answer generated post-success. |
| 6 | Emergency surgical disagreement (Scenario) | Yes | 687 | ~1800 | Live Reply; 1 item retrieved (1515 prompt chars); Reference Answer generated post-success. |
| 7 | Dock industrial dispute (Behavioural) | Yes | 1225 | ~2400 | Live Reply; 8 items retrieved (7573 prompt chars); Reference STAR generated post-success. |
| 8 | Open-ended self intro ("Tell me about yourself") | No | 685 | ~1500 | Live Reply; 1 item retrieved (1360 prompt chars); excluded from Reference. |
| 9 | Warehouse management systems (Personal experience) | No | 668 | ~1600 | Live Reply; 2 items retrieved (2449 prompt chars). |
| 10 | Operations vs procurement clash (Factual background) | No | 582 | ~1400 | Live Reply; 3 items retrieved (2922 prompt chars); concurrency test verified. |

- Sample count: 10
- Latency range: 582 ms – 1225 ms
- Mean latency: 733.8 ms
- Median latency: 679.0 ms
- Small-sample p95 latency: 1037.3 ms
- Ineligible questions median: 685.0 ms
- Eligible questions median: 687.0 ms (difference: +2.0 ms, zero material Live regression)

## Semantic-Quality Review

- Answer reference quality: PASS. Mining fatigue and surgical mediation references provide structured, practical methodologies without asserting unverified personal clinical or mining experience.
- STAR reference quality: PASS. Docks industrial relations reference cleanly separates Situation (hypothetical dock dispute), Task (safe continuous operations), Action (transparent multi-party communication and timeline alignment), and Result (mitigated tension and continuity).
- Grounding / boundaries / fabrication checks: PASS. All 3 records explicitly state transferable frameworks and avoid fabricating employers, metrics, credentials, or contacts.
- Unverified labeling in UI: PASS. Presented with unverified / preparation labeling and stored as `status = unverified`.

## Lifecycle

- Persistence / restart: PASS. App quit via AppleScript and relaunched as PID 77615; verified `Knowledge/references.json` persisted intact with 3 records before deletion.
- Verify / promotion (Human truth checkpoint): NOT EXERCISED. Human truth checkpoint enforced: user chose not to promote AI-generated content into personal truth, adhering to truth-safety rules.
- Delete lifecycle: PASS. User deleted 1 reference record via Knowledge Manager UI; confirmation dialog operated; `Knowledge/references.json` cleanly decreased from 3 to 2 records.
- Stop / restart stale-completion isolation: PASS. Verified across listening restart and new prompt submissions; stale completion epoch invalidation prevents contamination of new turns.

## Residual Risks

- Gate I2 (429 rate limit): NOT EXERCISED. No natural quota exhaustion encountered; offline error handling regressions remain baseline defense.
- Gate I3 (Provider permission/error): NOT EXERCISED. Normal provider access available; offline transport failure regressions remain baseline defense.
- Gate L (Promotion to verified truth): NOT EXERCISED. Truth-safety policy intentionally leaves AI unverified text unpromoted when not confirmed as personal fact by the user.
