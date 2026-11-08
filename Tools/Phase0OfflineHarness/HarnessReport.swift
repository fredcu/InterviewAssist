import Foundation

/// Renders `report.md`. Chinese text (the owner reads the plan documents in Chinese), English field
/// names so every number maps back to `manifest.json`.
struct ReportBuilder {
    let identity: RunIdentity
    let store: SecureStore
    let startedAt: Date
    let finishedAt: Date
    let results: [CaseResult]
    let metrics: Metrics
    let pinnedChecks: [String: Bool]
    let selfChecks: [String: Bool]

    private var quality: [CaseResult] { results.filter(\.isQuality) }
    private var lifecycle: [CaseResult] { results.filter { !$0.isQuality } }

    func markdown() -> String {
        var out: [String] = []
        out.append("# Phase 0 离线回放报告（模拟 transport，无网络）")
        out.append("")
        out.append("**状态：**负责人批准的离线 harness 一次性自检。5 个质量案例（N=5）+ 2 个生命周期案例（L=2），每例 1 次，全部使用固定模拟响应。**本报告不能用于任何模型质量、风格效果、API 延迟或费用结论。**")
        out.append("")
        out += identitySection()
        out += scopeSection()
        out += frozenSection()
        out += isolationSection()
        out += terminalStateSection()
        out += contextSection()
        out += actionSection()
        out += contentSection()
        out += lifecycleSection()
        out += disclosureSection()
        out.append("完成时间：\(SydneyTime.clock(finishedAt))")
        return out.joined(separator: "\n") + "\n"
    }
}

private extension ReportBuilder {
    func identitySection() -> [String] {
        var out: [String] = ["## 1. 运行身份与存储", ""]
        out.append("| 字段 | 值 |")
        out.append("| --- | --- |")
        out.append("| run_id | `\(identity.runId)` |")
        out.append("| 创建时间（Australia/Sydney） | \(SydneyTime.stamp(startedAt)) |")
        out.append("| 完成时间（Australia/Sydney） | \(SydneyTime.stamp(finishedAt)) |")
        out.append("| 分支 / 提交 | `\(identity.gitBranch)` / `\(identity.gitHead)` |")
        out.append("| 环境 | macOS \(identity.macOSVersion)，\(identity.swiftVersion) |")
        out.append("| 主机 | \(identity.hostName) |")
        out.append("| 运行 wrapper | `\(identity.wrapperPath)` sha256 `\(identity.wrapperSha256)` |")
        out.append("| 运行时 worktree | clean=\(identity.worktreeClean)，变更 \(identity.worktreeChanges.isEmpty ? "无" : identity.worktreeChanges.joined(separator: "、")) |")
        out.append("| 数据根目录 | `\(store.runDir.path)` |")
        out.append("| 目录 / 文件权限 | 0700 / 0600 |")
        out.append("| 白名单文件 | `manifest.json`、`fixtures/`、`requests/`、`responses/`、`ratings/`、`report.md` |")
        out.append("")
        return out
    }

    func scopeSection() -> [String] {
        var out: [String] = ["## 2. 范围与排除", ""]
        out.append("- 质量单位 **N=\(metrics.n)**（每个 `(case_id, attempt_id=1)` 一个不可变终态）；生命周期案例 **L=\(lifecycle.count)**，只作断言核对。")
        out.append("- 只复用无副作用逻辑：`ReplySuggester.isLongEnough` / `isChinese` / `transcriptPrompt` / `parse`、`TranscriptStore.commit`、`ReplyStore.add`、全部 `Config` 常量；编排按 `AppCoordinator.updateReply` 与 `ReplySuggester.suggest` 逐行镜像并标注行号。")
        out.append("- 明确未做：不启动 App，不调用 `start` / `submitText` / `suggest` / `prepare`，不实例化 `AppCoordinator` / 默认 `ProfileStore`，不读 Keychain、真实 Profile、历史或生产日志，不联网、不调用模型、不改 `ReplySuggester`／提示词／实时回答。")
        out.append("- 报告只覆盖离线 harness 能核验的部分：上下文整理、过滤判定、终态与计数、生命周期事件顺序。")
        out.append("")
        out.append("### 2.1 本固定集合实际覆盖的分支")
        out.append("")
        out.append("- 已覆盖：Standard 模式 You 行取消在途请求；合格新行取代旧请求的路径（构造性）；短句过滤且不漏答（预期 SKIP 保卡片）与短句过滤造成漏答（预期 answer）；事实题、假设题、资料不足桥接三类质量案例；不可解析响应与 HTTP 500 两类失败；迟到响应的附加事件处理。")
        out.append("- **未覆盖**（因此相关计数为 0，不能读作“已通过”）：超过 8 行的窗口淘汰、超过 5 张的卡片裁剪、同一 line ID 多张卡片的首张胜出分支、Phone 模式（`phone=true`，提示全标 Phone）、中文行分支与中文长度门槛、`skip`／`redacted`／`missing`／`not-run` 四种终态、`empty_content` 失败子原因、真实评审、真实延迟与 usage／费用。")
        out.append("")
        return out
    }

