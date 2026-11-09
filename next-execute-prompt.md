# Phase 1 离线计量入口：已实现，待全新独立复审

## 状态、角色与目标

- 状态：外部实现会话已完成上一份 handoff 所列的代码与文档工作；本会话不做自审。
- 候选提交 `d68d2af`（父提交 `5aa29d7`；代码基线 `08f8ee6`）。复审对象为候选提交本身。
- 目标：确认「只读 fixture 运行入口之外补齐本地离线计量能力 + 修正过时预注册说明」是否已按冻结口径完成，且未越界。

## 改动范围（相对 `5aa29d7`）

- 新增：`Tools/Phase1Shadow/StyleFixtureLabels.swift`（标签 manifest）、`StyleMeasureRun.swift`（终态/账本/M1–M9）、`StyleMeasureSelfCheck.swift`（39 项内存自检）。
- 修改：`Tools/Phase1Shadow/Phase1ShadowMain.swift`（新入口与用法）、`StyleFixtureRun.swift`（仅新增 measure 专用停止码、`checkKeys` 增加 `unknownCode` 参数）、`Tools/Phase1Shadow/README.md`、`docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`。
- 未改：`StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift` 相对 `08f8ee6` 为空 diff；冻结规则、判定顺序、阈值与 28 个自检样例均未变。
- 未创建 fixture、标签文件、报告、账本或运行目录；未运行评估；未接入 App／`AppCoordinator`／`ReplySuggester.suggest`／Phase 0；未使用网络、API、模型、真实或脱敏材料。

## 实现要点（对应上一份 handoff 的五项要求）

1. `--measure-fixture <path> --labels <path> [--expect-units <n>]`：严格 fixture ＋ 独立标签 manifest。manifest 字段 `case_id`／`attempt_id`／`label_status`／`sufficiency`／`target_style`；只接受 `adjudicated`，`unresolved` 停止；`clear` 必须填四种风格之一、`ambiguous`／`insufficient` 必须填 `not-estimable`；按 `(case_id, attempt_id)` 一对一核对，重复／遗漏／多余／未知取值一律停止；期望动作由冻结标签推出；标签字段若写进 fixture 会按 fixture 未知字段停止。
2. 复用既有 `validate` 与冻结估计器；一单位一终态。rejected 窗口、被裁掉的目标行、越界记录 → 该单位 `failed` 并停止该批，其余计划单位记 `not-run` 且仍各打印一行；账本满足 T7。
3. M1–M8 按预注册原义；M9 用 `DispatchTime.now().uptimeNanoseconds` 逐单位测「调度 → 记录通过白名单」，报告 valid／missing／median／p95（单位 µs，p95 为 nearest-rank 无插值）。
4. 输出只含不透明 ID、闭合标签／原因码／线索码、计数、终态与耗时；单位行与汇总行各有闭合键白名单，单位行另校验 cue 仅指该窗口 `Them` 行、且不含 ≥4 字符原文；默认只写 stdout，不建目录、不写文件、不联网。
5. README 与预注册已改为：`--run-fixture` 是单一 fixture 原型入口，新入口负责标签对账与 M1–M9，fixture 与标签分离，字段格式标为实现接口提案；冻结决定与待决项保留；未宣称评估获准。

## 已重跑的证据

- 编译：`swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift` → 退出 0。
- 三套自检：`PHASE1_SELF_CHECKS=34/34`、`PHASE1_FIXTURE_CHECKS=34/34`、`PHASE1_MEASURE_CHECKS=39/39`，三者均 PASS 且 `WROTE_NOTHING=true`（旧计数未回退）。
- 隔离：`sandbox-exec -f /tmp/p1-isolation.sb`（`deny network*`、`deny file-write*`，并拒绝 App 日志／数据目录／keychain／`~/.ssh` 读）下三种检查模式均 PASS；`--measure-fixture` 在同一隔离下跑通一次性两文件输入（仅含 3 个单位，已删除，不是评估 fixture），输出 3 条单位行、账本与 M1–M9，退出 0。
- 端到端停止：`unresolved` 标签 → `reason=label-unresolved field=labels[0].label_status`、退出 3；`clear` + `not-estimable` → `reason=label-target-inconsistent`、退出 3；重复 `--labels`、缺 `--labels` → `field=arguments`、退出 3。
- 变异（证明新自检非空壳）：删 `unresolved` 守卫 → `labels-reject-unresolved` FAIL；M1 谓词放宽为「任意估计都算对」→ `m2-excludes-wrong-label-estimate` FAIL（该检查是首轮变异未被捕获后补的）；「该 estimate 时接受 abstain」→ `m1-counts-satisfied-actions`、`m2-m3-clear-subset` FAIL；停止后把 `not-run` 改成 `missing` → `measure-books-failed-and-not-run` FAIL；p95 退化为最大值 → `m9-p95-nearest-rank` FAIL。
- `git diff --check` 干净；提交后工作区干净。

## 复审须重点核查

- 标签对账是否真的拒绝重复／遗漏／多余／未知取值／`unresolved`，是否存在绕过路径（重复 JSON 键、空白、大小写、非不透明 ID）。
- 终态账本：停止后是否每个计划单位都恰有一个终态、终态和是否恒等于 `N`、`BROKEN` 分支与 `STOPPED` 是否语义正确、`failed` 单位是否绝不回写为成功。
- M1–M8 每个分子分母是否与预注册定义逐条对应（尤其 M2／M3／M5 共用 clear 分母、M6 行＝目标列＝输出终态、M8 按人工充分度分层）。
- M9 是否只用单调时钟、是否逐单位、median／p95 定义是否与 README 一致、时钟倒退是否停止且不输出 M9。
- 输出白名单是否覆盖实际打印的每个 token；`us=` 在通过校验后追加属已注明设计，请判断是否可接受。
- 文档是否仍保留全部冻结决定与待决项，是否误称评估已获准或已运行，是否把实现接口提案写成已批准格式。
- 是否存在新增阈值、规则、次数、网络或文件写入。

## 完成标准与停止条件

- 通过标准：上述五项要求均已实现、冻结口径未变、文档一致，且无新增发现。
- 复审为只读：不得修改源码或文档，不得创建 fixture／标签／报告／运行目录，不得运行评估，不得联网或调用模型。
- 若复审认为需要修改冻结规则、改变预注册口径、接触评估材料或联网，停止并报告所需独立授权，不得自行扩大范围。
- 复审结论写入本 handoff 后再路由；若通过，下一步是负责人对评估运行（fixture 与标签内容及哈希、`N`、次数、标签流程、本地输出目录）的另行书面批准。

## 已知设计取舍（请复审明确认可或否决）

- 单位行的 `us=` 在记录通过白名单后追加：耗时无法是自身测量的一部分；该 token 只可能是不含分隔符的整数。
- `cancelled` 与 `redacted` 无触发机制，恒报 0，不暗示其可用。
- fixture／标签内容哈希、候选源码版本与生成时间未输出：预注册仍把哈希列为待决项。
- 停止批次只输出账本与 `PHASE1_MEASURE=STOPPED`，不输出 M1–M9。

每份最终报告发送前读取 `Australia/Sydney` 实际时间，最后可见行必须严格为 `完成时间：HH:MM`。

下一步：全新独立会话基于 `d68d2af` 对本实现做只读复审并给出 PASS 或逐条发现；通过后才进入负责人对评估运行的另行审批。
