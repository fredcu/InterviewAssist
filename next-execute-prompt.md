# Phase 1 合成评估预注册稿：负责人已批准文档任务，待全新文档会话起草

## 状态与角色

- 状态：**负责人已于 `2026-11-09` 在本会话批准“按推荐范围起草预注册稿”这一文档任务（仅本地 `StyleEstimator`、纯合成数据）。** 本文件等待一个**未参与该原型实现与后续修复的全新文档会话**承接起草；本会话只把批准固化为可执行任务，不写文档正文。
- 批准的原文选项：「批准提案：按推荐范围（仅本地 StyleEstimator、纯合成数据）起草 docs/ 预注册稿，由全新文档会话执行」。
- 该批准**仅覆盖文档起草**。评估器实现、fixture 制作、数据根、cohort 运行、模型／API 调用、真实或脱敏材料、App／Phase 0 接入全部仍未获批。
- 本次 handoff 起点：`main@4ddf15c604789e3dd7ba98fedbd1aa806eed564f`（启动前已核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净）。代码候选仍为 `10246451c76180d396edbccd50ab659a0131ad72`；`1024645..HEAD` 对 `Tools/Phase1Shadow/` 的唯一改动是 README 预期尾部的 3 行修正，原型代码零改动。
- 已验证基线（本会话只读复跑）：`swiftc -swift-version 5 -O` 编译通过，`--self-check` 退出码 0，`PHASE1_SELF_CHECKS=34/34`、`SAMPLE_WINDOWS=26`、`SAMPLE_WINDOW_CASES=2`、`SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`、`WROTE_NOTHING=true`；README 的 Expected tail 与实测输出逐字一致。该证据只说明回归行为，不代表准确率或评估效果。

## 已批准范围（文档任务）

唯一新增文件：`docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`。
唯一允许的既有文件改动：`docs/README.md` 加一行索引条目（沿用现有条目格式）。

预注册稿须用中文撰写，结构对齐 `docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md`，并对下列七项逐条给出**拟议值、负责人待决项与理由**：

1. 目标与边界：评估表达风格标签与弃权；不推断面试官身份、不评价回答质量、不作 Phase 2 放行证据。
2. 独立合成样本矩阵：新建人工合成对话，覆盖正式／简短／混合／跨轮变化／低充分度／中英文／确认语加问题／短追问；与 28 个自检回归样例分开，且不得由 Phase 0 的样本数推导。
3. 盲标与裁决：看候选输出前冻结每例风格、`clear`／`ambiguous`／`insufficient`、预期动作与证据行 ID；双人初标 + 第三人裁决 + 未决保留。
4. 比较口径：`(case_id, attempt_id)` 终态账本（estimate／abstain／failed／cancelled／redacted／not-run／missing）、期望动作满足数／`N`、clear 子集正确数与覆盖、模糊／不足子集正确弃权、clear 子集过度弃权、混淆表与分层原始数量。
5. 门槛与解释：列出候选门槛供负责人运行前批准；未获批前结果只能描述，不作 PASS 或放行结论。
6. 数据与复现控制：fixture／版本／case／attempt 标识、运行方式、字段白名单、报告路径、权限、同步／备份、保留期与删除责任人。
7. 停止条件：版本漂移、标签未决、输出不合规、对账失败、隐私或存储控制不足时的停止规则。

## 起草时的硬性约束

- 稿中每个数字（含 `N`、重复次数、门槛、保留期）必须标为**“拟议，待批准”**，不得写成已批准值，也不得声称有基线支持；`N` 不得从 Phase 0 或 28 个自检样例推导。
- 必须写明 28 个自检样例只作回归、不复用为评估集，自检通过不等于风格识别准确率。
- 不得创建 fixture、数据根、运行记录或报告；不得运行评估；不得改 `Tools/Phase1Shadow/` 源码、阈值或自检样例；不得接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness。
- 不得读取 Profile、个人 History、回答卡片、凭据或日志；不得发起网络、API 或模型调用。
- 若起草需要上述任何未获批项，立即停止并在报告中说明缺口。

## 完成标准

- `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md` 覆盖七项且逐项区分“拟议／待批／理由”；文件头写明“尚待负责人批准具体值，未授权运行”。
- `docs/README.md` 增加一行索引；除此之外无其他文件改动（`git status` 可核）。
- `git diff --check` 通过；随后按项目规则提交并推送 `main`，并把本 handoff 更新为“预注册稿起草完成，待独立设计复审”。
- 不得自行签 PASS，也不得把评审结论写成批准。

## 之后的门（任何 PASS 都不替代）

1. 未参与起草的审核会话独立复审该稿的完整性与口径一致性。
2. 负责人据此决定是否批准具体 fixture 清单、`N`、每例次数、标注与裁决人员、指标口径、门槛与数据控制。
3. 只有以上书面冻结后，才另开评估器实现任务（限于 `Tools/Phase1Shadow/`，先做无网络隔离验证与全新会话独立复审）。
4. 实现 PASS 后仍须负责人另行批准实际输入、次数、数据路径与保留控制，才能运行评估。模型／API、真实或脱敏材料、持久化、App／Phase 0 接入与 Phase 2 始终需要单独批准。

下一步：全新的文档执行会话（未参与本原型的实现、修复与复审）以本 handoff 为唯一入口起草 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`；起草期间保持纯文档、纯合成假设，不运行评估、不写代码。
