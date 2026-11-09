# Phase 1 Shadow: local style-rule prototype

Owner-approved offline prototype from
[`docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md`](../../docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md)
and the root `next-execute-prompt.md`. It estimates `neutral`, `formal`, `brief-reviewer-like` or
`mixed` wording register from a frozen window of synthetic lines, and abstains when the evidence is
ambiguous or insufficient.

Scope is deliberately narrow:

- pure functions; the window and the condition tags arrive as arguments and nothing else is read —
  no profile, no personal history, no reply card, no credential, no config, no clock, no network;
- no file, no directory, no report, no run data of its own. `--self-check` and
  `--verify-fixture-runner` print to stdout and write nothing; `--run-fixture` reads the one path it
  is given, read-only, and writes nothing but stdout (see “Read-only fixture runner”);
- not wired into the app, `AppCoordinator`, `ReplySuggester.suggest` or the Phase 0 harness; no
  production source, prompt or display path is touched;
- the labels describe wording register only. They are not a claim about who the interviewer is, and
  `neutral` is an expression label, not a failure or missing material.

## Run it

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
/tmp/phase1-shadow --verify-fixture-runner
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

Any other argument prints usage and exits 2, except the `--run-fixture` form below.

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

`--run-fixture <path> [--expect-units <n>]` is the only mode that reads a file. It exists so a later,
separately approved evaluation can call the unchanged estimator on approved synthetic material. It is
**not** that approval: creating a fixture, choosing the run count, `N`, the output location and the
label process all still need the owner's separate written approval, and no fixture ships with this
repository.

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
unechoed key cannot write into the stop line or forge a second one. A unit must declare `phone: false` (the plan fixes it), a stratum in `S1`–`S8`, a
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
`Phase1FixtureRun.StopCode`.

### Isolated run

All three modes were run under `sandbox-exec` with `(deny network*)`, `(deny file-write*)` and denied
reads of the app log, the app data directory, the keychain and `~/.ssh`, and all three produced their
normal output. That is the evidence that the runner needs no network and writes nothing:

```bash
sandbox-exec -f /tmp/phase1-isolation.sb /tmp/phase1-shadow --run-fixture <path>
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
