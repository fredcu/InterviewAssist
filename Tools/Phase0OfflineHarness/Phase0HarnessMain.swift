import Foundation

/// Entry point for the offline Phase 0 harness.
///
/// Usage:
///   phase0-harness --root /Users/fredcu/InterviewAssist-Evaluation/phase0
///                  --fixtures <repo>/Tools/Phase0OfflineHarness/fixtures
///                  --repo-root <repo> [--run-id Phase0-...]
///                  [--git-head <sha>] [--git-branch <name>] [--swift-version <text>]
///                  [--wrapper-path <rel>] [--wrapper-sha256 <sha>]
///                  [--worktree-clean yes|no] [--worktree-changes-json '["a b.swift","c,d.swift"]']
///
///   phase0-harness --self-check      # in-memory checks only: writes nothing, creates no run dir
///
/// The root is validated against the owner-approved path, so a mistyped argument stops the run
/// instead of writing somewhere else.
@main
struct Phase0HarnessMain {
    @MainActor
    static func main() {
        do {
            let code = try run()
            exit(code)
        } catch {
            let message = "\(error)\n"
            FileHandle.standardError.write(Data(message.utf8))
            exit(2)
        }
    }

    @MainActor
    static func run() throws -> Int32 {
        let options = try Options(arguments: Array(CommandLine.arguments.dropFirst()))

        // In-memory checks only. No run directory, no file, no case, no unit, no attempt.
        if options.selfCheck {
            let checks = HarnessSelfCheck.all()
            for name in checks.keys.sorted() {
                print("SELF_CHECK \(checks[name] == true ? "PASS" : "FAIL") \(name)")
            }
            let failed = checks.filter { !$0.value }.keys.sorted()
            print("PHASE0_SELF_CHECK=\(failed.isEmpty ? "PASS" : "FAIL \(failed.joined(separator: ","))")")
            print("PHASE0_SELF_CHECK_WROTE_NOTHING=true")
            return failed.isEmpty ? 0 : 1
        }

        // Evidence probe only: collects the run context and compares it with what the wrapper
        // declared. Writes nothing and creates no run directory.
        if options.probeContext {
            let evidence = RunContextProbe.collect(
                repoRoot: options.repoRoot,
                wrapperPath: options.wrapperPath,
                declared: RunContextProbe.Declared(
                    wrapperSha256: options.wrapperSha256,
                    gitHead: options.gitHead,
                    worktreeClean: options.worktreeClean,
                    worktreeChanges: options.worktreeChanges))
            print("PROBE declared_wrapper_sha256=\(evidence.declaredWrapperSha256)")
            print("PROBE actual_wrapper_sha256=\(evidence.actualWrapperSha256 ?? "unavailable")")
            print("PROBE declared_git_head=\(evidence.declaredGitHead)")
            print("PROBE actual_git_head=\(evidence.actualGitHead ?? "unavailable")")
            print("PROBE declared_worktree_clean=\(evidence.declaredWorktreeClean)")
            print("PROBE actual_worktree_clean=\(evidence.actualWorktreeClean ?? "unavailable")")
            print("PROBE declared_worktree_changes=\(Options.render(evidence.declaredWorktreeChanges))")
            print("PROBE actual_worktree_changes=\(Options.render(evidence.actualWorktreeChanges))")
            print("PROBE_WORKTREE_CHANGES_MATCH=\(evidence.worktreeChangesMatch)")
            if let error = evidence.gitProbeError { print("PROBE git_error=\(error)") }
            print("PROBE_MATCH=\(evidence.matches)")
            print("PHASE0_PROBE_WROTE_NOTHING=true")
            return evidence.matches ? 0 : 1
        }

        // Review finding 1: collect the wrapper hash and worktree state from the real file and the
        // real repository, then require them to match what the wrapper declared. A mismatch, or a
        // failed probe, stops the run before the run directory or any file is created.
        let evidence = RunContextProbe.collect(
            repoRoot: options.repoRoot,
            wrapperPath: options.wrapperPath,
            declared: RunContextProbe.Declared(
                wrapperSha256: options.wrapperSha256,
                gitHead: options.gitHead,
                worktreeClean: options.worktreeClean,
                worktreeChanges: options.worktreeChanges))
        guard evidence.matches else {
            throw HarnessError.fatal("""
                run context does not match its declared values, so no run was started:
                  wrapper  declared=\(evidence.declaredWrapperSha256) actual=\(evidence.actualWrapperSha256 ?? "unavailable")                  git head declared=\(evidence.declaredGitHead) actual=\(evidence.actualGitHead ?? "unavailable")                  worktree declared=\(evidence.declaredWorktreeClean) actual=\(evidence.actualWorktreeClean ?? "unavailable")                \(evidence.gitProbeError ?? "")
                """)
        }

        let identity = RunIdentity(
            runId: options.runId,
            gitHead: evidence.actualGitHead ?? options.gitHead,
            gitBranch: options.gitBranch,
            swiftVersion: options.swiftVersion,
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            hostName: ProcessInfo.processInfo.hostName,
            repoRoot: options.repoRoot,
            wrapperPath: options.wrapperPath,
            wrapperSha256: evidence.actualWrapperSha256 ?? "",
            worktreeClean: evidence.actualWorktreeClean ?? "unknown",
            worktreeChanges: evidence.actualWorktreeChanges,
            runContext: evidence)

        let store = try SecureStore.prepare(rootPath: options.root, runId: options.runId)
        let runner = HarnessRunner(identity: identity, store: store, fixturesDir: options.fixtures)
        let outcome = try runner.execute()

        print("PHASE0_OFFLINE_RUN_DIR=\(outcome.runDir.path)")
        print("PHASE0_N=\(outcome.metrics.n)")
        print("PHASE0_TERMINAL_STATES=\(outcome.metrics.stateCounts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ","))")
        print("PHASE0_IDENTITY=\(outcome.metrics.stateSum)/\(outcome.metrics.n) matches=\(outcome.metrics.identityHolds)")
        print("PHASE0_LIFECYCLE_ASSERTIONS=\(outcome.metrics.lifecycleAssertionsPassed)/\(outcome.metrics.lifecycleAssertionsTotal)")
        print("PHASE0_CHECKS=\(outcome.metrics.allChecksPass ? "PASS" : "FAIL \(outcome.metrics.failedChecks.joined(separator: ","))")")
        return outcome.metrics.allChecksPass && outcome.metrics.identityHolds ? 0 : 1
    }
}

