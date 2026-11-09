# Phase 1 只读 fixture 入口已实现；等待全新独立代码复审

## 状态与本轮授权

- 实现提交：`5094966556fcc7854058e08849c7afa355c7d09e`（`feat(phase1-shadow): add read-only fixture runner mode`），基线为 `8250252`。
- 负责人于 2026-11-09 在会话中授权**只读 fixture 入口实现轮**，范围仅限 `Tools/Phase1Shadow/`；未授权创建 fixture、运行评估、接入 App／Phase 0、调用网络／API／模型。
- 预注册方案仍以 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`（`0735c72`）为准；候选代码基线 `main@10246451c76180d396edbccd50ab659a0131ad72` 未变。

## 改动范围

- 新增 `Tools/Phase1Shadow/StyleFixtureRun.swift`：只读 fixture 读取、严格校验、批量运行、记录白名单与账本对账。
- 新增 `Tools/Phase1Shadow/StyleFixtureRunSelfCheck.swift`：29 条内存检查（无文件、无目录、无记录落盘）。
- 修改 `Tools/Phase1Shadow/Phase1ShadowMain.swift`：新增 `--verify-fixture-runner`、`--run-fixture <path> [--expect-units <n>]`；`--self-check` 输出保持不变。
- 修改 `Tools/Phase1Shadow/README.md`：新增运行模式、临时 fixture schema、记录白名单、退出码与隔离说明。
- **未改动** `StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift`——阈值、规则顺序、cue 词表与 28 个自检样例零改动。
- 未创建 fixture、标签、数据目录、运行记录或报告；未接入 App／`AppCoordinator`／`ReplySuggester.suggest`／Phase 0；未读取 Profile、History、回答卡片、凭据或日志。

## 需负责人确认的实现决定（代理解读，非既成事实）

1. fixture schema 暂定 `phase1-shadow-fixture-v1`：root 键 `fixture_version`／`revision`／`units`；unit 键 `case_id`／`attempt_id`／`stratum`／`language`／`phone`／`trigger_line_id`／`window`；line 键 `line_id`／`speaker`／`text`。未知键在任何层级都 fail-closed。这是实现为可运行的**最低必要**字段集；预注册稿把 fixture 字段留待负责人批准，未经批准不得据此创建 fixture。
2. 输出仅写 stdout：不写文件、不建目录、不采集内容哈希。内容哈希是否保留仍是负责人待决项，本次实现不采集，留出加字段的空间。
3. 新增可选 `--expect-units <n>` 门：与 fixture 单元数不符时在运行任何单元前停止，用来表达“本次获批的 N”。
4. 退出码：`0` 正常且账本对账；`1` 记录白名单违规或账本不符；`3` fixture／单元缺陷（含 `phone: true` 与 estimator `rejected`）；`2` 用法错误。

## 已验证证据

- 构建：`swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift` 成功。
- 未变基线：`--self-check` 仍为 `PHASE1_SELF_CHECKS=34/34`、`PHASE1_SELF_SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`。
- 新增检查：`--verify-fixture-runner` 为 `PHASE1_FIXTURE_CHECKS=29/29`、`PHASE1_FIXTURE_CHECK=PASS`。
- 隔离：三种模式均在 `sandbox-exec`（`(deny network*)`、`(deny file-write*)`，并拒绝读取 App 日志／数据目录／Keychain／`~/.ssh`）下正常输出，证明不需要网络且不写文件。
- 反空跑：在仓库外副本施加 5 个变异（去掉 `phone: false` 守卫、去掉 8 行窗口裁剪、去掉重复 `(case_id, attempt_id)` 守卫、去掉记录键白名单、去掉 fixture 文本守卫），每个都使对应检查失败。
- 停止路径实测（fixture 均在 `/tmp`，属一次性冒烟输入，非评估 fixture，未入 Git）：`phone: true` → `unit-phone-not-authorized`；未知字段 → `fixture-unknown-field`；`--expect-units 32` 对 1 例 → `fixture-unit-count-mismatch`；路径不存在 → `fixture-unreadable`；全部 exit `3`。正常 1 例 → 记录 + `PHASE1_RUN=OK`，exit `0`。
- `git diff --check` 通过。

## 待完成证据与门

- 全新会话独立代码复审（本条为门，未过不得进入运行准备）。
- 负责人批准：fixture 字段集、具体合成 fixture 内容与哈希决定、运行次数与本地输出目录、访问控制。
- 实现通过**不**授权评估运行；Phase 2 与 App 接入始终需要单独批准。

## 复审重点

- 校验顺序是否固定、是否 fail-closed（未知键、`phone` 非 `false`、非不透明 ID、trigger 被裁出窗口、estimator `rejected` 归类为 fixture 缺陷）。
- 记录是否只含白名单字段，是否可能泄漏输入文本（键白名单 + cue 行来源 + 文本子串三重检查是否足够）。
- 账本与停止语义是否与预注册稿第 7 节一致（先出记录再停批、不改写已出记录）。
- 是否确实未改动冻结规则与 28 个自检样例（四个规则／自检文件无 diff）。

## 停止条件

版本漂移、自检未通过、出现白名单外字段、账本不符、需要未获批资源（网络、真实或脱敏材料、App／Phase 0 接入、Profile／History 读取）时立即停止并只报告缺口；不得顺手改阈值、改 fixture、补跑或增加次数。

## 其他

- `docs/README.md` 第 7 行仍写“every proposed value … still awaits owner approval”，与 2026-11-09 的冻结决定不一致；该文件不在本轮授权范围，未修改，需要一轮文档任务单独修正。
- 所有最终工作报告发送前读取实际 `Australia/Sydney` 时间，最后可见行严格为 `完成时间：HH:MM`。

下一步：请安排一个全新会话做独立代码复审（不改代码，只出结论），通过后由负责人决定是否批准 fixture 内容与运行控制，评估运行仍须另行批准。
