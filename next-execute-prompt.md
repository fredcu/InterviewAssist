# Task：修复 Phase 0 harness 独立复审 FAIL

## 角色、状态与基线

- 角色：实现者；状态：独立只读复审 FAIL，要求新 revision。复审对象为 `a13d100a8704c42ee69bf791dc048dd1980adbe6`；当前 `main` 含复审路由提交 `88dd51d0f6b3f975a8c89a3b9578c0dfd37a40b9`，本 handoff 更新推送后从最新 `origin/main` 开始。
- 复审会话未改 harness 源码、fixture 或运行数据。实现后必须交全新独立审阅会话；作者不得自审。
- **不得运行真实 API／模型基线**；将来仍须负责人另行批准具体调用。

## 复审发现（必须修复）

1. **Wrapper 元数据没有生成，证据绑定也只查格式**：`scripts/run_phase0_offline_harness.sh:55,116-119` 使用 `WRAPPER_PATH`、`WRAPPER_SHA256`、`WORKTREE_CLEAN`、`WORKTREE_CHANGES`，但脚本没有给它们赋值。启用 `set -u` 时，普通调用在第 55 行退出，尚未编译或运行。另，`HarnessRunner.swift:263-268` 只检查哈希长度为 64、worktree 值为 `yes/no`；任意 64 个字符和伪造状态都能通过。实现须在运行时从实际 wrapper 与 Git 工作区采集元数据，采集失败即停止，并校验记录与实际来源相符。
2. **脱敏终态被记为未满足，而不是未知**：`CaseResult.swift:61-88` 没有单独处理 `.redacted`，因此它落入 `not-satisfied`，并由 `HarnessRunner.swift:111` 计入“无可用输出”。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md:74` 要求需脱敏的输出动作判定为未知。应单独报告该类，不计成功，也不要和已观察到的失败混为一类；增加对应自检。
3. **未知预期动作被并入无可用输出**：`CaseResult.swift:87-88` 返回 `unknown-expectation`，但 `HarnessRunner.swift:111` 会把它计入 `not_satisfied_no_usable_output`。`expectedAction` 是普通字符串，加载时没有枚举校验。对不在 `answer`／`clarify`／`skip` 集合内的冻结标签，应在运行前停止，或作为独立未知项报告；不得伪装成已观察的无输出结果，并增加自检。

## 已复核关闭的原发现

- 路径写入现在校验 run id、每个路径段、顶层白名单和运行目录内路径；fixture `caseId` 在构成文件名之前校验。
- fixture JSON（除 `privacy` 扫描词块）在复制前扫描；响应 SKIP／reply 正文在响应快照写入前扫描。拒绝时只记录类别，不写正文。
- reply 存在性与动作核验分开；answer／clarify 的模拟 reply 不计作完成。

## 范围与排除

- 仅修改 Phase 0 harness、运行 wrapper 与必要的自检／文档；不得改生产回答代码、fixture 或既有运行证据。
- 不运行完整 harness、不创建运行目录、不调用网络／API／模型、不启动 App，不读真实 Profile、历史、日志或 Keychain。
- 保持已批准范围：5 个质量案例、2 个生命周期案例、每例 1 次；不得新增 fixture、重复次数或审批范围。

## 证据与完成标准

- 复审期间执行的 Swift `-typecheck` 通过；没有重跑 `--self-check` 或完整 harness。上轮实现者报告编译、`--self-check` 33/33 与 `bash -n` 通过，但本次未独立重跑。
- 修复后至少执行 Swift 编译、自检及 `bash -n`；证明 wrapper 元数据来自实际文件与工作区，缺失或不匹配会失败；证明 `.redacted` 和未知预期动作不会混入错误或成功计数。
- 确认 production 源、fixture 与既有运行目录未变。完成实现并更新 handoff 后，在确认远端仍为本地提交祖先的前提下提交并推送到 `origin/main`。
- 最终报告最后可见行须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 系统时间。

下一步：由全新实现会话在本 handoff 已推送且从最新 `origin/main` 开始时修复三项发现；提交推送后，交全新独立会话只读复审，API／模型基线仍等待负责人另行批准。
