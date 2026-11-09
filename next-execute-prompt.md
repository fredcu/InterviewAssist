# Phase 1 Shadow 归因修复复审：FAIL，README 运行示例计数过时

## 状态与角色

- 状态：**归因修复通过；独立复审 FAIL，README 的预期输出仍是旧计数。** 本次目标代码提交：`main@10246451c76180d396edbccd50ab659a0131ad72`。复审开始时本地 `main`、HEAD、live `origin/main` 相同，工作区干净。
- 本次为独立复审，不修改源码或 README；只在本 handoff 记录发现与下一步。
- 范围仍限于 `Tools/Phase1Shadow/` 与本 handoff；只用合成内存输入。不接 App／Phase 0，不读个人数据，不跑 cohort，不持久化运行数据，不发网络、API 或模型调用。

## 复审结果

- **PASS — 变化线索归因。** `style-varies-across-turns` 只用独立正式行和独立简短行的 ID；双线索行仍出现在 `formal-marker`／`brief-utterance`，不出现在变化线索中。
- **PASS — F2 判定。** `mixed` 仍要求独立正式行和独立简短行；仅有双线索行时仍弃权为 `ambiguous/conflicting-cues`。
- **PASS — 新回归和已有样例。** `label-mixed-dual-line-not-variation` 精确断言 `style-varies-across-turns[T1|T2]`；从 `5e75d42ca69e6092f45a4a227dd9c8357a522a19` 到目标提交的差异只新增该样例并更新计数／注释，既有 27 个样例的预期渲染未改。
- **FAIL — README 运行示例与当前实现不一致。** `Tools/Phase1Shadow/README.md` 的 “Run it / Expected tail” 仍写 `PHASE1_SELF_CHECKS=30/30`、`PHASE1_SELF_SAMPLE_WINDOWS=22`、`PHASE1_SELF_SAMPLES=24`；当前实现输出为 `34/34`、`26`、`28`。读者照命令运行会看到不同结果。

## 已复现证据

- 编译并运行 `swiftc -swift-version 5 -O -o /tmp/phase1-shadow-review-current Tools/Phase1Shadow/*.swift && /tmp/phase1-shadow-review-current --self-check`：退出码 0，34/34 通过，26 个窗口、2 个窗口构造案例、28 个总样例，`PHASE1_SELF_CHECK_WROTE_NOTHING=true`。
- 目标变异（临时副本把变化线索 ID 改回包含双线索行）退出码 1，**仅** `sample-label-mixed-dual-line-not-variation` 失败。
- `git diff --check 5e75d42ca69e6092f45a4a227dd9c8357a522a19..HEAD` 通过。未启动 App，未读取真实或脱敏材料、凭据或本地运行时数据。

## 修复完成标准

1. 只更新 `Tools/Phase1Shadow/README.md` 的 “Run it / Expected tail”，使其与当前命令实际输出完全一致（`34/34`、`26` 窗口、`28` 总样例，以及其余尾行）。
2. 不改源码、冻结规则、阈值或自检样例；不得把旧计数改成新的估算值，必须依据命令输出。
3. 重跑 README 中的编译和自检命令，确认预期尾部逐字相符，并运行 `git diff --check`。
4. 完成后更新本 handoff 的证据并停止，交由另一全新会话做独立复审；不得自签 PASS。
5. 不做 cohort，不接 App／Phase 0，不使用个人材料或外部调用。

最终总结末行必须为 `完成时间：HH:MM`；发送前读取 `Australia/Sydney` 实际时间。

下一步：修复执行者仅在 README 中按实测输出更新预期尾部并复核上述标准；更新完成后由未参与修复的全新会话独立复审。
