import Foundation

/// `--keychain-preflight`: prints one safe status line and exits, without ever launching the
/// overlay/hotkeys/audio/Realtime/session machinery. This runs under the *signed InterviewAssist
/// binary itself*, so it's authoritative evidence of whether that exact code identity can
/// decrypt the stored API key without UI — a standalone `swift` interpreter script cannot answer
/// that (Keychain trusted-application/ACL decisions are caller-identity dependent).
enum KeychainPreflightCLI {
    static let flag = "--keychain-preflight"
    /// One-time-per-signing-identity warm-up: performs a normal interactive-capable read (the
    /// same one `RealtimeClient`/`ReferenceGenerator` already do) to (re-)establish trust for
    /// *this exact build's* code identity, then re-runs the strict probe. Empirically, on this
    /// project's current Keychain configuration, this has never shown a visible dialog — but
    /// unlike `--keychain-preflight`, it is not guaranteed non-blocking (that's exactly why the
    /// two are kept as separate, explicitly-named modes: automation should treat `--keychain-preflight`
    /// as the safe, always-fast gate, and only invoke `--keychain-authorize` as a deliberate,
    /// once-per-rebuild setup step — never silently from inside the safe gate itself).
    static let authorizeFlag = "--keychain-authorize"

    static func outputLine(for availability: KeychainAvailability) -> String {
        switch availability {
        case .available: return "KEYCHAIN_READY"
        case .missing: return "KEYCHAIN_MISSING"
        case .interactionRequired: return "KEYCHAIN_INTERACTION_REQUIRED"
        case .accessDenied: return "KEYCHAIN_ACCESS_DENIED"
        case .otherError(let status): return "KEYCHAIN_ERROR:\(status)"
        }
    }

    static func exitCode(for availability: KeychainAvailability) -> Int32 {
        switch availability {
        case .available: return 0
        case .missing: return 1
        case .interactionRequired: return 2
        case .accessDenied: return 3
        case .otherError: return 4
        }
    }

    /// Runs the non-interactive decryptability probe, prints its one-line result, and terminates
    /// the process immediately. Never returns.
    static func runAndExit() -> Never {
        let availability = KeychainStore.checkAvailability()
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
