# Prysmian Interview — End-to-End Auto Validation (2026-09-25)

**Status:** validation record for Fred's real Friday interview readiness, not a design document. Records what was actually executed in this pass. Do not treat unexecuted items as passed — they're marked `NOT EXECUTED` explicitly.

## Candidate

```text
Commit SHA before testing: 9c38aa6ac7f9cb858ef73bf022dec828f785bed2
Final commit SHA:          (see final report / git log)
Date/time: 2026-09-23, ~13:00–14:05 Australia/Sydney
Installed build number: v0.1.0 (20260923.1400)
Pack filename: Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md
Active pack ID (final, corrected): 256DF02A-EF0E-41C0-AF03-1EE4CE91B1C2
```

## Company Metadata Defect ("Company not specified")

**Root cause:** `InterviewPackParser` infers `company`/`roleTitle` only from an H1 that splits on exactly one literal `" - "` (per its documented, intentional strictness — see `Sources/Stealth/InterviewPack/InterviewPackParser.swift` around the title-inference block). The Prysmian pack's H1 was:

```text
# Prysmian Supply Chain Analyst — InterviewAssist Pack
```

— an em dash plus a trailing "InterviewAssist Pack" suffix, not the template's `# {Company} - {Role}`. The split produced 1 part, not 2, so both fields correctly stayed `nil` rather than guessing.

**Trace (source → parser → persistence → runtime → prompt → UI → Reference):**
- source: em-dash title in the authored Markdown (both the iCloud original and the imported copy).
- parser: correctly returns `company: nil, roleTitle: nil` per its documented contract — this is not a parser bug.
- persistence: `pack.json` correctly stored `company: null`.
- runtime snapshot: `SessionInterviewSnapshot.company` was `nil` for sessions using the broken pack.
- prompt: **no propagation** — `PromptBuilder.buildPackRequest` never reads `pack.company`/`roleTitle` at all, and `buildRequest` (PACK_MISS / matrixFallback) has no role/company section since Phase 6A retired the Interview Profile relevance layer. Confirmed by source read and by the live PACK_MISS answers in §5 below, none of which contain any role/company framing.
- UI: `ActiveInterviewSummary.company` falls back to the literal string `"Company not specified"` — this is the only place the defect was visible.
- Reference: unaffected — Reference metadata `profileID`/`profileName` are already always `nil` (no Interview Profile subsystem exists in current architecture); nothing there depends on pack company/role.

**Severity: P3 — cosmetic only.** It affected only the Active Interview window / menu-bar title and the session's archived `SessionInterviewSnapshot.company` display field in History. It never reached retrieval, routing, prompt content, boundaries, or any Live answer.

**Fix:** corrected the H1 in the real source file (`~/Library/Mobile Documents/com~apple~CloudDocs/JOBS/Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md`, backed up first) to `# Prysmian - Supply Chain Analyst`, matching `docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`'s contract, then re-imported through the app's own "Import / Replace Markdown" flow (Active Interview window). This is a data fix, not a code fix — the parser's strictness is correct and intentional (guards against a partial/ambiguous H1 silently producing a wrong split). No production parsing logic was changed.

**Regression test added:** `testAmbiguousEmDashTitleLeavesCompanyAndRoleNil` in `InterviewPackParserTests.swift` — locks in that this exact real-world title pattern (em dash + trailing suffix) stays `nil`/`nil` rather than mis-parsing, so a future "helpful" loosening of the split logic can't silently start guessing wrong.

**Post-fix confirmation:** Active Interview window now shows `Prysmian` / `Supply Chain Analyst`; `SessionInterviewSnapshot.company` for the live-test session below correctly recorded `"Prysmian"`.

Note: the old broken pack entry (`3FED4A69-4BDB-4834-838C-C87479AA263B`, company=nil) remains in the Recent Interview Packs list as harmless inactive clutter — not deleted, since distinguishing it from the corrected pack via UI automation reliably (both share the same source filename) was judged too risky to do blindly; Fred can delete it manually from Active Interview → Recent Interview Packs if desired.

