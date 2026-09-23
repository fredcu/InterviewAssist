import Foundation

/// `--keychain-preflight`: the safe, always-fast, never-blocking public entry point. It spawns a
/// short-lived `--keychain-probe-child` copy of this exact signed binary to perform the strict
/// no-UI decrypt query, and enforces the timeout itself by killing that child if needed — so the
/// long-running GUI app never carries an indefinitely blocked Security.framework call in its own
/// process (see `KeychainStore.checkAvailability`). This runs under the *signed InterviewAssist
/// binary itself* (both the parent and the child it spawns are this exact executable), which is
/// what makes it authoritative Keychain-ACL evidence — a standalone `swift` interpreter script
/// cannot answer that (Keychain trusted-application/ACL decisions are caller-identity dependent).
enum KeychainPreflightCLI {
    static let flag = "--keychain-preflight"
    /// Internal: performs exactly one strict no-UI decrypt query directly and exits — may hang
    /// indefinitely on this project's Keychain configuration, which is fine because it only ever
    /// runs as a short-lived child that the `--keychain-preflight` parent kills on timeout. Must
    /// never spawn another child itself (no recursive launching).
    static let childFlag = "--keychain-probe-child"
    /// One-time-per-signing-identity warm-up: performs a normal interactive-capable read (the
    /// same one `RealtimeClient`/`ReferenceGenerator` already do) to (re-)establish trust for
    /// *this exact build's* code identity, then re-runs the strict probe. Empirically, on this
    /// project's current Keychain configuration, this has never shown a visible dialog — but
    /// unlike `--keychain-preflight`, it is not guaranteed non-blocking. That's exactly why the
    /// two are kept as separate, explicitly-named modes: unattended automation must use only
    /// `--keychain-preflight` and must never invoke this flag itself (see
    /// `scripts/unattended-live-preflight.sh`) — only a human-driven Settings action, or a
    /// deliberately interactive setup step, should ever request it.
    static let authorizeFlag = "--keychain-authorize"

    static func outputLine(for availability: KeychainAvailability) -> String {
        switch availability {
        case .checking: return "KEYCHAIN_CHECKING" // never actually produced by a CLI mode.
        case .available: return "KEYCHAIN_READY"
        case .missing: return "KEYCHAIN_MISSING"
        case .interactionRequired: return "KEYCHAIN_INTERACTION_REQUIRED"
        case .accessDenied: return "KEYCHAIN_ACCESS_DENIED"
        case .otherError(let status): return "KEYCHAIN_ERROR:\(status)"
        }
    }

    static func exitCode(for availability: KeychainAvailability) -> Int32 {
        switch availability {
        case .checking: return 5 // never actually produced by a CLI mode.
        case .available: return 0
        case .missing: return 1
        case .interactionRequired: return 2
        case .accessDenied: return 3
        case .otherError: return 4
        }
    }

    /// Inverse of `outputLine(for:)` — how `checkAvailability()`'s parent process interprets its
    /// child's one line of stdout. Any unrecognized or garbled line maps to `.otherError(-1)`
    /// rather than crashing, since a corrupted child result must be treated conservatively.
    static func availability(forOutputLine line: String) -> KeychainAvailability {
        switch true {
        case line == "KEYCHAIN_READY": return .available
        case line == "KEYCHAIN_MISSING": return .missing
        case line == "KEYCHAIN_INTERACTION_REQUIRED": return .interactionRequired
        case line == "KEYCHAIN_ACCESS_DENIED": return .accessDenied
        case line.hasPrefix("KEYCHAIN_ERROR:"):
            return .otherError(Int32(line.dropFirst("KEYCHAIN_ERROR:".count)) ?? -1)
        default:
            return .otherError(-1)
        }
    }

    /// Runs the parent/timeout-wrapped decryptability probe, prints its one-line result, and
    /// terminates the process immediately. Never returns.
    static func runAndExit() -> Never {
        let availability = KeychainStore.checkAvailability()
        print(outputLine(for: availability))
        exit(exitCode(for: availability))
    }

    /// Runs the single unprotected probe directly (see `childFlag`'s doc) and exits. Never
    /// returns. Must only be invoked as `--keychain-probe-child` by `checkAvailability()`'s own
    /// child-process spawn.
    static func runChildAndExit() -> Never {
        let availability = KeychainStore.decryptProbeOnce()
        print(outputLine(for: availability))
        exit(exitCode(for: availability))
    }

    /// Runs the one-time-per-build warm-up (`KeychainStore.authorizeExisting()`) and prints the
    /// resulting status. Never returns.
    static func runAuthorizeAndExit() -> Never {
        let availability = KeychainStore.authorizeExisting()
        print(outputLine(for: availability))
        exit(exitCode(for: availability))
    }
}
