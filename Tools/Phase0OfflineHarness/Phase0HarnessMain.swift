import Foundation

/// Entry point for the offline Phase 0 harness.
///
/// Usage:
///   phase0-harness --root /Users/fredcu/InterviewAssist-Evaluation/phase0
///                  --fixtures <repo>/Tools/Phase0OfflineHarness/fixtures
///                  --repo-root <repo> [--run-id Phase0-...]
///                  [--git-head <sha>] [--git-branch <name>] [--swift-version <text>]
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
        let identity = RunIdentity(
            runId: options.runId,
            gitHead: options.gitHead,
            gitBranch: options.gitBranch,
            swiftVersion: options.swiftVersion,
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            hostName: ProcessInfo.processInfo.hostName,
            repoRoot: options.repoRoot)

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

private struct Options {
    let root: String
    let runId: String
    let fixtures: URL
    let repoRoot: String
    let gitHead: String
    let gitBranch: String
    let swiftVersion: String

    init(arguments: [String]) throws {
        var values: [String: String] = [:]
        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard key.hasPrefix("--"), index + 1 < arguments.count else {
                throw HarnessError.fatal("unexpected argument '\(key)'")
            }
            values[key] = arguments[index + 1]
            index += 2
        }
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
    }
}
