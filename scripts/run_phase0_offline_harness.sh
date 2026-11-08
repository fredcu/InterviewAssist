#!/usr/bin/env bash
# scripts/run_phase0_offline_harness.sh
#
# Builds and runs the Phase 0 offline replay harness (docs/CONVERSATION_FIRST_PHASE0_PLAN.md).
#
# What it guarantees:
#   * compiles the REAL Config / ReplySuggester / TranscriptStore / ReplyStore sources plus the
#     harness, with OpenAIChat / DebugLog / KeychainStore replaced by aborting shims;
#   * runs the binary under sandbox-exec with (deny network*) and no write access to the repo,
#     ~/Library/Logs/Stealth, ~/Library/Application Support/InterviewAssist or ~/Library/Keychains;
#   * writes only into /Users/fredcu/InterviewAssist-Evaluation/phase0/<run-id>/;
#   * verifies 0700/0600 permissions and the file allow-list, checks that the app log / history did
#     not change, then appends that evidence to the run's report.md.
#   * refuses to start if the worktree change list cannot be carried losslessly (rename/copy entry in
#     either status column, malformed entry, unknown status byte, or a path that is not valid UTF-8);
#     `--self-check` exercises that parser without touching git or the filesystem.
#
# Build artefacts live in a mktemp directory outside the repo and are removed on exit. Run data is
# never deleted here.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

APPROVED_ROOT="/Users/fredcu/InterviewAssist-Evaluation/phase0"
FIXTURES_DIR="$REPO_ROOT/Tools/Phase0OfflineHarness/fixtures"
STEALTH_LOG="$HOME/Library/Logs/Stealth/stealth.log"
HISTORY_DIR="$HOME/Library/Application Support/InterviewAssist/history"

COMPILED_SOURCES=(
  "StealthApp/Sources/Stealth/Support/Config.swift"
  "StealthApp/Sources/Stealth/Translation/ReplySuggester.swift"
  "StealthApp/Sources/Stealth/Stores/TranscriptStore.swift"
  "StealthApp/Sources/Stealth/Stores/ReplyStore.swift"
)

log() { printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- change-list parser
# `git status --porcelain=v1 -z --no-renames` on stdin -> a JSON array of paths on stdout.
#
# The listing is parsed as bytes. It fails closed (message on stderr, exit 2) instead of guessing:
#   * a path that is not valid UTF-8 — decoding with `replace` folds every invalid sequence onto
#     U+FFFD, so path bytes 0xff and 0xfe would become the same string and a path edited during the
#     run could still compare equal;
#   * a non-empty listing that does not end with NUL, so its last entry may be truncated;
#   * an entry that is not exactly `XY<space>PATH` — truncated, missing the separator, or the second
#     path of a rename/copy record, which would otherwise be read as a status prefix;
#   * a rename or copy in *either* status column, because such a record carries two paths in one NUL
#     field and cannot be read as one path per entry; or
#   * a status byte outside the porcelain v1 set.
#
# A JSON array is used because a comma-joined string cannot carry a path containing a comma, and
# `-z` is used because the non-`-z` form quotes and escapes unusual path bytes.
worktree_change_paths() {
  python3 -c '
import json, sys

# porcelain v1: X in M A D R C T U, Y in M A D T U, space for an unmodified column,
# ? for untracked and ! for ignored entries.
STATUS = b" MADRCUT?!"

raw = sys.stdin.buffer.read()
# `-z` terminates every entry with NUL, so a non-empty listing that does not end with one is
# truncated and must not be read as a complete list.
if raw and not raw.endswith(b"\x00"):
    sys.stderr.write("worktree listing is not NUL-terminated, so its last entry may be truncated: %r\n" % raw[-80:])
    raise SystemExit(2)

paths = []
for entry in raw.split(b"\x00"):
    if not entry:
        continue
    if len(entry) < 4 or entry[2:3] != b" ":
        sys.stderr.write("worktree listing has an entry that is not `XY<space>PATH`: %r\n" % entry)
        raise SystemExit(2)
    first, second = entry[0], entry[1]
    if first in b"RC" or second in b"RC":
        sys.stderr.write("worktree listing has a rename/copy entry, which carries a second path in the same NUL field: %r\n" % entry)
        raise SystemExit(2)
    if first not in STATUS or second not in STATUS:
        sys.stderr.write("worktree listing has an unknown status byte: %r\n" % entry[:3])
        raise SystemExit(2)
    try:
        path = entry[3:].decode("utf-8")
    except UnicodeDecodeError:
        sys.stderr.write("worktree path is not valid UTF-8 and cannot be carried losslessly: %r\n" % entry[3:])
        raise SystemExit(2)
    paths.append(path)
sys.stdout.buffer.write(json.dumps(sorted(paths), ensure_ascii=False).encode("utf-8"))
'
}

# ---------------------------------------------------------------- parser self-check
# `bash scripts/run_phase0_offline_harness.sh --self-check` runs only these checks: no git call, no
# build, no sandbox, no run directory, no file. The accept/refuse inputs are the same spellings the
# harness self-check uses, so both sides are shown to fail closed on the same bytes.
self_check_accept() { # name expected_json printf_listing
  local name="$1" expected="$2" got status
  set +e
  got="$(printf '%b' "$3" | worktree_change_paths 2>/dev/null)"
  status=$?
  set -e
  if [[ $status -eq 0 && "$got" == "$expected" ]]; then
    printf 'SELF_CHECK PASS %s\n' "$name"
    return 0
  fi
  printf 'SELF_CHECK FAIL %s (exit=%s got=%s)\n' "$name" "$status" "$got"
  return 1
}

self_check_refuse() { # name printf_listing
  local name="$1" status
  set +e
  printf '%b' "$2" | worktree_change_paths >/dev/null 2>&1
  status=$?
  set -e
  if [[ $status -ne 0 ]]; then
    printf 'SELF_CHECK PASS %s\n' "$name"
    return 0
  fi
  printf 'SELF_CHECK FAIL %s (the parser accepted a listing it must refuse)\n' "$name"
  return 1
}

wrapper_self_check() {
  local failures=0
  self_check_accept accepts_modified_with_spaces_and_commas \
    '["dir name with space/file, comma.swift", "plain.swift"]' \
    ' M dir name with space/file, comma.swift\0?? plain.swift\0' || failures=$((failures + 1))
  self_check_accept accepts_multibyte_utf8_path '["路径/文件.swift"]' \
    ' M 路径/文件.swift\0' || failures=$((failures + 1))
  self_check_accept accepts_empty_listing '[]' '' || failures=$((failures + 1))
  self_check_refuse refuses_rename_in_first_column 'R  new.swift\0old.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_rename_in_second_column ' R new.swift\0old.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_copy_in_first_column 'C  new.swift\0old.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_copy_in_second_column ' C new.swift\0old.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_truncated_entry ' M\0' || failures=$((failures + 1))
  self_check_refuse refuses_entry_without_separator ' Mxpath.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_bare_second_path ' M a.swift\0old.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_unknown_status_byte 'ZZ path.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_listing_without_trailing_nul ' M file.swift' || failures=$((failures + 1))
  self_check_refuse refuses_last_entry_without_trailing_nul ' M a.swift\0 M b.swift' || failures=$((failures + 1))
  # 0xff and 0xfe are the bytes the review paired: both become U+FFFD under `replace`.
  self_check_refuse refuses_non_utf8_path_ff ' M .\0377.swift\0' || failures=$((failures + 1))
  self_check_refuse refuses_non_utf8_path_fe ' M .\0376.swift\0' || failures=$((failures + 1))
  if [[ $failures -eq 0 ]]; then
    printf 'WRAPPER_SELF_CHECK=PASS\n'
    printf 'WRAPPER_SELF_CHECK_WROTE_NOTHING=true\n'
    return 0
  fi
  printf 'WRAPPER_SELF_CHECK=FAIL %s\n' "$failures"
  return 1
}

if [[ "${1:-}" == "--self-check" ]]; then
  if wrapper_self_check; then exit 0; fi
  exit 1
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/phase0-harness.XXXXXX")"
cleanup() { rm -rf "$WORK_DIR"; }
trap cleanup EXIT

# ---------------------------------------------------------------- preconditions
[[ "$(uname -s)" == "Darwin" ]] || fail "this harness must run on macOS"
[[ -d "$FIXTURES_DIR" ]] || fail "fixtures directory missing: $FIXTURES_DIR"
command -v swiftc >/dev/null || fail "swiftc not found"
command -v sandbox-exec >/dev/null || fail "sandbox-exec not found"

GIT_BRANCH="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD)"
GIT_HEAD="$(git -C "$REPO_ROOT" rev-parse HEAD)"
SWIFT_VERSION="$(swiftc --version 2>&1 | head -2 | tr '\n' ' ')"

# Run-context metadata (review finding 1). These were referenced but never assigned, so `set -u`
# aborted a normal invocation at the first log line. They are now collected from the real wrapper
# file and the real worktree, and the harness re-derives both values itself and refuses to run
# unless its own measurement matches.
WRAPPER_PATH="scripts/run_phase0_offline_harness.sh"
WRAPPER_SHA256="$(shasum -a 256 "$REPO_ROOT/$WRAPPER_PATH" | awk '{print $1}')"

# Change-list transport is a JSON array (see `worktree_change_paths` above): a path keeps its spaces
# and commas verbatim, and a rename/copy entry, a malformed entry or a non-UTF-8 path stops the run
# here instead of being folded into a comparable string.
WORKTREE_CHANGES_JSON="$(git -C "$REPO_ROOT" status --porcelain=v1 -z --no-renames | worktree_change_paths)" \
  || fail "could not read the worktree change list losslessly (rename/copy entry, malformed entry, unknown status byte or non-UTF-8 path); refusing to run"
if [[ "$WORKTREE_CHANGES_JSON" == "[]" ]]; then
  WORKTREE_CLEAN="yes"
else
  WORKTREE_CLEAN="no"
fi

[[ -n "$GIT_HEAD" ]] || fail "could not read HEAD from $REPO_ROOT"
[[ -n "$WRAPPER_SHA256" ]] || fail "could not hash the wrapper script"
[[ -n "$WORKTREE_CHANGES_JSON" ]] || fail "could not read the worktree change list"

RUN_ID="${1:-Phase0-$(TZ=Australia/Sydney date '+%Y%m%d-%H%M%S')}"

log "repo        : $REPO_ROOT"
log "branch/head : $GIT_BRANCH / $GIT_HEAD"
log "wrapper     : $WRAPPER_PATH sha256=$WRAPPER_SHA256 worktree_clean=$WORKTREE_CLEAN changes=$WORKTREE_CHANGES_JSON"
log "run id      : $RUN_ID"
log "data root   : $APPROVED_ROOT/$RUN_ID"

# ---------------------------------------------------------------- build
BIN="$WORK_DIR/phase0-harness"
log "compiling harness (no OpenAIChat / KeychainStore / DebugLog sources)…"
swiftc -swift-version 5 -O -o "$BIN" \
  "${COMPILED_SOURCES[@]/#/$REPO_ROOT/}" \
  "$REPO_ROOT"/Tools/Phase0OfflineHarness/*.swift

# The harness's own code must contain no networking call at all, and the only URLSession in the
# reused production sources must be the never-instantiated stored property of ReplySuggester.
NET_HITS="$(grep -cE 'URLSession\(|URLSession\.shared|\.dataTask|session\.data\(' \
  "$REPO_ROOT"/Tools/Phase0OfflineHarness/*.swift 2>/dev/null | awk -F: '{s+=$2} END {print s+0}' || true)"
SUGGESTER_HITS="$(grep -cE 'URLSession\(' \
  "$REPO_ROOT/StealthApp/Sources/Stealth/Translation/ReplySuggester.swift" || true)"
INSTANTIATIONS="$(grep -c 'ReplySuggester()' "$REPO_ROOT"/Tools/Phase0OfflineHarness/*.swift 2>/dev/null \
  | awk -F: '{s+=$2} END {print s+0}' || true)"
[[ "$NET_HITS" == "0" ]] || fail "networking code found in the harness sources ($NET_HITS hits)"
[[ "$SUGGESTER_HITS" == "1" ]] || fail "expected exactly one URLSession in ReplySuggester.swift, found $SUGGESTER_HITS"
[[ "$INSTANTIATIONS" == "0" ]] || fail "the harness must never instantiate ReplySuggester ($INSTANTIATIONS hits)"
log "network code: harness sources $NET_HITS, ReplySuggester URLSession occurrences $SUGGESTER_HITS (stored property, class never instantiated), ReplySuggester instances created: $INSTANTIATIONS"

# ---------------------------------------------------------------- isolation baseline
stat_of() { if [[ -e "$1" ]]; then stat -f '%z %m %i' "$1"; else echo 'absent'; fi; }
LOG_BEFORE="$(stat_of "$STEALTH_LOG")"
HISTORY_BEFORE="$(ls -1 "$HISTORY_DIR" 2>/dev/null | wc -l | tr -d ' ')"
APP_RUNNING="$(pgrep -x InterviewAssist >/dev/null 2>&1 && echo yes || echo no)"
log "stealth.log before: $LOG_BEFORE (app running: $APP_RUNNING)"
log "history files before: $HISTORY_BEFORE"

# ---------------------------------------------------------------- run under sandbox
PROFILE="$WORK_DIR/profile.sb"
cat >"$PROFILE" <<EOF
(version 1)
(allow default)
(deny network*)
(deny file-write*
  (subpath "$REPO_ROOT")
  (subpath "$HOME/Library/Logs/Stealth")
  (subpath "$HOME/Library/Application Support/InterviewAssist")
  (subpath "$HOME/Library/Keychains")
  (subpath "$HOME/.ssh"))
(deny file-read*
  (subpath "$HOME/Library/Logs/Stealth")
  (subpath "$HOME/Library/Application Support/InterviewAssist")
  (subpath "$HOME/Library/Keychains")
  (subpath "$HOME/.ssh"))
EOF

log "running harness under sandbox-exec (deny network*, deny app data/log/keychain)…"
set +e
sandbox-exec -f "$PROFILE" "$BIN" \
  --root "$APPROVED_ROOT" \
  --run-id "$RUN_ID" \
  --fixtures "$FIXTURES_DIR" \
  --repo-root "$REPO_ROOT" \
  --git-head "$GIT_HEAD" \
  --git-branch "$GIT_BRANCH" \
  --swift-version "$SWIFT_VERSION" \
  --wrapper-path "$WRAPPER_PATH" \
  --wrapper-sha256 "$WRAPPER_SHA256" \
  --worktree-clean "$WORKTREE_CLEAN" \
  --worktree-changes-json "$WORKTREE_CHANGES_JSON"
RUN_EXIT=$?
set -e
log "harness exit: $RUN_EXIT"

RUN_DIR="$APPROVED_ROOT/$RUN_ID"
[[ -d "$RUN_DIR" ]] || fail "run directory was not created: $RUN_DIR"

# ---------------------------------------------------------------- post-run verification
PROBLEMS=()

while IFS= read -r dir; do
  [[ -z "$dir" ]] && continue
  perms="$(stat -f '%OLp' "$dir")"
  [[ "$perms" == "700" ]] || PROBLEMS+=("directory mode $perms: $dir")
done < <(find "$RUN_DIR" -type d)

while IFS= read -r file; do
  [[ -z "$file" ]] && continue
  perms="$(stat -f '%OLp' "$file")"
  [[ "$perms" == "600" ]] || PROBLEMS+=("file mode $perms: $file")
done < <(find "$RUN_DIR" -type f)

ALLOWED_TOP=" manifest.json fixtures requests responses ratings report.md "
for entry in "$RUN_DIR"/*; do
  name="$(basename "$entry")"
  [[ "$ALLOWED_TOP" == *" $name "* ]] || PROBLEMS+=("unexpected entry: $name")
done

if find "$RUN_DIR" -type l | grep -q .; then PROBLEMS+=("symlink present under the run directory"); fi

LOG_AFTER="$(stat_of "$STEALTH_LOG")"
HISTORY_AFTER="$(ls -1 "$HISTORY_DIR" 2>/dev/null | wc -l | tr -d ' ')"

if [[ "$LOG_AFTER" != "$LOG_BEFORE" ]]; then
  if [[ "$APP_RUNNING" == "yes" ]]; then
    LOG_NOTE="取值在本次运行期间变化，但生产 App 当时正在运行；沙箱对该路径的写入已被拒绝，变化归属 App 而非 harness"
  else
    PROBLEMS+=("stealth.log changed: $LOG_BEFORE -> $LOG_AFTER")
    LOG_NOTE="changed"
  fi
else
  LOG_NOTE="未变化"
fi

if [[ "$HISTORY_AFTER" != "$HISTORY_BEFORE" ]]; then
  if [[ "$APP_RUNNING" == "yes" ]]; then
    HISTORY_NOTE="数量变化，但生产 App 当时正在运行（归属 App）"
  else
    PROBLEMS+=("history file count changed: $HISTORY_BEFORE -> $HISTORY_AFTER")
    HISTORY_NOTE="changed"
  fi
else
  HISTORY_NOTE="未变化"
fi

[[ "$RUN_EXIT" -eq 0 ]] || PROBLEMS+=("harness exit code $RUN_EXIT")

FILE_COUNT="$(find "$RUN_DIR" -type f | wc -l | tr -d ' ')"
DIR_COUNT="$(find "$RUN_DIR" -type d | wc -l | tr -d ' ')"

VERDICT="PASS"
if [[ ${#PROBLEMS[@]} -gt 0 ]]; then VERDICT="FAIL"; fi

# ---------------------------------------------------------------- append evidence to report.md
REPORT="$RUN_DIR/report.md"
[[ -f "$REPORT" ]] || fail "harness did not write report.md (exit $RUN_EXIT); the partial run directory was left in place"
NOW_CLOCK="$(TZ=Australia/Sydney date '+%H:%M')"
python3 - "$REPORT" "$NOW_CLOCK" "$VERDICT" "$RUN_DIR" "$FILE_COUNT" "$DIR_COUNT" \
  "$LOG_BEFORE" "$LOG_AFTER" "$LOG_NOTE" "$APP_RUNNING" \
  "$HISTORY_BEFORE" "$HISTORY_AFTER" "$HISTORY_NOTE" \
  "$RUN_EXIT" "${PROBLEMS[*]:-none}" "$NET_HITS" "$SUGGESTER_HITS" "$INSTANTIATIONS" \
  "$WRAPPER_SHA256" "$WORKTREE_CLEAN" "$WORKTREE_CHANGES_JSON" <<'PYEOF'
import pathlib
import sys

(report, clock, verdict, run_dir, files, dirs, log_before, log_after, log_note,
 app_running, hist_before, hist_after, hist_note, run_exit, problems,
 net_hits, suggester_hits, instantiations,
 wrapper_sha, worktree_clean, worktree_changes) = sys.argv[1:23]

path = pathlib.Path(report)
lines = path.read_text(encoding="utf-8").splitlines()
while lines and not lines[-1].strip():
    lines.pop()
# Replace the harness's own final clock line; this section ends with a fresh one.
if lines and lines[-1].startswith("完成时间："):
    lines.pop()

section = [
    "",
    "## 11. 运行前后隔离核对（scripts/run_phase0_offline_harness.sh）",
    "",
    "| 检查 | 结果 |",
    "| --- | --- |",
    "| 沙箱策略 | `(deny network*)` + 拒绝写入仓库、`~/Library/Logs/Stealth`、`~/Library/Application Support/InterviewAssist`、`~/Library/Keychains` |",
    f"| harness 退出码 | {run_exit} |",
    f"| 运行目录权限 | {dirs} 个目录全部 0700（不符即失败） |",
    f"| 文件权限 | {files} 个文件全部 0600（不符即失败） |",
    "| 文件白名单 | 仅 manifest.json／fixtures／requests／responses／ratings／report.md |",
    "| symlink | 运行目录下无 symlink |",
    f"| `stealth.log`（大小 mtime inode） | before=`{log_before}` after=`{log_after}` → {log_note} |",
    f"| `history/` 文件数 | before={hist_before} after={hist_after} → {hist_note} |",
    f"| App 当时是否在运行 | {app_running} |",
    f"| 运行 wrapper | `scripts/run_phase0_offline_harness.sh` sha256 `{wrapper_sha}` |",
    f"| 运行时 worktree | clean={worktree_clean}，变更={worktree_changes} |",
    f"| 编译集合网络调用（harness 源码） | {net_hits} 处（`URLSession(`／`URLSession.shared`／`dataTask`／`session.data(`） |",
    f"| `ReplySuggester.swift` 的 `URLSession(` | {suggester_hits} 处（`:16` stored property，仅实例化时创建） |",
    f"| harness 中创建 `ReplySuggester` 实例 | {instantiations} 次 |",
    f"| 核对结论 | **{verdict}** |",
    "",
    f"失败项：{problems}",
    "",
    f"- 运行目录：`{run_dir}`",
    "",
    f"完成时间：{clock}",
]
path.write_text("\n".join(lines + section) + "\n", encoding="utf-8")
PYEOF
chmod 600 "$REPORT"

# ---------------------------------------------------------------- summary
echo
log "run directory: $RUN_DIR"
log "files: $FILE_COUNT in $DIR_COUNT directories"
log "isolation verdict: $VERDICT"
if [[ ${#PROBLEMS[@]} -gt 0 ]]; then
  printf 'problem: %s\n' "${PROBLEMS[@]}" >&2
fi
log "report: $REPORT"

[[ "$VERDICT" == "PASS" && "$RUN_EXIT" -eq 0 ]]

