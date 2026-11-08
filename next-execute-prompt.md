# Task：独立只读复审 Phase 0 harness 复审 FAIL 的修复

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：4 项复审发现已修复并提交，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；修复提交 `a13d100a8704c42ee69bf791dc048dd1980adbe6`（父提交 `6bffe24`）；上一轮复审对象 `09264f6`。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 保持不变。
- **复审 PASS 之前不得进入真实 API／模型基线**；具体调用仍需负责人单独批准。

## 本次改动（仅 harness 与 wrapper）

1. **路径穿越（发现 1）**：新增 `PathSafety`。run id 必须是单一安全组件；相对路径必须为 1–3 个安全组件、顶层在白名单内、无 `.`／`..`／空段；解析后的路径必须仍在运行目录内。fixture 的 `caseId` 在变成文件名前先校验。写入前任一检查失败即抛错，不落盘。见 `HarnessCore.swift`（`PathSafety`、`SecureStore.write`）、`HarnessRunner.loadFixtures`。
2. **隐私覆盖（发现 2）**：写入前扫描对象改为磁盘上的**完整 fixture JSON**（去掉 `privacy` 块本身），因此 labels、`source`、`script[].body_json` 均被覆盖；fixture 无法解析时直接停止而不是跳过检查。新增 `PersistGate`：所有响应正文（含 SKIP 背后、此前未检查就写入的 raw body）在落盘前检查，命中即不写并记为 `redacted`。见 `HarnessCore.swift`、`CaseRun.deliver`、`HarnessRunner.preWritePrivacyCheck`。
3. **动作指标（发现 3）**：删除以模拟文本计完成率的 `action_completion`。改为 `action_verification`：只有可机械核验的单位得到 `verified-` 判定；预期 answer／clarify 且只产生 reply 文本的单位一律 `unassessable-without-adjudication`；另以 `reply_presence` 单独描述“存在 reply 文本”。见 `CaseResult.verdict`、`HarnessMetrics`、`HarnessReport` 第 7 节。
4. **证据绑定（发现 4）**：运行记录 wrapper 脚本 sha256 与运行时 worktree 状态（`run_context`、`sources.wrapper`），缺失即失败。见 `HarnessManifest`、`Phase0HarnessMain`、`scripts/run_phase0_offline_harness.sh`。

## 已核验证据（本会话实际执行）

- 编译通过：`swiftc -swift-version 5 -O` 编译 4 个生产源文件 + `Tools/Phase0OfflineHarness/*.swift`，无 error／warning。
- **`--self-check` 33/33 PASS**（新增模式，纯内存：路径穿越、隐私材料覆盖、响应落盘门、动作判定），并打印 `PHASE0_SELF_CHECK_WROTE_NOTHING=true`；运行前后 `.../phase0/` 下仍只有既有运行目录 `Phase0-20261108-231622`。
- `bash -n scripts/run_phase0_offline_harness.sh` 通过。
- 未触碰证据：既有运行目录保持 25 文件／5 目录、`report.md` 0700/0600 与 mtime 未变、`manifest.json` 仍为 head `97caa10` 且无 `run_context`；`git diff --name-only -- StealthApp/ docs/` 为空。

## 明确未验证（复审须注意）

- 按本轮范围“不运行完整 harness、不创建第二个运行目录”，**完整运行路径未被执行**：新的 `report.md`／`manifest.json` 字段渲染、`run_context` 校验、改动后的 `deliver` 与指标计算只在编译与纯函数自检层面验证。下一次获批运行将是首次端到端执行，复审应据此判断风险，不要把它当作已运行证据。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；问题写进结论，由下一轮实现处理，不得先修后宣布 PASS。
- 逐项核对 4 个发现是否真正关闭（含“自检是否可能平凡通过”“隐私门是否覆盖所有落盘材料”“动作判定是否仍可被读成完成率”“wrapper／worktree 绑定是否有实际约束力”）；确认未扩展 Phase 0 范围、未改生产代码、未改既有运行证据。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件

- 不联网、不调用模型／API、不读真实 Profile／历史／Keychain、不启动 App、不改生产代码、不新增 fixture 或重复次数、不删除批准目录外的数据；如需新增运行范围或改审批条件，停止并报告负责人。

## 完成标准与下一步

- 复审 PASS 后，才由负责人另行批准具体 API／模型调用；那时才进行首次端到端运行，并把 wrapper 哈希与 worktree 状态写入证据。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：由全新独立审阅会话在 `a13d100` 可见后只读复审修复与 `--self-check` 自检，重点判断 4 项发现是否关闭以及端到端路径未运行的风险；复审 PASS 前不得进入真实 API／模型基线，真实调用仍须负责人单独批准。
