# Phase 1 Shadow README 预期尾部已修正，待独立复审

## 状态与角色

- 状态：**跟进复审唯一 FAIL（README “Run it / Expected tail” 旧计数）已修复；等待未参与修复/实现的会话独立复审。** 本会话是执行模型，不自签 PASS。
- 复审基线：`main@02c9adb903682ee5c67d6b9d08472f6db2f560d0`（复审 FAIL 记录）；被修提交 `10246451c76180d396edbccd50ab659a0131ad72`。启动前已核对 `main`＝HEAD＝live remote `refs/heads/main`，工作区干净。
- 范围不变：只用合成内存输入；不接 App／Phase 0、不读个人数据、不做 cohort、不持久化运行数据、无网络／API／模型调用。

## 修改内容（严格按标准 1–2）

只改 `Tools/Phase1Shadow/README.md` 的 “Run it / Expected tail” 代码块，依据实测输出替换三行计数：

| 行 | 旧 | 新 |
| --- | --- | --- |
| `PHASE1_SELF_CHECKS` | `30/30` | `34/34` |
| `PHASE1_SELF_SAMPLE_WINDOWS` | `22` | `26` |
| `PHASE1_SELF_SAMPLES` | `24` | `28` |

未改源码、冻结规则、阈值、自检样例或其他文档段落；`SAMPLE_WINDOW_CASES=2`、`SELF_CHECK=PASS`、`WROTE_NOTHING=true` 三行原文保留。改动共 3 行（`git diff --stat`：1 file changed, 3 insertions(+), 3 deletions(-)）。

## 已核实证据

命令（与 README 中的两条命令逐字相同）：

```bash
swiftc -swift-version 5 -O -o /tmp/phase1-shadow Tools/Phase1Shadow/*.swift
/tmp/phase1-shadow --self-check
```

- 编译通过（只链接 Foundation，未编译任何生产源码）；`--self-check` 退出码 0。
- 实际尾部：`PHASE1_SELF_CHECKS=34/34`、`PHASE1_SELF_SAMPLE_WINDOWS=26`、`PHASE1_SELF_SAMPLE_WINDOW_CASES=2`、`PHASE1_SELF_SAMPLES=28`、`PHASE1_SELF_CHECK=PASS`、`PHASE1_SELF_CHECK_WROTE_NOTHING=true`。
- 逐字核对：把 README 的 ```text 代码块抽出与实际 `tail -6` 输出 `diff`，**无差异**（`EXACT MATCH`）。
- README 其余计数一致：`28 synthetic samples … 26 estimator windows (10 estimates, 7 abstentions, 9 invalid inputs) … 34 assertions`、`per-sample | 26`；全文中仅剩下的一处两位数出现在 `33-character id` 的 ID 长度说明，与自检计数无关。
- `git diff --check` 通过。

## 未做事项（仍关闭）

- 未改 `StyleEstimate.swift`、`StyleEstimator.swift`、`StyleRules.swift`、`StyleShadowSelfCheck.swift`（本提交只有 README 与本 handoff）。
- 未做评估 cohort；未定义或批准 fixture 集合、单位数 `N`、次数、标签流程、验收口径或存储。
- 未使用真实或脱敏个人材料；未读 Profile／History／回答卡片／凭据；无网络／API／模型调用；无持久数据或运行目录。
- 未接入 App、`AppCoordinator`、`ReplySuggester.suggest` 或 Phase 0 harness。
- 未声明风格识别准确率、真实延迟、成本或 Phase 1 放行结论。

## 复审要点（FAIL 即停，不改源码、不放宽指标、不补跑评估）

1. README 的 “Expected tail” 是否与实际 `--self-check` 输出逐字一致（`34/34`、`26`、`2`、`28`、`PASS`、`WROTE_NOTHING=true`）。
2. 本提交是否只改 README 的该代码块（外加 handoff）；源码、自检样例、阈值是否零改动。
3. README 其他计数（28 样例／26 窗口 = 10＋7＋9／34 断言／per-sample 26）是否与输出和自检常量一致。
4. 证据可复现：按 README 命令重跑是否得到相同尾部、退出码 0；`git diff --check` 是否通过。

下一步：由未参与本次修复与实现的审核模型在全新会话复审该文档修正与上述证据并给出 PASS／FAIL；评估运行、真实数据与任何生产接入继续等待负责人另行批准。
