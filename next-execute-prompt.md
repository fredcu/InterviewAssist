# Phase 1 Shadow F1/F2 修复复审：FAIL，待补双线索行回归

## 状态与角色

- 状态：**独立复审 FAIL；F1 与原 F2 案例通过，F2 的线索归因仍有缺陷。** 本次目标代码提交：`main@5e75d42ca69e6092f45a4a227dd9c8357a522a19`。复审开始时本地 `main`、HEAD、live `origin/main` 相同，工作区干净。
- 本次为独立复审，不修改原型源码，不自行修复，也不签 PASS。复审记录只更新本 handoff。
- 范围仍限于 `Tools/Phase1Shadow/` 与本 handoff；仅合成内存输入。不接 App／Phase 0，不读个人数据，不做 cohort，不持久化运行数据，不发网络、API 或模型调用。

## 复审结果

- **PASS — F1。** 非问句的正式标记不计入证据，也不阻止 `neutral`。
- **PASS — F2 原回归。** 独立正式行加独立简短行才能输出 `mixed`；`Could you elaborate?` 加普通问句仍弃权为 `ambiguous/conflicting-cues`。
- **FAIL — F2 线索归因。** `StyleEstimator.swift` 的 mixed 分支把双线索行加入 `formal-marker` 与 `brief-utterance`，随后也把它加入 `style-varies-across-turns`。窗口已有独立正式／简短行时，双线索行本身并不表示跨轮变化，不应出现在变化线索的行 ID 中。

### 复现

合成输入：

- `T1`: `Would you describe the rollout in more detail?`（独立正式行）
- `T2`: `Why?`（独立简短行）
- `T3`: `Could you elaborate?`（同一行同时具备正式和简短线索）

当前输出：

```text
estimate label=mixed sufficiency=clear cues=formal-marker[T1|T3],brief-utterance[T2|T3],style-varies-across-turns[T1|T2|T3]
```

预期 `mixed` 仍由 `T1` 与 `T2` 支撑；双线索 `T3` 可留在正式／简短线索中，但 `style-varies-across-turns` 只应引用独立支撑变化的 `T1|T2`。README 说双线索行不产生变化；当前样例没有覆盖它与独立正式／简短行同时出现的情况。

## 已复现证据

- 编译并运行 `swiftc -swift-version 5 -O -o /tmp/phase1-shadow-review Tools/Phase1Shadow/*.swift && /tmp/phase1-shadow-review --self-check`：退出码 0，33/33 检查通过；25 个 estimator 窗口、2 个窗口构造样例、27 个总样例；`PHASE1_SELF_CHECK_WROTE_NOTHING=true`。
- F1 临时变异（让非问句也计正式标记）只失败 `sample-label-neutral-amid-polite-acknowledgements`、`sample-abstain-non-question-markers-ignored`。
- F2 临时变异（让双线索行本身可触发 `mixed`）只失败 `sample-abstain-conflicting-single-line`、`sample-abstain-dual-plus-plain`。
- 对比 `c6a396f8b48f9efc0f5fc2915564039d9d6b5414..5e75d42ca69e6092f45a4a227dd9c8357a522a19`：原有 24 个样例的预期渲染保持不变；改动为新增回归、规则修正、文档与计数更新。
- `git diff --check` 通过。未启动 App、未运行真实或脱敏数据、未访问凭据或本地运行时数据。

## 修复完成标准

1. 在 `Tools/Phase1Shadow/StyleShadowSelfCheck.swift` 增加上述合成窗口，断言结果仍为 `mixed`，但 `style-varies-across-turns[T1|T2]` 不含双线索 `T3`。
2. 更新 README 与自检计数。不得改冻结规则或阈值来迁就当前输出。
3. 重跑编译、自检和针对本发现的临时变异；确认该样例能抓到双线索 ID 被加入变化线索的回归。
4. 仅在 `Tools/Phase1Shadow/` 和本 handoff 内工作；不得运行 cohort、使用个人材料或接入生产流程。
5. 修复后停止，交由未参与修复的全新会话独立复审；不得自签 PASS。

最终总结末行必须为 `完成时间：HH:MM`；发送前读取 `Australia/Sydney` 实际时间。

下一步：修复执行者在收到本 handoff 后，仅按上述标准补充双线索归因回归并更新证据；修复完成后由未参与修复的全新会话独立复审。
