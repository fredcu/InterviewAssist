# Phase 0 offline replay harness

Implements the owner-approved offline runner from
[`docs/CONVERSATION_FIRST_PHASE0_PLAN.md`](../../docs/CONVERSATION_FIRST_PHASE0_PLAN.md):
5 quality cases (`N=5`) + 2 lifecycle cases (`L=2`), one attempt each, fixed simulated responses,
no network, no API key, no app start.

## Run it

```bash
bash scripts/run_phase0_offline_harness.sh            # new run id from Australia/Sydney time
bash scripts/run_phase0_offline_harness.sh Phase0-x   # explicit run id
```

The script compiles with `swiftc` (no Xcode project needed), runs the binary under
`sandbox-exec`, then verifies permissions, the file allow-list and the app log/history, and appends
that evidence to `report.md`.

Data root (owner-approved, never in Git):

```
/Users/fredcu/InterviewAssist-Evaluation/phase0/<run-id>/
  manifest.json  fixtures/  requests/  responses/  ratings/  report.md
```

Directories are `0700`, files `0600`, no symlink component, no overwrite.

## What is reused from production

Compiled unchanged, so filtering, prompt assembly and parsing are the shipping code:

| file | used for |
| --- | --- |
| `Support/Config.swift` | every threshold, the model id, the timeout, `replyInstructions` |
| `Translation/ReplySuggester.swift` | `isLongEnough`, `isChinese`, `transcriptPrompt`, `parse` |
| `Stores/TranscriptStore.swift` | `commit` (trim/blank rules, line cap) |
| `Stores/ReplyStore.swift` | `add` (newest-first card cap) |

`OpenAIChat`, `DebugLog` and `KeychainStore` are **not** compiled: `HarnessShims.swift` provides
aborting stand-ins, so a real request, a credential read or a log write is impossible rather than
merely unlikely. The orchestration that owns those side effects
(`AppCoordinator.updateReply`, `ReplySuggester.suggest`) is mirrored step by step in `CaseRun.swift`
with the production line numbers quoted next to each rule.

## Fixtures

`fixtures/*.json` are synthetic (no real profile, history, transcript or model output). Each one
carries the full profile snapshot, the ordered committed lines, the previously displayed cards, the
frozen human labels, the scripted transport and the lifecycle assertions. Lines that no script step
commits are *seeded* into the transcript before the replay window, which is how a case can show a
previous card without inventing an extra (superseded) request.

Scope is locked: the harness refuses to run unless it finds exactly 5 quality + 2 lifecycle
fixtures, and an unknown lifecycle assertion id is a hard error rather than a silent pass.

## What the numbers mean

`report.md` verifies context assembly, filter decisions, terminal states, the
`N = filtered + not-run + missing + cancelled + failed + redacted + skip + reply` identity, the
short-line-filter miss rate and the lifecycle event order. Because every reply is a canned fixture
string, none of it is evidence about model quality, style, latency or cost; fact (`F`/`C`) and
style (`S`) stay unadjudicated and are reported as `N/A` with explicit unjudgeable counts.