    func frozenSection() -> [String] {
        var out: [String] = ["## 3. 冻结输入与源码哈希", "", "### 3.1 Fixture（标签在任何输出前冻结）", ""]
        out.append("| case_id | 集合 | revision | fixture sha256 | labels sha256 | 冻结时间 |")
        out.append("| --- | --- | --- | --- | --- | --- |")
        for result in results {
            let fixture = result.fixture
            let copy = store.runDir.appendingPathComponent("fixtures/\(fixture.caseId).json")
            out.append("| `\(fixture.caseId)` | \(fixture.caseSet) | \(fixture.revision) | `\(short(Hash.sha256(file: copy) ?? "missing"))` | `\(short(Freeze.labelsDigest(fixture)))` | \(fixture.labels.frozenAt) |")
        }
        out.append("")
        out.append("### 3.2 编译进 harness 的生产源码（复用部分）")
        out.append("")
        out.append("| 文件 | sha256 |")
        out.append("| --- | --- |")
        for path in HarnessRunner.compiledSources {
            out.append("| `\(path)` | `\(short(fileHash(path)))` |")
        }
        out.append("")
        out.append("`Config.replyInstructions` sha256：`\(short(Hash.sha256(Config.replyInstructions)))`")
        out.append("")
        out.append("### 3.3 镜像的协议参数（未发送）")
        out.append("")
        out.append("| 参数 | 值 |")
        out.append("| --- | --- |")
        out.append("| model | `\(Config.replyModel)` |")
        out.append("| endpoint | `\(Config.chatURL.absoluteString)` |")
        out.append("| temperature | \(RequestSnapshot.temperature) |")
        out.append("| max_tokens | \(RequestSnapshot.maxTokens) |")
        out.append("| timeout | \(Int(Config.replyTimeout)) s |")
        out.append("| streaming / retry / seed | false / false / 未设 |")
        out.append("| 实际返回模型标识 | 无（未发送任何请求） |")
        out.append("")
        return out
    }
}

private extension ReportBuilder {
    func short(_ hash: String) -> String { String(hash.prefix(16)) }

    func fileHash(_ relative: String) -> String {
        let url = URL(fileURLWithPath: identity.repoRoot).appendingPathComponent(relative)
        return Hash.sha256(file: url) ?? "missing"
    }
}

