# Task：独立只读复审 Phase 0 字节级比对与列表终止修复

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：实现者已按上一轮 FAIL 修复两项并提交，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；被审代码提交 `88c97ecf627b08a2f70f5b0662d806db8656a20a`（父提交 `1515897`，只更新 handoff）；上轮复审对象 `9795043`。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 未变。
- 复审 PASS 之前不得进入真实 API／模型基线；真实调用仍需负责人单独批准。

## 本次修复（对应上轮两项发现）

1. **字节级比对**（`Tools/Phase0OfflineHarness/RunContextProbe.swift:95-100`）：`samePaths` 不再用 `String` 排序比较，而是把每条路径映射为 UTF-8 字节数组、按 `lexicographicallyPrecedes` 排序后逐字节相等；NFC `é`（`C3 A9`）与 NFD `e` + U+0301（`65 CC 81`）这类仅规范等价的拼写不再匹配。
2. **列表终止**（`RunContextProbe.swift:190-193`、`scripts/run_phase0_offline_harness.sh:65-70`）：非空列表必须以 NUL 结束，否则拒绝——Swift 返回 nil → `gitProbeError` → 运行前停止；wrapper 写 stderr 并 exit 2 → `WORKTREE_CHANGES_JSON=… || fail`。空列表（干净 worktree）仍被接受，两侧一致。
3. **自检**：harness 新增 3 项（`HarnessSelfCheck.swift:255`、`:260`、`:265`），总数 67→**70**；wrapper 新增 2 项（`scripts/run_phase0_offline_harness.sh:144-145`），13→**15**。

## 已核验证据（本会话实际执行）

- **修复前复现**：Swift 侧 `parseStatusEntries(" M file.swift")` 与 `parseStatusEntries(" M a.swift\0 M b.swift")` 均被接受；`samePaths(["é"], ["e\u{301}"])` 为 true，且 `"é" == "e\u{301}"` 为 true 而 UTF-8 字节为 `[195,169]` vs `[101,204,129]`；wrapper 对同样两种输入输出 `["file.swift"]`、`["a.swift","b.swift"]`（exit 0）。
- **修复后**：同一组直连探针返回 `no_trailing_nul_accepted=false`、`last_entry_unterminated_accepted=false`、`same_paths_nfc_nfd=false`、`terminated_accepted=true`、`empty_listing=[]`。
- `swiftc -swift-version 5 -O` 编译 4 个生产源 + `Tools/Phase0OfflineHarness/*.swift`：exit 0，0 行输出。
- harness `--self-check`：**70/70 PASS**、0 FAIL，exit 0，`PHASE0_SELF_CHECK_WROTE_NOTHING=true`。
- wrapper `--self-check`：**15/15 PASS**，exit 0，`WRAPPER_SELF_CHECK_WROTE_NOTHING=true`；`bash -n` 与 `git diff --check` 通过。
- **变异检验**（/tmp 副本，未改仓库）：用 `9795043` 的 `RunContextProbe.swift` 配新自检 → 恰好 3 项失败（上列 3 项）；删掉 NUL 终止守卫 → 仅 `git_status_z_parser_refuses_listing_without_trailing_nul` 失败；wrapper 删掉守卫 → 仅 2 项拒绝用例失败。新用例确实针对这两项修复，不是平凡通过。
- 真实列表仍可用：本仓库 `git status --porcelain=v1 -z --no-renames` 经 wrapper 解析出 4 条修改路径；`--probe-context` 声明值与实测一致 → `PROBE_WORKTREE_CHANGES_MATCH=true`、`PROBE_MATCH=true`、exit 0。
- 未创建运行目录（`/Users/fredcu/InterviewAssist-Evaluation/phase0` 仍只有 `Phase0-20261108-231622`）；未启动 App，未读真实 Profile／历史／Keychain，未联网，未调用 API／模型，未运行完整 harness。

## 明确未验证（复审须注意）

- 完整 harness 未运行：`run_context` 进 `manifest.json`／`report.md` 的最终渲染仍只到编译与构造层面。
- 本机 APFS 在创建文件时把 NFD 名称改写为 NFC（实测 `git status` 输出 `63 61 66 c3 a9`），因此无法用新建文件在真实仓库复现 NFC/NFD 折叠；该项由自检与直连探针覆盖，比较规则本身不依赖可达性。
- 未枚举其它 Git 版本的 porcelain v1 状态码（白名单仍为 ` MADRCUT?!`）。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；问题写进结论，由下一轮实现处理，不得先修后宣布 PASS。
- 重点核对：`samePaths` 是否真正与 `String` 语义无关（空列表、重复项、多字节路径、NFC/NFD）；NUL 终止规则是否会误拒合法列表；两侧对空列表的处理是否一致；新自检是否可能平凡通过（可复跑上述变异检验）；是否越界改了生产代码、fixture 或既有证据。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件与完成标准

- 发现新的未修复问题 → 写 FAIL 并在 handoff 写明下一轮修复范围；不得修改被审文件，不得先修后宣布 PASS。
- PASS → 在 handoff 记录 PASS 与依据，并把下一步限定为“负责人批准后再进入真实 API／模型基线”，不得自行发起真实调用。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：全新独立审阅会话（不复用本实现会话）在干净工作区对 `88c97ecf627b08a2f70f5b0662d806db8656a20a` 做只读复审。
