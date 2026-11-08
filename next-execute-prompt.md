# Task：独立只读复审 Phase 0 离线回放 runner

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：实现已提交并完成一次本地自检，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；实现提交 `09264f64901bddb0555f6ce9cbc2ea28c81dcf72`（父提交 `97caa10`）；规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 已独立复审 PASS 且负责人已批准本轮范围。
- **复审 PASS 之前不得进入真实 API／模型基线**；具体调用仍需负责人单独批准。

## 实现范围（仅本提交）

- `Tools/Phase0OfflineHarness/`：离线 runner（Swift，`swiftc` 直接编译，不依赖 Xcode 工程）、7 个合成 fixture、README。
  - 复用生产逻辑：`Config`、`ReplySuggester`（`isLongEnough`／`isChinese`／`transcriptPrompt`／`parse`）、`TranscriptStore.commit`、`ReplyStore.add`，均原文件编译。
  - `OpenAIChat`、`DebugLog`、`KeychainStore` 只以 `fatalError` 替身存在；`AppCoordinator.updateReply` 与 `ReplySuggester.suggest` 的编排在 `CaseRun.swift` 逐条镜像并标注生产行号。
- `scripts/run_phase0_offline_harness.sh`：编译 → `sandbox-exec`（`deny network*`，并拒绝读写仓库、App 日志、App 数据、Keychains）→ 校验权限／白名单／symlink／日志与历史未变 → 把核对结果追加进报告。构建产物落在 `mktemp` 目录并于退出时清理，运行数据不删除。
- 未改动任何生产源码、提示词或实时回答路径。

## 已核验证据（负责人本地，一次性运行）

- 运行目录：`/Users/fredcu/InterviewAssist-Evaluation/phase0/Phase0-20261108-231622/`（不在 Git、不在本仓库）。目录 0700、文件 0600、无 symlink、仅白名单 6 项。
- `N=5`，`5 = filtered 2 + not-run 0 + missing 0 + cancelled 0 + failed 0 + redacted 0 + skip 0 + reply 3`，对账一致；`R=3`；`F=C=S=0` 且 `fact/style_unjudgeable = 3/R`；动作完成率 4/5；短句过滤漏答 1/1（漏答数/N = 1/5）。
- 生命周期 `L=2`，断言 12/12（取消后迟到响应的附加事件；不可解析与 HTTP 500 两类失败、无重试、无卡片变更）。
- 无网络：harness 源码网络调用 0 处；编译集合中唯一 `URLSession` 是 `ReplySuggester.swift:16` 的 stored property，且从不实例化 `ReplySuggester`；运行在 `(deny network*)` 下完成。
- 隔离：`stealth.log` 与 `history/` 文件数在运行前后未变（当时生产 App 正在运行，沙箱已拒绝对该路径的写入，报告如实标注）。
- 报告自身已披露：固定模拟响应 + 同一次会话编写标签 ⇒ 动作匹配是构造性结果；无评审、无真实延迟、无费用数据。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；发现问题写进复审结论，由下一轮实现处理，不得先修后宣布 PASS。
- 逐项核对：与规程的范围／排除项是否一致；终态互斥、分母与对账公式；是否在任何地方把模拟响应当作模型质量证据；隐私检查与写入隔离是否可核验；fixture 是否确为合成且标签先于输出冻结；脚本的检查是否可能被平凡通过或自证；`manifest.json`／`report.md` 字段是否覆盖规程要求的报告项；报告声明的覆盖范围是否夸大（第 2.1 节已列未覆盖分支）。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件

- 不联网、不调用模型／API、不读真实 Profile／历史／Keychain、不启动生产 App、不改生产代码、不新增 fixture 或重复次数、不删除批准目录外的数据。
- 若发现范围越界、隐私或隔离证据不成立、或报告字段与规程不符，直接判 FAIL 并停止，不尝试就地修补。

## 完成标准与下一步

- 复审 PASS 后，才由负责人另行批准具体 API／模型调用（fixture 哈希、模型、项目／凭据、次数／费用上限、存储与保留）；基线完成仅产生报告与门槛建议，不自动进入 Phase 1／2 或现场验收。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：由全新独立审阅会话在本提交可见后只读复审 `Tools/Phase0OfflineHarness/`、`scripts/run_phase0_offline_harness.sh` 与一次运行的 `report.md`／`manifest.json`；复审 PASS 前不得进入真实 API／模型基线，真实调用仍须负责人单独批准。
