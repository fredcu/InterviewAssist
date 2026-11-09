# Phase 1 fixture runner 两项复审发现：已修复，待全新独立复审

## 状态与范围

- 角色：原实现会话，按上一份 Handoff 授权的窄范围修复两项复审发现；本会话不做自审。
- 候选提交 `f6a7feb`（父提交 `1da830e`，即上轮复审基线；上轮复审对象 `5094966` 仍是其祖先）。
- 允许并实际改动的文件：`Tools/Phase1Shadow/StyleFixtureRun.swift`、`Phase1ShadowMain.swift`、
  `StyleFixtureRunSelfCheck.swift`、`README.md`。
- `StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift`
  相对冻结基线 `8250252` 仍为空 diff：冻结规则、判定顺序与 28 个自检样例未变。
- 未创建 fixture、未运行评估、未增加次数，未接入 App／`AppCoordinator`／`ReplySuggester.suggest`／
  Phase 0，未使用网络、API、模型、真实或脱敏材料。

## 修复内容

1. **未知 JSON 字段名不再写入停止日志**（原发现 1）。
   `Phase1FixtureRun.Stop` 现在只有一个构造入口，构造时经 `Stop.safeField` 归一化 `field`：仅当键路径
   是有界（不超过 64 字符）ASCII 记号（字母、数字、`_`、`.`、`[`、`]`、`-`）时原样输出，否则替换为
   固定标记 `unrecognized`。`checkKeys` 对未知键名做同一判定并保留容器固定路径，所以含空格／换行／引号／
   非 ASCII 的键名既不会出现在内存中的 `Stop.field`，也不会出现在 `render()` 的单行输出里，无法伪造第二行。
   安全键名（如 `notes`、`units[0].label`、`units[0].window[0].at_ms`）仍照旧被命名，诊断能力不变；
   `renderPath` 产出的路径同样经过该净化器。
2. **重复命令行选项不再覆盖数量门**（原发现 2）。
   `RunFixtureArguments` 现要求每个选项最多出现一次：重复 `--expect-units` 或重复 `--run-fixture` 置
   `malformed`，保留首个值，主入口在读取任何文件之前以 `reason=fixture-unreadable field=arguments` 退出 3。
   单次形式解析行为不变。
3. **自检由 29 项增至 34 项**，`checkCount` 同步为 34，新增：
   `stop-unsafe-root-field-not-echoed`、`stop-unsafe-unit-field-not-echoed`、`cli-accepts-options-once`、
   `cli-rejects-duplicate-expect-units`、`cli-rejects-duplicate-run-fixture`。原有 29 项断言未改。
   README 的计数、停止条件表、schema 说明与变异说明已同步。

## 已重跑的证据

- 编译：`swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift` → 退出 0，无诊断。
- `--verify-fixture-runner`：`PHASE1_FIXTURE_CHECKS=34/34`、`PHASE1_FIXTURE_CHECK=PASS`、
  `PHASE1_FIXTURE_CHECK_WROTE_NOTHING=true`。
- `--self-check`：`PHASE1_SELF_CHECKS=34/34`、`PHASE1_SELF_SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`
  （冻结样例未动）。
- 隔离：`sandbox-exec -f /tmp/p1-isolation.sb`（`deny network*`、`deny file-write*`，并拒绝 App 日志、
  App 数据目录、keychain、`~/.ssh` 读）下两种检查模式均正常输出；`--run-fixture` 重复选项在该隔离下仍在
  解析阶段停住，未读取文件。
- 变异（证明新检查非空壳）：把 `checkKeys` 的标记选择与 `Stop.safeField` 同时还原为原样回显 →
  `stop-unsafe-root-field-not-echoed`、`stop-unsafe-unit-field-not-echoed` FAIL；把两处 `if … == nil`
  还原为覆盖式赋值 → `cli-rejects-duplicate-expect-units`、`cli-rejects-duplicate-run-fixture` FAIL（32/34）。
- `git diff --check` 干净；提交后工作区干净，`origin/main` 快进一致。

## 复审须重点核查

- 停止行的完整词汇是否只剩闭合枚举、整数索引与被净化过的键路径；除安全键名外是否仍存在可注入字符。
- “保留首个值 + `malformed`”是否真的阻止读取文件，以及单次调用是否未被误伤。
- 新增 5 项检查是否覆盖原发现，且未把冻结规则或 28 个样例带入改动。
- 是否引入任何新阈值、新规则、次数、fixture、评估或 App／Phase 0 依赖。

## 完成标准与边界

- 复审仅针对上述两项修复与新增自检；通过标准为：两项发现已闭合，且无新增发现。
- 不得借复审创建 fixture、运行评估、增加次数、修改冻结规则或样例，或使用网络、API、模型、真实／脱敏材料。
- 评估运行（fixture 内容与哈希、`N=32`、次数、标签流程、本地输出目录）仍须负责人另行书面批准。
- 每份最终报告发送前读取 `Australia/Sydney` 实际时间，并以 `完成时间：HH:MM` 作为最后可见行。

下一步：全新独立会话基于 `f6a7feb` 对上述两项修复做只读独立复审并给出 PASS 或逐条发现；通过后才进入负责人对评估运行的另行审批。
