# Task：Conversation-First Phase 0 规程独立审阅

## 角色、状态与基线

- 角色：新会话中的独立设计审阅者；状态：Phase 0 回放／评估规程待审。
- 分支：`main`。审阅基线：`84c086693e1c176b65f52c32f91b0d5e3287094b`。审阅前核对 `main`、HEAD、实时 `origin/main` 和干净工作区，查看基线到 HEAD 的实际 diff。
- 方案：`docs/CONVERSATION_FIRST_PHASE0_PLAN.md`；主设计：`docs/CONVERSATION_FIRST_ROADMAP.md`。负责人要求转交实现模型；本轮只编写规程文档，没有改代码、生成回放数据、读取个人运行数据或调用 API／模型。
- 主设计已由独立会话审阅 PASS；这不替代本规程的独立审阅。

## 审阅重点

1. 对照当前 `AppCoordinator`、`Config`、`ReplySuggester`、`DebugLog`、`HistoryLog` 核验输入条件、短句过滤、请求取消、上下文和全文日志描述。
2. 确认回放固定 Profile、phone、最近对话、先前建议、提示／模型参数、过滤与取消状态，且不同比较臂不互相泄漏答案。
3. 确认数据只可来自合成 fixture 或调用前已获批脱敏的 fixture；核验隐私边界、存储权限、保留／删除责任及 API 数据留存仍是开放控制，不可被当作已验证。
4. 确认基线、人工标签、事实与风格指标、延迟／成本记录、样本数与费用上限、停止和回退门槛可执行且未沿用未测旧数字。
5. 确认本规程不授权读取个人 Profile／history、写入真实数据、模型/API 调用或运行时实现；不复活归档系统。

## 边界与下一门

- 只审阅设计文档，不改文件、不运行构建／测试／UI／设备、不访问 Keychain 或个人运行数据。
- PASS 后仅请负责人决定是否授权离线 runner 与合成 fixture 的实现；实际模型/API 调用仍需单独批准，包含数据、模型、凭据、次数／费用、存储和保留条件。
- 若不通过，交回原规划会话做限定修订；不得自行执行任何 Phase 0 数据或模型操作。
- 最终报告用简洁中文，最后可见行必须是 `完成时间：HH:MM`，使用报告前即时读取的 `Australia/Sydney` 时间。

下一步：独立审阅者在方案和此 Handoff 已推送且 `main` 工作区干净后，以新会话审阅；PASS 后由负责人决定是否授权离线 runner 实现。
