# Task：独立只读复审 Phase 0 run-context 变更列表修复

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：第三轮复审的单项发现已修复并提交，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；修复提交 `2dfa063e486f7c803c95b90f6f4a275e9056cfe0`（父提交 `2750f12`）；上轮复审对象 `d055598`。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 未变。
- **复审 PASS 之前不得进入真实 API／模型基线**；具体调用仍需负责人单独批准。

## 上一轮发现与本次修复

发现：`RunContextValidation.matches` 比对 wrapper 哈希、HEAD 与 `worktree_clean`，但未比对已采集的变更路径列表；dirty worktree 声明 `clean=no` 加伪造／过期路径列表仍通过，随后仍创建运行目录；wrapper 用 `awk '{print $NF}'` 拆路径会截断含空格的文件名。

1. `RunContextValidation.matches` 现在要求 `samePaths(declared, actual)`：两侧排序后逐项相等，不允许新增、遗漏、截断或改写；`RunContextEvidence.worktreeChangesMatch` 单独暴露该结论。
2. 变更列表改用 JSON 数组（`--worktree-changes-json`）传输，wrapper、常规运行与 `--probe-context` 共用同一种表示，空格与逗号原样保留；旧的逗号拼接参数已删除。
3. 探测端读取 `git status --porcelain=v1 -z --no-renames`（每项 NUL 分隔、单一路径、无引号转义，仍用 `--no-optional-locks` 保持只读）；若出现 rename／copy 双路径则判定无法无损解析并停止，而不是比对错误列表。
4. manifest 记录两侧列表与 `declared_matches_actual`；`runContextChecks` 新增 `worktree_changes_match_repository`，任一不符即失败。

## 已核验证据（本会话实际执行）

- `swiftc -swift-version 5 -O` 编译 4 个生产源 + `Tools/Phase0OfflineHarness/*.swift`：exit 0，输出 0 行（无 error／warning）。
- `--self-check`：**58/58 PASS**，exit 0，打印 `PHASE0_SELF_CHECK_WROTE_NOTHING=true`。新增：伪造列表拒绝、截断列表拒绝、一致列表通过、乱序列表通过、含空格与逗号的路径往返一致、NUL 列表解析保留空格逗号、rename 双路径被拒。
- `--probe-context`：与 wrapper 相同来源的声明 → `PROBE_WORKTREE_CHANGES_MATCH=true`、`PROBE_MATCH=true`、exit 0；伪造列表 `["stale/path.swift"]`（`clean=no`）→ 两者均 false、exit 1；同一组正确声明在脚本同款 `sandbox-exec`（`deny network*` + 拒绝写仓库/日志/App 数据/Keychains）下同样 `PROBE_MATCH=true`、无 git 错误。
- wrapper 元数据块在 `set -euo pipefail` 下实跑，输出 `CLEAN=no` 与 6 项 `CHANGES_JSON=[...] `（排序、可被 `json.loads` 解析）；`bash -n` 通过。
- `git status --short --branch` 在实现期间仅列出 harness 与 wrapper 的修改；未创建运行目录，`Phase0-20261108-231622` 仍为 25 文件、权限与 mtime 未变；`StealthApp/`、`docs/`、`fixtures/` 无改动。

## 明确未验证（复审须注意）

- 按范围仍未运行完整 harness、未创建运行目录：`run_context` 在 `manifest.json`／`report.md` 中的最终渲染只在编译与构造层面验证；下一次获批运行将是首次端到端执行。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；问题写进结论，由下一轮实现处理，不得先修后宣布 PASS。
- 重点核对：变更列表是否真的进入判定且不可被绕过（含空列表、乱序、重复、空格/逗号、rename）；manifest 两侧列表是否可能不一致却仍标 true；wrapper 与 harness 是否使用同一种表示；新增自检是否可能平凡通过；是否越界改了生产代码、fixture 或既有证据。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件

- 不联网、不调用模型／API、不读真实 Profile／历史／Keychain、不启动 App、不改生产代码、不新增 fixture 或重复次数、不删除批准目录外的数据；若路径编码仍无法无损承载或需扩大范围，停止并报告负责人。

## 完成标准与下一步

- 复审 PASS 后，才由负责人另行批准具体 API／模型调用；首次端到端运行会把 `run_context` 的声明/实测两侧写入证据。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：由全新独立审阅会话在 `2dfa063` 可见后只读复审变更列表的无损比对与相关自检；复审 PASS 前不得进入真实 API／模型基线，真实调用仍须负责人单独批准。
