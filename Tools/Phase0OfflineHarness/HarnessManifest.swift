import Foundation

/// Writes `manifest.json`: the run's identity, frozen inputs, terminal-state accounting, isolation
/// statements and the list of claims this run cannot support.
struct ManifestBuilder {
    let identity: RunIdentity
    let store: SecureStore
    let startedAt: Date
    let finishedAt: Date
    let fixtures: [Fixture]
    let fixtureRecords: [[String: Any]]
    let results: [CaseResult]
    let metrics: Metrics
    let pinnedChecks: [String: Bool]
    let selfChecks: [String: Bool]
    let virtualEndMs: Int

    func dictionary() -> [String: Any] {
        var out: [String: Any] = [:]
        out["schema"] = "phase0-offline-harness/1"
        out["run_id"] = identity.runId
        out["created_at_sydney"] = SydneyTime.stamp(startedAt)
        out["finished_at_sydney"] = SydneyTime.stamp(finishedAt)
        out["timezone"] = "Australia/Sydney"
        out["git"] = ["branch": identity.gitBranch, "head": identity.gitHead]
        out["run_context"] = [
            "git_head_at_run": identity.gitHead,
            "git_branch_at_run": identity.gitBranch,
            "worktree_clean_at_run": identity.worktreeClean,
            "worktree_changes_at_run": identity.worktreeChanges,
            "note": "git head is the commit checked out when the run started; the wrapper hash binds the script that produced this directory (review finding 4).",
        ]
        out["environment"] = [
            "swift": identity.swiftVersion,
            "macOS": identity.macOSVersion,
            "host": identity.hostName,
            "repo_root": identity.repoRoot,
        ]
        out["storage"] = [
            "approved_root": SecureStore.approvedRoot,
            "run_directory": store.runDir.path,
            "permissions": ["run_directory": "0700", "subdirectories": "0700", "files": "0600"],
            "allowed_file_list": ["manifest.json", "fixtures/", "requests/", "responses/", "ratings/", "report.md"],
            "symlink_policy": "every path component is lstat-checked before a directory or file is created; a symlink stops the run",
            "overwrite_policy": "an existing run directory or file stops the run; nothing is ever overwritten",
        ]
        out["scope"] = [
            "artifact_origin": "simulated",
            "quality_units_N": 5,
            "lifecycle_cases_L": 2,
            "attempts_per_case": 1,
            "fixture_count": fixtures.count,
            "network": "disabled",
            "api_calls": 0,
            "model_calls": 0,
            "app_started": false,
            "production_entry_points_called": false,
        ]
        out["model_config"] = [
            "model": Config.replyModel,
            "endpoint": Config.chatURL.absoluteString,
            "temperature": RequestSnapshot.temperature,
            "max_tokens": RequestSnapshot.maxTokens,
            "timeout_seconds": Config.replyTimeout,
            "streaming": false,
            "url_session": "ephemeral in production; not created here",
            "app_layer_retry": false,
            "seed": NSNull(),
            "returned_model_id": NSNull(),
            "note": "Recorded as the production configuration the harness mirrors. Nothing was sent, so no returned model id or usage exists.",
        ]
        out["sources"] = sourceRecords()
        out["fixtures"] = fixtureRecords
        out["pre_run"] = [
            "captured_before_first_committed_line": true,
            "mechanism": "fixture bytes and label digests are hashed from the frozen fixture files before any case runs; the same files are copied into fixtures/ byte for byte",
            "labels_frozen_at": fixtures.map { $0.labels.frozenAt },
            "label_hashes": fixtureRecords.map {
                ["case_id": $0["case_id"] ?? "", "labels_sha256": $0["labels_sha256"] ?? ""]
            },
        ]
        out["post_run"] = [
            "virtual_clock_end_ms": virtualEndMs,
            "terminal_state_counts": metrics.stateCounts,
            "identity": metrics.dictionary()["identity"] ?? [:],
            "checks_all_passed": metrics.allChecksPass,
            "failed_checks": metrics.failedChecks,
        ]
        out["pinned_checks"] = pinnedChecks
        out["harness_self_checks"] = selfChecks
        out["denominators"] = metrics.dictionary()
        out["cases"] = results.map { $0.dictionary() }
        out["isolation"] = Self.isolation
        out["disclosures"] = Self.disclosures
        out["not_evidence_for"] = Self.notEvidenceFor
        return out
    }
}

extension ManifestBuilder {
    static let isolation: [String: String] = [
        "network": "no URLSession client, no OpenAIChat and no Keychain code is compiled into this binary; the shims abort on use; the run is executed under sandbox-exec with (deny network*)",
        "debug_log": "DebugLog is a shim that aborts, so ~/Library/Logs/Stealth is never opened",
        "history_log": "HistoryLog is not compiled and no app history directory is touched",
        "profile_store": "ProfileStore is not compiled; the profile text comes from the fixture snapshot only",
        "keychain": "KeychainStore is a shim that aborts; no credential is read",
        "app": "no app bundle is launched and no production entry point (start/submitText/suggest/prepare) is called",
        "writes": "the harness writes only inside the run directory and never outside it",
    ]

    static let disclosures = [
        "固定模拟响应：所有 reply 文本都由 fixture 预先写好、由无网络替身返回；动作匹配、长度与终态只是对 harness 的工程自检，不是模型行为。",
        "标签与模拟响应由同一次实现会话编写：本轮的 action 匹配是构造性结果，不能当作独立标注证据。",
        "未运行任何评审：两名独立评审、第三位裁决与分歧统计均未发生，事实（F/C）与风格（S）分母为 0，显示 N/A。",
        "计时是虚拟时钟：事件顺序由脚本毫秒加串行序号判定，没有任何真实延迟测量。",
        "费用未知：没有调用 API，没有 usage 数据，也不存在“已发出后取消”。",
        "请求体哈希基于键排序后的规范化 JSON；与生产实际发送的字节仅键顺序不同。",
        "运行目录位于负责人本地，未纳入 Git、聊天或云同步；harness 无法证明外部备份软件不会同步该路径。",
    ]

    static let notEvidenceFor = [
        "真实模型回答质量或事实准确性",
        "AI reviewer 或 panel 情境下的风格适配",
        "API 延迟、吞吐或费用",
        "生产 App 的界面或实时行为",
    ]

    private func sourceRecords() -> [String: Any] {
        func record(_ relative: String) -> [String: Any] {
            let url = URL(fileURLWithPath: identity.repoRoot).appendingPathComponent(relative)
            return ["path": relative, "sha256": Hash.sha256(file: url) ?? "missing"]
        }
        let harnessDir = URL(fileURLWithPath: identity.repoRoot)
            .appendingPathComponent("Tools/Phase0OfflineHarness")
        let harnessFiles = (try? FileManager.default.contentsOfDirectory(atPath: harnessDir.path))?
            .filter { $0.hasSuffix(".swift") }.sorted() ?? []
        return [
            "wrapper": ["path": identity.wrapperPath, "sha256": identity.wrapperSha256],
            "compiled_production_files": HarnessRunner.compiledSources.map(record),
            "referenced_only_files": HarnessRunner.referencedSources.map(record),
            "harness_files": harnessFiles.map { record("Tools/Phase0OfflineHarness/\($0)") },
            "reply_instructions_sha256": Hash.sha256(Config.replyInstructions),
        ]
    }
}

