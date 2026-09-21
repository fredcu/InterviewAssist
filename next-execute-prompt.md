# Next Execute Prompt — Behavioural Primary Selector v2 (real-data verification required)

Baseline: `main` at `b7ee6ad` (code under review: `be1585d Harden behavioural primary selection`).

Goal: the behavioural-primary selector must pick the correct single past-event story on
**Fred's real knowledge**, and abstain when the evidence can't tell candidates apart.
Wednesday interview: a wrong story is worse than no primary; no primary must never
become "I don't have that experience".

Keep the accepted architecture: `isPreciseMatch` (broad retrieval confidence) and
`BehaviouralPrimarySelector` (strict event identity) stay separate. Retrieval
ranking, Matrix truth, Router, Assembler, Realtime/audio, `run.sh`: unchanged.

---

## 1. Evidence — what `be1585d` actually does on real data

The live app loads `~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json`
(**live**), not only the bundled `StealthApp/Resources/Knowledge/knowledge.json`. They differ:
live `erp.stocktake-p0` and `inventory.core` differ from bundled, and
`behavioural.wa-customer-transfer` exists only in live.

Probe of current `main` with the Sydney Trains profile active:

| Question | Data | Current primary | Correct |
|---|---|---|---|
| critical system issue … inventory operations | both | `erp.serial-truncation` | `erp.stocktake-p0` |
| dealt with an inventory challenge | live | `behavioural.wa-customer-transfer` | none |

Mechanisms (hand-verified against real token overlaps):

1. **Phrase hits rank first.** Serial's topic `"system issue"` exact-matches the question.
   P0 has no matching phrase but far better coverage. Overlap after scaffolding removal:
   P0 = {critical, system, issue, inventory, affected}; serial = {system, issue, affected}.
2. **Interview scaffolding counts as evidence.** "tell/about/time" aren't stop words.
   WA won the inventory question with {inventory, time}, where "time" came from "on time" in WA's outcome.
3. **"Discriminative" isn't discriminative.** `max(2, ceil(N*0.25))` treats a token shared
   by both candidates in a 2-item pool as discriminative.
4. **Tests were synthetic.** The P0 regression gave P0 a topic ("critical system issue")
   that real data doesn't have, and dropped serial's real `"system issue"` topic. All tests
   passed; the real defect remained.

## 2. Required changes

### 2.1 Selector rules (in `BehaviouralPrimarySelector.swift`)

- **Scaffolding filter (selector-local; do NOT edit `TextNormalizer`):** remove from query
  tokens: `tell about time example examples give describe situation occasion instance share walk through deal dealt handle handled`.
  Keep domain/event words (system, issue, problem, inventory, customer, critical, urgent…).
- **Input candidate pool:** the complete `behaviouralEligiblePool` passed by the retriever:
  normally selected items, in retrieval order, behavioural-capable, non-boundary,
  excluding the profile fallback, and containing evidence or outcomes.
- **Discriminative token:** document frequency `== 1` within that input pool, computed
  once before the event-eligibility rules below. Do not recompute after filtering.
- **Strong phrase:** exact topic/alias phrase match; phrase tokens minus scaffolding;
  strong if ≥3 tokens, or 2 tokens with ≥1 discriminative token.
