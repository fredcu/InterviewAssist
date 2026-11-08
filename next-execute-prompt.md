# Task：修复 Phase 0 UTF-8 自检的假阳性

## 角色、状态与依据

- 角色：实现／修复；Round 6 独立复审结论：FAIL。当前主线为 `e416598c466da07bc8ee600540cc30d6294a1e2b`，只比被审代码 `88c97ecf627b08a2f70f5b0662d806db8656a20a` 多本 handoff 文档更新；工作区干净，复审时 live `origin/main` 与 `e416598` 一致。
- 下一会话从最新已推送的 `main` 开始；改动范围限于 `Tools/Phase0OfflineHarness/HarnessSelfCheck.swift` 的无效 UTF-8 自检。

## 复审发现

- `HarnessSelfCheck.swift:271-277` 的三组无效 UTF-8 `Data` 都缺少结尾 NUL。`RunContextProbe.parseStatusEntries` 先在 `RunContextProbe.swift:193` 因缺少 NUL 拒绝输入，因此自检没有覆盖其后的严格 UTF-8 解码。
- 证据：当前自检通过；在临时副本把严格 `String(data:encoding:)` 改成有损 `String(decoding:as:)` 后，自检仍通过。仅在临时副本给三组无效 UTF-8 输入加上末尾 `0x00` 后，严格解码版本通过，有损解码变异恰好使 `git_status_z_parser_refuses_non_utf8_path` 失败。
- 这是假阳性测试缺口，不是生产解析器缺陷。不要改生产解析器、fixture 或运行数据。

## 修复范围与验收

- 只给三组无效 UTF-8 Git 状态记录补上终止字节 `0x00`，让每个输入都符合其余解析条件，确保失败来自严格 UTF-8 解码。
- 编译离线 harness 并运行 `--self-check`，全部 70 项通过；在 `/tmp` 副本把严格解码变成有损解码，该项自检必须失败。
- 运行 wrapper `--self-check`，15 项通过；运行 `bash -n scripts/run_phase0_offline_harness.sh` 和 `git diff --check`。
- 不运行完整 harness，不启动 App，不读个人数据／Keychain，不访问网络，不调用 API 或模型，不创建或修改运行目录。
- 修复后提交并推送 `main`；随后由全新独立审阅会话只读复审修复提交，作者不得自审。

## 停止条件

- 若分支、提交或工作区不符合上述前提，或发现需要修改约定范围外代码，停止并报告，不自行扩展范围。
- 所有最终报告最后可见行必须为 `完成时间：HH:MM`；发送前即时读取 `Australia/Sydney` 时间。

下一步：全新实现会话从最新已推送的 `main` 开始，仅修复上述自检并完成验收；修复提交推送后交全新独立审阅会话。
