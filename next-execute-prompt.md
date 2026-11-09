# Phase 1 fixture runner 独立复审：FAIL

## 状态与范围

- 角色：全新会话独立只读代码复审；目标候选 `main@5094966556fcc7854058e08849c7afa355c7d09e`，基线 `825025288326f0491b6291874a4faed7e8a2adcc`。
- 复审开始时 `main@1ab582e529ae17a4382a65c41cc7acb0fbe67790`，工作区干净且与 `origin/main` 一致；候选提交是其祖先。
- 范围：`Tools/Phase1Shadow/` 的只读 fixture runner、命令行解析、自检及 README；未运行 fixture 或评估，未访问 App 数据、凭据、网络或模型。
- `StyleRules.swift`、`StyleEstimator.swift`、`StyleEstimate.swift`、`StyleShadowSelfCheck.swift` 相对基线无差异。

## 复审结论与发现

### 必须修复

1. **未知 JSON 字段会把输入内容写入停止日志** — `Tools/Phase1Shadow/StyleFixtureRun.swift:328-333`、`:125-130`。
   `checkKeys` 把任意未知键放入 `Stop.field`，`Stop.render()` 未转义就打印。比如含空格或换行的 JSON 字段名会泄漏到 stdout，还能伪造额外日志行。停止记录应只输出安全的固定路径或通用未知字段标记；加入含空格、换行及非 ASCII 键名的自检，确认原键不会出现在输出。

2. **重复命令行选项会覆盖数量门** — `Tools/Phase1Shadow/Phase1ShadowMain.swift:96-129`。
   两次 `--expect-units` 会采用最后一个值；例如一单位 fixture 配上 `--expect-units 32 --expect-units 1` 会通过原本不匹配的门。重复 `--run-fixture` 也会悄悄换掉文件路径。解析器应拒绝任一重复选项，并为两种重复情况加自检。

## 已查与未查

- 检查了实现提交完整 diff、相关 estimator/window 调用、CLI、README、自检及预注册稿第 7 节停止规则。
- Handoff 中记录的编译、自检、隔离和变异证据未在本轮重跑；本轮未运行测试或 fixture。
- 现有 29 项 runner 自检未覆盖未知字段名输出和重复命令行选项。

## 完成标准与边界

- 仅修复上述两项，并补齐对应自检；冻结规则与原有 28 个样例保持不变。
- 重新提供编译、原有及新增自检、`git diff --check` 证据；不得创建正式 fixture、运行评估、增加次数、接入 App／Phase 0，或使用网络、API、模型、真实或脱敏材料。
- 实现者不得自审；修改后须由全新独立会话复审。每份最终报告发送前读取 `Australia/Sydney` 实际时间，并以 `完成时间：HH:MM` 作为最后可见行。

下一步：原实现会话在负责人明确授权上述窄范围修复后处理两项发现；修复完成后由全新独立会话复审，运行准备仍等待负责人另行批准。
