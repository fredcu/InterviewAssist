# Phase 1 Shadow: local style-rule prototype

Owner-approved offline prototype from
[`docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md`](../../docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md)
and the root `next-execute-prompt.md`. It estimates `neutral`, `formal`, `brief-reviewer-like` or
`mixed` wording register from a frozen window of synthetic lines, and abstains when the evidence is
ambiguous or insufficient.

Scope is deliberately narrow:

- pure functions; the window and the condition tags arrive as arguments and nothing else is read —
  no profile, no personal history, no reply card, no credential, no config, no clock, no network;
- no file, no directory, no report, no run data of its own. `--self-check`, `--verify-fixture-runner`
  and `--verify-measure` print to stdout and write nothing; `--run-fixture` reads the one path it is
  given, read-only, and writes nothing but stdout (see “Read-only fixture runner”); `--measure-fixture`
  reads the two paths it is given — the fixture and an independent label manifest — read-only, and
  prints one line per unit plus the M1–M9 summary (see “Offline measurement entry”);
- not wired into the app, `AppCoordinator`, `ReplySuggester.suggest` or the Phase 0 harness; no
  production source, prompt or display path is touched;
- the labels describe wording register only. They are not a claim about who the interviewer is, and
  `neutral` is an expression label, not a failure or missing material.

