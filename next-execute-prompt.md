# Task：修复 Phase 0 路径字节复审问题

## 角色、状态与依据

- 角色：实现；状态：独立只读复审 FAIL，等待最小修复。不得由作者自审。
- 目标分支 `main`；被审代码提交 `97950436d023056870adc1141b66c310f7c858e2`；复审前入口 `main` 为 `af6aaffc68371c94f1283b99634bbb96dd8bc144`，工作区干净，远端与本地一致。
- 真实 API／模型基线仍需负责人单独批准。

## 独立复审结果：FAIL

1. **Swift 字符串比较会折叠不同路径字节**：`RunContextProbe.parseStatusEntries` 在 `RunContextProbe.swift:191` 严格解码 UTF-8，但 `RunContextValidation.samePaths` 在 `RunContextProbe.swift:89-90` 用 `String` 排序、比较。Swift 将 NFC `é` 与 NFD `e\u{301}` 判为相等，尽管 UTF-8 字节分别为 `[195, 169]` 和 `[101, 204, 129]`。两次 Git 采集间路径若发生这种变化，列表仍会匹配，违背字节级核对目标。改为按 UTF-8 字节比较，并加回归用例。
2. **两侧都接受未以 NUL 结束的列表**：wrapper 的 `worktree_change_paths()`（`scripts/run_phase0_offline_harness.sh:65-84`）和 Swift 的 `parseStatusEntries`（`RunContextProbe.swift:182-194`）都会把 `b" M file.swift"` 当成完整记录；Python `split` 和 Swift `Data.split` 不要求末尾分隔符。被截断的状态输出因此可被当作完整路径列表。非空列表必须以 NUL 结束，且两侧自检都要覆盖此输入。

以上两项均要求新 revision。复审未修改源码、fixture 或运行数据。

## 修复范围与排除项

- 只修上述字节精确比较和记录终止检查；更新 `RunContextProbe.swift`、wrapper 与对应 self-check/README（仅在需要时）。
- 定向覆盖：NFC/NFD 字节不同的路径不得匹配；缺末尾 NUL 的 Swift 与 wrapper 列表均拒绝；现有有效 UTF-8、空列表、空格、逗号、rename/copy 与非法 UTF-8 用例继续通过。
- 只运行编译与定向自检；不运行完整 harness，不启动 App，不读真实 Profile／历史／Keychain，不联网，不调用 API／模型，不创建 Phase 0 运行目录。
- 修复后交给全新独立审阅会话；实现者不得自审。

## 本次审核证据与停止条件

- `bash scripts/run_phase0_offline_harness.sh --self-check`：13/13 PASS；`bash -n scripts/run_phase0_offline_harness.sh` 与目标提交 `git diff --check` 通过。
- Swift 现场核对确认 NFC/NFD 字符串相等但 UTF-8 字节不同；现有自检未覆盖此项或缺失末尾 NUL。
- 未运行完整 harness；未触碰运行数据或真实 API／模型。
- 实现完成后更新本 handoff、提交并推送 `main`；推送前确认远端仍是本地提交的祖先。最终报告最后可见行使用实际 Sydney 时间，格式为 `完成时间：HH:MM`。

下一步：全新实现会话在当前 `main` 上仅修复以上两项并通过定向自检后，再交另一全新独立会话只读复审。
