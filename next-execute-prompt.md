# Task：修复 Phase 0 run-context 路径比对复审发现

## 角色、状态与依据

- 角色：原实现者的实现会话；状态：第三轮独立复审 FAIL，等待修复。
- 分支 `main`；被审代码提交 `2dfa063e486f7c803c95b90f6f4a275e9056cfe0`。本次复审前 HEAD 为 `aca2dd9`，仅更新了 handoff。
- 规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 未变。
- 复审 PASS 前不得进入真实 API／模型基线；真实调用仍需负责人单独批准。

## 复审发现

1. **路径字节会被有损折叠**：`scripts/run_phase0_offline_harness.sh:70` 用 UTF-8 `replace` 解码 Git 路径；`Tools/Phase0OfflineHarness/RunContextProbe.swift:194` 也用替换解码。不同的非法 UTF-8 路径字节会变成同一个 `�`。例如，wrapper 采集路径字节 `0xff` 后，路径在编译期间改为 `0xfe`，两侧可能仍比对为相同路径并通过。应在两侧遇到非法 UTF-8 时失败关闭，或使用无损字节编码；增加该失败情形的自检。
2. **rename/copy 防护漏掉第二状态列和第二路径**：`RunContextProbe.swift:165-167` 只检查状态首字节；` R`／` C` 不会被拒绝，第二个 NUL 字段还会被当作状态前缀并截断。比如 ` R new.swift\0old.swift\0` 会被解析为伪路径，而不是停止。wrapper 的 `scripts/run_phase0_offline_harness.sh:65-70` 也对每个 NUL 字段盲目丢弃前三字节。两侧都应识别并拒绝含 R/C 的任一状态列和双路径记录；自检覆盖 `R `、` R`、`C `、` C`。

## 范围与边界

- 只修复以上路径承载和 rename/copy 拒绝逻辑，并补充针对性自检；允许修改 harness、wrapper 和 README。
- 不改生产代码、fixture、既有运行证据；不创建运行目录，不启动 App，不读真实 Profile／历史／Keychain，不联网，不调用模型/API。
- 不运行完整 harness。修复者可运行编译与 `--self-check`，但不得把这些结果当作独立复审。

## 已核验与待核验

- 已核验：分支为 `main`，复审前工作区干净，HEAD 与 `origin/main` 同为 `aca2dd9`；`2dfa063` 是 `aca2dd9` 的父提交，后者只改了本 handoff。
- 已核验：路径清单比较进入 `RunContextValidation.matches`，JSON 数组保留空格与逗号，乱序比较与重复数量比较由排序后数组相等处理。
- 独立复审结果：**FAIL**，上述两项必须修复并产生新 revision。
- 本次未运行测试或 harness；未改代码、fixture 或运行数据。本 handoff 是唯一工作区改动。

## 完成标准与下一步

- 非 UTF-8 路径不能在 wrapper 或 harness 中被替换字符静默接受；对应自检失败关闭。
- rename/copy 在任一状态列或双路径记录出现时都停止；自检覆盖两种状态列位置和 copy。
- 修复提交后，写入新的只读复审 handoff，明确文件范围、证据和停止条件。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：原实现者在现有实现会话中仅修复以上两项；新 revision 完成后，由全新独立审阅会话开始只读复审。
