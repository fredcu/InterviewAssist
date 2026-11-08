# Task：Paste key refresh 与 pending-send 独立审核后的负责人手工检查

## 角色、状态与依据

- 角色：产品负责人；状态：待执行本地 macOS app 手工检查。
- 分支：`main`。被审核实现：`77a134d035cfce4740cfef04fe22608227b8b190`；审核时 HEAD：`921af639a5799500402c1bf4d7b3e8b3d66fb474`。实现提交是审核 HEAD 的祖先，且之后仅有 handoff/policy 文档更新。
- 独立审核结论：PASS。`xcodegen generate` 成功；`AppCoordinatorPasteTests` 8 项通过；全量 XCTest 86 项通过；指定 `git diff --check` 通过。
- 尚未完成：以下本地 UI 检查。审核会话未操作 app、模拟器或设备，也未修改实现。

## 范围与检查

只在 macOS app 内检查 Paste 行为；不操作模拟器或物理设备。开始前确认 `main`、工作区干净，并确认当前代码仍包含上面的实现提交；若有后续相关实现变更，停止并重新审核。

1. **发送期间防重复：**在 Paste 输入问题后点 Send，准备仍在进行时按两次 ⌘Return。确认只出现一条 Them 记录，并且当前 history 文件只有一个对应 `line` 事件。
2. **保留下一题：**发送仍在进行时，把编辑框内容改成另一题。第一轮完成后确认新内容仍在框内、tab 仍为 Paste；再发送它，确认 history 中出现第二个 `line` 事件。
3. **准备期间换 key：**启动 Paste 发送，在 Send 仍禁用时于 Settings 保存另一个有效 key。当前发送可以用旧 key 完成；随后不按 Start 再 Paste 一题，确认触发新一轮 `TRANSLATE warm-up cloud` 并使用新 key。

## 完成与停止条件

- 为每项记录可核对的 UI/history/log 证据；不要记录或暴露 key 值。不得把 XCTest 结果当作 UI 验收证据。
- 任一项失败时停止后续验收，记录观察到的行为，并交回原实现会话做限定整改；通过时记录负责人接受结果，再由负责人决定后续任务。
- 最终报告须简洁中文。最后可见行必须是 `完成时间：HH:MM`，使用报告前即时读取的 `Australia/Sydney` 系统时间。

下一步：产品负责人确认此 handoff 已推送且当前 `main` 仍包含指定实现提交后，使用新会话执行三项本地 UI 检查；全部通过后记录接受结果并决定后续任务。
