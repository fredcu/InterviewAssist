# Phase 1 Shadow 原型：F1/F2 修复完成，待独立复审

## 状态与角色

- 状态：**F1、F2 已修复并通过合成内存自检；等待未参与实现的全新审核会话复审。** 本会话是执行模型，不自行签 PASS。
- 复审基线：`main@bcf6b5034be22d9fda56cc4d3307fb322453635b`（复审 FAIL 记录）；被修提交 `c6a396f8b48f9efc0f5fc2915564039d9d6b5414`。启动前已核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净。
- 授权范围不变：只改 `Tools/Phase1Shadow/`（加本 handoff）；合成内存样例；不接入 App／Phase 0，不读个人数据，不做评估 cohort，不持久化运行数据，不发网络／API／模型调用。

## 修复内容（让实现符合冻结规则，未改阈值或规则定义）

- **F1 — 非问句行不再贡献正式标记。** `StyleEstimator.features(of:)` 先判定问句，非问句行的标记计数归零（`let markers = isQuestion ? … : 0`）。因此 “Thank you.”／“Please, go on.” 既不能凑够正式阈值，也不能阻止 `neutral`；这与 README“只有问句式 `Them` 行提供证据”一致。
- **F2 — `mixed` 必须是跨轮变化。** 判定顺序改为：① `formalLines` 与 `briefLines` 都非空（两条不同的行各自独立支撑）→ `mixed`；② 否则只要存在同行双线索行（`dualLines`）→ `ambiguous`／`conflicting-cues`；之后才是 formal／brief／neutral／insufficient。单条 “Could you elaborate?” 加普通问句不再被误报 `mixed`。
- **附带修正：** 无任何证据时（例如只有礼貌确认语）弃权不再输出空 `plain-register[]`，改为 `cues=none`，保持线索闭集与“线索必带 ID”不变量。
- README 的规则表、判定顺序、失败边界同步为：证据范围仅限问句式 `Them` 行；`mixed` 需“独立正式行 + 独立简短行”；双线索行永不产生单标签估计；问句行上的正式标记才阻止 `neutral`。

## 回归样例（运行前已冻结，均已实现）

| 样例 | 窗口要点 | 冻结预期渲染 | 修复前 |
| --- | --- | --- | --- |
| `label-neutral-amid-polite-acknowledgements`（F1） | 礼貌非问句 + 3 条普通问句 | `estimate label=neutral sufficiency=clear cues=plain-register[T2\|T3\|T4]` | `abstain`／`weak-formal-evidence` |
| `abstain-non-question-markers-ignored`（F1） | 仅两条非问句 “Thank you.”、“Please, go on.” | `abstain sufficiency=insufficient reason=insufficient-plain-evidence cues=none` | `estimate label=formal` |
| `abstain-dual-plus-plain`（F2） | “Could you elaborate?” + 1 条普通问句 | `abstain sufficiency=ambiguous reason=conflicting-cues cues=formal-marker[T1],brief-utterance[T1]` | `estimate label=mixed` |

## 已核实证据

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
```

- 编译通过（只链接 Foundation，未编译任何生产源码）；退出码 0。
- 自检：`PHASE1_SELF_CHECKS=33/33`、`PHASE1_SELF_SAMPLE_WINDOWS=25`、`PHASE1_SELF_SAMPLE_WINDOW_CASES=2`、`PHASE1_SELF_SAMPLES=27`、`PHASE1_SELF_CHECK=PASS`、`PHASE1_SELF_CHECK_WROTE_NOTHING=true`；25 条 `SAMPLE` 行。
- 样例与断言：27 样例（25 窗口 = 9 估计 + 7 弃权 + 9 无效输入，加 2 个窗口构造）；33 断言（25 逐样例 + 2 窗口 + 6 不变量）。
- 原有 24 个样例的冻结预期渲染未改：本文件 diff 中被删除的行只有计数注释与 `sampleCount`/`checkCount` 常量。
- 变异对照（`/tmp` 副本，未动仓库）：
  - 回退 F1（非问句也计标记）→ 恰好 `sample-label-neutral-amid-polite-acknowledgements`、`sample-abstain-non-question-markers-ignored` 失败；
  - 回退 F2（允许双线索行凑 `mixed`）→ `sample-abstain-conflicting-single-line`、`sample-abstain-dual-plus-plain` 失败。
- 早前四项变异仍有效（简短阈值、`neutral` 正式标记门、conflicting 规则、语言校验）；`git diff --check` 无空白错误。

## 未做事项（仍关闭）

- 未做评估 cohort 运行；未定义或批准 fixture 集合、单位数 `N`、次数、标签流程、验收口径或存储。
- 未使用真实或脱敏个人材料；未读 Profile、个人 History、回答卡片或凭据；无网络／API／模型调用；无持久数据、报告或运行目录。
- 未接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness；未改生产源码、提示词或展示流程。
- 未声明风格识别准确率、真实延迟、成本或 Phase 1 放行结论。

## 复审要点（FAIL 即停，不改规则、不放宽指标、不补跑评估）

1. F1 是否真正关闭：`StyleEstimator.features(of:)` 是否只在问句行计入标记，非问句行能否影响 `formal`／`neutral`。
2. F2 是否真正关闭：`mixed` 分支是否要求 `formalLines` 与 `briefLines` 同时非空；双线索行是否必然落到 `ambiguous`／`conflicting-cues`；`style-varies-across-turns` 是否只引用不同行。
3. 旧缺陷是否出现回归：原有 24 个样例预期渲染是否仍逐字一致、无样例被删改。
4. 附带修正是否正确：无证据弃权是否输出 `cues=none` 且不破坏线索闭集／ID 不变量。
5. 文档一致性：README 规则表、判定顺序、失败边界、样例与断言计数（27／33／25＋2）是否与实现和输出一致。
6. 证据可复现：自检 33/33、退出码 0，两个 F1／F2 变异对照是否只触发声明的样例失败。

下一步：由未参与实现的审核模型在全新会话复审 F1／F2 修复、三个回归样例与上述证据并给出 PASS／FAIL；评估运行、真实数据与任何生产接入继续等待负责人另行批准。
