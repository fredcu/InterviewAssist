# Phase 1 离线计量工具与预注册对齐：外部实现任务

## 状态、角色与目标

- 状态：负责人授权外部实现模型完成本 handoff 所列的代码与文档工作；本授权不包括创建评估 fixture、标注或运行评估。
- 角色：负责人选定的外部实现模型。实现与独立复审必须分开；实现会话不得自审。
- 分支：`main`。代码基线：`08f8ee6c4e6000b56b0612a61b9f94977d3f2704`；本 handoff 更新只增加文档提交。开始时 HEAD 应包含本 handoff，且相对该代码基线只有 `next-execute-prompt.md` 有变化。核对当前分支、HEAD、origin/main 与工作区；若源文件另有变化或工作区不干净，停止报告。
- 目标：在当前只读 fixture runner 之上补齐本地离线评估计量能力，并修正过时的预注册说明。复用冻结的估计器与指标定义，不改变规则或阈值。

## 已确认状态与审批边界

- 当前 `--run-fixture <path> [--expect-units <n>]` 读取一个严格 JSON fixture，逐单位调用冻结估计器，校验输出记录并写到 stdout；它不计算 M1–M9，也不记录每单位耗时。
- `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md` 仍写着运行入口不存在，并提议把标注与输入放进 JSONL。两处说明须按当前代码校正。
- 预注册已冻结的范围与口径必须保留：仅全新人工合成输入；8 个互斥分层各 4 例、`N=32`、每例一次；2 名互盲初标者与 1 名第三人裁决；运行前 `unresolved=0`；报告 M1–M9 描述结果；T1–T5 无数值质量门槛，T6/T7 只用于分层报告和账本完整性。
- 尚未批准的具体人员、评估材料、fixture 与标签哈希、实际本地目录及访问控制等仍是负责人待决事项。不得把工具实现授权解释为评估运行授权。

## 允许范围

只可按需修改下列路径：

- `Tools/Phase1Shadow/Phase1ShadowMain.swift`
- `Tools/Phase1Shadow/StyleFixtureRun.swift`
- `Tools/Phase1Shadow/StyleFixtureRunSelfCheck.swift`
- 在 `Tools/Phase1Shadow/` 新增实现或内存自检文件
- `Tools/Phase1Shadow/README.md`
- `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`

不得修改 `StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift` 的规则、判定顺序或 28 个样例；不得接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0。

## 实现要求

1. 增加最小离线计量入口，接受当前严格输入 fixture 与独立标签 manifest。manifest 的最小实现接口提案为：`case_id`、`attempt_id`、`label_status=adjudicated`、`sufficiency`、`target_style`。`clear` 必须有四种目标风格之一；`ambiguous`／`insufficient` 必须是 `not-estimable`。按 `(case_id, attempt_id)` 一对一核对；拒绝重复、遗漏、多余、未知标签或 `unresolved`。期望动作由冻结标签推出：`clear` 要求 `estimate(target_style)`，其余要求 `abstain`。标签文件不得混进当前 fixture 的白名单字段；该接口须在文档标为提案，不代表负责人已批准实际评估数据格式。
2. 对每个计划单位使用现有验证与冻结估计器，不复制或改变风格规则。保留一单位一终态；失败、停止及未运行单位按预注册规则入账，遇到 fixture/window 缺陷或证据完整性问题立即停止后续处理。
3. 按预注册原定义计算 M1–M8。M9 使用单调时钟逐单位测量从调度开始至输出验证完成的耗时；不得用墙上时钟或整批总耗时替代。报告有效样本数、缺失数、中位数与 p95。
4. 输出仅含获准的 ID、闭合标签／原因码／线索码、计数、终态、哈希与耗时；不得输出输入文本、引文、自由文本理由、标注者身份或其他文件内容。命令默认只写 stdout，不建目录、不写文件、不联网。
5. 将 README 和预注册中的过时运行说明改为：现有 `--run-fixture` 是单 fixture 原型运行入口；新计量入口负责独立标签对账与 M1–M9。fixture 与标签 manifest 分开；字段格式标为实现接口提案，须经负责人批准后才能用于真实评估数据。保留预注册中所有已冻结决定与待决项，不宣称评估已获准。

## 禁止事项

- 不创建、标注或保存任何 32 例评估 fixture、标签文件、报告、账本或运行目录。
- 不调用新计量入口处理评估数据；不得启动评估、增加评估尝试或生成质量结论。
- 不使用真实／脱敏材料、Profile、History、凭据、网络、API 或模型。
- 不改任何冻结指标、阈值、样本数、分层、语言分布或标注规则；不增加 `phone=true` 对照、重复运行或任意质量 PASS/FAIL 门槛。
- 不将 fixture、标签、报告或运行产物提交到 Git。

## 验证与证据

- 编译：`swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift`。
- 保持现有 `--self-check` 和 `--verify-fixture-runner` 通过；验证旧计数未回退。
- 为计量逻辑增加小型内存自检，覆盖标签匹配、重复／缺失 ID、分母为零、各终态对账、指标分子分母和单调计时；不得写入或运行 32 例评估材料。
- 在拒绝网络与文件写入的隔离环境中运行自检；记录命令、退出码、检查数和无写入证据。
- `git diff --check` 通过；确认冻结规则文件和 28 个样例相对基线无 diff。不得运行真实评估作为验收证据。

## 完成标准与停止条件

- 文档准确区分已有 runner、新增计量入口和仍待负责人审批的评估执行；冻结口径未变。
- 新入口只读指定输入、输出不泄露输入内容，M1–M9、状态账本和 M9 计时符合预注册定义；内存自检与隔离证据通过。
- 若实现需要修改冻结规则、改变预注册口径、接触评估材料、创建持久化数据或联网，立即停止并报告所需的独立授权，不得自行扩大范围。
- 完成后按仓库规则提交到 `main`；推送前确认 live `origin/main` 是本地 HEAD 的快进祖先。远端已前进则停止，不得强推。更新本 handoff，路由到全新独立复审。
- 外部实现会话的最终报告发送前，读取 `Australia/Sydney` 实际时间；最后可见行必须严格为 `完成时间：HH:MM`。

下一步：负责人把本 handoff 交给全新外部实现会话；该会话先核对分支、HEAD、远端和干净工作区后开始，仅执行上述工具与文档范围，完成后交由另一全新会话独立复审。
