# Phase 1 Shadow 本地规则原型：实现完成，待独立复审

## 状态与角色

- 状态：**实现与合成内存自检已完成（执行模型会话）**，等待未参与实现的审核模型在全新会话独立复审。未自行签 PASS。
- 授权来源：负责人 `2026-11-09` “批准”的范围——只做 `Tools/Phase1Shadow/` 离线原型与合成内存自检。
- 起点：`main@7b47a60ee9f69829b512f5a7cd8e8ac4c977dfd5`。启动前已核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净。
- Phase 0 离线基线仍关闭；本实现不读取其输入、目录、次数、保留或调用批准。

## 改动文件（只有新增）

| 文件 | 作用 |
| --- | --- |
| `Tools/Phase1Shadow/StyleEstimate.swift` | 输入／输出类型：`ShadowLine`、`ShadowConditions`、四个标签、线索代码闭集、充分度、终止原因、`ShadowStyleOutcome`（estimate／abstain／rejected）与 `render()`。 |
| `Tools/Phase1Shadow/StyleRules.swift` | 冻结词表与阈值（窗口 8、长度阈值、问句检测、正式标记词表、`ShadowTextScan`）。 |
| `Tools/Phase1Shadow/StyleEstimator.swift` | 纯函数 `StyleEstimator.estimate(window:conditions:)`、`validate`、`ShadowWindow.tail`、逐行特征提取。 |
| `Tools/Phase1Shadow/StyleShadowSelfCheck.swift` | 24 个合成内存样例与 30 项断言。 |
| `Tools/Phase1Shadow/Phase1ShadowMain.swift` | `--self-check` 唯一模式；其他参数打印用法并退出 2。 |
| `Tools/Phase1Shadow/README.md` | 规则表、判定顺序、失败边界、自检构成与“这些数字不代表什么”。 |

另仅更新本 handoff。无生产源码、提示词、fixture、评估运行或数据目录改动。

## 规则定义与限制

- 窗口：`ShadowWindow.tail` 取最后 8 条已提交行，保留顺序与 `You`／`Them` 标记；估计器再独立拒绝 >8 行输入。
- 只有问句式 `Them` 行提供证据；短确认语（如 “Got it.”）被忽略而非当作简短线索。长度单位为“CJK 字符 + 拉丁词”，中文 7–9 单位为空档。
- 判定顺序：无效输入→`rejected`；无 `Them` 行→`insufficient`/`no-interviewer-line`；唯一证据是同行既简短又正式→`ambiguous`/`conflicting-cues`；正式与简短并存→`mixed`；正式标记合计 ≥2→`formal`；简短问句 ≥2→`brief-reviewer-like`；无正式标记且普通问句 ≥3→`neutral`；其余→`insufficient`（按所见线索给 `weak-formal-evidence`／`single-brief-utterance`／`insufficient-plain-evidence`）。
- 输出只含 4 个线索代码、4 个标签、3 个充分度、已定义原因码与 fixture 内不透明行 ID；无自由文本、无引文、无身份判断。`estimate` 结构上不携带充分度字段，弃权结构上不能携带标签，因此弃权无法被读成 `neutral`。
- 无效输入：空窗口／>8 行／空 ID／重复 ID／非不透明 ID（ASCII、字母开头、≤32 字符）／空白文本／语言标签与文本脚本不符，全部 `rejected`，绝不猜成 `neutral`。
- 已写明的失败边界（README）：重复的“简短但礼貌”问句保持 ambiguous；`mixed` 可由两行（各一）判定；窗口内任一正式标记都会挡住 `neutral`；标记为固定子串表，无词形／否定／上下文处理。
- `phone` 标签被校验但不参与任何规则，自检断言其开关不改变输出。

## 已核实证据

命令（无 Xcode 工程；二进制写 `/tmp`，不写仓库、不写任何数据目录）：

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
```

- 编译通过（只链接 Foundation，未编译任何生产源码）。
- 自检结果：`PHASE1_SELF_CHECKS=30/30`、`PHASE1_SELF_SAMPLE_WINDOWS=22`、`PHASE1_SELF_SAMPLE_WINDOW_CASES=2`、`PHASE1_SELF_SAMPLES=24`、`PHASE1_SELF_CHECK=PASS`、`PHASE1_SELF_CHECK_WROTE_NOTHING=true`，退出码 0；无参数时打印用法并退出 2。
- 24 样例：8 估计（`label-formal/brief-reviewer-like/neutral/mixed` × 英／中）、5 弃权、9 无效输入，加 2 个窗口构造（12 行→末 8 行；3 行原样返回）。30 断言 = 22 逐样例 + 2 窗口 + 6 不变量（不塌陷成 neutral、estimate⇔clear、渲染闭集、线索 ID 属于本窗口 `Them` 行、`phone` 不敏感、100 次重复一致）。
- 变异对照（在 `/tmp` 副本上进行，未改仓库）：`briefLinesForEstimate` 2→1、移除 `neutral` 的 `markerTotal == 0` 门、停用 conflicting 规则、移除语言标签校验，各自使对应样例 FAIL——断言非空转。
- 变异对照暴露一处未覆盖路径（`neutral` 的正式标记门），已用**同一冻结样例的替代拼写**补上（`abstain-weak-formal` 追加一个含 3 条普通问句的窗口，期望渲染相同），样例数与断言数不变；此为运行后加强，非放宽。
- `git diff --check` 无空白错误。

## 未做事项（仍关闭）

- 未做评估 cohort 运行；未定义或批准 fixture 集合、单位数 `N`、次数、标签流程、验收口径或存储。
- 未使用真实或脱敏个人材料；未读取 Profile、个人 History、回答卡片或凭据；无网络、API 或模型调用；无持久数据、报告或运行目录。
- 未接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness；未改生产源码、提示词或展示流程。
- 未声明任何风格识别准确率、真实延迟、成本或 Phase 1 放行结论。

## 复审要点（FAIL 即停，不改规则、不放宽指标、不补跑评估）

1. 纯函数边界：估计器与窗口构造是否只依赖入参，无 I/O、无凭据、无 Profile／History／卡片读取。
2. 线索与隐私：输出是否为闭集，是否只带 4 个线索代码与 fixture 内不透明行 ID，有无正文／引文／身份判断泄漏。
3. 弃权语义：`ambiguous`／`insufficient` 是否只出现在 abstain；无效输入是否全部 `rejected` 且不被读成 `neutral`。
4. 规则与 README 是否一致（阈值、判定顺序、失败边界）；标签与原因码命名是否与设计文档用语一致。
5. 证据是否可复现：24 样例／30 断言／输出计数与实际一致，变异对照确实使断言失败，重复运行结果一致。

## 路由

下一步：未参与实现的审核模型在全新会话按上述复审要点独立复审 6 个文件与自检证据并给出 PASS／FAIL；评估运行与任何生产接入继续等待负责人另行批准。
