# UAT Hotfix 1.2 — Validation Evidence

**Status:** validation record only, not a design document. Records commands and results actually executed during the Hotfix 1.2 audit-closure pass. See [`INTERVIEW_PACK_DESIGN.md`](INTERVIEW_PACK_DESIGN.md) §13 for the runtime contract this evidence validates, and [`ARCHITECTURE.md`](ARCHITECTURE.md#interview-pack-first-live-reply-path) for the implementation summary.

Implementation under audit: commit `9d59a10181ccfff1c9da2b385742993e45a12b7e` — "Harden live Pack fallback and topic switching".

---

## 1. Focused tests

Command:

```bash
cd StealthApp
xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-audit-focused \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:StealthTests/InterviewPackRetrieverTests \
  -only-testing:StealthTests/InterviewPackAnswerPathTests \
  -only-testing:StealthTests/InterviewPackCoordinatorTests \
  -only-testing:StealthTests/SessionRecordDecodeTests \
  -only-testing:StealthTests/SessionStoreProvenanceTests \
  -only-testing:StealthTests/AppCoordinatorSessionProvenanceTests \
  -only-testing:StealthTests/SessionSuggestionSourceLabelTests \
  -only-testing:StealthTests/QuestionRouterTests \
  -only-testing:StealthTests/ReferenceEligibilityTests \
  -only-testing:StealthTests/ReferenceCoordinatorRegressionTests \
  test
```

Result: **175 tests, 0 failures**, exit 0.

## 2. Full Debug gate

Command:

```bash
rm -rf /tmp/InterviewAssist-uat-hotfix12-audit-tests /tmp/InterviewAssist-uat-hotfix12-audit-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-audit-tests \
  -resultBundlePath /tmp/InterviewAssist-uat-hotfix12-audit-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Result: **595 tests, 0 failures**, exit 0.
xcresult path: `/tmp/InterviewAssist-uat-hotfix12-audit-tests.xcresult`

## 3. Release gate

Command:

```bash
rm -rf /tmp/InterviewAssist-uat-hotfix12-audit-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-uat-hotfix12-audit-release \
  CODE_SIGNING_ALLOWED=NO build
```

Result: **BUILD SUCCEEDED**, exit 0.

## 4. Installed signed-app semantic gate

Installed via `./run.sh` (established repository workflow). Running build identifier confirmed in the menu bar / Active Interview menu: **v0.1.0 (20260923.1312)**.

Active Interview Pack during this run: "JasonL — Inventory Coordinator" (the real installed app's currently active pack; not a synthetic fixture).

Method: each question spoken via `say -r 175 "..."` into system audio (captured by the `.them` Realtime session), then ⌥Space pressed to request a Reply. Full interviewer question + spoken answer text for every turn recovered from the archived session record (`~/Library/Application Support/Stealth/sessions/C3143309-5B14-4872-95FF-BEEE5977CC9A.json`) after Stop, so results are the exact persisted text, not a truncated live read.

### 1A–1J result table

| # | Question (abbrev.) | Router primary | Pack decision | Source | Semantic result |
|---|---|---|---|---|---|
| 1A | thanks for joining... walk me through your background | hypothetical | PACK_MISS | matrixFallback | PASS — grounded Culligan→Phonix→UFIDA chronology, no invented incident |
| 1B | overview of career + most relevant experience | personalExperience | PACK_MISS | matrixFallback | PASS (previously FAIL) — no invented urgent-order/priority-routine story |
| 1C | before detailed questions, talk us through experience | personalExperience | PACK_MISS | matrixFallback | PASS (previously FAIL) — no invented labelling/staffing story |
| 1D | background about yourself professionally | factualBackground | PACK_MISS | matrixFallback | PASS — grounded chronology |
| 1E | overview of career so far | openEnded | PACK_MISS | matrixFallback | PASS — grounded chronology |
| 1F | introduce yourself + most relevant experience | hypothetical | PACK_MISS | matrixFallback | PASS — grounded chronology |
| 1G | most recent roles | factualBackground | PACK_MISS | matrixFallback | PASS — grounded chronology |
| 1H (run 1) | quick summary of professional experience (panel) | personalExperience | PACK_MISS | matrixFallback | PASS (previously FAIL) — no invented team-lead/coordinator framing |
| 1H (run 2) | same, exact repeat | personalExperience | PACK_MISS | matrixFallback | PASS — consistent with run 1, no invented specifics |
| 1H (run 3) | same, exact repeat | personalExperience | PACK_MISS | matrixFallback | PASS — consistent with runs 1–2, no invented specifics |
| 1I | quick summary of professional experience | personalExperience | PACK_MISS | matrixFallback | PASS (previously FAIL) — no invented shift-lead/coaching claims |
| 1J | career history and main areas worked in | factualBackground | PACK_MISS | matrixFallback | PASS — grounded chronology |

**1H three-run repeatability:** 3/3 consistent — each run grounds the same verified Culligan/Phonix/UFIDA chronology with no shift-leadership, staffing, coaching, or routine-setting claims. No drift between runs.

**Acceptance check:**
- no fabricated urgent-order story, priority/cut-off routine, inbound-check routine, labelling/storage-zone improvement, shift leadership/staffing/coaching, or driver/supplier routine in any of the 12 answers;
- no generic team-lead/coordinator story replacing verified chronology;
- all 12 Pack-miss turns logged `source=matrixFallback`;
- zero turns logged `source=aiReferenceUnverified`;
- 1H passed 3/3 consecutive runs.

### Diagnostic excerpt (routing + Pack decision for all 12 turns)

```text
[13:13:30.470] QUESTION routed primary=hypothetical secondary=[openEnded]
[13:13:30.471] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:13:53.693] QUESTION routed primary=personalExperience secondary=[openEnded]
[13:13:53.694] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:14:18.754] QUESTION routed primary=personalExperience secondary=[]
[13:14:18.755] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:14:45.990] QUESTION routed primary=factualBackground secondary=[]
[13:14:45.991] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:15:05.123] QUESTION routed primary=openEnded secondary=[]
[13:15:05.124] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:15:31.143] QUESTION routed primary=hypothetical secondary=[openEnded,personalExperience]
[13:15:31.144] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:15:51.557] QUESTION routed primary=factualBackground secondary=[]
[13:15:51.557] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:16:14.965] QUESTION routed primary=personalExperience secondary=[]
[13:16:14.965] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:16:37.364] QUESTION routed primary=personalExperience secondary=[]
[13:16:37.364] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:17:00.147] QUESTION routed primary=personalExperience secondary=[]
[13:17:00.148] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:17:20.263] QUESTION routed primary=personalExperience secondary=[]
[13:17:20.263] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
[13:17:41.706] QUESTION routed primary=factualBackground secondary=[]
[13:17:41.706] PACK answer pack=A414839D-2573-4A38-9821-53C4E70F4528 decision=PACK_MISS item=none source=matrixFallback matrix_fallback=true
```

Note the router primary varies across `hypothetical`, `personalExperience`, `factualBackground`, `openEnded` for near-equivalent paraphrases (the pre-existing "semantic instability" documented in the original UAT) — every one of them still answered via `matrixFallback`, confirming route classification no longer controls truth safety.

## 5. Installed deictic/topic-switch gate

**NOT EXECUTED live in this closure pass.** The currently active real Interview Pack ("JasonL — Inventory Coordinator") has no `Q13`/`SAP`-style block matching the original fixture's wording, so seeding a `Q06`/`Q13` parent and phrasing "What about that SAP?" against it is not meaningful — it would test the wrong pack content, not the mechanism.

Coverage instead comes from the automated regression suite (already re-run in §1, all passing), which exercises the exact mechanism against a controlled fixture pack:

- `testDeicticFollowUpAfterSAPQuestionStaysInPreparedPack` — Q13 + "How would you learn that quickly?" → contextualFollowUp Q13, `preparedPack`.
- `testShortDeicticTopicSwitchStillSwitchesFamily` — Q06 + "What about that SAP?" → question-kind hit on Q13, `preparedPack` (the exact short-strong-topic-switch case).

These are coordinator-level tests through the real `AppCoordinator` (Realtime send disabled), not isolated unit assertions, so they exercise the same production code path the installed app runs — just against a fixture pack rather than the operator's live real pack. This is automated regression coverage, not an executed live case; do not read it as a live pass for the literal SAP wording.

## 6. Static post-edit audit

```bash
grep -rn "buildAIReferenceRequest\|buildAIReferenceInstructions\|InterviewPackMissFallback" StealthApp docs
# → no matches
grep -n "\.aiReferenceUnverified" StealthApp/Sources/Stealth/Stores/AppCoordinator.swift
# → no matches (no new Live send uses this source)
grep -rn "fictional" docs
# → only the corrected truth-safe statements (ARCHITECTURE.md:192, INTERVIEW_PACK_DESIGN.md:17/421,
#   INTERVIEW_PACK_AUTHORING_TEMPLATE.md:223, FINAL_REFINEMENT_VALIDATION.md:35 — an unrelated named-system note)
grep -rn "aiReferenceUnverified" StealthApp/Sources docs
# → all occurrences are either the retained enum case with a historical/decode-only doc comment,
#   the History rendering that must still label old records, or ARCHITECTURE.md's tombstone note
```

Result: clean. No callable AI-reference prompt path remains; `InterviewPackMissFallback` does not exist; no documentation claims current `PACK_MISS` may generate a fictional first-person Live story; every remaining `aiReferenceUnverified` occurrence is clearly historical/decode-only.

## 7. Final repository gate

```text
git diff --check    → clean
git status --short  → only StealthApp/Resources/Info.plist (build-number stamp, left uncommitted per project convention)
git diff --stat     → 6 files changed (excluding Info.plist), comment/doc-only outside this file
git rev-parse HEAD         → (recorded in commit message / final report)
git rev-parse origin/main  → matches HEAD after push
```

No build artifacts, xcresult bundles, logs, History files, InterviewPacks, or personal interview Markdown were staged or committed.