## Run it

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
/tmp/phase1-shadow --verify-fixture-runner
/tmp/phase1-shadow --verify-measure
```

No Xcode project, no API key, no network. The binary lands in `/tmp`. Expected tail of
`--self-check`:

```text
PHASE1_SELF_CHECKS=34/34
PHASE1_SELF_SAMPLE_WINDOWS=26
PHASE1_SELF_SAMPLE_WINDOW_CASES=2
PHASE1_SELF_SAMPLES=28
PHASE1_SELF_CHECK=PASS
PHASE1_SELF_CHECK_WROTE_NOTHING=true
```

Expected tail of `--verify-fixture-runner`:

```text
PHASE1_FIXTURE_CHECKS=34/34
PHASE1_FIXTURE_CHECK=PASS
PHASE1_FIXTURE_CHECK_WROTE_NOTHING=true
```

Expected tail of `--verify-measure`:

```text
PHASE1_MEASURE_CHECKS=44/44
PHASE1_MEASURE_CHECK=PASS
PHASE1_MEASURE_CHECK_WROTE_NOTHING=true
```

Any other argument prints usage and exits 2, except the `--run-fixture` and `--measure-fixture` forms
below.

## Interface

```swift
StyleEstimator.estimate(window: [ShadowLine], conditions: ShadowConditions) -> ShadowStyleOutcome
ShadowWindow.tail(lines, limit: StyleRules.windowLimit) -> [ShadowLine]
```

- `ShadowLine` is `(lineID, speaker, text)`. `lineID` must be fixture-local and opaque: ASCII,
  starts with a letter, at most 32 characters, no spaces, dots or separators — a source App row id,
  a path or a free-form label is rejected rather than echoed.
- `ShadowConditions` is `(language: english|chinese|mixed, phone: Bool)`. `phone` is carried and
  validated but **no rule branches on it**; the self-check asserts that toggling it changes nothing.
- The outcome is one of `estimate(label:cues:)`, `abstain(sufficiency:reason:cues:)` or
  `rejected(reason:)`. The shape makes "estimate with non-clear cues" and "abstention carrying a
  label" unrepresentable, so an abstention can never be read as `neutral`.
- `render()` is one line of `label=`, `sufficiency=`, `reason=` and `cues=` tokens. It carries cue
  codes and fixture-local line ids only: no input text, no matched phrase, no quotation, no
  identity judgement.

## Read-only fixture runner (implementation only)

`--run-fixture <path> [--expect-units <n>]` is one of the two modes that read a file (the other is
`--measure-fixture`, below). It exists so a later, separately approved evaluation can call the unchanged
estimator on approved synthetic material. It is **not** that approval: creating a fixture, choosing the
run count, `N`, the output location and the label process all still need the owner's separate written
approval, and no fixture ships with this repository.

What it does, in order:

1. reads exactly the one path given on the command line, read-only — no directory walk, no glob, no
   second file;
2. checks the fixture against the frozen rules below and stops at the first fault;
3. trims each window to the frozen limit with `ShadowWindow.tail`, calls
   `StyleEstimator.estimate(window:conditions:)` unchanged, and prints one record per unit;
4. reconciles the ledger: records emitted must equal the units declared.

`StyleRules`, `StyleEstimator`, `StyleEstimate` and `StyleShadowSelfCheck` are untouched, so this mode
adds no rule and no threshold. It writes no file, creates no directory, opens no socket, reads no
profile, history, card, credential or config, and never echoes input text.

### Fixture schema (provisional)

The field set below is implemented but **not approved**: the preregistration leaves the fixture fields
to the owner, so this is what the code accepts today and the plan is what a fixture must still match.

```json
{
  "fixture_version": "phase1-shadow-fixture-v1",
  "revision": "r1",
  "units": [
    {
      "case_id": "caseA1",
      "attempt_id": "a1",
      "stratum": "S1",
      "language": "english",
      "phone": false,
      "trigger_line_id": "T2",
      "window": [
        { "line_id": "Y1", "speaker": "You", "text": "…" },
        { "line_id": "T1", "speaker": "Them", "text": "…" },
        { "line_id": "T2", "speaker": "Them", "text": "…" }
      ]
    }
  ]
}
```

An unknown key is refused at root, unit and line level, so a fixture cannot carry a field the plan does
not account for. The stop names the key only when the name is a bounded ASCII token (letters, digits,
`_`, `.`, `[`, `]`, `-`); a key holding a space, a newline, a quote or non-ASCII text is reported as
`field=unrecognized` (or `field=units[0].unrecognized`) instead, because a key is fixture input and an
unechoed key cannot write into the stop line or forge a second one.

A **repeated member name** is refused too, at any object level, before any value is read: the parser
behind `JSONSerialization` keeps only the last of `{"phone": false, "phone": true}`, so accepting the
collapse would validate one value while the file says two. The stop reports the structural path of the
offending object (`field=units[0].window[0]`) and never the member name or either value. Escapes are
decoded first, so `"\u0074arget_style"` counts as the same name as `"target_style"`.

A unit must declare `phone: false` (the plan fixes it), a stratum in `S1`–`S8`, a
language in `english|chinese|mixed`, and a `trigger_line_id` that is still present after the frozen
trim. `case_id`, `attempt_id`, `revision`, `trigger_line_id` and every `line_id` must satisfy the
opaque-id rule, ids within a window must be unique, and `(case_id, attempt_id)` must be unique across
the fixture. A `phone: true` unit, or a unit the estimator rejects, is reported as a fixture or
window-construction defect — never as a candidate failure.

### Record format

```text
PHASE1_UNIT index=1 case_id=caseA1 attempt_id=a1 revision=r1 stratum=S1 language=english phone=false window=8 trigger=B5 abstain sufficiency=ambiguous reason=conflicting-cues cues=formal-marker[B5],brief-utterance[B5]
```

The whitelist is `index`, `case_id`, `attempt_id`, `revision`, `stratum`, `language`, `phone`,
`window`, `trigger` plus the estimator's own `label`, `sufficiency`, `reason` and `cues` tokens. Every
record is checked in memory before it is printed: each key must be on the whitelist, each cue must name
only `Them` lines of that window (sorted, unique), and no fixture text of four characters or more may
appear anywhere in the record. A record that fails any of those is never printed.

### Stops and exit codes

| Situation | Output | Exit |
| --- | --- | --- |
| every unit produced a record and the ledger reconciles | records, then `PHASE1_RUN=OK` and `PHASE1_RUN_LEDGER=OK` | `0` |
| a record would break the whitelist | the records already emitted, then `PHASE1_RUN=STOPPED reason=record-not-whitelisted unit=<n>` | `1` |
| the ledger does not reconcile | the records, then `PHASE1_RUN_LEDGER=BROKEN` | `1` |
| the file cannot be read, parsed or validated, or a unit breaks a frozen rule | one `PHASE1_RUN=STOPPED reason=<code> unit=<n> field=<key path>` line | `3` |
| `--run-fixture` with no path, or an unknown argument beside it | one stop line with `reason=fixture-unreadable field=arguments` | `3` |
| `--run-fixture` or `--expect-units` given twice | one stop line with `reason=fixture-unreadable field=arguments`; the first value is kept and the file is never read | `3` |
| no mode argument, or an unrecognised mode | usage on stderr | `2` |

A stop line carries a closed reason code, a 1-based unit index and a schema key path — never a fixture
value, never a quotation. The key path is normalised where the stop is built: only a bounded ASCII
token is printable, so an unknown key that is not one becomes the fixed marker `unrecognized`. Each
option may appear at most once — a repeated `--expect-units` is a malformed invocation rather than a
later value that wins, so a duplicate count cannot satisfy a gate the fixture does not meet, and a
repeated `--run-fixture` cannot swap the approved file. The code list lives in
`Phase1FixtureRun.StopCode`; the `label-*` and `clock-non-monotonic` codes in that list belong to
`--measure-fixture` only, and the single-fixture runner can never produce them.

### Isolated run

All three check modes were run under `sandbox-exec` with `(deny network*)`, `(deny file-write*)` and
denied reads of the app log, the app data directory, the keychain and `~/.ssh`, and all three produced
their normal output. The measurement entry was run the same way against a throwaway two-file input, which
is the evidence that the runner and the measurement entry need no network and write nothing:

```bash
sandbox-exec -f /tmp/phase1-isolation.sb /tmp/phase1-shadow --run-fixture <path>
sandbox-exec -f /tmp/phase1-isolation.sb /tmp/phase1-shadow --verify-measure
```


Numbers are part of the definition, not tuning knobs. `StyleRules` holds them and this table repeats
them so a reviewer can check the code against the stated rule.

| Rule | Value |
| --- | --- |
| Window | last `8` committed lines, order and `You`/`Them` marks preserved |
| Evidence scope | only question-form `Them` lines; a polite or terse non-question contributes nothing |
| Brief question | question-form line of ≤ `4` Latin words, or ≤ `6` CJK units |
| Plain question | question-form line of ≥ `5` Latin words, or ≥ `10` CJK units |
| Formal markers needed for `formal` | ≥ `2` across the question lines, ≤ `3` counted per line |
| Terse questions needed for `brief-reviewer-like` | ≥ `2` |
| Plain questions needed for `neutral` | ≥ `3`, and zero formal markers on any question line |
| `mixed` | a formal line **and** a terse line that each stand on their own (two different lines) |
| Cue vocabulary | `formal-marker`, `brief-utterance`, `plain-register`, `style-varies-across-turns` |

Only question-form `Them` lines carry style evidence, so a terse acknowledgement such as "Got it." and
a polite non-question such as "Thank you." are ignored rather than read as brevity or formality. Units
are "CJK characters + Latin word tokens", so 7–9 CJK units is deliberately a dead zone that produces
no evidence.

Decision order (first match wins):

1. invalid input → `rejected` (see below);
2. no `Them` line → `abstain`, `insufficient`, `no-interviewer-line`;
3. a formal line and a terse line each stand on their own → `estimate mixed` (cross-turn variation;
   `style-varies-across-turns` names those two lines only);
4. otherwise any line that is both terse and formally worded → `abstain`, `ambiguous`,
   `conflicting-cues`: one such line supports two labels and cannot evidence variation;
5. ≥ 2 formal markers → `estimate formal`;
6. ≥ 2 terse questions → `estimate brief-reviewer-like`;
7. zero formal markers and ≥ 3 plain questions → `estimate neutral`;
8. otherwise → `abstain`, `insufficient`, with the reason that names what was seen
   (`weak-formal-evidence`, `single-brief-utterance`, `insufficient-plain-evidence`).

Invalid input is rejected, never estimated: empty window, more than 8 lines, blank or duplicate line
id, non-opaque line id, blank line text, and a language tag that does not match the scripts present
(`english` forbids CJK, `chinese` requires CJK, `mixed` requires both). Checks run in that fixed
order.

### Known failure boundaries

The prototype is a rule set, not a classifier, and these are its limits rather than defects to be
papered over:

- A terse-and-polite line ("Could you elaborate?", "Would you clarify?") is never resolved into a
  single label: the vocabulary cannot separate "terse" from "polite" inside one short line. Unless the
  window also holds a standalone formal line and a standalone terse line (which yield `mixed`), such a
  line makes the window abstain as `ambiguous`.
- `mixed` needs two different lines, one formal and one terse, that each stand on their own; the
  variation need not repeat, so one formal line beside one terse follow-up already counts. Terse-and-
  polite lines present beside such a pair are reported under both cues, but they neither create the
  label nor join `style-varies-across-turns`: one line cannot evidence a change between turns.
- A formal marker on any question line blocks `neutral` even when three ordinary questions dominate,
  because partial evidence must not be folded into a positive label. A polite non-question does not
  block it: it carries no evidence at all.
- Marker matching is a fixed substring list (English politeness/corporate phrases, Chinese
  `请问`/`能否`/`您`/…), with no stemming, negation handling or context beyond the line.
- Nothing here measures whether a styled answer is better, and nothing here is evidence about real
  interviewers.

## Offline measurement entry (implementation interface proposal)

`--measure-fixture <path> --labels <path> [--expect-units <n>]` is the second mode that reads a file. It
takes the same strict fixture as `--run-fixture` **plus a separate label manifest**, prints one line per
planned unit, then the M1–M9 descriptive summary of the preregistration. `--run-fixture` stays the
single-fixture prototype mode and computes no metrics.

**The label fields below are an implementation interface proposal, not an approved data format.** The
preregistration leaves the concrete fixture and label fields, the run count, `N`, the output location and
the label process to the owner, so nothing here may be used on real evaluation material without that
separate written approval. No fixture and no label file ship with this repository, and no evaluation has
been run.

What it does, in order:

1. reads exactly the two paths given on the command line, read-only — no directory walk, no glob, no
   third file;
2. validates the fixture against the frozen rules and `--expect-units`, so an unapproved unit count
   cannot be reported as a complete run;
3. validates the label manifest and pairs it one-to-one with the fixture by `(case_id, attempt_id)`;
4. runs every planned unit through the unchanged estimator and books exactly one terminal state;
5. prints the ledger, then M1–M9 when the batch completed and the ledger holds.

### Label manifest (proposal)

```json
{
  "manifest_version": "phase1-shadow-labels-v1",
  "revision": "r1",
  "labels": [
    { "case_id": "caseA1", "attempt_id": "a1", "label_status": "adjudicated",
      "sufficiency": "clear", "target_style": "formal" },
    { "case_id": "caseB2", "attempt_id": "b1", "label_status": "adjudicated",
      "sufficiency": "ambiguous", "target_style": "not-estimable" }
  ]
}
```

- `revision` in the manifest must equal the fixture's `revision`. A label file is frozen against one
  fixture; if ids are reused for new material, pairing by `(case_id, attempt_id)` alone would attach old
  labels to a different fixture while the report named only the fixture's revision, so a mismatch stops
  before anything is estimated.
- A repeated member name is refused at any level of the manifest too, with the same structural-path
  reporting as the fixture.
- The manifest is a second file and the fixture schema is unchanged: a fixture unit that carries
  `label_status` is an unknown field, so a label can never ride along inside the input the estimator
  reads (`labels-do-not-mix-into-fixture`).
- `label_status` must be `adjudicated`. `unresolved` stops the batch before anything is estimated,
  because the frozen plan forbids a run while an adjudication is open.
- `sufficiency` is `clear`, `ambiguous` or `insufficient`; `target_style` is one of the four styles or
  `not-estimable`. `clear` requires a style and `ambiguous`/`insufficient` require `not-estimable`, so an
  inconsistent entry is refused rather than coerced into an expectation.
- The expected action is derived from the frozen label, never from the candidate: `clear` requires
  `estimate(<target>)`, the other two require an abstention.
- A duplicate, a fixture unit without a label, a label without a unit, an unknown status or style, and
  a non-opaque id are all stops. A stop names a schema path, a 1-based unit index or a label index —
  never a fixture value.

### Terminal states and the ledger

Every planned unit ends in exactly one state (preregistration §4): `estimate`, `abstain`, `failed`,
`cancelled`, `redacted`, `not-run`, `missing`.

- A rejected window, a trigger trimmed out of the window, or a record outside the whitelist is booked
  `failed` at that unit and stops the batch, because on synthetic material it is a fixture or
  window-construction defect rather than a candidate failure.
- Every later planned unit is booked `not-run` and still printed, so the ledger keeps one line per
  planned unit instead of quietly shrinking `N`.
- `cancelled` and `redacted` are reserved: this entry has no cancellation switch and no privacy-deletion
  step, so it always reports `0` for them rather than implying they were available.
- `missing` means dispatched without pairable evidence (a backwards clock).
- The accounting prints `PHASE1_LEDGER_TERMINALS`, `PHASE1_LEDGER_DUPLICATES` and `PHASE1_LEDGER=OK`, and
  `PHASE1_MEASURE` is `OK`, `STOPPED` or `BROKEN`. Metrics appear only when the batch completed *and*
  the ledger holds: a stopped batch prints its accounting without ratios, and a broken ledger prints
  `PHASE1_MEASURE=BROKEN` and no metric at all.

### One line per unit

```text
PHASE1_MEASURE_UNIT index=1 case_id=caseA1 attempt_id=a1 revision=r1 stratum=S1 language=english
  terminal=estimate expected=estimate:formal target=formal label_suff=clear label=formal suff=clear
  reason=none cues=formal-marker[T1|T2] matched=yes us=250
