# Phase 1 合成评估预注册稿：起草完成，待全新独立设计复审

## 状态与角色

- 状态：**预注册稿已由全新文档会话起草完成（`2026-11-09`）；尚待未参与起草与原型实现的独立复审会话审阅。稿内每个数字仍为「拟议，待批准」，负责人未批准任何具体值，运行未授权。**
- 起草授权来源：上一版 handoff 记录的负责人批准（仅本地规则原型、纯合成数据、仅文档）。
- 目标分支与起点：`main`，起草起点 `d72e385`（启动前核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净）。
- 候选代码：`main@10246451c76180d396edbccd50ab659a0131ad72`；`1024645..HEAD` 对 `Tools/Phase1Shadow/` 的唯一改动是 `README.md` 预期尾部 3 行数字，原型代码零改动。

## 本次改动

- 新增 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`（216 行）：结构对齐 `docs/CONVERSATION_FIRST_PHASE1_SHADOW_PLAN.md`，逐条覆盖授权的七项（目标与边界、独立合成样本矩阵、盲标与裁决、比较口径、门槛与解释、数据与复现控制、停止条件），每项含「拟议值／负责人待决／理由」，另设「待负责人决定与下一门」。
- `docs/README.md` 仅加一行索引。除该两项外无文件改动（`git status` 可核）。
- 未改动 `Tools/Phase1Shadow/` 源码、阈值或自检样例；未创建 fixture、数据根、运行记录或报告；未运行评估；未接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness；未读取 Profile、个人 History、回答卡片、凭据或日志；未发起网络／API／模型调用。

## 稿件关键拟议值（全部未批准，即复审对象）

- 覆盖矩阵 8 分层 × 每层 4 例 → `N = 32`；明示与 Phase 0 的 5 个案例、28 个自检样例、34 条断言无关。
- 32 个重复单位与 8 个 `phone` 对照单独分列、不进 `N`；若负责人要求按 Shadow 设计字面计，改用 `N = 64`。
- 指标 M1–M9、候选门槛 T1–T8；保留期拟议 90 天，并明示**不沿用** Phase 0 的 30 天。
- 明示 28 个自检样例只作回归、不复用为评估集，自检 `PASS` ≠ 风格识别准确率。
- 明示现有二进制只接受 `--self-check`，**没有**批量运行入口；运行前须另批一项实现任务。
- 明示 `rejected`（输入不合规）须同时触发 fixture 缺陷停止规则，不得静默计入候选失败率。

## 已验证证据（本次只读）

- 复跑自检（`swiftc -swift-version 5 -O -o /tmp/...`，产物仅在 `/tmp`，未写仓库）：退出码 0，`PHASE1_SELF_CHECKS=34/34`、`PHASE1_SELF_SAMPLE_WINDOWS=26`、`SAMPLE_WINDOW_CASES=2`、`SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`、`WROTE_NOTHING=true`；`README.md` 预期尾部与实测逐字一致。该证据只说明回归行为，不代表准确率或评估效果。
- `git diff --check` 与 `git diff --cached --check` 通过（修正了稿件 EOF 多余空行，现结尾为单换行）。
- 提交 `81258cb docs: draft Phase 1 synthetic evaluation pre-registration`，仅含上述两个文件。

## 待验证（复审任务的范围）

1. 七项是否逐条覆盖，且每项都区分「拟议／待批／理由」；文件头是否写明「尚待负责人批准具体值，未授权运行」。
2. 口径一致性：终态集与 Shadow 设计一致；M1–M9 与 T1–T8 互不矛盾；`rejected` 归类与 fixture 缺陷停止规则不冲突；`N`、重复单位、`phone` 对照的分离在全稿一致。
3. 无「已批准」「有基线支持」的表述，无 PASS／放行结论；数字未从 Phase 0 或自检样例推导。
4. 数据控制与停止条件是否足以阻止「用不合规证据得出干净结论」；数据根、权限、保留、删除责任人是否仍需负责人逐项确认。

## 完成标准（复审）

- 复审报告逐条列出通过项、缺口与必须修改项；结论不得写成批准或 PASS，也不得把负责人待决项代为实现决定。
- 若发现必须修改项：只改 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`（必要时其 `docs/README.md` 索引行），按项目规则提交并推送 `main`，再把本 handoff 改写为「复审发现待修」并列出待修清单。
- 若无需修改：把本 handoff 改写为「预注册稿复审完成，待负责人逐项批准具体值」，并列出负责人待决要点。
- 除上述文档外不得新增或改动任何文件；不得创建 fixture、数据根、运行记录或报告。

## 停止条件

- 复审若需要读取 Profile、个人 History、凭据或日志，或需要网络／API／模型调用、真实或脱敏材料、创建 fixture／数据根／运行，立即停止并报告缺口。
- 不得为实现未批准的批量运行入口而改 `Tools/Phase1Shadow/` 源码：那需要负责人单独批准与独立实现任务。

## 之后的门（任何 PASS 都不替代）

1. 负责人据此决定是否批准具体 fixture 清单、`N`、每例次数、标注与裁决人员、指标口径、门槛与数据控制。
2. 只有以上书面冻结后，才另开实现任务（限于 `Tools/Phase1Shadow/`，先做无网络隔离验证，再交全新会话独立复审）。
3. 实现通过后仍须负责人另行批准实际输入、次数、数据路径与保留控制，才能运行评估。
4. 模型／API、真实或脱敏材料、持久化运行数据、App／Phase 0 接入与 Phase 2 始终需要单独批准。

下一步：由一个未参与起草与原型实现的全新复审会话，以本 handoff 为唯一入口独立复审 `docs/CONVERSATION_FIRST_PHASE1_PREREGISTRATION.md`；复审期间保持纯文档、纯合成假设，不运行评估、不写代码。
