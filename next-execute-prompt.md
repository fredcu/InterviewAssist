# Task：Phase 0 全量离线基线 —— 用已复审代码跑一次，再交独立复审

## 角色、状态与依据

- Round 7（`2001c21` 的 UTF-8 自检修复）**独立复审 PASS**，该修复任务关闭。本 handoff 是它的后继任务。
- 角色：实现／运行会话（全新会话，执行一次完整离线运行）；完成后由**另一全新独立会话**只读复审，作者不得自审。
- 基线：`main` = `2c5b797e2a6f65b5e5592ed719fa50f56de3ba94`（= `origin/main`），工作区干净。
  已复审的 harness 代码即该提交；wrapper 与 `Tools/Phase0OfflineHarness/` 自 `88c97ec`／`9795043` 后未变。

## Round 7 复审结论（PASS，逐条对齐）

复审对象 `2001c21`（`fix(phase0): NUL-terminate the non-UTF-8 status self-check inputs`）。全程只读；
变异验证只在 `/tmp` 副本内进行。

1. **PASS —— 三道门里只有严格解码能拒绝。** 临时探针（`/tmp/phase0-gate-test`，直接调用仓库的
   `parseStatusEntries`）在严格解码构建下，三条已加 NUL 的无效 UTF-8 列表全部返回 `nil`；
   把同一批字节中的无效字节换成 `a` 后**全部成功解析**（`a.sw`／`a.sw`／`aa.sw`），证明 193 行尾 NUL 门
   （首条语句）与 196–202 行的 `XY<space>`＋状态字节＋非空路径门都放行，唯一拒绝者就是 204 行的
   `String(data:encoding:.utf8)`。
2. **PASS —— 自检有真实区分力。** `/tmp` 副本把 204 行改为 `String(decoding:pathBytes, as: UTF8.self)` 后：
   `69 PASS / 1 FAIL`，唯一失败项是 `git_status_z_parser_refuses_non_utf8_path`，退出码 1，
   `PHASE0_SELF_CHECK=FAIL`。同一构建下修复**前**的自检仍 `70 PASS / 0 FAIL` —— Round 6 报告的假阳性
   被复现并已关闭。
3. **PASS —— 注释与行为一致（实测，非只读注释）。** 去掉尾 NUL 后两条构建都仍返回 `nil`（193 行截断门）；
   已加 NUL 时严格版 `nil`、有损版解析出 `"�.sw"`／`"a�.sw"` —— `0xFF` 与 `0xFE` 都折叠为 U+FFFD，
   与注释所述"有损解码会静默通过"一致。截断门的覆盖没有丢失：它仍由
   `git_status_z_parser_refuses_truncated_entry` 与 wrapper 侧 `refuses_listing_without_trailing_nul`
   ／`refuses_last_entry_without_trailing_nul` 分别覆盖。
4. **PASS —— 范围未扩散。** `2001c21` 只改 `Tools/Phase0OfflineHarness/HarnessSelfCheck.swift`（+9/−4）；
   自检键集合改前改后均为 70 个且完全相同（只换输入字节，未增删检查项）；`2001c21^..HEAD` 内
   `RunContextProbe.swift`、wrapper、`fixtures/`、harness `README.md` 均无差异；工作区干净
   （`--untracked-files=all` 无输出）。

其他复核证据：用仓库源构建的 `--self-check` `70 PASS / 0 FAIL`（`PHASE0_SELF_CHECK=PASS`）；
wrapper `--self-check` `15 PASS / 0 FAIL`；`bash -n` 退出 0；`git diff --check` 无输出；
两者均报 `..._WROTE_NOTHING=true`。复审未创建或修改任何运行目录，未读个人数据或 Keychain，
未联网、未调用 API 或模型，未启动 App。

## 本任务的已批准范围

- 用现有 wrapper 执行**恰好一次**完整离线运行：`bash scripts/run_phase0_offline_harness.sh`
  （run id 用脚本生成的 Australia/Sydney 时间戳）。范围仍是负责人已批准的 5 个质量案例 +
  2 个生命周期案例、每例 1 次、固定**模拟**响应。
- 运行目录只落在 `/Users/fredcu/InterviewAssist-Evaluation/phase0/<新 run-id>/`，目录 0700／文件 0600。
- 运行前确认工作区干净并记下当时的 `HEAD`：harness 会自行重算 wrapper 哈希、`git rev-parse HEAD` 与
  `git status --porcelain=v1 -z --no-renames`，任一不符即停止且不建目录。

## 排除项与停止条件

- **不得修改或删除既有运行目录 `Phase0-20261108-231622`**（25 个文件，mtime 均停在 11-08 23:16）；
  它是旧代码的对照证据，只能在新报告里引用，不得覆盖或清理。
- 不执行真实 API／模型基线；不联网、不读 Keychain、不启动 App、不读个人 History／日志内容。
  具体 API／模型调用仍须负责人单独批准（`docs/CONVERSATION_FIRST_PHASE0_PLAN.md` 的下一审批门）。
- 若运行前工作区不干净、run-context 校验失败、出现写入运行目录之外的证据、或隐私扫描命中触发停止，
  则停止并把结果与类别写入本 handoff，不做手工补救、不手改 `report.md`。
- 若负责人对**新一轮**运行的数据根访问／备份同步边界／保留期限／删除责任人尚未在记录中确认，
  先向负责人确认再运行，不要假定沿用旧批准。
- 不新增 fixture、不改重复次数、不改审批范围、不改生产回答代码。

## 完成标准与证据

- 一次成功运行，并给出：新 run-id、运行时刻 `HEAD` 与 wrapper SHA-256、wrapper 打印的权限／白名单／
  app 日志检查结论、`report.md` 的
  `N = filtered + not-run + missing + cancelled + failed + redacted + skip + reply` 对账结果、
  5 质量 + 2 生命周期的分布，以及"运行目录之外无写入"的证据。
- 与 `Phase0-20261108-231622` 对照说明本轮修复是否改变了上下文装配／过滤／终态分布（只说明差异，
  不以前一轮数字替代本轮结论）。
- 结论、证据与未决项写入本 handoff，提交并推送 `main`；随后交全新独立会话只读复审新运行及其报告。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

## 本次执行状态（2026-11-09）

- 前置条件已满足：负责人在 `2026-11-09 09:24 AEDT` 逐项确认数据根访问范围／同步备份边界／保留期限／删除责任人，确认记录写在
  `docs/CONVERSATION_FIRST_PHASE0_PLAN.md`「负责人确认记录（2026-11-09 09:24 AEDT）」。
  未来 API 项目的服务端保留／删除条件与凭据来源仍未确认（不影响本轮无网络离线运行）。
- 基线：`main` = `origin/main` = `0d42fc0`（相对 `2c5b797` 只有 2 个文档提交），工作区干净；
  wrapper 与 `Tools/Phase0OfflineHarness/` 仍是 Round 7 复审通过的那份代码。
- 本会话按只读核查 + 一次含写入的运行执行：确认记录提交推送后，用 wrapper 跑**恰好一次**完整离线运行。

下一步：本运行会话在确认记录已推送且工作区干净后执行那一次完整离线运行，并把结果、证据与对账写入本 handoff；运行完成后由**另一全新独立会话**只读复审该运行的报告与证据链，真实 API／模型基线仍等待负责人单独批准。
