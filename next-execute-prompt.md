# Task：`2001c21` UTF-8 自检修复的正式复审（更正此前由执行会话签署的 PASS）

## 更正：此前那条 PASS 不构成复审

- `2026-11-09 08:41` 的提交 `c4349b1` 曾把 `2001c21` 记为「Round 7 复审 PASS」。该结论由**执行会话**签署，
  不是审核模型出具的；按本项目分工（执行模型只执行、不做审核），它只算**执行会话的只读复核**，
  **不构成独立复审**。因此该修复的复审门**重新打开**。
- 历史不改写（不 force-push、不改旧提交）：以本文件为唯一现行记录，`c4349b1` 及 `7285b97` 里的「复审 PASS」措辞作废。
- 不受影响：Phase 0 离线基线阶段已按负责人在 `2026-11-09 10:00 AEDT` 的决定关闭（`af52333`）；
  那次运行的 Round 8 PASS 是审核模型出具的（`aba8225`），与本更正无关。

## 复审对象

- `2001c214efd6bef4a5500ab2967bb016fc3b266a`
  （`fix(phase0): NUL-terminate the non-UTF-8 status self-check inputs`），
  只改 `Tools/Phase0OfflineHarness/HarnessSelfCheck.swift`（+9/−4）。
- 执行会话当时的观察（**仅供参考，不是证据，不得直接引用为结论**）：三条输入补了尾 NUL；
  仓库源自检 `70 PASS / 0 FAIL`；有损解码变异 `69/1` 且唯一失败项是该检查；去掉 NUL 时两版仍拒绝。
  这些都需要复审自行重跑确认。

## 角色与约束

- 角色：**只读复审，由审核模型在全新会话中执行**。执行会话不得参与复审、不得代签结论或改写判定。
- 只读：不改代码／fixture／文档／运行数据；不运行完整 harness（不创建运行目录）；不联网、不调用 API 或模型；
  不启动 App；不读个人 History／日志内容或 Keychain。变异验证只在 `/tmp` 副本内进行。

## 需独立确认的 4 条断言

1. 三条无效 UTF-8 `Data` 都满足尾 NUL、`XY<space>` 前缀、两个状态字节在 porcelain v1 集合内、路径非空，
   因此 `parseStatusEntries` 只可能在 `RunContextProbe.swift:204` 的严格 `String(data:encoding:.utf8)` 处返回 nil。
2. 该自检有真实区分力：把 204 行换成有损 `String(decoding:as:)` 后，`git_status_z_parser_refuses_non_utf8_path`
   必须失败，且应当只有它失败。
3. 注释与代码行为一致——要在 `/tmp` 副本里实测，不能只读注释。
4. 范围未扩散：除该自检文件外，`RunContextProbe.swift`、wrapper、`fixtures/`、harness `README.md` 在该提交内均未改动。

## 复现命令（只读，产物只落 `/tmp`）

```bash
swiftc -swift-version 5 -O -o /tmp/round7-review \
  StealthApp/Sources/Stealth/Support/Config.swift \
  StealthApp/Sources/Stealth/Translation/ReplySuggester.swift \
  StealthApp/Sources/Stealth/Stores/TranscriptStore.swift \
  StealthApp/Sources/Stealth/Stores/ReplyStore.swift \
  Tools/Phase0OfflineHarness/*.swift
/tmp/round7-review --self-check                          # 期望 70 PASS / 0 FAIL
bash scripts/run_phase0_offline_harness.sh --self-check   # 期望 15 PASS
bash -n scripts/run_phase0_offline_harness.sh             # 期望 exit 0
git diff --check                                          # 期望无输出
```

## 完成标准与停止条件

- 逐条给出 4 条断言的 PASS／FAIL 及对应证据；把结论写入本 handoff，提交并推送 `main`。
  执行会话只做机械提交推送，**不得**改动或润色结论。
- PASS → `2001c21` 才算正式关闭（这是本方向唯一的未结门）。FAIL → 写明缺口证据并路由回修复，由新的执行会话处理。
- 若 `main` 已前进到本记录之后（其后仅文档提交除外），或工作区存在非本文档改动，停止并报告，不自行修复。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

下一步：由审核模型在全新会话中执行 `2001c21` 的只读复审并把结论写入本 handoff；执行会话在此只做提交推送、不参与判定，待该结论出具后才可宣布该修复关闭。