private extension ReportBuilder {
    func isolationSection() -> [String] {
        var out: [String] = ["## 4. 隔离与无网络证据", ""]
        out.append("- **没有可用的网络路径**：编译集合只含 `Config`、`ReplySuggester`、`TranscriptStore`、`ReplyStore` 与 harness 自身；`OpenAIChat`、`KeychainStore`、`DebugLog` 以替身提供，调用即 `fatalError`。编译集合中唯一一处 `URLSession` 是 `ReplySuggester.swift:16` 的 stored property，只有实例化 `ReplySuggester` 才会创建它，而 harness 只调用其静态纯函数，从不构造该类型的实例（脚本以类型名加空括号检索 harness 源码，命中 0 次）。")
        out.append("- **沙箱**：运行命令包在 `sandbox-exec` 里，策略同时 `(deny network*)` 与拒绝读写仓库、`~/Library/Logs/Stealth`、`~/Library/Application Support/InterviewAssist`、`~/Library/Keychains`；harness 仍完整跑完，说明它没有访问这些位置。")
        out.append("- **无 App**：不加载 App bundle，不实例化 `AppCoordinator`，不调用 `start` / `submitText` / `suggest` / `prepare`。")
        out.append("- **写入**：仅运行目录；已存在的目录或文件直接报错，不覆盖；每个路径组件都做 lstat 检查，出现 symlink 立即停止。")
        out.append("- **证据绑定（复审发现 1）**：wrapper 哈希与 Git 工作区状态由 harness 自己重新采集后与声明值比对：wrapper 声明 `\(String(identity.runContext.declaredWrapperSha256.prefix(16)))`／实测 `\(String((identity.runContext.actualWrapperSha256 ?? "unavailable").prefix(16)))`；HEAD 声明 `\(identity.runContext.declaredGitHead)`／实测 `\(identity.runContext.actualGitHead ?? "unavailable")`；worktree 声明 `\(identity.runContext.declaredWorktreeClean)`／实测 `\(identity.runContext.actualWorktreeClean ?? "unavailable")`，变更路径声明 \(identity.runContext.declaredWorktreeChanges.count) 条／实测 \(identity.runContext.actualWorktreeChanges.count) 条（列表一致：`\(identity.runContext.worktreeChangesMatch)`）；结论 `\(identity.runContext.matches ? "一致" : "**不一致**")`。不一致会在写入任何文件前终止运行。")
        out.append("- **运行前后外部核对**：`scripts/run_phase0_offline_harness.sh` 在运行前后记录 `stealth.log` 的大小／mtime／inode、`history/` 文件数、以及运行目录权限与文件白名单，结果追加在本报告末尾。")
        out.append("")
        return out
    }

    func terminalStateSection() -> [String] {
        var out: [String] = ["## 5. 质量单位终态与计数", ""]
        out.append("`N = filtered + not-run + missing + cancelled + failed + redacted + skip + reply`")
        out.append("")
        out.append("`\(metrics.n) = \(count("filtered")) + \(count("not-run")) + \(count("missing")) + \(count("cancelled")) + \(count("failed")) + \(count("redacted")) + \(count("skip")) + \(count("reply"))`（合计 \(metrics.stateSum)，\(metrics.identityHolds ? "对账一致" : "**对账不一致，不得报告质量结论**")）")
        out.append("")
        out.append("| case_id | 终态 | 说明 | 进入内容分母 R |")
        out.append("| --- | --- | --- | --- |")
        for result in quality {
            out.append("| `\(result.fixture.caseId)` | \(result.terminal.rawValue) | \(result.terminalDetail ?? "") | \(result.inR ? "是" : "否") |")
        }
        out.append("")
        out.append("R = \(metrics.r)（只取 `terminal_state=reply` 且文本完整未改写）；L 案例不计入 N。")
        out.append("")
        return out
    }

    func count(_ state: String) -> Int { metrics.stateCounts[state] ?? 0 }
}

private extension ReportBuilder {
    func contextSection() -> [String] {
        var out: [String] = ["## 6. 上下文整理证据（每例）", ""]
        for result in quality {
            out.append("### `\(result.fixture.caseId)`")
            out.append("")
            if let filter = result.filter {
                out.append("- 过滤判定：分支 `\(filter.branch)`，Han=\(filter.hanCount)，ASCII 词=\(filter.asciiWordCount)，去空白/标点字符=\(filter.chineseCharCount)（阈值 \(filter.chineseThreshold) 字符 / \(filter.wordThreshold) 词），`isLongEnough=\(filter.isLongEnough)`")
            }
            out.append("- 卡片：运行前 \(result.cardsBefore)，运行后 \(result.cardsAfter)（上限 \(Config.replyKeepCount)）")
            if result.requests.isEmpty {
                out.append("- 请求：未发出（预期请求数 \(result.fixture.expect.requests)）")
            }
            for request in result.requests {
                out.append("- 请求 `\(request.requestId)`（触发行 `\(request.triggerRef)`）：窗口 \(request.windowRefs.count) 行 \(request.windowRefs)，进入提示的卡片 \(request.cardsIncluded)，候选卡片 \(request.cardsConsidered)")
                out.append("  - system sha256 `\(short(request.systemSha256))`，user sha256 `\(short(request.userSha256))`，body sha256 `\(short(request.bodySha256))`")
            }
            out.append("- 终态：`\(result.terminal.rawValue)`" + (result.subReason.map { "（子原因 `\($0)`）" } ?? ""))
            out.append("")
        }
        out.append("请求体与提示全文见 `requests/`，模拟响应见 `responses/`。所有请求 `sent=false`。")
        out.append("")
        return out
    }
}


