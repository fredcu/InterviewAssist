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
            declaredWorktreeChanges: declaredWorktreeChanges,
            actualWorktreeChanges: actualWorktreeChanges,
            gitProbeError: gitProbeError)
    }

    /// True only when the two change lists hold exactly the same paths.
    var worktreeChangesMatch: Bool {
        RunContextValidation.samePaths(declaredWorktreeChanges, actualWorktreeChanges)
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
            "collection": "the harness hashes the wrapper file and runs `git rev-parse HEAD` / `git status --porcelain=v1 -z --no-renames` itself; a mismatch or a failed probe stops the run before anything is written, a path that is not valid UTF-8 or a rename/copy entry is refused instead of being compared through a replacing decode, and the two change lists are compared byte for byte so paths that are only canonically equivalent never match",
        ]
        if let gitProbeError { out["git_probe_error"] = gitProbeError }
        return out
    }
}

enum RunContextValidation {
    /// Pure comparison, so the rule itself can be checked without a repository or a filesystem.
    ///
    /// Review finding (round 3): the wrapper hash, HEAD and clean flag were compared but the change
    /// lists were not, so a dirty worktree with a fabricated or stale path list still matched. The
    /// lists are now part of the comparison.
    static func matches(
        declaredWrapperSha256: String,
        actualWrapperSha256: String?,
        declaredGitHead: String,
        actualGitHead: String?,
        declaredWorktreeClean: String,
        actualWorktreeClean: String?,
        declaredWorktreeChanges: [String],
        actualWorktreeChanges: [String],
        gitProbeError: String? = nil
    ) -> Bool {
        guard gitProbeError == nil,
              let actualWrapperSha256, let actualGitHead, let actualWorktreeClean
        else { return false }
        return declaredWrapperSha256 == actualWrapperSha256
            && declaredGitHead == actualGitHead
            && declaredWorktreeClean == actualWorktreeClean
            && samePaths(declaredWorktreeChanges, actualWorktreeChanges)
            && !declaredWrapperSha256.isEmpty
            && !declaredGitHead.isEmpty
    }

    /// Exact multiset comparison. Order is not part of the evidence, so both sides are sorted, but
    /// no path may be added, dropped, truncated or altered — including spaces and commas inside a
    /// path, which the transport keeps verbatim by using a JSON array instead of a joined string.
    ///
    /// The comparison runs on UTF-8 bytes on purpose. `String ==` is Unicode *canonical equivalence*,
    /// so NFC `é` (`C3 A9`) and NFD `e` + U+0301 (`65 CC 81`) compare equal as strings although Git
    /// holds them as different byte sequences. Comparing the bytes keeps every spelling of a path
    /// distinct, so a path rewritten between the wrapper's capture and the probe cannot pass as
    /// unchanged.
    static func samePaths(_ lhs: [String], _ rhs: [String]) -> Bool {
        func bytewise(_ paths: [String]) -> [[UInt8]] {
            paths.map { Array($0.utf8) }.sorted { $0.lexicographicallyPrecedes($1) }
        }
        return bytewise(lhs) == bytewise(rhs)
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
        case .success(let data):
            // Strict decode: a replacing decode would hide output the probe cannot read.
            if let output = String(data: data, encoding: .utf8) {
                actualHead = output.trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                probeError = join(probeError, "git rev-parse HEAD returned bytes that are not valid UTF-8")
            }
        case .failure(let message):
            probeError = join(probeError, "git rev-parse HEAD failed: \(message)")
        }

        var actualClean: String?
        var actualChanges: [String] = []
        // `-z --no-renames` keeps the listing unambiguous: no quoting, no abbreviated rename form,
        // one path per NUL-terminated entry, so a path may contain spaces or commas verbatim.
        switch git(["status", "--porcelain=v1", "-z", "--no-renames"], repoRoot: repoRoot) {
        case .success(let data):
            if let parsed = Self.parseStatusEntries(data) {
                actualChanges = parsed
                actualClean = parsed.isEmpty ? "yes" : "no"
            } else {
                probeError = join(probeError, """
                    git status listing cannot be read losslessly: a non-NUL-terminated listing, a \
                    rename/copy entry in either status column, a malformed entry, an unknown status \
                    byte, or a path that is not valid UTF-8
                    """)
            }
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

    /// Parses `git status --porcelain=v1 -z --no-renames` output.
    ///
    /// Each entry is `XY<space>PATH` terminated by NUL; with `-z` there is no quoting and, with
    /// `--no-renames`, no second path, so the bytes after `XY<space>` are the path exactly as
    /// stored — spaces and commas included.
    ///
    /// The listing is read as bytes and never through a replacing decode: `String(decoding:as:)`
    /// folds every invalid sequence onto U+FFFD, so two different paths could compare equal and a
    /// path edited during the run would silently match. Returning nil makes the probe report an
    /// error and the run stop before anything is written. That happens when
    ///
    ///   * a path is not valid UTF-8;
    ///   * a non-empty listing does not end with NUL, so its last entry may be truncated;
    ///   * an entry is not exactly `XY<space>PATH` — truncated, missing the separator, or the second
    ///     path of a rename/copy record (whose bytes would otherwise be read as a status prefix);
    ///   * either status column is `R` or `C`, because a rename or copy carries a second path in the
    ///     same NUL block and the probe passes `--no-renames`, so seeing one means the assumption
    ///     broke; or
    ///   * a status byte is outside the porcelain v1 set.
    static func parseStatusEntries(_ output: Data) -> [String]? {
        // `git status -z` terminates every entry with NUL, so a non-empty listing has to end with
        // one; without this check a truncated listing would be read as a complete list.
        if !output.isEmpty, output.last != 0 { return nil }
        var paths: [String] = []
        for entry in output.split(separator: 0, omittingEmptySubsequences: true) {
            // `XY<space>` is three bytes and at least one path byte has to follow.
            guard entry.count > 3 else { return nil }
            let first = entry[entry.startIndex]
            let second = entry[entry.startIndex + 1]
            guard entry[entry.startIndex + 2] == statusSeparator else { return nil }
            guard !isRenameOrCopy(first), !isRenameOrCopy(second) else { return nil }
            guard isStatusByte(first), isStatusByte(second) else { return nil }
            let pathBytes = Data(entry[(entry.startIndex + 3)...])
            guard let path = String(data: pathBytes, encoding: .utf8) else { return nil }
            paths.append(path)
        }
        return paths.sorted()
    }

    /// Convenience for the self-check, which writes its listings as readable strings.
    static func parseStatusEntries(_ output: String) -> [String]? {
        guard let data = output.data(using: .utf8) else { return nil }
        return parseStatusEntries(data)
    }

    private static let statusSeparator = UInt8(ascii: " ")

    private static func isRenameOrCopy(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: "R") || byte == UInt8(ascii: "C")
    }

    /// Every status byte porcelain v1 can emit: the `X` column is one of `M A D R C T U`, the `Y`
    /// column one of `M A D T U`, an unmodified column is a space, and `??` / `!!` mark untracked and
    /// ignored entries. Anything else means the listing is not the form this parser assumes.
    private static func isStatusByte(_ byte: UInt8) -> Bool {
        " MADRCUT?!".utf8.contains(byte)
    }

    private enum ProbeResult {
        case success(Data)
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
        guard process.terminationStatus == 0 else {
            let message = String(decoding: data, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return .failure("exit \(process.terminationStatus): \(message)")
        }
        return .success(data)
    }
}