- **Eligibility (any):**
  - A: ≥1 strong phrase
  - B: overlap ≥3 AND discriminative ≥1
  - C: overlap ≥2 AND discriminative ≥2 AND ≥1 overlap token comes from the item's
    **title/topics/aliases** (not evidence-only; otherwise incidental evidence words like
    P0's "urgent customer dispatches" select P0 for an urgent-customer question)
- **Ranking:** discriminative ↓, overlap ↓, strong phrases ↓, title overlap ↓, existing order.
- **Clear-winner margin:** the top-ranked eligible candidate must pass at least one of
  A–C against **each** other eligible candidate (`runner` below means the candidate
  currently being compared). Beating only the second-ranked candidate is insufficient.
  - A: disc ≥ runner.disc + 1 AND overlap ≥ runner.overlap
  - B: overlap ≥ runner.overlap + 2 AND disc ≥ 1
  - C: top has ≥1 strong phrase, runner has 0, AND overlap **≥** runner.overlap
    (use ≥, not >: on live data negative-stock and inventory.core tie at overlap 4 —
    inventory.core only gets there via the question's verb "investigated")
  - If only one candidate is eligible, accept it.
  - If any comparison fails A–C, return `nil` (ambiguous); do not select a lower-ranked
    candidate as a fallback. If no candidates are eligible, return `nil` (none).

Rules may be tuned, but only if §3's table still passes on both data sources.

### 2.2 Decouple provenance (`KnowledgeRetriever.swift`, `PromptBuilder.swift`)

- Revert `hasPreciseVerifiedMatch || primaryBehaviouralItemID != nil` → `isPreciseMatch` result only.
- PromptBuilder: emit `PRIMARY VERIFIED EXAMPLE` whenever `primaryBehaviouralItemID`
  resolves to a selected item, independent of `hasPreciseVerifiedMatch`.

### 2.3 Wording ban (`PromptBuilder.swift`)

Replace the bare word "confidence" in the internal-concept ban with
"retrieval/selection/model confidence, confidence score". Fred saying "I'm confident…"
must stay allowed. Keep bans on Matrix, knowledge base, retrieval, candidate IDs,
primary-example selection, prompt rules, verified/unverified as metadata.

### 2.4 Diagnostics (`InterviewDiagnostics.swift`)

`BEHAVIOURAL primary=<id|none> confidence=<high|ambiguous|none> top_disc=N top_overlap=N runner=<id|none> runner_disc=N runner_overlap=N strong_phrases=N`
— `ambiguous` when eligible candidates exist but the top candidate fails the margin
against any eligible competitor. For ambiguity, `runner` identifies the first competitor
in ranking order that blocks acceptance; otherwise it is the second-ranked eligible
candidate, or none. No evidence text.

### 2.5 Keep as-is

No-primary safety block, separated candidate blocks, follow-up pinning, WA behaviour.

## 3. Acceptance contract — real data, verification pending

The previous draft attributed these expectations to a Python simulation, but did not
attach its script, raw output, data hashes, or exact profile IDs. Treat the table as the
required expected results, not as completed verification. The revised all-candidate
margin also needs verification. The Swift implementation must reproduce every row.

| # | Question | Bundled | Live |
|---|---|---|---|
| 1 | Tell me about a time when you had to deal with a critical system issue that affected inventory operations. | `erp.stocktake-p0` | `erp.stocktake-p0` |
| 2 | Tell me about a time you found a serial number or traceability problem between systems. | `erp.serial-truncation` | `erp.serial-truncation` |
| 3 | Tell me about a time you investigated a negative stock or inventory transaction problem. | `erp.negative-stock` | `erp.negative-stock` |
| 4 | Tell me about a time you supported a major ERP implementation or UAT project. | `erp.uat-migration` | `erp.uat-migration` |
| 5 | Tell me about a time you managed a difficult supplier transition or exit. | `procurement.supplier-exit` | `procurement.supplier-exit` |
| 6 | Tell me about a time you negotiated a cost reduction with a supplier. | none | none |
| 7 | Tell me about a time you used automation to improve a manual process. | none | none |
| 8 | Give me an example of a system problem you found. | none | none |
| 9 | Tell me about a time you dealt with an inventory challenge. | none | none |
| 10 | Tell me about a time when you had to respond to an urgent customer requirement. | none (WA absent) | `behavioural.wa-customer-transfer` |

Rows 6–7 are **justified abstentions**. In row 6, supplier-exit and paper-cups share
{cost, negotiated, reduction, supplier}; in row 7, bom-kit and replenishment-app share
{automation, manual}. The metadata can't separate them. Do not change metadata or rules
just to force a winner.

How to test:

- **Reproducible inputs:** record the code SHA, SHA-256 of both knowledge files, and the
  exact Sydney Trains profile name, `focusItemIDs`, and `supportingItemIDs`. Capture these
  read-only before testing and use the same profile context for bundled and live runs.
  Include the runnable probe/test command and raw output in the report; if citing the
  earlier Python simulation, also provide its script and output. Do not invent missing
  evidence. Keep live personal data and live probe artifacts out of git.
- **Real retrieval path:** run each table question independently through the production
  Router and KnowledgeRetriever with no previous-turn context. Let retrieval construct
  the selector input pool; do not hand-pick candidates, force the route, or substitute
  synthetic metadata. Record routed type, ordered candidate IDs, and actual primary.
- **Committed tests:** load the real bundled `knowledge.json` unchanged. Assert rows 1–10
  (bundled column), using the same explicitly recorded profile context, plus P0 prompt
  isolation for row 1: `PRIMARY VERIFIED EXAMPLE` with ID
  `erp.stocktake-p0`; the serial outcome text `end-to-end serial traceability` is absent; no
  `inventory.core` evidence appears in the primary block. Existing synthetic tests may stay
  as unit tests, but they are not release evidence. Fix the invented P0 fixture: it must not
  carry topics real P0 lacks.
- **Live gate (read-only, not committed):** run the same 10 questions against the live
  file with the Sydney Trains focus/support IDs and paste the raw output in the report.
  Never write to Application Support.
- Add unit tests for: 2-item pool shared token is not discriminative; provenance false +
  primary non-nil still emits `PRIMARY VERIFIED EXAMPLE`; "confident" is not banned;
  explicit boundary still shown with no-primary block.
- Add a three-candidate regression with `(discriminative, overlap)` values
  `(3,3), (2,3), (1,8)` and no strong phrases. All three meet event eligibility; the top
  beats the second candidate under A but fails against the third, so it must abstain.
  Construct actual token sets that yield these signals through the selector.

## 4. Stop conditions

- If live inputs or the exact profile context cannot be read, report the blocked gate;
  do not substitute bundled data or claim both sources passed. Do not commit or push.
- If any §3 row fails on either data source: **stop. Do not commit or push.** Report the
  row, the per-candidate signals, and a proposed fix.
- If a correct result seems to require changing metadata: report it as a manual
  recommendation. Do not edit bundled or live knowledge.

## 5. Gates

From `StealthApp`, after focused tests pass:

```sh
xcodegen generate
rm -rf /tmp/InterviewAssist-primary-v2-tests /tmp/InterviewAssist-primary-v2-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug -derivedDataPath /tmp/InterviewAssist-primary-v2-tests \
  -resultBundlePath /tmp/InterviewAssist-primary-v2-tests.xcresult CODE_SIGNING_ALLOWED=NO test
rm -rf /tmp/InterviewAssist-primary-v2-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-primary-v2-release CODE_SIGNING_ALLOWED=NO build
```

Then `git diff --check`, confirm the diff touches only the selector, retriever wiring,
PromptBuilder, diagnostics, tests, and optionally a doc note. Do not stage the pre-existing
`Info.plist` build-stamp change or `build.noindex/`.

Commit `Fix behavioural primary selection on real knowledge` and push `main` **only if**
every §3 row passes on both data sources and both builds exit 0.

These are implementation gates, not independent review or live-answer acceptance.
Do not run `run.sh` or install this as the Wednesday interview candidate until a fresh
independent review has passed. The implementation session stops with its evidence report
and manual live checks marked **NOT EXECUTED**. After independent review, perform the
manual checks below on the reviewed candidate; logs alone cannot establish answer quality.

## 6. Report (evidence, not checkmarks)

1. HEAD before/after, commit SHA, changed files.
2. §3 table filled with actual Swift results for bundled **and** live (raw output),
   input hashes, exact profile context, and runnable commands.
3. For rows 1, 3, 6: per-candidate signals (overlap, discriminative, strong phrases).
4. Debug test count/failures/xcresult path; Release exit code.
5. Metadata recommendations for Fred to review manually before Wednesday. At minimum:
   whether `inventory.core` should drop `.behavioural`, and whether paper-cups and
   bom-kit need distinguishing aliases.
6. Manual live check status, **only after independent review passes**: `run.sh` with
   Sydney Trains active, ask rows 1, 1's follow-up
   "What was the outcome?", 10, 8; confirm the `BEHAVIOURAL primary=` log lines match §3.
   Also inspect the actual answers: row 1 uses P0 only, without serial facts or generic
   inventory substitution, and preserves Fred's recommendation ownership; its follow-up
   stays on P0; row 10 uses WA; row 8 does not merge events or claim Fred lacks experience
   when no primary is selected. Spoken answers must not expose internal metadata.
   Report answer evidence separately from logs. Say **NOT EXECUTED** if not done; do not
   infer live acceptance from tests or logs.

Stop after this pass.
