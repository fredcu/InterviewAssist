# Task：Round 7 独立复审 —— Phase 0 UTF-8 自检修复

## 角色、状态与依据

- 角色：只读独立复审（全新会话，不得是本次修复作者；作者不得自审）。状态：待复审。
- 复审对象：`main` 上的 `2001c214efd6bef4a5500ab2967bb016fc3b266a`
  （`fix(phase0): NUL-terminate the non-UTF-8 status self-check inputs`），已推送到 `origin/main`；预期工作区干净。
- 被审改动只有 `Tools/Phase0OfflineHarness/HarnessSelfCheck.swift:269-282`（自检代码）。
  生产解析器 `RunContextProbe.swift`、wrapper `scripts/run_phase0_offline_harness.sh`、fixtures、README
  在本提交中都应未被改动 —— 这是复审要确认的范围约束之一。

## 需独立确认的断言

1. 三组无效 UTF-8 `Data` 现在都以 `0x00` 结尾，且其余条件都满足（`XY<space>` 前缀、两个状态字节在 porcelain v1
   集合内、路径非空），因此 `parseStatusEntries` 只可能在 `RunContextProbe.swift:204` 的严格
   `String(data:encoding:.utf8)` 处返回 nil；第 193 行的截断门与第 196-202 行的形状门都不可能先拒绝。
2. 该自检有真实区分力：把第 204 行换成有损 `String(decoding:as:)` 后，`git_status_z_parser_refuses_non_utf8_path`
   必须失败（Round 6 报告的假阳性必须已消失）。
3. 注释与代码行为一致 —— 不要只信注释，要在 `/tmp` 副本里实测。
4. 范围未扩散：除上述自检文件外，无生产代码、wrapper、fixture、运行数据改动。

## 复现命令（只读，不建运行目录、不写文件）

```bash
swiftc -swift-version 5 -O -o /tmp/phase0-review \
  StealthApp/Sources/Stealth/Support/Config.swift \
  StealthApp/Sources/Stealth/Translation/ReplySuggester.swift \
  StealthApp/Sources/Stealth/Stores/TranscriptStore.swift \
  StealthApp/Sources/Stealth/Stores/ReplyStore.swift \
  Tools/Phase0OfflineHarness/*.swift
/tmp/phase0-review --self-check                          # 期望 70 PASS / 0 FAIL，PHASE0_SELF_CHECK=PASS
bash scripts/run_phase0_offline_harness.sh --self-check   # 期望 15 PASS，WRAPPER_SELF_CHECK=PASS
bash -n scripts/run_phase0_offline_harness.sh             # 期望 exit 0
git diff --check                                          # 期望无输出
```

变异验证只在 `/tmp` 副本内进行，禁止在仓库工作树内改代码。

## 实现侧已提交的证据（需独立复核，不作为结论）

- harness `--self-check`：70 PASS / 0 FAIL。
- 修复后有损解码变异：69 PASS / 1 FAIL，唯一失败项就是 `git_status_z_parser_refuses_non_utf8_path`。
- 对照：用修复前版本的自检 + 有损解码构建，仍 70 PASS / 0 FAIL —— 即被报告的假阳性已复现，并被本次修复关闭。
- wrapper `--self-check` 15 PASS；`bash -n` 与 `git diff --check` 干净。
- 未运行完整 harness、未启动 App、未读个人数据或 Keychain、未联网、未调用 API 或模型、未创建或修改运行目录。

## 排除项与停止条件

- 不修改任何代码；复审若发现缺口，只写结论到本 handoff 并路由，不自行修复。
- 不运行完整 harness，不启动 App，不读个人数据／Keychain，不访问网络，不调用 API 或模型，不创建或修改运行目录。
- 若 `main` 已前进到 `2001c21` 之后（后续仅文档提交除外），或工作区存在非本文档改动，停止并报告，不自行修复。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

## 完成标准

- 逐条对齐上面 4 条断言，给出明确的 PASS 或 FAIL 结论及对应证据。
- 把复审结论写入本 handoff，提交并推送 `main`；作者不得自审、不得自证。

下一步：全新只读复审会话在确认 `main` 为 `2001c21`（或其后仅含文档提交）时开始独立复审；PASS 则把该自检修复任务标为完成并路由到 Phase 0 计划中的下一阶段工作，FAIL 则写清缺口证据并路由回修复。