struct Options {
    let root: String
    let runId: String
    let fixtures: URL
    let repoRoot: String
    let gitHead: String
    let gitBranch: String
    let swiftVersion: String
    let wrapperPath: String
    let wrapperSha256: String
    let worktreeClean: String
    let worktreeChanges: [String]
    let selfCheck: Bool
    let probeContext: Bool

    /// Entry point for the in-memory self-check: exercises the same parser the CLI uses.
    static func parseChangeListForSelfCheck(_ json: String) -> [String]? {
        try? parseChangeList(json)
    }

    /// Renders a list the same way it is transported, so probe output can be compared byte for byte.
    static func render(_ paths: [String]) -> String {
        (try? JSONSerialization.data(withJSONObject: paths, options: [.sortedKeys]))
            .map { String(decoding: $0, as: UTF8.self) } ?? "[]"
    }

    /// The change list travels as a JSON array so a path keeps its spaces and commas verbatim: a
    /// comma-joined string could not represent them losslessly.
    static func parseChangeList(_ json: String?) throws -> [String] {
        guard let json, !json.isEmpty else { return [] }
        guard let data = json.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [String]
        else {
            throw HarnessError.fatal("--worktree-changes-json must be a JSON array of strings, got: \(json)")
        }
        return array
    }

    init(arguments: [String]) throws {
        var values: [String: String] = [:]
        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard key.hasPrefix("--") else {
                throw HarnessError.fatal("unexpected argument '\(key)'")
            }
            // A bare flag (`--self-check`) means "true"; anything else takes the next token as value.
            if index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") {
                values[key] = arguments[index + 1]
                index += 2
            } else {
                values[key] = "true"
                index += 1
            }
        }
        if values["--self-check"] == "true" {
            selfCheck = true
            probeContext = false
            root = SecureStore.approvedRoot
            fixtures = URL(fileURLWithPath: values["--fixtures"] ?? ".")
            repoRoot = values["--repo-root"] ?? "."
            runId = "self-check"
            gitHead = "unknown"
            gitBranch = "unknown"
            swiftVersion = values["--swift-version"] ?? "unknown"
            wrapperPath = "unknown"
            wrapperSha256 = ""
            worktreeClean = "unknown"
            worktreeChanges = []
            return
        }

        // Evidence probe: needs the same declarations as a real run, but writes nothing.
        if values["--probe-context"] == "true" {
            selfCheck = false
            probeContext = true
            root = SecureStore.approvedRoot
            fixtures = URL(fileURLWithPath: values["--fixtures"] ?? ".")
            repoRoot = values["--repo-root"] ?? "."
            runId = "probe"
            gitHead = values["--git-head"] ?? ""
            gitBranch = values["--git-branch"] ?? ""
            swiftVersion = values["--swift-version"] ?? "unknown"
            wrapperPath = values["--wrapper-path"] ?? ""
            wrapperSha256 = values["--wrapper-sha256"] ?? ""
            worktreeClean = values["--worktree-clean"] ?? ""
            worktreeChanges = try Options.parseChangeList(values["--worktree-changes-json"])
            return
        }
        selfCheck = false
        probeContext = false
        guard let root = values["--root"] else {
            throw HarnessError.fatal("--root is required (must be \(SecureStore.approvedRoot))")
        }
        guard let fixtures = values["--fixtures"] else {
            throw HarnessError.fatal("--fixtures is required")
        }
        guard let repoRoot = values["--repo-root"] else {
            throw HarnessError.fatal("--repo-root is required")
        }
        self.root = root
        self.fixtures = URL(fileURLWithPath: fixtures)
        self.repoRoot = repoRoot
        runId = values["--run-id"] ?? "Phase0-\(SydneyTime.compactRunId())"
        gitHead = values["--git-head"] ?? "unknown"
        gitBranch = values["--git-branch"] ?? "unknown"
        swiftVersion = values["--swift-version"] ?? "unknown"
        wrapperPath = values["--wrapper-path"] ?? ""
        wrapperSha256 = values["--wrapper-sha256"] ?? ""
        worktreeClean = values["--worktree-clean"] ?? "unknown"
        worktreeChanges = try Options.parseChangeList(values["--worktree-changes-json"])
    }
}
