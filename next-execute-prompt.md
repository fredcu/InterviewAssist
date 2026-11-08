# Task：独立只读复审 Phase 0 harness 第二轮回审 FAIL 的修复

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：3 项复审发现已修复并提交，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；修复提交 `d055598038daeb32fd3147200ec2678ac556c42d`（父提交 `b5b5ee1`）；上轮复审对象 `a13d100`。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 未变。
- **复审 PASS 之前不得进入真实 API／模型基线**；具体调用仍需负责人单独批准。

## 本次改动（仅 harness、wrapper 与文档）

1. **Wrapper 元数据（发现 1）**：`scripts/run_phase0_offline_harness.sh` 现在真的给 `WRAPPER_PATH`／`WRAPPER_SHA256`／`WORKTREE_CLEAN`／`WORKTREE_CHANGES` 赋值（从 wrapper 文件哈希与 `git status --porcelain=v1` 采集），采集失败即 `fail`。harness 不再相信声明值：`RunContextProbe` 自己重新哈希 wrapper、执行 `git rev-parse HEAD` 与 `git status --porcelain=v1`（`--no-optional-locks`，只读），任一不符或探测失败即**在创建运行目录前**终止（`Phase0HarnessMain`）。旧的“只看长度/形状”检查已删除，改为 `declared_matches_actual` 等实质比对（`HarnessRunner.runContextChecks`），manifest 记录声明值与实测值两侧（`run_context`）。
2. **脱敏终态（发现 2）**：`.redacted` 不再落入 `not-satisfied`。`CaseResult.verdict` 在判定预期之前先处理 `.redacted`，返回 `unassessable-redacted`（动作未知），指标单列 `unassessable_redacted`，既不计成功也不并入“无可用输出”（规程第 74 行）。
3. **未知预期动作（发现 3）**：新增 `FrozenLabels`（仅 `answer`／`clarify`／`skip`）。加载 fixture 时校验，非集合内即停止运行；同时保留 `unknown-expected-action` 独立判定与 `unknown_expected_action` 计数桶，不再并入“无可用输出”。

## 已核验证据（本会话实际执行）

- `swiftc -swift-version 5 -O` 编译 4 个生产源 + `Tools/Phase0OfflineHarness/*.swift`：无 error／warning。
- `--self-check`：**50/50 PASS**，exit 0，打印 `PHASE0_SELF_CHECK_WROTE_NOTHING=true`。新增覆盖：`redacted` 三例（answer／skip 均为 unassessable-redacted、非 not-satisfied、非 verified）、未知标签独立桶、`rejects_other_labels`、以及 declared-vs-actual 六例（伪造 64 位哈希、wrapper 文件缺失、过期 HEAD、伪造 worktree 标志、git 探测失败、空声明全部拒绝）。
- `--probe-context`（新增，纯采集＋比对，不写文件）：正确声明 → `PROBE_MATCH=true`；伪造 64 位哈希 → `PROBE_MATCH=false`；过期 HEAD（`97caa10`）→ `PROBE_MATCH=false`；在脚本同款 `sandbox-exec`（`deny network*` + 拒绝写仓库/日志/App 数据/Keychains）下同样 `PROBE_MATCH=true`，说明沙箱内 `git` 只读探测可用。
- wrapper 元数据块单独在 `set -euo pipefail` 下实跑：输出 `RESOLVED wrapper=… sha=8c8b5e1c… clean=no changes=…`，未出现未绑定变量；`bash -n` 通过。
- 未触碰：`git status --porcelain -- StealthApp/ docs/ Tools/Phase0OfflineHarness/fixtures/` 为空；既有运行目录 `Phase0-20261108-231622` 仍为 25 文件、权限与 mtime 未变。

## 明确未验证（复审须注意）

- 按范围仍未运行完整 harness、未创建运行目录：新的 `run_context`／`action_verification` 字段渲染、`manifest.json` 的声明/实测记录、以及实际运行中的终止路径只在编译、自检与 `--probe-context` 层面验证；下一次获批运行将是首次端到端执行。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；问题写进结论，由下一轮实现处理，不得先修后宣布 PASS。
- 逐项核对：声明值是否真的来自实际文件与工作区、不符是否真的阻断且在任何写入之前；`unassessable-redacted` 与 `unknown-expected-action` 是否与成功／失败计数彻底分离；新增自检是否可能平凡通过；是否仍存在把模拟文本读成动作完成的路径；是否越界改了生产代码、fixture 或既有证据。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件

- 不联网、不调用模型／API、不读真实 Profile／历史／Keychain、不启动 App、不改生产代码、不新增 fixture 或重复次数、不删除批准目录外的数据；如需新增运行范围或改审批条件，停止并报告负责人。

## 完成标准与下一步

- 复审 PASS 后，才由负责人另行批准具体 API／模型调用；那时进行首次端到端运行，`run_context` 的声明/实测两侧与 wrapper 哈希会写入证据。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：由全新独立审阅会话在 `d055598` 可见后只读复审三项修复、`--self-check` 与 `--probe-context` 证据；复审 PASS 前不得进入真实 API／模型基线，真实调用仍须负责人单独批准。
