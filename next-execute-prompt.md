# 审核任务：四项小改进的实现（日志、回答长度、Target role 生成、重新生成按钮）

角色与状态：**独立审核**。实现已完成（4 个提交），尚未审核。审核者与原实现者必须是不同会话；不要自证、不要顺手改实现。
基线：`main` @ `d1508f2`（在 `0f7836c` 之后新增 4 个提交）。代码在 `StealthApp/Sources/Stealth/`。

## 全局规则（必须遵守）

- `xcodebuild` 每次都带 `-derivedDataPath <dir>.noindex`，`<dir>` 在任务自己的临时目录内；结束时先打印字面路径再 `rm -rf`。结束前对 `InterviewAssist` 跑 `mdfind 'kMDItemKind == "Application" && kMDItemFSName == "InterviewAssist*"c'`，删除除 `/Applications/InterviewAssist.app` 外的所有构建副本（`pgrep -x Xcode`、`pgrep xcodebuild` 无进程时才可删 `DerivedData/InterviewAssist-*`），报告删除数量和大小。
- 测试命令：`cd StealthApp && xcodegen generate && xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -derivedDataPath <dir>.noindex CODE_SIGNING_ALLOWED=NO test`。
- **不要**读取、修改 `~/Library/Application Support/InterviewAssist/profile.md`。
- 不要 `./run.sh`、不要安装应用、不要提交 `Resources/Info.plist` 的 build 号改动、不要发网络请求。
- 审核结论只写文档（本文件或 `docs/`）；**不要**修改 `Sources/` 或 `Tests/`，发现的问题写进结论交主会话决定。
- 最终报告用中文，最后一行严格为 `完成时间：HH:MM`（先运行 `TZ=Australia/Sydney date '+%H:%M'` 读取，不得估计；读不到写 `完成时间：无法读取`）。本要求原样保留在任何再下发的 handoff 里。

## 待审提交与要求

1. `60ae1cb` fix: stop the debug log growing without bound — 两类周期日志改每 1000 次一行（首条保留），`DROPPED`/错误/状态变化/`TRANSLATE`/`REPLY` 不变；`DebugLog` 首次写入前超 5 MB 则 `stealth.log` → `stealth.log.1`（覆盖旧 `.1`，只留一个），大小检查与改名是传入 URL/阈值的函数并有临时目录单测；`CLAUDE.md` 的 Debug log 一行补了轮转说明。
2. `b72359c` feat: keep open experience answers short — 只在 `Config.replyInstructions` 的 Length 段加"开放式经验题 2–3 句 / 50 词以内"一档；行为题、假设题 STAR 规则、事实规则、Limit 规则、SKIP 均未改；Profile 未改；`ReplySuggesterTests` 新增断言。
3. `ebd620c` feat: fill Target role from a pasted job description — Edit Profile… 底栏 `Target role` 按钮（无密钥禁用）打开 sheet（多行框 + Generate + Cancel，失败一行错误）；`TargetRoleFiller` 用 `OpenAIChat.complete`（`gpt-4.1-mini`、temperature 0、超时 `Config.replyTimeout`），只输出四行，story 只能取自 `### Story N — 标题`；写回为纯函数（只换 `## Target role` 到下一个 `## ` 之间，缺标题则插在 `## Candidate` 前），结果赋给 `ProfileStore.text` 走现有自动保存；单测覆盖替换/缺标题/段末无后续标题/重复两次一致/其他段落不变/提示词/标题提取，chat 闭包注入。
4. `d1508f2` feat: add a regenerate button for the newest answer — `AppCoordinator.regenerateReply()` 取最后一条 `.them`（Phone 模式取最后一行），走与 `updateReply` 同一条路径（取消在途、`isThinking`、同一 history session token、遵守字数下限），不重复提交行、不改 transcript、不产生新 `line` 事件；新卡片 `replies.add` 并入，旧卡片保留；`OverlayView.replyPane` 标题行右侧 `arrow.clockwise` 小图标，`.help("Regenerate")`，生成中/无可重做行禁用；`AppCoordinatorPasteTests` 新增 5 条测试。

## 实现者记录的偏差（请核对是否可接受）

- `AppCoordinatorPasteTests` 原本没有注入式假 suggester（只有 `servicePreparer` 桩），为可观测地产生回答卡片，`AppCoordinator.init` 新增 `suggestProvider: SuggestProvider? = nil`（默认 nil = 真实 `ReplySuggester`）。
- Story 标题取破折号（`—`/`–`/`-`）之后的部分，提示词要求原样复制；`### Stories …` 这类小节标题不算 story。
- 新增 `Config.targetRoleModel = "gpt-4.1-mini"`，超时复用 `Config.replyTimeout`（8 s），未新增超时项。
- `ProfileStore.template` 的 Target role 段补了第四行 `- Stories to lead with:`，使模板与生成结果一致。
- `ProfileEditorView` 改为 `init(coordinator:)`（`store` 由 `coordinator.profile` 提供），`AppDelegate.openProfile()` 随之改一行。
- `## Target role` 段延伸到文件末尾时，保留原文件是否以换行结尾。
- `CLAUDE.md` 的补充句用英文写（该文档本身是英文）。

## 已验证 / 待验证

已验证（实现者）：`xcodebuild test` 114 tests / 0 failures（基线 86）；日志轮转在测试运行中现场发生（28 MB `stealth.log` → `stealth.log.1`，新日志 3 KB）。
待验证（主会话，需要真实模型/安装版）：任务 2 的四个问题 `Tell me about your UAT experience`、`Tell me about a time you handled a conflict`、`What's your background in procurement?`、`What would you do if a supplier missed a delivery?`（用 `say -v Karen …` 或 Paste，看词数是否符合 50/100 词档）；Target role 真实生成一次并确认 profile 其余部分不变；安装版上点一次 Regenerate 确认出现第二张卡片。

## 完成标准与停止条件

完成标准：逐条给出 4 个提交"符合/不符合 + 证据（文件:行或测试名）"，列出所有偏差与遗漏，给出通过或驳回结论，并写明主会话还需要做的人工验证。
停止条件：发现需要新决定、或与要求冲突且无法从代码判断时，停止并报告，不要自行改实现。复审不自行升级模型。

下一路由：审核者在实现者会话结束后，用**新会话**开始上述审核；审核通过后由主会话做人工验证与安装。
