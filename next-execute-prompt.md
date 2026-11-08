# Task：修复 Phase 0 run-context 变更路径列表漏校验

## 角色、状态与基线

- 角色：仅实现；状态：独立只读复审 FAIL，等待有限修复。
- 目标分支：`main`。复审代码提交：`d055598038daeb32fd3147200ec2678ac556c42d`；当前文档 tip：`0ddfd790c3f26182630df3665412459543d50974`，其间只有 handoff 文档变化。
- 实现只能在本 handoff 提交推送后开始，并基于当时的 `origin/main`；改完后须由全新独立会话复审。
- 独立复审 PASS 前不得进入真实 API／模型基线；具体调用仍需负责人单独批准。

## 复审结果

- **FAIL，要求新 revision。** `RunContextValidation.matches` 比对 wrapper 哈希、HEAD 和 `worktree_clean`，却未比对已采集的 `declaredWorktreeChanges` 与 `actualWorktreeChanges`（`Tools/Phase0OfflineHarness/RunContextProbe.swift:21-29,51-70`）。例如 dirty worktree 中声明 `clean=no` 但伪造或过期变更路径时，`matches` 仍为 true；`Phase0HarnessMain` 因此继续到 `SecureStore.prepare` 创建运行目录（`Phase0HarnessMain.swift:82-104`），manifest 还会把两份不同列表标为 `declared_matches_actual=true`。
- Wrapper 通过 `awk '{print $NF}'` 拆路径（`scripts/run_phase0_offline_harness.sh:58-65`），含空格的文件名会被截断；当前校验遗漏使此差异也静默通过。
- `unassessable-redacted` 与 `unknown-expected-action` 已分别计数；模拟 `reply` 不会计作动作完成。未发现生产代码、fixture 或既有运行数据越界修改。

## 实现范围

- 让 run-context 比较覆盖声明与实测的变更路径列表；路径表示须能无损保留空格和逗号，并由 wrapper、常规运行与 `--probe-context` 共用。
- 在 `HarnessSelfCheck` 加入：变更列表不符必拒绝；一致列表可通过；含空格／逗号的路径可往返一致。
- 只改 harness、wrapper 和必要文档；不改生产代码、fixture 或运行数据。

## 完成证据

- 用 `swiftc -swift-version 5 -O` 编译规定的 4 个生产源与 harness，无 error／warning。
- `--self-check` 全部通过，并报告未写文件。
- `--probe-context` 的一致声明通过，伪造变更路径失败；确认没有创建运行目录或改动运行数据。
- `bash -n scripts/run_phase0_offline_harness.sh` 通过；记录 `git status --short --branch`。
- 不运行完整 harness，不调用 API／模型，不启动 App，不读 Profile／历史／Keychain。

## 提交、停止与后续

- 完成修复与证据后，在 `main` 提交并推送；推送前确认 live `origin/main` 仍是本地提交的快进祖先。不得强推。
- 若路径编码仍无法无损承载，或执行需扩大到真实数据／API／模型，停止并报告负责人。
- 最终报告最后可见行使用 `完成时间：HH:MM`，发送前即时读取 `Australia/Sydney` 时间。

下一步：本 handoff 提交推送可见后，由新实现会话只修复变更路径列表的无损比对并完成上述证据；完成后交给全新独立审阅会话，不运行真实 API／模型基线。
