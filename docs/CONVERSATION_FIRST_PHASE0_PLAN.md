# Conversation-First Phase 0：回放与评估规程

**状态：规划草案，待新会话独立审阅及负责人批准。** 当前只授权本文，不授权创建数据、实现 runner、读取个人运行数据、访问 Keychain、执行测试或调用 API／模型；不改变实时回答。源码基线：`main@84c086693e1c176b65f52c32f91b0d5e3287094b`。

## 回放输入与冻结条件

使用人工合成 fixture；仅接受负责人事先批准、在本流程外已完成脱敏的其他 fixture。JSONL 每例保存：`case_id/revision`、来源与审批标识、完整 Profile 快照及 SHA-256、`phone`、有序已提交行（稳定 ID／speaker／合成相对时间／text）、先前展示卡片、触发行、请求快照、人工标签、结果状态。人工标签在看输出前冻结：当前问题、题型、风格线索及证据、neutral／formal／brief-reviewer-like／mixed、clear／ambiguous／insufficient、允许事实与故事 ID、明确未做过、未记录字段、禁止推断、answer／SKIP／clarify。这些是表达标签，不是面试官身份事实；先前建议也不是事实来源。

按当前 `AppCoordinator`、`ReplySuggester`、`Config` 冻结：

- 已提交文本去首尾空白，空行不提交；partial 不入请求。触发时取最后 **8 行**（含当前行、短行和 You 行），按 oldest-first；卡片取当前最多 **5 张**、newest-first，同 line ID 首张胜出，仅匹配窗口行的 `.english` 内容插入提示，不加翻译。固定 Profile 全文（含偏好与 Limit），不读取默认 `profile.md`。固定 case 的比较臂不能用各自生成的答案回填先前建议。
- Standard 的 You 行取消在途请求；Them 短行不触发也**不取消旧请求**；Phone 任一 speaker 可触发，提示全标 Phone。当前中文检测为 Han 数量 > 0 且不少于 ASCII 英文词数；中文去空白／标点后至少 **5 字符**，其他按空白至少 **3 词**。记录检测分支、计数和过滤结果；短问漏答仍计入现状问题。
- 合格新行取消旧请求；Stop／clear／Start 取消，Start 清上下文；旧 session 结果不得写入新历史。生命周期案例另存事件顺序、request/session ID、取消原因与响应到达次序，使用无网络替身控制超时、迟到和失败；这类结果不计模型质量或真实延迟。
- 固定完整 system/user 文本及哈希：当前 `Config.replyInstructions` + `\n\n# Fred's profile\n` + Profile，以及当前 `transcriptPrompt`；模型 `gpt-4.1`，Chat Completions endpoint，temperature **0.5**、max_tokens **300**、timeout **8 秒**，非 streaming、ephemeral session、无应用层 retry、未设 seed。保存源码／协议／fixture 哈希、环境与日期、实际返回模型标识（若有）；服务端漂移与随机性仍须披露。

## 脱敏、日志与存储

当前 `ReplySuggester.suggest` 把完整问题和回答写到 `~/Library/Logs/Stealth/stealth.log`；协调器把转录、问答及翻译写入 `~/Library/Application Support/InterviewAssist/history/`。取消结果也可能先写 DebugLog。只替换 HistoryLog 目录不够。

未来 runner 必须与生产入口隔离：不启动 App，不调用 submitText／Start／suggest／prepare，不实例化默认 ProfileStore／AppCoordinator；仅复用无副作用的过滤、拼接和解析逻辑，另行批准的 transport 复现请求。先用无网络证据证明参数等价和写入隔离，不能靠清除真实日志补救。如何实现隔离尚未批准。

人工检查与本地敏感字段检查必须在任何调用或新写入前完成，覆盖 Profile、全部上下文、先前建议、标签和备注；不读取原始历史来做脱敏，不存重识别映射。输出先在内存检查再保存；若需脱敏改写，标记 `output_redacted`，相关长度／风格不可比较，不打印泄漏片段。失败日志只记 case ID／错误类别，无请求体、错误正文、凭据或完整响应包。

拟定唯一数据根目录 `/Users/fredcu/InterviewAssist-Evaluation/phase0/<run-id>/`：仅允许 `manifest.json`、`fixtures/`、`requests/`、`responses/`、`ratings/`、`report.md`，内容均为已批准合成／脱敏材料；目录 0700、文件 0600，拒绝 symlink 越界，仅负责人及授权本地评审访问，不入 Git／聊天／云同步。创建后最晚 30 天或负责人完成决策／取消时删除，以较早者为准；延期另批，删除失败必须披露。**执行前待负责人确认：**该路径访问和备份／同步边界、保留期限、删除责任人；未来 API 项目的服务端保留／删除条件及凭据来源。本地删除不能承诺删除外部副本；这些控制未落实不执行。

## 指标、覆盖与停止条件

先测当前 baseline；无获批 candidate 时不虚构比较臂。覆盖正式／简短／混合／逐轮变化／低置信度、中英文、确认加问题、短追问、行为／假设、相邻经验、明确缺口与未记录、故事追问、phone、窗口淘汰、SKIP／空输出／失败／取消迟到。先冻结清单与标签，独立核对并记录分歧；未来 candidate 按 case 配对、固定相同输入、盲评并记录唯一改动。

记录事实 supported／unsupported／contradicted 及 Profile 引用、故事混合／缺项推断／假设冒充亲历、最后问题回答与覆盖、风格 appropriate／partial／inappropriate／unjudgeable、词／字符／句数及分语言分题型分布。现有 prompt 的长度要求仅作遵循项，不当新门槛。报告分子／分母、失败／过滤／取消／脱敏与缺失；不能用风格收益抵消事实错误。

以单调时钟记录请求开始、响应完成、解析／可展示或丢弃，报告分组原始计数、median／p95（小样本注明不稳定），不称为音频端到端延迟。捕获服务端 token usage、请求数和批准价格版本计算估算费用；当前 OpenAIChat 不暴露 usage，隔离 transport 取数方式待实现审阅。未知费用记 unknown，已发出后取消不等于免费。样本数、重复数、调用／费用上限由负责人在调用前批准；质量／延迟门槛须有基线后再定，不沿用旧数字。

低置信度只按人工标签分层，baseline 沿用中性提示，不声称已有分类器。当前 SKIP／failed 保留旧卡片，不自动追加 fallback 调用；未来风格回退另批。授权缺失、输入／哈希漂移、日志或隐私隔离失败、证据解析／计时失败、超预算即停止受影响方法与后续依赖；发现事实虚构先暂停新增调用、报告后由负责人决定是否继续基线，不顺手改 prompt。

## 下一审批门

新会话独立审阅本方案通过后，负责人批准离线 runner／合成 fixture 实现范围；实现经独立审阅和无网络隔离验证后，**具体 API／模型调用仍须单独批准**（fixture 哈希、模型、项目／凭据、次数／费用上限、存储与保留）。基线完成仅产生报告和门槛建议，不自动进入 Phase 1／2 或现场验收。所有最终报告发送前读取实际 Australia/Sydney 时间，最后可见行严格为 `完成时间：HH:MM`。

下一步：新会话独立审阅者在方案与入口 handoff 提交后审阅；通过后等待负责人批准离线实现，模型执行另设批准门。