private extension ReportBuilder {
    func actionSection() -> [String] {
        var out: [String] = ["## 7. 动作可核验状态、reply 存在性与短句过滤漏答", ""]
        out.append("| case_id | 冻结预期动作 | 观察到的状态 | 判定 |")
        out.append("| --- | --- | --- | --- |")
        for result in quality {
            out.append("| `\(result.fixture.caseId)` | \(result.fixture.labels.expectedAction) | \(result.observedAction) | \(result.actionVerdict) |")
        }
        out.append("")
        out.append("- **动作核验（分母始终为 N=\(metrics.n)）**：verified-satisfied **\(metrics.actionVerifiedSatisfied)/\(metrics.n)**、verified-missed **\(metrics.actionVerifiedMissed)/\(metrics.n)**、unassessable-without-adjudication **\(metrics.actionUnassessableNeedsAdjudication)/\(metrics.n)**、unassessable-redacted **\(metrics.actionUnassessableRedacted)/\(metrics.n)**、unknown-expected-action **\(metrics.actionUnknownExpectation)/\(metrics.n)**、无可用输出 **\(metrics.actionNotSatisfied)/\(metrics.n)**。")
        out.append("- **不把模拟文本计作动作完成**：预期为 answer／clarify 且只产生 reply 文本的单位一律列为 unassessable，因为“答对最后问题并覆盖必需点”只能由内容裁定；本报告不给出动作完成率分子含这些单位的结果。")
        out.append("- **需脱敏的输出记为动作未知**（规程第 74 行）：`unassessable-redacted` 单独计数，既不计成功，也不并入“无可用输出”或已观察失败。")
        out.append("- **未知预期动作单列**：冻结标签不在 `answer`／`clarify`／`skip` 内的单位报告为 `unknown-expected-action`，且在运行前就会被拒绝（fixture 缺陷，不会进入运行结果）。")
        out.append("- reply 存在性（纯描述，不是动作完成）：**\(metrics.replyTextCount)/\(metrics.n)**。")
        out.append("- 短句过滤漏答率（只衡量长度过滤造成的已观察漏答）：**\(metrics.shortLineMisses.count)/\(metrics.shortLineMisses.count + (metrics.shortLineDenominator.count - metrics.shortLineMisses.count))**；冻结分母 \(metrics.shortLineDenominator.map { "`\($0.fixture.caseId)`" }.joined(separator: "、"))；其中 missing=\(metrics.shortLineMissing.filter { $0.terminal == .missing }.count)、not-run=\(metrics.shortLineMissing.filter { $0.terminal == .notRun }.count)。该漏答数 / N = \(metrics.shortLineMisses.count)/\(metrics.n)。")
        out.append("- 错误跳过（预期 answer／clarify 却 SKIP）：**\(metrics.wrongSkips.count)/\(metrics.expectedAnswerUnits.count)**；模型 SKIP 总数 \(metrics.modelSkips.count)/\(metrics.n)。")
        out.append("- 本指标不称为“总体短问漏答率”；通过过滤后的错误 SKIP、故障、取消或无响应按各自终态报告，不计入该分子。")
        out.append("")
        return out
    }

