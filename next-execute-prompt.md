# Phase 1 合成 fixture 与标签建议：待负责人审阅

## 状态与范围

- 状态：候选材料草拟完成；等待负责人审阅确切内容、哈希和运行安排。
- 角色：材料起草，不做最终标注，不运行计量，不宣称评估获准。
- 代码候选：`f0d7344`（已通过独立代码复审）；本 handoff 更新基于 `main` 上 `9eeeae4`。
- 草案目录：`/Users/fredcu/Project/InterviewAssist-Phase1-Approval-Draft/r1/`，不在 Git 中。

## 草案文件与哈希

- `fixture.r1.json`：32 个合成单位，S1–S8 各 4 例；语言分布按预注册矩阵；每例 8 行，触发行在窗口末尾。SHA-256：`ab3deb5d5664ca20a377c678cc7dba5c8bae4ac947540c1d8f62008ccf45af62`。
- `label-proposal.r1.csv`：32 行模型建议，全部标记 `proposal-not-adjudicated`，不是 `--labels` 可读的 manifest。只供负责人审阅；不得给盲标人员看。SHA-256：`7305c260613baf15fbe46c6939f95c1ca4cc221769f4149067db99e4dc065700`。
- `DRAFT-NOTES.md`：内容状态、盲标边界与建议。SHA-256：`02e6f5cce945438c80ded5e20f9fc337ba70d4de2a5eeebe7fef4d97ff9ccc74`。

## 已做检查

- 结构检查通过：32 单位、每层 4 例、语言分布与预注册一致、每例 8 行、触发行均为末行、ID 符合不透明格式、建议证据 ID 指向该单位的 `Them` 行。
- 未运行估计器、自检、`--measure-fixture` 或任何评估；未生成最终标签 manifest。
- 草案文件未提交 Git；未创建评估输出目录。

## 建议与负责人待批

- `N=32`：沿用预注册已冻结值；每个单位一次。
- 运行次数：建议一次完整 `--measure-fixture`；不重复运行或补跑。若中止，先报告，不以重跑替代。
- 标签流程：按预注册，两名互盲初标者独立标注，第三人裁决分歧；裁决仍无据则保留 `unresolved`。不得把 `label-proposal.r1.csv` 给标注者看；最终 manifest 必须由盲标与裁决结果生成，在候选输出前冻结并计算哈希。初标者和裁决者不得兼任候选实现者或运行执行者。负责人仍须确定具体人员。
- 输出目录建议：`/Users/fredcu/Library/Application Support/InterviewAssist-Phase1/`。这是应用现有 Profile/History 目录的同级独立目录，目前不存在，尚未创建，需负责人确认。

负责人需审核 fixture 哈希与内容、标签建议是否采纳、标注人员身份、最终标签 manifest 与哈希、运行次数和输出目录。评估前需确认 fixture 与最终 manifest 的 revision 都为 `r1`。

## 停止条件

- 本阶段只准备材料，不运行评估。只有负责人明确接受上述 fixture 哈希并完成盲标、冻结最终 manifest 与其哈希、确认输出路径后，才可进入新的执行任务。
- 任何内容修改都产生新 revision 和新哈希；不得覆盖已批准版本。存在 `unresolved`、哈希不符或批准缺项时停止。
- 不读取真实数据，不接入 App/Phase 0，不联网调用服务或模型；不提交 fixture、标签或运行产物到 Git。
- 最终报告发送前读取 `Australia/Sydney` 实际时间，最后可见行严格为 `完成时间：HH:MM`。

下一步路由：负责人先审阅上述三个草案文件并明确接受或提出修改，同时确定标注人员与输出目录；完成盲标、裁决和最终 manifest 哈希审批后，才由全新执行会话按一次、`N=32` 的批准范围运行。