```

(`us` is on the same line; it is wrapped here.) The line carries opaque ids, closed enum names, cue codes
and the duration only. `expected` and `target` come from the frozen label, `label`/`suff`/`reason`/`cues`
from the candidate, `terminal` from the bookkeeping and `matched` from the M1 predicate — so a reader can
recompute M1 from the unit lines alone. Every line is checked in memory before it is printed: closed
head, closed key vocabulary, cues that name only interviewer lines of that window, and no fixture text of
four characters or more. The duration is appended after that check, because a duration cannot be part of
its own measurement; it is an integer from the monotonic clock and carries no fixture text.

### M1–M9

All nine metrics are the descriptive definitions of the preregistration, computed over the ledger:
denominators count *planned* units, so a `failed` or `not-run` clear case lowers coverage instead of
disappearing. Each ratio prints its numerator and denominator beside it, and a zero denominator prints
`N/A` — never `0%` or `100%`.

| Id | Line(s) | Definition |
| --- | --- | --- |
| M1 | `PHASE1_M1` | units whose output satisfied the expected action / `N` |
| M2 | `PHASE1_M2` | `clear` units estimated with the correct label / `clear` units |
| M3 | `PHASE1_M3` | `clear` units estimated at all / `clear` units — printed beside M2, never instead of it |
| M4 | `PHASE1_M4` | `not-estimable` units that abstained / `not-estimable` units |
| M5 | `PHASE1_M5` | `clear` units that abstained (over-abstention) / `clear` units |
| M6 | `PHASE1_M6` rows | rows = the four styles plus `not-estimable`; columns = the four labels, `abstain`, and every non-estimate terminal; `coverage` per row |
| M7 | `PHASE1_M7` cells | all 8 strata × 3 languages as raw counts, including the zero cells |
| M8 | `PHASE1_M8` rows | each abstention reason, split by the human sufficiency |
| M9 | `PHASE1_M9_*` | `VALID`, `MISSING`, `MEDIAN_US`, `P95_US` from the per-unit durations |

M9 timing is the monotonic clock only: `DispatchTime.now().uptimeNanoseconds` sampled immediately before
the unit is dispatched and once more when its record has passed the whitelist. It is never the wall clock
and never a whole-batch total. Durations are integer microseconds. The median is the middle value, or the
integer mean of the two middle values; p95 is nearest-rank (`ceil(0.95 n)`), with no interpolation, so
every reported number is a duration that actually occurred. A unit with no valid evidence contributes to
`MISSING`, not to a zero.

## Self-check

28 synthetic samples, all in memory — 26 estimator windows (10 estimates, 7 abstentions, 9 invalid
inputs), plus 2 window-construction cases — checked by 34 assertions:

| Kind | Count | What it asserts |
| --- | --- | --- |
| per-sample | 26 | exact rendering: outcome shape, label or abstention reason, sufficiency, cue codes and cue line ids |
| window construction | 2 | 12 lines → last 8 with order and speakers preserved; a short window is returned unchanged |
| invariants | 6 | no abstention/rejection is readable as `neutral`; `estimate` ⇔ `clear`, abstain ⇒ `ambiguous`/`insufficient`, rejected ⇒ no sufficiency; the rendering is a closed vocabulary (four cue codes, no input text, no identity terms); cue ids are sorted, unique and belong to `Them` lines of that window; the `phone` tag is behaviourally inert; 100 repeats are byte-identical |

Each check prints `SELF_CHECK PASS|FAIL <name>`, and every sample prints one `SAMPLE <name> <render>`
line as reviewer evidence. Sample names:

- estimates: `label-formal-english`, `label-formal-chinese`, `label-brief-english`,
  `label-brief-chinese`, `label-neutral-english`, `label-neutral-chinese`, `label-mixed-english`,
  `label-mixed-chinese`, `label-neutral-amid-polite-acknowledgements`,
  `label-mixed-dual-line-not-variation`;
- abstentions: `abstain-conflicting-single-line`, `abstain-no-them-line`, `abstain-weak-formal`,
  `abstain-single-brief`, `abstain-few-plain`, `abstain-non-question-markers-ignored`,
  `abstain-dual-plus-plain`;
- invalid input: `reject-empty-window`, `reject-window-exceeds-limit`, `reject-blank-line-id`,
  `reject-duplicate-line-id`, `reject-nonopaque-line-id`, `reject-blank-line-text`,
  `reject-english-condition-mismatch`, `reject-chinese-condition-mismatch`,
  `reject-mixed-condition-mismatch`.

Four samples are regression pins for independently reviewed findings: a polite non-question must not
count as formality nor block `neutral` (`label-neutral-amid-polite-acknowledgements`,
`abstain-non-question-markers-ignored`), a terse-and-polite line beside an ordinary question must
abstain rather than claim cross-turn variation (`abstain-dual-plus-plain`), and a terse-and-polite line
beside a standalone formal/terse pair must stay out of `style-varies-across-turns`
(`label-mixed-dual-line-not-variation`).

Some samples carry alternate spellings that must render identically, so the fail-closed checks are
exercised by more than one input (`source/app:12`, `T 1`, `1T` and a 33-character id for the id rule;
a weak-formal window with three ordinary questions beside it, which would otherwise fall through to
`neutral`).

The checks were validated by mutation: setting `briefLinesForEstimate` to 1, removing the
`markerTotal == 0` guard on `neutral`, disabling the conflicting-cue rule, dropping the language
check, counting formal markers on non-question lines (F1), letting terse-and-polite lines create
`mixed` (F2), or letting a terse-and-polite line join the variation cue each makes the corresponding
sample fail, so the suite is not vacuous.

### Fixture-runner checks

`--verify-fixture-runner` runs 34 in-memory checks over the reader, the validator, the runner, the
record whitelist, the stop-line rendering and the command line: no fixture file, no run, no record on
disk. Each prints `FIXTURE_CHECK PASS|FAIL <name>`, and the declared count is reconciled with the number
that ran.

| Kind | Count | What it asserts |
| --- | --- | --- |
| accepted fixtures | 2 | a minimal fixture and a three-stratum fixture decode and validate |
| emitted records | 4 | one record per unit; the frozen tail limit is applied; no line text appears; the ledger reconciles |
| file-level stops | 10 | not JSON, root not an object, unknown field at root/unit/line, missing field, a quoted `phone`, wrong version, empty units, `--expect-units` mismatch |
| unit-level stops | 8 | non-opaque id, unknown stratum, unknown language, `phone: true`, duplicate `(case_id, attempt_id)`, duplicate line id, blank text, trigger trimmed out of the window |
| rejected window | 1 | a unit the estimator rejects stops the batch at that unit and keeps the records already emitted |
| record whitelist | 4 | an extra key, smuggled fixture text, or a cue naming a `You` line is refused; a genuine estimator record is accepted |
| stop-line safety | 2 | an unknown key holding a space, a newline and non-ASCII text is replaced by the fixed marker — at root (`field=unrecognized`) and under a unit (`field=units[0].unrecognized`) — so the key never appears and no second line can be forged |
| command line | 3 | a single `--run-fixture`/`--expect-units` pair still parses; a repeated `--expect-units` and a repeated `--run-fixture` are malformed and keep the first value |

These checks were validated by mutation too: removing the `phone: false` guard, the tail trim, the
duplicate-`(case_id, attempt_id)` guard, the record key whitelist or the fixture-text guard each makes
the matching check fail, so the suite is not vacuous. The same holds for the two findings this revision
fixes: restoring the raw-key echo (in `checkKeys` and in `Stop.safeField`) fails both stop-line checks,
and letting a repeated option overwrite the first value fails both command-line checks.

### Measurement checks

`--verify-measure` runs 44 in-memory checks over the label manifest, the terminal bookkeeping, the metric
arithmetic and the clock: no fixture file, no label file, no run. Each prints
`MEASURE_CHECK PASS|FAIL <name>`, and the declared count is reconciled with the number that ran.

| Kind | Count | What it asserts |
| --- | --- | --- |
| label manifest | 18 | a valid entry and a valid `not-estimable` entry are accepted; `unresolved`, an unknown status, an unknown style, an unknown sufficiency and an inconsistent `clear`/`not-estimable` pair are refused; duplicate, missing, extra, unknown-field, missing-field, wrong-version, non-opaque, empty and wrong-revision manifests are refused; a label field inside a fixture unit is an unknown fixture field |
| duplicate JSON members | 4 | a repeated member name is refused in the fixture root/unit, in a label entry and inside a window line, and the stop names the object's structural path without echoing the member name or either value |
| terminals | 4 | one line per planned unit; an estimate and an abstention are booked with their own terminal and a real duration; a rejected window is booked `failed` and leaves the remaining units `not-run` |
| metrics | 8 | M1 counts a correct abstention as satisfied and a wrong label as unsatisfied; M2/M3 share the clear denominator while only the matching label counts as correct; M4/M5 cover over-abstention; a zero denominator renders `N/A`; M6 has all ten columns plus coverage; M7 reports every stratum × language cell including the zeros; M8 splits each reason by human sufficiency |
| M9 and the ledger | 5 | median for odd and even samples; p95 by nearest rank with no interpolation; a backwards clock books `missing` and stops without reporting M9; the terminal counts add up to `N`; a duplicated unit breaks the ledger and withholds every metric |
| output whitelist | 3 | no unit line carries fixture text; an extra key is refused; every summary line passes the closed-key check |
| command line | 2 | `--measure-fixture` without `--labels` is malformed; a repeated `--labels` is malformed and keeps the first path |

These checks were validated by mutation as well: removing the `unresolved` guard fails
`labels-reject-unresolved`; making the M1 predicate accept any estimate fails
`m2-excludes-wrong-label-estimate`; accepting an abstention where an estimate was required fails
`m1-counts-satisfied-actions` and `m2-m3-clear-subset`; dropping the `not-run` fill fails
`measure-books-failed-and-not-run`; and letting p95 fall back to the maximum fails
`m9-p95-nearest-rank`. `m2-excludes-wrong-label-estimate` exists because the first mutation run showed the
suite could not tell a right label from a wrong one — a gap worth keeping closed rather than explaining.
The two parser fixes are covered the same way: removing the revision guard fails
`labels-reject-revision-mismatch`, removing either duplicate-member scan fails its duplicate checks, and
letting the scan echo the repeated name fails `duplicate-field-at-line-level` and
`duplicate-field-stop-omits-values`.

## What these numbers do not mean

The samples are hand-written and the assertions are about this code's own behaviour. Nothing here is
a style-recognition accuracy measurement, a latency measurement, a cost measurement or a Phase 1
release decision, and no run over real or redacted material exists — such a run needs the owner's
separate approval of the fixture set, the unit count `N`, the repeats, the label process, the metric
rules and the storage controls.

`--run-fixture` changes what is *possible*, not what is *authorized*. No evaluation fixture exists in
this repository, no evaluation has been run, and the mode produces prototype output only: no accuracy
figure, no M1–M9 report, no T6/T7 pass and no Phase 1 decision follows from using it. The self-check
and fixture-runner strings are parser and validator inputs, not evaluation cases: like the 28
self-check windows they must not be reused, reordered or parameterised into the evaluation set.

`--measure-fixture` likewise changes what is *possible*, not what is *authorized*. No evaluation fixture,
no label manifest and no run exist; the entry has never been pointed at 32 cases, so it produces no
M1–M9 result, no ledger for a real batch and no timing distribution. Its output is descriptive by
construction: no PASS/FAIL, no threshold and no accuracy claim, and the per-unit durations describe this
machine's offline loop only — not audio capture, not end-to-end reply latency. Content hashes of the
fixture and the label file appear in the preregistration's allowed report fields but are still an open
owner decision, so this entry prints none of them.
