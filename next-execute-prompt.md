# Phase 1 离线计量入口：复审失败，待修复

## 状态与目标

- 角色：原实现会话负责修复；之后由全新独立会话复审。
- 候选实现：`d68d2af4fa5417cb34a9f3dba18e2af327e6013c`，父提交 `5aa29d7`。
- 本次复审基于 `main` 上的 `fa2ac0002426df5d95ea50429cc0f39ec5d7843c`；开始时工作区干净，候选提交是 `HEAD` 祖先。
- 完成只读复审后按仓库交接规则核对 live `origin/main`，当时为 `fa2ac0002426df5d95ea50429cc0f39ec5d7843c`，与本地 `HEAD` 一致。
- 结论：FAIL。发现两项可能让错误标签进入计量或让格式错误输入通过的问题；未改源码，未创建运行材料，未运行评估。

## 复审发现

1. **未核对 fixture 与 manifest 的 revision。** `Tools/Phase1Shadow/StyleFixtureLabels.swift` 的 `reconcile` 只按 `(case_id, attempt_id)` 配对；`Manifest.revision` 虽经格式校验，却不与 `fixture.revision` 比较。相同 ID 在不同 revision 重用时，旧标签可静默套到新 fixture，输出还只记录 fixture revision。修复为不一致时在任何估计前停止，并加内存自检。
2. **重复 JSON 字段未拒绝。** `StyleFixtureLabels.decode` 与 `Phase1FixtureRun.decode` 先用 `JSONSerialization` 转成字典再检查键，重复字段因此无法被 `checkKeys` 发现。只读内存探针确认 `{"target_style":"neutral","target_style":"formal"}` 被接受并折叠为一个值。修复为 fixture 与 manifest 的每个 JSON 对象都拒绝重复成员名，并加内存自检；不得静默选取任一值。

## 已核查范围与证据

- 已静态核对标签状态、目标与充分度一致性、ID 字符范围、大小写与空白处理、fixture/manifest 一对一配对、M1–M8 分子分母、M6/M7/M8 分类、M9 单调时钟及 nearest-rank p95、停止账本、输出白名单与文档授权边界。
- 指标算式、终态处理、`us=` 在白名单检查后追加，以及文档保留冻结口径与未授权评估状态，未发现其他问题。
- 未运行项目自检或评估；复审期间未联网。另运行了上述不读写项目文件的 Foundation 解析探针。

## 修复范围与排除项

- 只改 `Tools/Phase1Shadow/` 中解析、版本对齐与对应内存自检；如接口说明需调整，只更新相关 README。保留 `StyleRules`、估计规则、阈值与既有样例。
- 不创建 fixture、标签、报告或目录；不运行评估；不接入 App、Phase 0、网络、API 或模型；不自行评估标签内容。
- 修复后运行既有自检与新增检查，并记录实际命令和结果。若修复需改变冻结规则或预注册口径，停止并报告负责人。

## 完成标准与下一步

- fixture 与 manifest revision 不同必定在估计前停止。
- fixture 与 manifest 中任意层级的重复 JSON 字段必定在估计前停止，且停止输出不含输入值。
- 自检覆盖两项修复；冻结规则、阈值及 28 个既有样例不变；无 fixture 或评估运行。
- 修复提交后再交全新独立会话复审。通过后，仍须负责人另行书面批准 fixture 与标签内容、哈希、`N`、运行次数、标签流程和本地输出目录，才可运行评估。
- 最终总结最后一行须按 `Australia/Sydney` 实际时间写成 `完成时间：HH:MM`。

下一步：原实现会话在本 handoff 提交推送后修复两项发现并补自检；修复提交完成后，才由全新独立复审会话开始只读复审。
