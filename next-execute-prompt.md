# Task：Round 8 独立复审 —— Phase 0 全量离线基线运行 `Phase0-20261109-092512`

## 角色、状态与依据

- 角色：**只读独立复审**（全新会话，不得是本次运行的执行会话；执行者不得自审）。状态：待复审。
- 复审对象：**运行时刻** `main` = `70a635ea499220ec5f5637d3f6552c01017c105a`（此后 `main` 只多出记录本次运行的文档提交
  `7285b97`），以及该基线产生的一次运行
  `/Users/fredcu/InterviewAssist-Evaluation/phase0/Phase0-20261109-092512/`（25 个文件、5 个目录）。
- 运行已按 owner 确认执行完毕：四项数据根控制由负责人在 `2026-11-09 09:24 AEDT` 逐项确认，
  记录在 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md`「负责人确认记录（2026-11-09 09:24 AEDT）」。
  未来 API 项目的服务端保留／删除条件与凭据来源仍未确认。
- 执行者（本会话）不是复审者；复审必须由另一全新会话完成。

## 执行侧已记录的证据（需独立复核，不作为结论）

- 运行命令：`bash scripts/run_phase0_offline_harness.sh`，wrapper 退出码 0，隔离结论 `PASS`，`失败项：none`。
- run-context：运行时刻 `HEAD=70a635e`、`worktree_clean=yes`、变更 `[]`、
  wrapper sha256 `d3c04ba3c9e89151748bded03126879b551c834a315090e325a375bbb9c33477`；
  harness 自测哈希／HEAD／clean／change-list 均与声明一致（报告 §4）。
- 计数：`N=5`；终态 `filtered=2, reply=3`，其余 0；`5 = 2+0+0+0+0+0+0+3` 对账一致（`PHASE0_IDENTITY=5/5 matches=true`）；
  `R=3`；生命周期断言 `12/12`（`PHASE0_LIFECYCLE_ASSERTIONS=12/12`）；`PHASE0_CHECKS=PASS`。
- 权限：5 个目录全 0700、25 个文件全 0600、无 symlink、顶层仅白名单条目（`stat -f '%OLp'` 实测，非只读报告）。
- 隔离：`stealth.log` 大小／mtime／inode 前后相同（`28381791 1794133004 29016107`），`history/` 文件数 27→27，
  App 当时在运行但归属未变；临时构建目录由 wrapper trap 清除；仓库 `git status` 干净、无运行目录外新文件。
- 旧运行 `Phase0-20261108-231622` 未被修改或删除（文件数仍 25，无文件比本次日志更新）。
- 与旧运行对照：报告 §5–§9 逐行 diff 只有两类差异 —— 报告措辞与 §7 动作判定语义（`d055598` 的复审修复）；
  **上下文装配、请求 system/user/body 哈希、过滤判定、终态分布、生命周期断言完全一致**。
- 未做：未再运行 harness、未改任何代码／fixture／文档（仅本 handoff 与 owner 确认记录）、未联网、未调用 API 或模型、
  未启动 App、未读个人 History／日志内容或 Keychain。

## 需独立确认的断言

1. **运行绑定到已复审代码**：报告 §1／§4 的 HEAD、wrapper 哈希与实际仓库一致；`Tools/Phase0OfflineHarness/`
   与 wrapper 自 `88c97ec`／`9795043` 以来除已被复审的 `2001c21` 自检改动外无变化；生产源（`Config`、
   `ReplySuggester`、`TranscriptStore`、`ReplyStore`）未被改动。请自行用 `git diff`／`shasum` 核对，不要只信本 handoff。
2. **对账恒等式与终态互斥**：`N=5` 且每个 `(case_id, attempt_id=1)` 恰一个终态；`R` 只取 `reply`；
   `filtered` 单位确实未发请求且不取消旧请求。
3. **上下文证据符合冻结规则**：抽查 `requests/` 中 `Q1`／`Q2`／`Q5` 请求体与 `Q1` 触发行，核对 8 行窗口
   （oldest-first）、5 张卡片（newest-first）、仅 `.english` 入提示、无翻译；并核对报告里的 system/user/body 哈希。
4. **过滤判定**：`Q3`／`Q4` 的 `branch=non_chinese`、`isLongEnough=false`、未发请求、旧卡片保留，与
   `ReplySuggester.isLongEnough` 当前实现一致（含阈值 5 字符／3 词）。
5. **动作判定未虚报**：`answer`／`clarify` 且只有模拟文本的单位一律 `unassessable-without-adjudication`，
   没有被计作完成；`verified-satisfied 1/5`、`verified-missed 1/5`；reply 存在性只作描述。
6. **生命周期**：`L1`／`L2` 的 12 条断言逐条成立，`cancelled` 在迟到响应之前锁定，迟到内容未落盘。
7. **隔离与权限**：自己重跑 `stat`／`find` 核对 0700／0600、白名单、无 symlink；确认 `report.md` §11 的
   `stealth.log` 与 `history/` 前后值属实；确认运行目录外无写入。
8. **与旧运行的一致性结论**：确认上述 `§5–§9` 差异只来自报告措辞与动作语义修复，不涉及装配／过滤／终态。
9. **报告自我披露属实**：§10.2 列出的 70 项自检与当前 `--self-check` 输出一致（可自行构建核对）；
   §10.1 关于"固定模拟响应、无评审、虚拟时钟、无 usage"的表述与本运行实际一致。
10. **范围未扩散**：`phase0/` 下只有两个运行目录；没有第三次运行、没有新增 fixture、没有 API 调用痕迹。

## 排除项与停止条件

- 不修改任何代码、fixture、文档或运行数据；复审若发现问题，只写结论到本 handoff 并路由，不自行修复。
- **不得再运行 harness**（本轮只授权一次），不得修改或删除 `Phase0-20261109-092512` 与 `Phase0-20261108-231622`。
- 不启动 App、不读个人 History／日志内容或 Keychain、不联网、不调用 API 或模型。
- 若 `main` 已前进到 `70a635e` 之后（后续仅文档提交除外）、工作区有非本文档改动、或运行目录文件数与证据不符，
  停止并报告，不自行修复。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

## 完成标准

- 逐条对齐上面 10 条断言，给出明确 PASS／FAIL 与对应证据（含自行执行的命令输出）。
- 把复审结论写入本 handoff，提交并推送 `main`。
- PASS 后本阶段只产生"离线 harness 基线已核验"的结论；**真实 API／模型基线仍需负责人单独批准**
  （fixture 哈希、模型、项目／凭据、次数／费用上限、存储与保留），不得由本轮复审代为授权。

下一步：全新只读复审会话在确认 `main` 为 `70a635e` 或其后仅含文档提交（当前为 `7285b97`）、工作区干净时开始独立复审该运行与报告；PASS 则把离线基线阶段标为完成并把真实 API／模型调用的批准请求交负责人决定，FAIL 则写清缺口证据并路由回修复（不重跑，除非负责人另行批准一次新运行）。