    func contentSection() -> [String] {
        var out: [String] = ["## 8. 事实、风格与长度：本轮全部未裁定", ""]
        out.append("- 事实：`C=0/0`、`F=0`、`fact-unjudgeable` **\(metrics.factUnjudgeable)/R**。没有任何主张被裁定为 supported／unsupported／contradicted，因此违规率显示 N/A，已确认违规下界为 0（下界不代表无违规）。")
        out.append("- 风格：`S=0`、`appropriate/partial/inappropriate` 均为 N/A、`unjudgeable` **\(metrics.styleUnjudgeable)/R**；`S/N` 为 0/\(metrics.n)。")
        out.append("- 长度：只有 R 中有完整计数的输出构成样本（样本数 \(metrics.lengthSamples)），词／字符／句数为机械计数，仅描述这批模拟文本；prompt 长度要求的遵循率 N/A。")
        if metrics.lengthSamples > 0 {
            out.append("")
            out.append("| case_id | words | chars | sentences |")
            out.append("| --- | --- | --- | --- |")
            for result in quality {
                guard let length = result.replyLength else { continue }
                out.append("| `\(result.fixture.caseId)` | \(length.words) | \(length.chars) | \(length.sentences) |")
            }
        }
        out.append("")
        out.append("- 延迟与费用：无真实调用，`median/p95` 与 token usage 均为 N/A；事件时间取自虚拟时钟（脚本毫秒 + 串行序号）。")
        out.append("")
        return out
    }
}

private extension ReportBuilder {
    func lifecycleSection() -> [String] {
        var out: [String] = ["## 9. 生命周期案例（L=\(lifecycle.count)，不进入 N）", ""]
        out.append("调度符合断言：**\(metrics.lifecycleAssertionsPassed)/\(metrics.lifecycleAssertionsTotal)**（缺失断言不计符合）。")
        out.append("")
        for result in lifecycle {
            out.append("### `\(result.fixture.caseId)`")
            out.append("")
            out.append("| seq | 虚拟 ms | 事件 | 请求 | 单位已锁定后发生 | 说明 |")
            out.append("| --- | --- | --- | --- | --- | --- |")
            for event in result.events {
                out.append("| \(event.seq) | \(event.atMs) | \(event.kind) | \(event.requestId ?? "-") | \(event.additional ? "是" : "否") | \(event.detail) |")
            }
            out.append("")
            out.append("每个请求各自的终态（case 级终态只是本案例第一个终态事件，L 不算评分单位）：")
            out.append("")
            out.append("| 请求 | 触发行 | 终态 | 子原因 | 内容是否落盘 |")
            out.append("| --- | --- | --- | --- | --- |")
            for request in result.requests {
                out.append("| `\(request.requestId)` | `\(request.triggerRef)` | \(request.terminal?.rawValue ?? "none") | \(request.subReason ?? "-") | \(request.contentPersisted ? "是" : "否") |")
            }
            out.append("")
            out.append("| 断言 | 结果 | 依据 |")
            out.append("| --- | --- | --- |")
            for assertion in result.assertions {
                out.append("| `\(assertion.id)` \(assertion.text) | \(assertion.passed ? "PASS" : "FAIL") | \(assertion.reason) |")
            }
            out.append("")
        }
        out.append("L 只核对调度、终态互斥与事件顺序，不评估内容质量，也不证明真实延迟。")
        out.append("")
        return out
    }

    func disclosureSection() -> [String] {
        var out: [String] = ["## 10. 披露与本报告不支持的主张", ""]
        out.append("### 10.1 方法披露")
        out.append("")
        for disclosure in ManifestBuilder.disclosures { out.append("- \(disclosure)") }
        out.append("")
        out.append("### 10.2 工程自检")
        out.append("")
        out.append("- 固定参数核对：\(pinnedChecks.allSatisfy { $0.value } ? "全部通过" : "**存在不符**")（\(pinnedChecks.keys.sorted().joined(separator: "、"))）。")
        out.append("- harness 自检（路径穿越、隐私材料覆盖、响应落盘门、动作判定；字面量，不构成 fixture／评分单位）：\(selfChecks.allSatisfy { $0.value } ? "全部通过" : "**存在不符**")，共 \(selfChecks.count) 项（\(selfChecks.keys.sorted().joined(separator: "、"))）。")
        out.append("- 案例级检查：\(metrics.allChecksPass ? "全部通过" : "失败项 \(metrics.failedChecks.joined(separator: "、"))")。")
        out.append("")
        out.append("### 10.3 本报告不支持")
        out.append("")
        for item in ManifestBuilder.notEvidenceFor { out.append("- \(item)") }
        out.append("")
        out.append("### 10.4 下一步")
        out.append("")
        out.append("- 由全新独立会话只读复审本 harness、固定合成 fixture、无网络证据与报告字段；复审 PASS 之前不得进入真实 API／模型基线，真实调用仍需单独批准。")
        out.append("")
        return out
    }
}

