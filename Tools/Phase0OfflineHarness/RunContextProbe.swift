import Foundation

/// What the wrapper declared on the command line, and what the run actually observed.
///
/// Review finding 1: the previous build only checked that the wrapper hash looked like 64 characters
/// and that the worktree flag looked like `yes`/`no`, so any fabricated pair passed. The harness now
/// collects both values itself — hashing the wrapper file and asking Git about the worktree — and
/// stops unless the declared values match what it measured.
struct RunContextEvidence {
    let wrapperPath: String
    let declaredWrapperSha256: String
    let actualWrapperSha256: String?
    let declaredGitHead: String
    let actualGitHead: String?
    let declaredWorktreeClean: String
    let actualWorktreeClean: String?
    let declaredWorktreeChanges: [String]
    let actualWorktreeChanges: [String]
    let gitProbeError: String?

    var matches: Bool {
        RunContextValidation.matches(
            declaredWrapperSha256: declaredWrapperSha256,
            actualWrapperSha256: actualWrapperSha256,
            declaredGitHead: declaredGitHead,
            actualGitHead: actualGitHead,
            declaredWorktreeClean: declaredWorktreeClean,
            actualWorktreeClean: actualWorktreeClean,
            gitProbeError: gitProbeError)
    }

    var dictionary: [String: Any] {
        var out: [String: Any] = [
            "wrapper_path": wrapperPath,
            "declared_wrapper_sha256": declaredWrapperSha256,
            "actual_wrapper_sha256": actualWrapperSha256 ?? "unavailable",
            "declared_git_head": declaredGitHead,
            "actual_git_head": actualGitHead ?? "unavailable",
            "declared_worktree_clean": declaredWorktreeClean,
            "actual_worktree_clean": actualWorktreeClean ?? "unavailable",
            "declared_worktree_changes": declaredWorktreeChanges,
            "actual_worktree_changes": actualWorktreeChanges,
            "declared_matches_actual": matches,
            "collection": "the harness hashes the wrapper file and runs `git rev-parse HEAD` / `git status --porcelain=v1` itself; a mismatch or a failed probe stops the run before anything is written",
        ]
        if let gitProbeError { out["git_probe_error"] = gitProbeError }
        return out
    }
}

enum RunContextValidation {
    /// Pure comparison, so the rule itself can be checked without a repository or a filesystem.
    static func matches(
        declaredWrapperSha256: String,
        actualWrapperSha256: String?,
        declaredGitHead: String,
        actualGitHead: String?,
        declaredWorktreeClean: String,
        actualWorktreeClean: String?,
        gitProbeError: String? = nil
    ) -> Bool {
        guard gitProbeError == nil,
              let actualWrapperSha256, let actualGitHead, let actualWorktreeClean
        else { return false }
        return declaredWrapperSha256 == actualWrapperSha256
            && declaredGitHead == actualGitHead
            && declaredWorktreeClean == actualWorktreeClean
            && !declaredWrapperSha256.isEmpty
            && !declaredGitHead.isEmpty
    }
}

/// Collects the run context from the real filesystem and the real Git repository.
enum RunContextProbe {
    struct Declared {
        let wrapperSha256: String
        let gitHead: String
        let worktreeClean: String
        let worktreeChanges: [String]
    }

    static func collect(repoRoot: String, wrapperPath: String, declared: Declared) -> RunContextEvidence {
        let wrapperURL = URL(fileURLWithPath: repoRoot).appendingPathComponent(wrapperPath)
        let actualWrapper = Hash.sha256(file: wrapperURL)

        var probeError: String?
        if actualWrapper == nil {
            probeError = "wrapper file not readable: \(wrapperPath)"
        }

        var actualHead: String?
        switch git(["rev-parse", "HEAD"], repoRoot: repoRoot) {
        case .success(let output):
            actualHead = output.trimmingCharacters(in: .whitespacesAndNewlines)
        case .failure(let message):
            probeError = join(probeError, "git rev-parse HEAD failed: \(message)")
        }

        var actualClean: String?
        var actualChanges: [String] = []
        switch git(["status", "--porcelain=v1"], repoRoot: repoRoot) {
        case .success(let output):
            let lines = output.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
            actualClean = lines.isEmpty ? "yes" : "no"
            actualChanges = lines.map { line in
                let trimmed = line.count > 3 ? String(line.dropFirst(3)) : line
                return trimmed.trimmingCharacters(in: .whitespaces)
            }.filter { !$0.isEmpty }
        case .failure(let message):
            probeError = join(probeError, "git status failed: \(message)")
        }

        return RunContextEvidence(
            wrapperPath: wrapperPath,
            declaredWrapperSha256: declared.wrapperSha256,
            actualWrapperSha256: actualWrapper,
            declaredGitHead: declared.gitHead,
            actualGitHead: actualHead,
            declaredWorktreeClean: declared.worktreeClean,
            actualWorktreeClean: actualClean,
            declaredWorktreeChanges: declared.worktreeChanges,
            actualWorktreeChanges: actualChanges,
            gitProbeError: probeError)
    }

    private static func join(_ existing: String?, _ addition: String) -> String {
        existing.map { $0 + "; " + addition } ?? addition
    }

    private enum ProbeResult {
        case success(String)
        case failure(String)
    }

    /// Read-only `git` invocation: no network, no index update, no write.
    private static func git(_ arguments: [String], repoRoot: String) -> ProbeResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        // --no-optional-locks keeps `status` from refreshing/writing the index, so the probe stays
        // read-only even inside a sandbox that denies writes to the repository.
        process.arguments = ["-C", repoRoot, "--no-optional-locks"] + arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return .failure("could not launch git: \(error.localizedDescription)")
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            return .failure("exit \(process.terminationStatus): \(output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return .success(output)
    }
}

