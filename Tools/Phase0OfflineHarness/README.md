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

In-memory checks only — creates no run directory and writes no file:

```bash
swiftc -swift-version 5 -O -o /tmp/phase0-harness \
  StealthApp/Sources/Stealth/Support/Config.swift \
  StealthApp/Sources/Stealth/Translation/ReplySuggester.swift \
  StealthApp/Sources/Stealth/Stores/TranscriptStore.swift \
  StealthApp/Sources/Stealth/Stores/ReplyStore.swift \
  Tools/Phase0OfflineHarness/*.swift
/tmp/phase0-harness --self-check     # path traversal, privacy gate, action verdicts
```

The wrapper's change-list parser has its own self-check — no git call, no build, no sandbox, no run
directory, no file:

```bash
bash scripts/run_phase0_offline_harness.sh --self-check   # accept/refuse cases for the listing parser
```

Run-context probe — collects the real wrapper hash and worktree state and checks them against what
a wrapper declared. Writes nothing and creates no run directory:

```bash
/tmp/phase0-harness --probe-context --repo-root "$PWD" \
  --wrapper-path scripts/run_phase0_offline_harness.sh \
  --wrapper-sha256 "$(shasum -a 256 scripts/run_phase0_offline_harness.sh | awk '{print $1}')" \
  --git-head "$(git rev-parse HEAD)" --worktree-clean "$(test -z "$(git status --porcelain=v1)" && echo yes || echo no)" \
  --worktree-changes-json '[ "path with space/a, b.swift" ]'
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

Every write goes through `PathSafety`: the run id must be one safe component, a relative path must
have 1–3 components with no `.`/`..`/empty part and an allow-listed top level, and the resolved path
must stay inside the run directory. A rejection is fatal; nothing is written.

Each run records the wrapper script's SHA-256 and the worktree state at run time (`run_context`,
`sources.wrapper`). The harness does not trust the declared values: it re-hashes the wrapper file and
runs `git rev-parse HEAD` / `git status --porcelain=v1 -z --no-renames` (with `--no-optional-locks`,
so nothing is written) and stops before creating a run directory if **any** declared value differs —
the wrapper hash, the HEAD, the clean flag *and* the change list itself.

The change list travels as a JSON array (`--worktree-changes-json`), because a comma-joined string
cannot represent a path containing a comma and `awk '{print $NF}'` truncates a path containing a
space. `-z --no-renames` gives one unambiguous path per NUL-terminated entry.

Both sides read that listing as bytes and **fail closed** instead of guessing, before any directory or
file exists. The run stops when

- a non-empty listing does not end with NUL, so its last entry may be truncated;
- any entry is not exactly `XY<space>PATH` — truncated, missing the separator, or the bare second path
  of a rename/copy record, which would otherwise be read as a status prefix;
- either status column is `R` or `C`, because such a record carries two paths in one NUL field, so the
  listing is not one path per entry;
- a status byte is outside the porcelain v1 set;
- the path bytes are not valid UTF-8.

A replacing decode (`String(decoding:as:)`, Python's `decode("utf-8", "replace")`) is never used: it
maps every invalid sequence onto `�`, so path bytes `0xff` and `0xfe` would become the same string and
a path edited during the run could still compare equal. The two lists are then compared **byte for
byte**, not with `String ==`: that operator is Unicode canonical equivalence, so NFC `é` (`C3 A9`) and
NFD `e` + U+0301 (`65 CC 81`) are "equal" as strings although Git holds different byte sequences.

The wrapper and the probe make the same decision; `scripts/run_phase0_offline_harness.sh --self-check`
and `--self-check` cover the same accept/refuse spellings (`R `, ` R`, `C `, ` C`, a listing with no
trailing NUL, a truncated entry, a missing separator, an unknown status byte, `0xff` and `0xfe` paths,
NFC vs NFD path bytes, plus spaces, commas and multibyte UTF-8 that must still be accepted).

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

Action is reported as `action_verification`, never as a completion rate over simulated text:
only mechanically decidable units get a `verified-` verdict (wrong skip, short-line-filter miss,
SKIP expectation with the previous card kept or lost). An `answer`/`clarify` expectation with a
reply text is `unassessable-without-adjudication`, because "answered the last question and covered
the required points" needs a reviewer. `reply_presence` is reported separately and describes only
that a reply text exists.

Two more buckets stay out of every success or observed-failure count:

- `unassessable-redacted` — the output needed redaction, so the action is *unknown* (plan line 74),
  not a failure and not a success;
- `unknown-expected-action` — the frozen label is not `answer`/`clarify`/`skip`; a real run refuses
  to start on such a fixture instead of reporting it as "no usable output".

Every fixture JSON and every response body (including the body behind a SKIP) is scanned before it
is written; a finding blocks the write and the unit becomes `redacted` with no text persisted.
