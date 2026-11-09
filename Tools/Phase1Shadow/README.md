# Phase 1 Shadow: local style-rule prototype

Owner-approved offline prototype from
[`docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md`](../../docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md)
and the root `next-execute-prompt.md`. It estimates `neutral`, `formal`, `brief-reviewer-like` or
`mixed` wording register from a frozen window of synthetic lines, and abstains when the evidence is
ambiguous or insufficient.

Scope is deliberately narrow:

- pure functions; the window and the condition tags arrive as arguments and nothing else is read —
  no profile, no personal history, no reply card, no credential, no config, no clock, no network;
- no file, no directory, no report, no run data: the only mode is `--self-check`, which prints to
  stdout and writes nothing;
- not wired into the app, `AppCoordinator`, `ReplySuggester.suggest` or the Phase 0 harness; no
  production source, prompt or display path is touched;
- the labels describe wording register only. They are not a claim about who the interviewer is, and
  `neutral` is an expression label, not a failure or missing material.

## Run it

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
```

No Xcode project, no API key, no network. The binary lands in `/tmp`. Expected tail:

```text
PHASE1_SELF_CHECKS=34/34
PHASE1_SELF_SAMPLE_WINDOWS=26
PHASE1_SELF_SAMPLE_WINDOW_CASES=2
PHASE1_SELF_SAMPLES=28
PHASE1_SELF_CHECK=PASS
PHASE1_SELF_CHECK_WROTE_NOTHING=true
```

Any argument other than `--self-check` prints usage and exits 2.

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

## Frozen rules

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

## What these numbers do not mean

The samples are hand-written and the assertions are about this code's own behaviour. Nothing here is
a style-recognition accuracy measurement, a latency measurement, a cost measurement or a Phase 1
release decision, and no run over real or redacted material exists — such a run needs the owner's
separate approval of the fixture set, the unit count `N`, the repeats, the label process, the metric
rules and the storage controls.
