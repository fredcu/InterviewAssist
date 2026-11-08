# `2001c21` UTF-8 自检修复：正式独立复审 PASS

## 角色、状态与依据

- 状态：**PASS**。由全新独立复审会话判定；未采信 `c4349b1` 中执行会话签署的旧 PASS，该旧记录仍作废。
- 结论已写入本 handoff；后续执行会话只负责机械提交推送，不得润色或改写判定。
- 对象：`2001c214efd6bef4a5500ab2967bb016fc3b266a`，`Tools/Phase0OfflineHarness/HarnessSelfCheck.swift`（+9/−4）。
- 复审起始：`main@1793f6e95fcbc790b5f24c5c5cd0d28dceb76a1a`，工作区干净；本地 `origin/main` 跟踪引用相同。按本任务约束未查询 live remote。
- Phase 0 离线基线阶段仍按 `af52333` 关闭；真实 API／模型调用未获批准。

## 四项断言

1. **PASS — 严格 UTF-8 门是唯一拒绝点。** 三条输入均以 `20 4d 20` 开始、以 NUL 结束，状态列有效，路径非空。它们通过 `RunContextProbe.swift:193-202` 的 NUL、长度、分隔符、状态检查；在 `:204` 严格 UTF-8 解码处被拒绝。逐条探针确认每条都调用解码一次。
2. **PASS — 自检能识别有损解码。** 原版构建的 `--self-check` 为 `70 PASS / 0 FAIL`。仅在 `/tmp` 副本把严格解码换成 `String(decoding:as:)` 后，结果为 `69 PASS / 1 FAIL`、退出码 1，唯一失败项是 `git_status_z_parser_refuses_non_utf8_path`。
3. **PASS — 注释与行为相符。** 三条输入去掉尾 NUL 后，严格版和有损版均在解码前拒绝；保留 NUL 后，两版都到达解码门，严格版返回 nil，有损版分别解析出 `�.sw`、`�.sw`、`a�.sw`。将非法字节换成 `a` 后，三条均通过前置格式门并解析为 `a.sw` 或 `aa.sw`。由于自检使用 `&&`，有损变异在首项失败后会短路；逐条探针已覆盖三项，所以这不构成缺口。
4. **PASS — 改动范围受限。** `2001c21^..2001c21` 只改 `HarnessSelfCheck.swift`（+9/−4）；`RunContextProbe.swift`、wrapper、fixtures 和 harness README 均未改。

## 复核证据与边界

- `swiftc -swift-version 5 -O` 临时构建成功；`--self-check` 70 项全通过，`PHASE0_SELF_CHECK_WROTE_NOTHING=true`。
- `bash scripts/run_phase0_offline_harness.sh --self-check` 为 15 项全通过；`bash -n scripts/run_phase0_offline_harness.sh` 和 `git diff --check` 均退出 0。
- 有损变异与逐条探针都只在 `/tmp` 副本执行，临时产物已清理。未运行完整 harness、未改源码／fixture／运行目录、未启动 App、未联网、未调用 API／模型、未访问个人 History／日志或 Keychain。
- PASS 只正式关闭 `2001c21` 这道复审门；不恢复 `c4349b1`／`7285b97` 的执行会话 PASS，也不重新打开已关闭的离线基线阶段。

所有最终工作报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

下一步：执行会话在确认工作区只有本 handoff 文档改动后机械提交并推送，不得改写结论；完成后 Phase 0 暂无授权工作，负责人批准新范围时再由全新执行会话起草并交另一全新独立会话复审。
