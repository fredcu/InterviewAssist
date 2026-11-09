# Phase 1 Shadow 变化线索归因修复完成，待独立复审

## 状态与角色

- 状态：**跟进复审指出的 F2 线索归因缺陷已修复并通过合成内存自检；等待未参与修复/实现的审核会话复审。** 本会话是执行模型，不自签 PASS。
- 复审基线：`main@1c75484aa5473cdf73425668cf10ec8113bae52e`（跟进复审 FAIL 记录）；被修提交 `5e75d42ca69e6092f45a4a227dd9c8357a522a19`。启动前已核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净。
- 范围不变：只改 `Tools/Phase1Shadow/` 与本 handoff；合成内存输入；不接 App／Phase 0、不读个人数据、不做 cohort、不持久化运行数据、无网络／API／模型调用。

## 修复内容（只修归因，未改冻结规则、阈值或判定顺序）

- `mixed` 分支的 `style-varies-across-turns` 改为只引用**独立支撑变化**的行：`formalIDs + briefIDs`（即 `formalLines` 与 `briefLines` 的 ID），不再把同行双线索行 `dualLines` 计入。
- 双线索行仍保留在它同时支撑的 `formal-marker` 与 `brief-utterance` 里；`mixed` 的成立条件（独立正式行 + 独立简短行）不变，`dualLines` 单独出现时仍走 `ambiguous`／`conflicting-cues`。
- `StyleCueCode.styleVariesAcrossTurns` 增加注释说明“只列独立支撑的行”；`StyleEstimator` mixed 分支注释同步；README 规则表第 3 步与失败边界注明该归因。

## 冻结回归样例（运行前已冻结，已实现）

| 样例 | 窗口 | 冻结预期渲染 |
| --- | --- | --- |
| `label-mixed-dual-line-not-variation` | `T1` “Would you describe the rollout in more detail?”（独立正式）、`T2` “Why?”（独立简短）、`T3` “Could you elaborate?”（同行双线索） | `estimate label=mixed sufficiency=clear cues=formal-marker[T1\|T3],brief-utterance[T2\|T3],style-varies-across-turns[T1\|T2]` |

修复前该窗口输出的变化线索是 `style-varies-across-turns[T1|T2|T3]`（含双线索行），与复审复现一致。

## 已核实证据

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
```

- 编译通过（只链接 Foundation，未编译任何生产源码）；退出码 0。
- 自检：`PHASE1_SELF_CHECKS=34/34`、`PHASE1_SELF_SAMPLE_WINDOWS=26`、`PHASE1_SELF_SAMPLE_WINDOW_CASES=2`、`PHASE1_SELF_SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`、`PHASE1_SELF_CHECK_WROTE_NOTHING=true`；26 条 `SAMPLE` 行。
- 样例与断言：28 样例（26 窗口 = 10 估计 + 7 弃权 + 9 无效输入，加 2 个窗口构造）；34 断言（26 逐样例 + 2 窗口 + 6 不变量）。
- 新样例实测输出与冻结预期逐字一致（见上表）。
- 针对性变异（`/tmp` 副本，未动仓库）：把变化线索改回 `formalCueIDs + briefCueIDs`（含双线索行）→ **只** `sample-label-mixed-dual-line-not-variation` 失败，退出码 1。
- 既有 27 个样例的冻结预期渲染未改：本文件 diff 中被删除的行只有计数注释、`sampleCount`/`checkCount`、被修的两行归因代码与相应注释。
- `git diff --check` 无空白错误；改动仅 `Tools/Phase1Shadow/` 与本 handoff。

## 未做事项（仍关闭）

- 未做评估 cohort 运行；未定义或批准 fixture 集合、单位数 `N`、次数、标签流程、验收口径或存储。
- 未使用真实或脱敏个人材料；未读 Profile、个人 History、回答卡片或凭据；无网络／API／模型调用；无持久数据、报告或运行目录。
- 未接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness；未改生产源码、提示词或展示流程。
- 未声明风格识别准确率、真实延迟、成本或 Phase 1 放行结论。

## 复审要点（FAIL 即停，不改规则、不放宽指标、不补跑评估）

1. `style-varies-across-turns` 是否只引用独立支撑变化的行；双线索行是否仍出现在 `formal-marker`／`brief-utterance`，且不再出现在变化线索。
2. `mixed` 成立条件是否仍要求独立正式行 + 独立简短行；`dualLines` 单独存在时是否仍为 `ambiguous`／`conflicting-cues`。
3. 既有 27 个样例的预期渲染是否逐字未变、无样例被删改。
4. 文档一致性：README 规则表、判定顺序、失败边界、样例与断言计数（28／34／26＋2）是否与实现和输出一致。
5. 证据可复现：自检 34/34、退出码 0；把变化线索改回包含双线索行是否只触发 `sample-label-mixed-dual-line-not-variation` 失败。

下一步：由未参与本次修复与实现的审核模型在全新会话复审该归因修复、新回归样例与上述证据并给出 PASS／FAIL；评估运行、真实数据与任何生产接入继续等待负责人另行批准。
