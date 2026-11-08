# Phase 0 离线基线：Round 8 独立复审结果

## 角色、状态与依据

- 角色：只读独立复审；状态：**PASS**。复审会话与运行会话分离，未重跑完整 harness。
- 运行：`Phase0-20261109-092512`，产物位于 `/Users/fredcu/InterviewAssist-Evaluation/phase0/Phase0-20261109-092512/`。
- 运行基线：`main@70a635ea499220ec5f5637d3f6552c01017c105a`；复审起始 `main@c82cd3d4fa11e2d40c8519ed2ef01606651fbad6` 相对运行基线只有文档改动，工作区干净。
- 负责人于 `2026-11-09 09:24 AEDT` 确认本轮数据根控制；记录在 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md`。真实 API／模型项目的服务端保留条件与凭据来源仍未确认。

## 十项复审结果

1. **PASS — 运行身份。** manifest 的 HEAD、工作区状态和 wrapper SHA 与报告一致；当前 wrapper SHA-256 为 `d3c04ba3c9e89151748bded03126879b551c834a315090e325a375bbb9c33477`。运行使用的四个生产源码哈希与当前文件一致；`2001c21..70a635e` 范围内没有 wrapper、harness 或这些生产源码改动。运行后仅有 `next-execute-prompt.md` 文档改动。
2. **PASS — 终态对账。** 5 个质量单位各有唯一 `(case_id, attempt_id=1)`；`N=5=filtered 2 + reply 3`，其他终态为 0；`R=3`，只含 reply。Q3/Q4 未发请求。它们没有待处理请求，因此“短行不取消在途请求”由生产代码顺序核对（短行门先于取消），本轮 fixture 未直接覆盖该竞态。
3. **PASS — 请求上下文。** Q1/Q2/Q5 的窗口、触发行和哈希与请求文件相符；Q1 的 C1 英文建议只出现一次，未加入译文。窗口与卡片上限为 8/5；本轮输入未达到上限，且报告已披露边界未覆盖。
4. **PASS — 过滤。** Q3/Q4 均为 `non_chinese`、2 个 ASCII 词、`isLongEnough=false`，无请求且保留旧卡片；当前实现阈值与计划一致（中文 5 字符、其他 3 词）。
5. **PASS — 动作判定。** 三个模拟 reply 均为 `unassessable-without-adjudication`；verified-satisfied 与 verified-missed 各 `1/5`。reply 存在性 `3/5` 仅作描述。
6. **PASS — 生命周期。** L1/L2 共 `12/12` 条断言成立；L1 先锁定 cancelled，再记录迟到响应，响应内容未落盘。L2 错误体未落盘，无 usage 或应用层 retry。
7. **PASS — 隔离和权限。** 独立 `find/stat` 得到 25 文件、5 目录、无 symlink、白名单一致，目录 `0700`、文件 `0600`。`stealth.log` 大小／mtime／inode 与 §11 前后记录相同，History 文件数为 27；未读其内容。写入代码将持久文件限制在运行目录；临时构建目录已清除。
8. **PASS — 旧运行对照。** 旧运行仍有 25 个文件；其最新文件 mtime 早于本轮报告。§5–§9 的差异只有隐私检查措辞和 §7 动作判定修正；上下文、哈希、过滤、终态与生命周期断言相同。
9. **PASS — 自检披露。** 临时构建的 `--self-check` 输出 70 项；名称、顺序和值与 report §10.2 和 manifest 一致，全部通过，`WROTE_NOTHING=true`。
10. **PASS — 范围。** `phase0/` 仅有本轮与旧轮两个运行目录；七个 fixture 与仓库文件逐字节相同；六个请求文件均 `sent=false`，三个响应均标为 simulated。没有 API／模型调用或第三次运行。

## 限制与未决项

- 本结果只核验离线 harness、模拟 fixture 和报告；不证明生产 App、真实模型质量、事实准确性、延迟或费用。
- 本轮未覆盖超过 8 行／5 张卡片的裁剪、Phone、中文分支及在途请求与短行过滤的交错；报告已披露这些限制。
- 复审未启动 App、未读个人 History／日志内容或 Keychain、未访问 API／模型。首轮状态核查按项目规则只读了一次远端 HEAD SHA；其余证据均来自本机运行文件与仓库。
- 真实 API／模型基线仍未获批；不得把本次 PASS 当作调用授权。

## 执行侧准备（真实 API／模型基线：**未获批，未执行**）

以下由执行会话按 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md`「下一审批门」与「回放输入与冻结条件」整理，供负责人逐项在记录中签字；签字并交另一全新独立会话复审之前，不得发出任何真实请求，本节不构成任何授权。

- ① fixture 哈希：七个 fixture（5 质量 + 2 生命周期）的 sha256 与标签冻结时间，须与运行 `Phase0-20261109-092512` 报告 §3.1 一致。
- ② 模型与协议：`gpt-4.1`、Chat Completions、temperature 0.5、max_tokens 300、timeout 8s、非 streaming、无应用层 retry、未设 seed。
- ③ 项目与凭据来源：OpenAI project id 与 API key 的存放方式（例如 Keychain 条目或环境变量），禁止写入 Git、报告、日志或聊天。
- ④ 次数与费用上限：质量案例最多 5 次真实请求（每例 1 次），生命周期沿用无网络替身；当前 `OpenAIChat` 不暴露 usage，费用按批准价目估算或记 unknown。
- ⑤ 存储与保留：请求／响应快照只写入运行目录（0700／0600、30 天或负责人决策完成时删除），以及是否允许保存请求体全文。
- ⑥ 需另行批准：真实调用下不再有沙箱 `(deny network*)` 保护，须先确定隔离与停止条件（凭据只从批准来源读取、失败即停、任何隐私扫描命中即停、不得清除生产日志补救)。

## 下一步

下一步：负责人若要进入真实 API／模型基线，先明确批准 fixture 哈希、模型、项目与凭据来源、调用次数／费用上限及存储／保留条件；全部获批后再由全新执行会话准备任务，并由另一全新独立会话复审，若不批准则离线基线阶段到此完成。

所有最终工作报告的最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。
