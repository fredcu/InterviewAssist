# Task：修复 Phase 0 离线 harness 只读复审 FAIL

## 角色、状态与基线

- 角色：实现者；状态：独立复审 FAIL，等待有界修复。审核对象为 `09264f64901bddb0555f6ce9cbc2ea28c81dcf72`；审核时 `main` 为 `78946af2a48a4c85a9f6746f6ad7dab4f36f031d`，工作区干净，`origin/main` 与本地一致。
- 开始前再次核对 `main`、HEAD、`origin/main` 和干净工作区；从包含本 handoff 的最新 `origin/main` 开始。只修复下列审核发现，不扩展 Phase 0 范围。
- 既有运行证据：`/Users/fredcu/InterviewAssist-Evaluation/phase0/Phase0-20261108-231622/`。目录权限、文件权限、白名单和无 symlink 核对通过；`N=5` 对账通过，生命周期断言 `12/12`。这些证据不代表模型质量。

## 复审发现（必须修复）

1. `SecureStore.write` 只检查相对路径的首段，且文件名使用 fixture 的 `caseId` 拼接；`../` 可穿过白名单并逃出运行目录。见 `HarnessCore.swift:384-440`、`HarnessRunner.swift:144-149`。验证 ID 和最终路径都不能越出批准目录；加入一个小型自检覆盖路径穿越。
2. 写入前隐私扫描不覆盖完整 fixture：`Freeze.materialText` 漏掉多项 label、`source` 和 `script.body_json`；`CaseRun.deliver` 对 SKIP 路径未检查正文就写入完整 raw body。见 `HarnessCore.swift:476-493`、`HarnessRunner.swift:132-148`、`CaseRun.swift:274-323`。任何可能落盘的 fixture／响应文本都须先检查；失败时不得写入含敏感文本的材料。
3. `action_completion` 将 canned reply 文本存在记为满足 answer，但规程要求正确回答最后问题并覆盖必需点。见 `CaseResult.swift:46-70`、`HarnessMetrics.swift:51-55`、`HarnessReport.swift:176-188`。把指标改为准确描述可观测的 reply presence，不能把模拟文本计作动作完成。
4. 本次报告的 `manifest.git.head` 是 `97caa1052431f8aebf8dafa540f09400e9b6493a`，比 harness 实现提交早；Manifest 没有记录执行 wrapper `scripts/run_phase0_offline_harness.sh` 的哈希。见运行目录 `manifest.json` 的 `git`／`sources` 字段及实现提交时间 `2026-11-08T23:16:40+11:00`。在以后生成运行证据时记录 wrapper 哈希和 worktree 状态；不得改写既有运行目录。

## 范围与排除

- 允许修改 harness、运行脚本及其报告字段，并添加最小路径／隐私自检。
- 不改生产回答路径、提示词、真实用户数据或既有运行证据；不启动 App，不读 Profile、历史、日志或 Keychain。
- 不运行完整 harness、不创建第二个运行目录、不联网、不调用 API／模型。若修复必须新增运行范围或改审批条件，停止并报告负责人。

## 完成标准与下一步

- 路径穿越自检失败关闭；所有落盘 fixture／响应材料都经过完整隐私检查；报告不把模拟回复算作动作完成；未来运行报告能绑定 wrapper 哈希与 worktree 状态。
- 记录修复文件和实际运行的最小自检，不修改既有运行数据；提交并推送 handoff 更新前，确认 live `origin/main` 仍是本地提交的祖先。实现完成后交全新独立会话只读复审；复审 PASS 前不得进入真实 API／模型基线，调用仍需负责人另行批准。
- 最终工作总结最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

下一步：由全新实现会话在本 handoff 已推送至 `origin/main` 且分支与工作区核对通过后，按上述范围修复并提交；完成后转交另一个全新会话独立复审。
