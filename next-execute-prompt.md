# Phase 1 离线计量入口两项复审发现：已修复，待全新独立复审

## 状态与角色

- 角色：原实现会话按上一份 handoff 修复两项 FAIL 发现；本会话不做自审。
- 候选提交 `f0d7344`（父提交 `6b76692`；上一轮复审对象 `d68d2af` 仍是其祖先）。
- 修复前工作区干净，`origin/main` 与本地 `HEAD` 一致。

## 修复内容

1. **revision 对齐**（`StyleFixtureLabels.swift`）：`reconcile` 首行比较 `manifest.revision` 与 `fixture.revision`，不一致即抛 `label-revision-mismatch`（`field=revision`），发生在任何单位被估计、任何记录被打印之前。
2. **重复 JSON 成员**（新增 `StyleJSONScan.swift`）：`JSONSerialization` 会折叠同名成员（后者覆盖前者），因此改为在取值前扫描原始文本。fixture 与 manifest 的每个对象层级都拒绝重复成员名，分别抛 `fixture-duplicate-field` / `label-duplicate-field`；停止行只报该对象的结构路径（如 `units[0].window[0]`、`labels[0]`），从不报成员名或任一取值。扫描器先解码转义，`"\u0074arget_style"` 与 `"target_style"` 视为同名，转义不能绕过。

## 改动范围

- 改：`StyleFixtureRun.swift`（两个新停止码 + 扫描接入）、`StyleFixtureLabels.swift`（revision 守卫 + 扫描接入）、`StyleMeasureSelfCheck.swift`（新增 5 项自检，39→44）、`Tools/Phase1Shadow/README.md`、`docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`。
- 新增：`StyleJSONScan.swift`（单用途重复成员扫描，含转义与代理对解码）。
- 未改：`StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift` 相对 `6b76692` 为空 diff；冻结规则、阈值、判定顺序与 28 个既有样例不变。
- 未创建 fixture、标签、报告或目录；未运行评估；未接入 App／Phase 0；未联网、未用 API 或模型。

## 已重跑的证据

- 编译：`swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift` → 退出 0，零 error/warning。
- 三套自检：`PHASE1_SELF_CHECKS=34/34`、`PHASE1_FIXTURE_CHECKS=34/34`、`PHASE1_MEASURE_CHECKS=44/44`，均 PASS 且 `WROTE_NOTHING=true`。
- 端到端（一次性 `/tmp` 两文件输入，用完删除，非评估材料）：
  - fixture 根层重复 `revision` → `PHASE1_RUN=STOPPED reason=fixture-duplicate-field`（无 `field`），退出 3；
  - manifest 条目重复 `target_style` → `reason=label-duplicate-field field=labels[0]`，退出 3，行内不含成员名与任一取值；
  - 用 `\u0074arget_style` 写法重复 → 同样被拒；
  - `revision` 不一致 → `reason=label-revision-mismatch field=revision`，退出 3。
- 变异（证明新检查非空壳）：删 revision 守卫 → `labels-reject-revision-mismatch` FAIL；删 fixture 端扫描 → `fixture-rejects-duplicate-field`、`duplicate-field-at-line-level` FAIL；删 manifest 端扫描 → `labels-reject-duplicate-field`、`duplicate-field-stop-omits-values` FAIL；让扫描回显成员名 → `duplicate-field-at-line-level`、`duplicate-field-stop-omits-values` FAIL。
- 隔离：`sandbox-exec -f /tmp/p1-isolation.sb`（`deny network*`、`deny file-write*`，拒绝 App 日志／数据目录／keychain／`~/.ssh` 读）下三种检查模式均 PASS。
- `git diff --check` 干净；冻结文件空 diff。

## 复审须重点核查

- 扫描器是否覆盖所有对象层级（fixture 根、单位、窗口行，manifest 根、条目），是否可被转义、代理对、`\/`、非 ASCII 键名或紧邻分隔符绕过；是否存在把合法 JSON 误判为重复的情形。
- 判定顺序：重复检查是否确实在 `checkKeys`、类型检查与标签语义检查之前，且停止行不含输入值或成员名。
- revision 守卫是否在任何估计与记录打印之前。
- 新增 5 项自检是否真的覆盖两项发现；冻结口径与 28 个样例是否未变；是否存在新增阈值、规则或网络／文件写入。
- 文档是否已写入新规则，且未改变任何冻结决定或宣称评估获准。

## 完成标准与停止条件

- 通过标准：两项发现均已闭合，无新增发现，冻结口径未变。
- 复审为只读：不得修改源码或文档，不得创建 fixture／标签／报告／运行目录，不得运行评估，不得联网或调用模型。
- 若认为需要修改冻结规则、预注册口径、接触评估材料或联网，停止并报告所需独立授权。
- 通过后仍须负责人另行书面批准 fixture 与标签内容、哈希、`N`、运行次数、标签流程与本地输出目录，才可运行评估。

## 已知设计取舍（请复审明确认可或否决）

- 重复成员只报对象结构路径、不报成员名，与第一轮「键名不写入停止日志」的结论一致。
- 重复检测只判成员名重复，不改变其余 JSON 语法；语法错误仍由 `JSONSerialization` 报 `fixture-not-json`／`label-not-json`。
- 扫描器假设输入已被 `JSONSerialization` 接受为合法 JSON，按合法语法单向推进，不做语法校验。

每份最终报告发送前读取 `Australia/Sydney` 实际时间，最后可见行必须严格为 `完成时间：HH:MM`。

下一步：全新独立会话基于 `f0d7344` 对两项修复做只读复审并给出 PASS 或逐条发现；通过后才进入负责人对评估运行的另行审批。
