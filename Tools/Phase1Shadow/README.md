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
PHASE1_SELF_CHECKS=30/30
PHASE1_SELF_SAMPLE_WINDOWS=22
PHASE1_SELF_SAMPLE_WINDOW_CASES=2
PHASE1_SELF_SAMPLES=24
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
| Brief question | question-form line of ≤ `4` Latin words, or ≤ `6` CJK units |
| Plain question | question-form line of ≥ `5` Latin words, or ≥ `10` CJK units |
| Formal markers needed for `formal` | ≥ `2` across the window, ≤ `3` counted per line |
| Terse questions needed for `brief-reviewer-like` | ≥ `2` |
| Plain questions needed for `neutral` | ≥ `3`, and zero formal markers in the window |
| Cue vocabulary | `formal-marker`, `brief-utterance`, `plain-register`, `style-varies-across-turns` |

Only question-form `Them` lines carry style evidence, so a terse acknowledgement such as "Got it." is
ignored rather than read as brevity. Units are "CJK characters + Latin word tokens", so 7–9 CJK units
is deliberately a dead zone that produces no evidence.

Decision order (first match wins):

1. invalid input → `rejected` (see below);
2. no `Them` line → `abstain`, `insufficient`, `no-interviewer-line`;
3. every piece of evidence is a line that is both terse and formally worded → `abstain`, `ambiguous`,
   `conflicting-cues`;
4. formal and terse evidence both present (in different lines) → `estimate mixed`;
5. ≥ 1 formal line and ≥ 2 formal markers → `estimate formal`;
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

- Repeated terse-but-polite questions ("Could you elaborate?", "Would you clarify?") stay
  `ambiguous`: the vocabulary cannot separate "terse" from "polite" inside one short line.
- `mixed` can be estimated from two lines, one of each register; it does not require the variation to
  repeat, so a single terse follow-up beside one formal line already counts as variation.
- A formal marker anywhere in the window blocks `neutral` even when three ordinary questions
  dominate, because partial evidence must not be folded into a positive label.
- Marker matching is a fixed substring list (English politeness/corporate phrases, Chinese
  `请问`/`能否`/`您`/…), with no stemming, negation handling or context beyond the line.
- Nothing here measures whether a styled answer is better, and nothing here is evidence about real
  interviewers.

## Self-check

24 synthetic samples, all in memory — 22 estimator windows (8 estimates, 5 abstentions, 9 invalid
inputs), plus 2 window-construction cases — checked by 30 assertions:

| Kind | Count | What it asserts |
| --- | --- | --- |
| per-sample | 22 | exact rendering: outcome shape, label or abstention reason, sufficiency, cue codes and cue line ids |
| window construction | 2 | 12 lines → last 8 with order and speakers preserved; a short window is returned unchanged |
| invariants | 6 | no abstention/rejection is readable as `neutral`; `estimate` ⇔ `clear`, abstain ⇒ `ambiguous`/`insufficient`, rejected ⇒ no sufficiency; the rendering is a closed vocabulary (four cue codes, no input text, no identity terms); cue ids are sorted, unique and belong to `Them` lines of that window; the `phone` tag is behaviourally inert; 100 repeats are byte-identical |

Each check prints `SELF_CHECK PASS|FAIL <name>`, and every sample prints one `SAMPLE <name> <render>`
line as reviewer evidence. Sample names:

- estimates: `label-formal-english`, `label-formal-chinese`, `label-brief-english`,
  `label-brief-chinese`, `label-neutral-english`, `label-neutral-chinese`, `label-mixed-english`,
  `label-mixed-chinese`;
- abstentions: `abstain-conflicting-single-line`, `abstain-no-them-line`, `abstain-weak-formal`,
  `abstain-single-brief`, `abstain-few-plain`;
- invalid input: `reject-empty-window`, `reject-window-exceeds-limit`, `reject-blank-line-id`,
  `reject-duplicate-line-id`, `reject-nonopaque-line-id`, `reject-blank-line-text`,
  `reject-english-condition-mismatch`, `reject-chinese-condition-mismatch`,
  `reject-mixed-condition-mismatch`.

Some samples carry alternate spellings that must render identically, so the fail-closed checks are
exercised by more than one input (`source/app:12`, `T 1`, `1T` and a 33-character id for the id rule;
a weak-formal window with three ordinary questions beside it, which would otherwise fall through to
`neutral`).

The checks were validated by mutation: setting `briefLinesForEstimate` to 1, removing the
`markerTotal == 0` guard on `neutral`, disabling the conflicting-cue rule, or dropping the language
check each makes the corresponding sample fail, so the suite is not vacuous.

## What these numbers do not mean

The samples are hand-written and the assertions are about this code's own behaviour. Nothing here is
a style-recognition accuracy measurement, a latency measurement, a cost measurement or a Phase 1
release decision, and no run over real or redacted material exists — such a run needs the owner's
separate approval of the fixture set, the unit count `N`, the repeats, the label process, the metric
rules and the storage controls.
