# Task：独立只读复审 Phase 0 路径字节与 rename/copy 修复

## 角色、状态与依据

- 角色：全新独立审阅会话；状态：原实现者已修复第三轮复审的两项发现并提交，等待只读复审。实现与复审必须分开，作者不得自审。
- 分支 `main`；被审代码提交 `97950436d023056870adc1141b66c310f7c858e2`（父提交 `44d86b2`，仅更新 handoff）；上轮复审对象 `2dfa063`。规程 `docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 未变。
- 复审 PASS 之前不得进入真实 API／模型基线；真实调用仍需负责人单独批准。

## 本次修复（对应上轮两项发现）

1. **路径字节不再被有损折叠**：wrapper 的变更列表解析抽成 `worktree_change_paths()`（`scripts/run_phase0_offline_harness.sh:56`），用严格 UTF-8 解码，非法字节写 stderr 并 exit 2；采集点改为 `WORKTREE_CHANGES_JSON="$(… | worktree_change_paths)" || fail …`（`:177`），因此在任何目录或文件创建之前停止。harness 侧 `RunContextProbe.parseStatusEntries` 改按 `Data` 字节解析（`Tools/Phase0OfflineHarness/RunContextProbe.swift:180`），路径用 `String(data:encoding:.utf8)` 严格解码；`git()` 返回 `Data`，`rev-parse` 与 `status` 两处都严格解码（`:113`、`:129`），失败即进 `gitProbeError`，`matches` 为 false。
2. **rename/copy 在任一状态列都被拒**：两侧都拒绝第一、第二状态列中的 `R`/`C`，并要求 `XY<space>` 三字节加至少一个路径字节、状态字节在 porcelain v1 白名单（` MADRCUT?!`，`:212`）内。`R  new\0old\0`、` R new\0old\0`、`C …`、` C …`、缺分隔符、截断项与裸旧路径字段全部停止，不再被解析成伪路径。
3. **自检**：harness `--self-check` 的解析器用例由 1 项替换为 11 项（`HarnessSelfCheck.swift:222-258`），总数 67；wrapper 新增 `--self-check`（13 项 accept/refuse，`scripts/run_phase0_offline_harness.sh:120`），不调用 git、不编译、不进沙箱、不建目录、不写文件。

## 已核验证据（本会话实际执行）

- `swiftc -swift-version 5 -O` 编译 4 个生产源 + `Tools/Phase0OfflineHarness/*.swift`：exit 0，输出 0 行（无 error／warning）。
- harness `--self-check`：**67/67 PASS**、0 FAIL，exit 0，打印 `PHASE0_SELF_CHECK_WROTE_NOTHING=true`。新增用例含 `R `/` R`/`C `/` C`、路径字节 `0xff`／`0xfe`、截断、缺分隔符、未知状态字节，以及必须仍被接受的多字节 UTF-8、空格与逗号。
- wrapper `--self-check`：**13/13 PASS**，exit 0，打印 `WRAPPER_SELF_CHECK_WROTE_NOTHING=true`；`bash -n` 通过。
- 真实 git 字节：临时仓库（`/tmp` 下，含 `dir name with space/file, comma.swift`、`路径/文件.swift`）的 `git status --porcelain=v1 -z --no-renames` 经同一解析函数得到同名字符串数组；同仓库 `git mv` 后不带 `--no-renames` 的字节 `RM renamed.swift\0tracked.swift\0` 被拒（exit 2，两侧路径都未进入列表）。
- wrapper 元数据块（脚本 1–192 行，未改语义）在临时仓库实跑：`worktree_clean=no`，`changes=["new file.swift","scripts/metadata-block.sh"]`；把 git 换成输出 `RM renamed.swift\0tracked.swift\0` 与 ` R new.swift\0old.swift\0` 的桩时打印 `FAIL: could not read the worktree change list losslessly …` 并 exit 1。
- harness `--probe-context`：本仓库 worktree dirty 时 `PROBE_WORKTREE_CHANGES_MATCH=true`、`PROBE_MATCH=true`、exit 0；同一哈希与 HEAD 配伪造列表 `["stale/path.swift"]` → 两者 false、exit 1。
- 未创建运行目录：`/Users/fredcu/InterviewAssist-Evaluation/phase0` 仍只有 `Phase0-20261108-231622`。未启动 App，未读真实 Profile／历史／Keychain，未联网，未调用模型/API，未运行完整 harness。

## 明确未验证（复审须注意）

- 按范围未运行完整 harness：`run_context` 在 `manifest.json`／`report.md` 中的最终渲染仍只在编译与构造层面验证，下一次获批运行才是首次端到端执行。
- 本机 APFS 拒绝非 UTF-8 文件名（`OSError: Illegal byte sequence`），真实 `git status` 无法在本机产生非法 UTF-8 路径字节；该失败分支只由构造字节的自检与桩 git 覆盖，现网可达性未验证。
- 状态字节白名单（` MADRCUT?!`）按 porcelain v1 文档取值；若 Git 将来新增状态码会被误拒（fail closed），本会话未枚举其它 Git 版本。

## 复审要求（只读）

- 不修改代码、fixture 或运行数据；问题写进结论，由下一轮实现处理，不得先修后宣布 PASS。
- 重点核对：两侧是否都真正按字节处理、任何非法 UTF-8 是否都失败关闭；`R`/`C` 是否在任一列都被拒、双路径记录是否不再被解析成伪路径；白名单是否会漏掉真实 porcelain v1 状态码；wrapper 与 harness 的自检是否可能平凡通过；是否越界改了生产代码、fixture 或既有证据。
- 输出：PASS 或 FAIL，附逐条发现（`文件:行`）与是否要求新 revision。

## 停止条件与完成标准

- 发现新的未修复问题 → 写 FAIL 并在 handoff 写明下一轮修复范围；不得修改被审文件，不得先修后宣布 PASS。
- PASS → 在 handoff 记录 PASS 与依据，并把下一步限定为“负责人批准后再进入真实 API／模型基线”，不得自行发起真实调用。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：全新独立审阅会话（不复用本实现会话）在干净工作区对 `97950436d023056870adc1141b66c310f7c858e2` 做只读复审。
