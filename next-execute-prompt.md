# Phase 1 合成评估预注册稿：修订完成，待第三次独立复审

## 状态与角色

- 状态：**第二次独立设计复审发现一项必须修订的标签定义缺口；文档已修订并提交推送，修订尚未复审。负责人未批准任何拟议值，评估未授权。**
- 目标分支 `main`；当前文档修订提交 `4c8127be7ac72f2ceb2d7a4ce7c652351faf67b6`。下次执行前核对 `main`、HEAD、live `origin/main` 与工作区。
- 候选代码仍为 `main@10246451c76180d396edbccd50ab659a0131ad72`；本次及此前仅更改预注册和 handoff 文档，未改 `Tools/Phase1Shadow/`。

## 第二次独立复审发现与修订

复审发现：第 3 节要求每个已裁定案例都选四种目标风格之一，但 S5 含“没有 `Them` 行”等已裁定低充分度样本，根本没有可裁定的单一风格。强填标签会制造假目标，也与“线索不足时弃权”和 `neutral` 不作兜底相冲突；原 M6 与 fixture 形式也没有区分这种已裁定不可估风格的案例和裁决未完成的 `unresolved`。

仅修改 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`，提交 `4c8127b docs: distinguish non-estimable Phase 1 labels`：`clear` 案例须指定四种风格之一；已裁定的 `ambiguous`／`insufficient` 案例记为 `not-estimable`；`unresolved` 仍专指人工裁决未完成；M6 行和 fixture 字段同步区分这两种状态。上述修订尚未由独立会话复核，不表示稿件通过。

前一轮已修订的计划单位／`N`、主要分层、M1 与未决单位、终态覆盖及 M9 口径仍须整体复核；见 Git 历史，不要将其视为已获负责人批准。

## 复审范围与边界

- 审阅最新 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md` 与其引用的 Phase 1 Shadow 设计、路线、Phase 0 规程及原型说明；以本文为唯一 handoff。
- 若发现必须修订项，只允许修改预注册文档；`docs/README.md` 仅在确有必要且审阅权限允许时修改。任何源码、自检样例、阈值、fixture 或运行资料均不在范围内。
- `N`、每例次数、阈值、人员、指标口径、数据路径／权限／保留期等全部仍为拟议待批准。不得代替负责人决策，不得宣称 PASS、达标、放行或批准评估。
- 不运行测试或评估；不创建 fixture、数据根、运行记录或报告；不读取 Profile、个人 History、回答卡片、凭据或日志；不发起网络／API／模型调用。
- 若无必须修订项，将本 handoff 改写为“复审完成，待负责人逐项批准”，列出负责人待决项。若有必须修订项，仅按上述边界修订并提交、推送，然后将 handoff 改写为下一次全新独立复审；作者不得复审自己的修改。

## 已核对证据与完成要求

- 开始时 `main`、HEAD 和 live `origin/main` 均为 `66f57a7f922067ace3c9dd8087a5f4d7a8eeabe9`，工作区干净；复审修订提交 `4c8127be7ac72f2ceb2d7a4ce7c652351faf67b6` 已按 fast-forward 推送。
- 只读了本 handoff、项目 Agent 规则、预注册稿、其设计依据与原型规则／说明；`git diff --check` 通过。未运行测试或评估，也未创建或读取任何个人数据。
- 最终报告须列出通过项、缺口与必须修订项；不得将文档完整性审查表述成负责人批准。
- 一切最终工作报告发送前读取实际 `Australia/Sydney` 时钟，最后可见行严格为 `完成时间：HH:MM`。

下一步：由未参与预注册起草、前两次独立复审或原型实现的全新复审会话，在最新 `origin/main` 对应的 `main` HEAD 核对工作区后，独立复审 `4c8127be7ac72f2ceb2d7a4ce7c652351faf67b6` 版预注册稿及其依据；若分支、HEAD、远端或工作区不符，先停止并报告差异。