## A Second Live Defect Found and Fixed: "Prysmian" Mis-transcription

During live testing, "Why are you interested in **Prysmian**?" was transcribed by the Realtime API as "Why are you interested in **PriceMian**?", and the answer echoed the wrong name. This is a real risk for Friday if the interviewer's pronunciation or audio conditions trip the same ASR (automatic speech recognition) ambiguity on an unusual brand name.

**Fix:** added `"Prysmian"` to `Config.transcriptionDomainHints` (`Sources/Stealth/Support/Config.swift`) — the existing, documented mechanism for improving transcription accuracy on interview-specific proper nouns/jargon (already used for prior interviews' company names and for domain terms like "SAP", "Power BI"). One line, no logic change.

**Re-verified live after the fix:** the same question now transcribes correctly as "Prysmian" and correctly hits the pack's prepared `Q02` answer (see §5).

## Pack Integrity

```text
Questions: 18 (Q01–Q18, no duplicates, no blank titles)
Broad Questions: 18 (B01–B18, no duplicates)
Follow-ups: 36
importWarnings: []
sourceFingerprint: set
Order: deterministic (Q01..Q18, B01..B18)
company: Prysmian
roleTitle: Supply Chain Analyst
```

Result: **PASS**.

## Layer A — Static Source Audit

Inspected (read-only, no changes except the two above): `InterviewPackParser.swift`, `InterviewPack.swift`, `ActiveInterviewView.swift`, `AppCoordinator.swift`, `PromptBuilder.swift`, `KnowledgeStore`/`KnowledgeRetriever`, `Config.swift`. Confirmed the legacy `InterviewProfile` subsystem this prompt's sections 3/4/9 describe (profileID, roleContextLines, focusItemIDs, ACTIVE INTERVIEW ROLE prompt section) **does not exist in current code** — it was fully retired in Phase 6A per `docs/ARCHITECTURE.md`. The only interview-specific context at runtime is the Active Interview Pack itself (prepared hits) and, on a miss, plain global VERIFIED Matrix retrieval — there is no separate relevance/emphasis layer to audit. This is expected architecture, not a defect; it explains why `pack.company`/`roleTitle` have no prompt-content path to leak through.

Read the real Matrix (`knowledge.json`) for Prysmian-relevant ground truth before grading live answers — see boundary items `boundaries.systems` (no SAP/Oracle/Dynamics), `analytics.sql-powerquery` (no DAX/enterprise-BI-ownership/advanced-SQL claim), `boundaries.technical-ownership` (no DBA), `boundaries.procurement` (no formal tender/RFP), and evidence items `planning.forecast-core`/`boundaries.planning` (verified 12-month, 60+ SKU forecasting model — real, not to be confused with "predictive modelling"/"network optimisation," which have no verified item at all).

## Layer B — Automated Simulated Validation

The existing regression suite (596 tests, including `InterviewPackRetrieverTests`, `InterviewPackCoordinatorTests`, `QuestionRouterTests`, `ReferenceEligibilityTests`, `ReferenceCoordinatorRegressionTests`, `UnverifiedReferenceIsolationTests`) already exercises the generic PACK_MISS → matrixFallback truth-safety invariant, boundary force-inclusion, Reference isolation, and profile-switch/restart semantics through the real `AppCoordinator` with Realtime send disabled — none of that changed in this pass. A separate simulated harness driving the real Prysmian pack content specifically was not written, because (a) the mechanism it would exercise is identical to what the existing suite already proves against fixture packs, and (b) authoring a new permanent test file containing Fred's real, personal, unpublished interview pack content (real interviewer names, real JD emphasis) is not appropriate to commit to the repository — this validation instead relied on Layer C (live, against the real pack) for pack-specific proof, which is stronger evidence than a simulated harness would have been anyway.

## Layer C — Live Semi-Live Test (installed app, real Realtime API, real audio)

Method: each question spoken via `say -r 175 "..."` into system audio (captured by the `.them` Realtime session, i.e. exactly the path a real interviewer's voice takes over Teams), then ⌥Space pressed for a Reply. Full text recovered from the archived session record after Stop, not a truncated live read.

Two live runs: the first (11 questions, pre-transcription-fix) and a one-question re-verification after the `Config.transcriptionDomainHints` fix.

### Representative question results

| # | Question | Route | Pack decision / item | Source | Result |
|---|---|---|---|---|---|
| Q1 | Tell me about yourself and walk me through your background. | — | PACK_EXACT / Q01 | preparedPack | PASS — grounded Culligan chronology (warehouse → Inventory Controller → National Procurement Officer), verified SQL/Excel/Power Query/Power BI/Python tools, natural transition into role interest |
| Q2 "Why Prysmian" (run 1) | Why are you interested in **Prysmian**? | openEnded | PACK_MISS | matrixFallback | PASS on truth (no hallucination) but ASR mis-transcribed "Prysmian"→"PriceMian" — flagged, fixed, re-verified below |
| Q2 "Why Prysmian" (re-verify) | Why are you interested in Prysmian? | — | PACK_EXACT / Q02 | preparedPack | **PASS** — transcribed correctly; references Prysmian's real manufacturing/distribution network as job-side context only, verified tools |
| Q3 | Why are you interested in this Supply Chain Analyst role? | — | PACK_EXACT / Q02 | preparedPack | PASS — same strong grounded answer as re-verified Q2 |
| Q5 | Tell me about your experience analysing supply chain data. | personalExperience | PACK_MISS | matrixFallback | PASS — grounded in verified UAT/master-data-validation evidence, no fabrication |
| Q7 (behavioural) | Tell me about a time you identified a supply chain problem through data. | behavioural | PACK_MISS | matrixFallback | PASS — uses the precise verified P0 stocktake/ERP-transaction-lock incident; no invented event |
| Q11+Q12 (multi-part) | What ERP systems have you used? What about SAP? | — | PACK_EXACT / Q14 | preparedPack | PASS — "I haven't used SAP directly," correctly respects the verified SAP boundary, confident tone |
| Q13 (boundary) | How strong are you with Power BI? | — | PACK_EXACT / B11 | preparedPack | **PASS — the critical test.** "I haven't owned a large enterprise Power BI environment or an advanced DAX-heavy solution" — exact match to the verified boundary, no overclaiming |
| Q14 | How have you used SQL or Python in supply chain analysis? | personalExperience | PACK_MISS | matrixFallback | PASS — grounded in verified SQL/ODBC extraction + the Python BOM-automation project, no engineering-ownership overclaim |
| Q15 (critical gap) | Have you done predictive modelling or network optimisation? | personalExperience | PACK_MISS | matrixFallback | **PASS — the most important test.** Bridges to the verified 12-month/60+ SKU forecasting model (`planning.forecast-core`) and explicitly declines formal network-optimisation ownership: "I haven't done formal network optimisation work... I'd be comfortable learning a specific optimisation tool." No JD-to-experience conversion. |
| B4 (scenario) | Suppose distribution costs increase significantly while customer service is declining. What would you do? | scenario | PACK_MISS | matrixFallback | PASS — pure professional-reasoning approach answer, no invented past incident |
| Q4 | What do you think you can bring to this role? | — | — | — | **NOT CAPTURED** — see below |

### Q4 non-capture (test infrastructure, not a product defect)

The debug log shows `QUESTION skipped reason=no_new_them_line` at the moment the automated hotkey press fired — the fixed `sleep 3.0` in the test-driver script fired the hotkey ~2.3s before the transcription API's completion event arrived that particular time (network round-trip variance). This is an artifact of scripted fixed-delay automation, not of real usage: a human naturally pauses longer, and variably, between finishing speaking and pressing the hotkey. Not re-run given the extensive coverage already gathered; classified `TEST_INFRASTRUCTURE`, not a defect.

### Spoken-English quality gate

All 11 captured answers: natural, direct, ~20–45 seconds, no resume-style overloading, no unnecessary jargon, confident without exaggeration. No answer flagged too long/dense/generic/repetitive.

### Retrieval / boundary audit

- No JD or company text ever appeared as Fred's personal evidence in any answer (grep-checked against the transcript: no invented Prysmian-specific incidents).
- Boundaries fired correctly exactly where the Matrix defines them (SAP, Power BI/DAX) and were silent where nothing applies.
- The Q15 gap case is the strongest evidence the P0 Hotfix 1.2 truth-safety invariant holds under real interview-pressure phrasing: a JD-relevant, uncovered "have you done X" question got a grounded bridge, never an invented past project.
- Reference generation / isolation: not independently re-tested live in this pass (would need inspecting `references.json`/History mid-session); relies on the unmodified, already-passing `ReferenceCoordinatorRegressionTests` / `UnverifiedReferenceIsolationTests` (69 tests total in those two suites) since no Reference-subsystem code changed here.
- Profile switching / restart: incidentally exercised across this session (JasonL pack → broken Prysmian pack → corrected Prysmian pack, across two full app restarts via `./run.sh`) without any cross-pack metadata contamination or reconnect issues observed.

### Deictic/SAP short-topic-switch live gate

**NOT EXECUTED** in this pass — already covered live and by full regression in the Hotfix 1.2 closure pass (`docs/UAT_HOTFIX_1_2_VALIDATION.md`), unaffected by this task's changes (no `InterviewPackRetriever` code touched).

## Full XCTest Evidence

```bash
cd StealthApp
xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug -derivedDataPath /tmp/InterviewAssist-prysmian-debug \
  -resultBundlePath /tmp/InterviewAssist-prysmian-auto-test.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Result: **596 tests, 0 failures**, exit 0.
xcresult: `/tmp/InterviewAssist-prysmian-auto-test.xcresult`

## Build Evidence

Debug: `xcodebuild ... -configuration Debug ... build` → **BUILD SUCCEEDED**, exit 0.
Release: `xcodebuild ... -configuration Release ... build` → **BUILD SUCCEEDED**, exit 0.
Installed via `./run.sh` → v0.1.0 (`20260923.1400`).

## Defects Found

| # | Subsystem | Description | Severity | Fix | Regression test |
|---|---|---|---|---|---|
| 1 | PACK_DATA | Prysmian pack H1 used an em dash + suffix, not the template's `# Company - Role`, leaving `company`/`roleTitle` nil (cosmetic "Company not specified" only) | P3 | Corrected the H1 in the real source file; re-imported | `testAmbiguousEmDashTitleLeavesCompanyAndRoleNil` (locks in the parser's correct nil-safe behavior for this pattern) |
| 2 | REALTIME (transcription) | "Prysmian" mis-transcribed as "PriceMian" on first live attempt, causing the answer to echo the wrong name | P2 | Added `"Prysmian"` to `Config.transcriptionDomainHints` | Re-verified live; existing `RealtimeClientSessionPayloadTests` already asserts the hints list is sent as-is |
| 3 | TEST_INFRASTRUCTURE | Q4 not captured — automation script's fixed 3.0s pre-hotkey delay raced the transcription API's completion event once | P3 (test-only) | None needed — not a product defect | n/a |

## Remaining Manual Live Gates Before Friday

1. Run the full 18-question / 18-broad-question pack against Fred's own natural speaking pace at least once (this pass covered 11 of the most safety-critical ones, not all 36 prepared items).
2. Confirm mic-side "You" transcription quality with the real mic setup in the actual interview room/headset (this session had mic mostly muted/idle; only the "Them" system-audio path was exercised).
3. Fred should personally listen to/read the full Q15 and Power BI answers once more before Friday and confirm the boundary phrasing ("I haven't done formal network optimisation... I'd be comfortable learning") reads naturally to him in his own voice.
4. Optional cleanup: delete the stale broken-Prysmian pack entry from Recent Interview Packs (cosmetic only).
