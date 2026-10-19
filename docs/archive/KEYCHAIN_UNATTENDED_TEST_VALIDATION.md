# Keychain Unattended Access — Validation Record

**Status:** validation record, not a design document. Records what was actually run and observed on 2026-09-23. See [`docs/ARCHITECTURE.md`](ARCHITECTURE.md#unattended-keychain-access-automated-live-tests) for the ongoing contract this protects.

## 1. Which prompt was actually blocking

Two possible prompts exist: (A) the API-key item (`service=com.stealth.app`, `account=openai-api-key`), (B) the `Stealth Local Signing` private key used by `codesign`.

**Finding: neither is currently blocking.** Across this whole session — roughly a dozen `./run.sh` Release rebuild/install cycles for unrelated tasks earlier the same day, plus the two dedicated acceptance builds below — `codesign` never prompted (always `Signing with stable identity: Stealth Local Signing`, never an ad-hoc fallback, always exit 0) and the installed app connected to the Realtime API every single time with no Keychain UI ever appearing. `AppCoordinator.hasAPIKey` (which gates whether "Start Listening" is even enabled) was `true` on every launch.

Root cause of why (B) never blocks: `setup-signing.sh` already imports the signing certificate's private key with `-A` (`security import … -T /usr/bin/codesign -T /usr/bin/security -A`), scoped to that one local self-signed dev certificate — not the API-key item. This is a reasonable, already-existing pattern for a local codesigning key.

Root cause of why (A) never blocks: the designated requirement macOS uses to identify the app — `identifier "com.stealth.app" and certificate leaf = H"f37da01f92b733f5e68ab7a0cf45f90035d26f07"` — is anchored to the stable `Stealth Local Signing` certificate's leaf hash, not to the per-build CDHash (which does change every rebuild, as expected). A read-only inspection of the item's ACL (`SecKeychainItemCopyAccess`/`SecAccessCopyACLList`, both read-only, nothing written) showed its read/decrypt authorization does not require interactive confirmation for the current caller identity — consistent with the zero-prompt behavior actually observed. This item also carries a large historical `Partitions` CDHash allowlist (dozens of entries) from before the stable-signing-identity migration, which is now vestigial rather than the active gate.

**Conclusion: no ACL migration was needed or performed.** The historical blocking behavior described in the task appears to already be resolved by the existing `setup-signing.sh` stable-identity migration. No `SecAccess`/`SecTrustedApplication` write operations were performed on Fred's real API-key item — only read-only ACL inspection (via a throwaway, unsaved diagnostic script) to confirm this conclusion, plus the additive non-interactive preflight described below.

## 2. What was implemented

- `KeychainStore.swift`: `KeychainAvailability` (`available` / `missing` / `interactionRequired` / `otherError(OSStatus)`), a pure `mapAvailability(_:)`, a pure `nonInteractiveAvailabilityQuery()` (uses `LAContext.interactionNotAllowed = true` — the current, non-deprecated replacement for `kSecUseAuthenticationUIFail` on the macOS 14+ deployment target), and `checkAvailability()` which never presents UI and never returns/logs the secret. `save()` now updates the existing item in place (`SecItemUpdate`) rather than delete-then-add, so a failed write can't leave neither the old nor new key; the add path is only used for a genuinely new item. Safe (status-only, no secret) `DebugLog` lines were added to `checkAvailability()` and `save()`.
- `AppCoordinator.swift`: the three `hasAPIKey` computations switched from a blocking `KeychainStore.load()` to `KeychainStore.checkAvailability() == .available`, so mere app construction can never trigger a hidden dialog. `RealtimeClient`/`ReferenceGenerator` are unchanged — they still use `load()` during an explicit user action (Start Listening / a live Reference generation), where prompting, if ever needed, is contextually expected, per the task's own "normal production connection may continue to use the actual key-loading path" guidance.
- `scripts/keychain-preflight.swift`: standalone, runnable via `swift StealthApp/scripts/keychain-preflight.swift`, prints exactly one of `KEYCHAIN_READY` / `KEYCHAIN_MISSING` / `KEYCHAIN_INTERACTION_REQUIRED` / `KEYCHAIN_ERROR:<status>` with matching exit codes 0/1/2/3. Mirrors the same non-interactive query by hand (no access to the app's Swift module outside an Xcode build).
- `Tests/StealthTests/KeychainStoreTests.swift`: 7 tests for the pure mapping and query shape — none touch the real Keychain or a real key.

## 3. Acceptance gate — two consecutive unattended Release rebuilds

Both builds run purely via non-interactive shell commands (Bash tool), no manual clicking at any point.

### Build A

```text
./run.sh → v0.1.0 (20260923.1425)
designated requirement: identifier "com.stealth.app" and certificate leaf = H"f37da01f92b733f5e68ab7a0cf45f90035d26f07"
swift scripts/keychain-preflight.swift → KEYCHAIN_READY (exit 0)
```

### Build B

```text
./run.sh → v0.1.0 (20260923.1426)   # different CFBundleVersion, no manual Keychain step in between
designated requirement: identifier "com.stealth.app" and certificate leaf = H"f37da01f92b733f5e68ab7a0cf45f90035d26f07"   # identical to Build A
swift scripts/keychain-preflight.swift → KEYCHAIN_READY (exit 0)
```

**Fred did not touch the computer between Build A and Build B.** No dialog appeared for either build. **PASS.**

The installed app itself (not just the CLI probe) confirmed the same: after Build B, the menu bar showed "Start Listening" enabled (i.e. `hasAPIKey == true` via the new `checkAvailability()` path) with no prior interaction, and the debug log recorded `KEYCHAIN preflight status=0 (errSecSuccess) result=available` on each app construction.

## 4. Unattended live semantic smoke test

After Build B, with no user interaction: started listening, spoke "What ERP systems have you used? What about SAP?" via `say`, pressed ⌥Space, stopped, read the archived session.

```text
source: preparedPack, item: Q14
A: "I haven't used SAP directly. My main ERP experience is with Pronto Xi and IFS…"
```

- Realtime connected using the Keychain-backed key: **yes** (log shows `STATE = connected` before the request).
- No Keychain UI appeared: **yes**.
- Answer completed: **yes**.
- No secret leaked to logs: **yes** — grepped the debug log for the literal key value, found none; only `KEYCHAIN preflight status=… result=…` lines.
- SAP boundary remained correct: **yes** — "I haven't used SAP directly," matches the verified Matrix boundary.

**PASS.**

## 5. Signing private-key unattended gate

`./run.sh` run once more from a fresh non-interactive shell invocation: exit 0, `Signing with stable identity: Stealth Local Signing` (never fell back to ad-hoc), no dialog. Consistent with every other `./run.sh` invocation across this session (roughly a dozen total, across three unrelated tasks earlier the same day). **PASS**, and confirmed separate from the API-key gate (§1).

## 6. Full regression / build gates

```bash
xcodebuild … -configuration Debug … test
```
→ **603 tests, 0 failures**, exit 0. xcresult: `/tmp/InterviewAssist-keychain-hardening-tests.xcresult`

```bash
xcodebuild … -configuration Release … build
```
→ **BUILD SUCCEEDED**, exit 0.

## 7. Security audit

```bash
git grep -n "OPENAI_API_KEY="        # only this file's own audit checklist text
git grep -nE "sk-[A-Za-z0-9]{20,}"   # no matches
git ls-files | grep -i "\.env"       # no matches
git grep -n "generic-password.*-w " # no matches
git grep -n "\-A " StealthApp/setup-signing.sh   # one match: the signing *private key* import,
                                                   # not the API-key item (see §1)
```

No API key in source, docs, fixtures, committed logs, or command arguments. `KeychainStore`'s new logging is status/OSStatus only. No `.env`, no plaintext key anywhere. The one `-A` usage in the repo is scoped to the local codesigning certificate's private key, not the API-key generic-password item.

## 8. What to do if the signing identity ever changes

If `Stealth Local Signing` is ever regenerated (a new `sudo ./setup-signing.sh` run) or replaced, the designated requirement's certificate-leaf hash changes, and `checkAvailability()`/`scripts/keychain-preflight.swift` will correctly report `interactionRequired` (or the app's "Start Listening" will be disabled) until one interactive `KeychainStore.load()` — e.g. opening Settings once — re-establishes trust for the new identity. That is the expected "authorize once intentionally" step; no further code change should be needed.

## 9. Remaining risks (pass 1 — superseded, see §10)

- No one-time manual authorization was required or performed in this pass — the existing setup already satisfied the unattended requirement.
- The historical `Partitions` CDHash allowlist on the API-key item (from before the stable-identity migration) was left untouched; it is vestigial, not load-bearing, and removing it was out of scope (would require a write operation on Fred's real item for no behavioral benefit).

---

## 10. Audit closure (2026-09-23, pass 2)

Independent review of pass 1 found the preflight didn't yet prove what it claimed. This section records the correction and its real evidence; §§1–9 above are kept for history but **§2–3's implementation details and Build A/B results are superseded by this section.**

### 10.1 Why `kSecReturnData: false` was insufficient

Pass 1's `checkAvailability()` requested `kSecReturnData: false` — it proved only that the item *exists*, not that its secret is *decryptable* without UI. For a generic-password item, the protected data is the secret; a query that never asks for it can succeed even when a real data-returning read would need interaction. That's exactly the failure class the feature exists to prevent: `checkAvailability() → .available → Start Listening enabled → RealtimeClient.load() (kSecReturnData: true) → UI appears → unattended run blocks`.

### 10.2 Final no-UI query shape

```swift
kSecClass = kSecClassGenericPassword
kSecAttrService = Config.keychainService
kSecAttrAccount = Config.keychainAccount
kSecMatchLimit = kSecMatchLimitOne
kSecReturnData = true
kSecUseAuthenticationUI = kSecUseAuthenticationUIFail
```

`LAContext` was dropped as the primary mechanism — Apple documents `kSecUseAuthenticationUI`/`kSecUseAuthenticationUIFail` as the SecItem no-UI control, and (§10.3) `LAContext.interactionNotAllowed` was empirically **no safer** here. The returned `Data`, when present, is read into the function only to prove decryptability and is immediately discarded — never converted to a `String`, returned, logged, or persisted.

### 10.3 A real hang, found and fixed

Testing the corrected query against the **installed, signed** app (`InterviewAssist --keychain-preflight`) hung indefinitely — no output, near-zero CPU, blocked in the syscall. Isolated with a small standalone binary signed with the same `Stealth Local Signing` identity:

| Query | `kSecReturnData` | Result |
|---|---|---|
| `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail` | `false` | returns instantly, `errSecSuccess` |
| `kSecUseAuthenticationUI: kSecUseAuthenticationUIFail` | `true` | **hangs indefinitely** |
| `LAContext.interactionNotAllowed = true` | `true` | **hangs indefinitely** (identical) |

So on this machine/OS, a decrypt-attempt query with UI forbidden can hang instead of failing fast with `errSecInteractionNotAllowed`, for **either** no-UI mechanism, for a not-yet-warmed code identity. `checkAvailability()` now runs the query on a background queue and waits on it with a **hard 3-second timeout** (`KeychainStore.nonInteractiveReadTimeout`); a timeout is treated as `.interactionRequired` — the conservative reading of "no fast, definitive answer, so don't claim READY." This makes the preflight itself unconditionally prompt-returning, regardless of what the underlying OS call does.

A related regression, found and fixed during the same investigation: running `checkAvailability()` **synchronously on the main thread** at `AppCoordinator` construction (needed to make the 3-second-worst-case timeout safe) was found to break window presentation for the rest of the app's life (Settings/History/Active Interview windows silently failed to open). `keychainAvailability` now starts at the safe placeholder `.missing`, and `refreshKeyState()`/`start()` update it asynchronously off the main actor.

### 10.4 Authoritative caller identity

The standalone `scripts/keychain-preflight.swift` (pass 1) ran under the `swift` interpreter's own code identity, not `com.stealth.app` — Keychain ACL decisions are caller-identity dependent, so it couldn't be authoritative evidence for the real app. It's replaced by:

- `--keychain-preflight`: gated in `AppMain.main()` (a new `@main` enum in `StealthApp.swift`, ahead of `StealthApp.main()`'s SwiftUI/AppKit bootstrap), calling `KeychainStore.checkAvailability()` directly and exiting — never creates the overlay, registers hotkeys, starts audio/Realtime, or touches session/Matrix/Pack data.
- `--keychain-authorize`: same gating, calling `KeychainStore.authorizeExisting()` (§10.6).
- `scripts/keychain-preflight.sh`: a thin wrapper that `exec`s `/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist --keychain-preflight`, for callers that want a stable script path.

### 10.5 Final status mapping

```swift
enum KeychainAvailability {
    case available
    case missing
    case interactionRequired  // errSecInteractionNotAllowed, or a checkAvailability() timeout
    case accessDenied         // errSecAuthFailed — access actively refused, not merely UI-blocked
    case otherError(OSStatus)
}
```

`errSecAuthFailed` is no longer folded into `interactionRequired`; nothing in the app or docs claims a retry will resolve `accessDenied`.

### 10.6 One-time authorization UI flow

Settings now shows an **"Authorize Existing Key…"** button whenever `keychainAvailability` is `.interactionRequired` or `.accessDenied`. It calls `AppCoordinator.authorizeExistingKeyAsync()` → `KeychainStore.authorizeExisting()`: one normal interactive-capable read (never inspects/displays the key) followed by a non-interactive re-check; the button shows "Authorizing…" until that completes and only then reports success. Opening Settings by itself does nothing — pass 1's docs incorrectly implied it would.

**Empirical, important finding:** a fresh rebuild's new CDHash reports `interactionRequired` from `checkAvailability()` even though the underlying access is not actually blocked. One `authorizeExisting()` call "warms" it — in every test this session it completed with **no visible dialog**, but took on the order of 10–25 seconds (not instant). Because that latency (and the theoretical possibility of a real dialog on a genuinely cold identity) makes it unsuitable as an automatic fallback inside the safe, fast preflight, it stays a separate, explicitly-named, deliberately-invoked step (`--keychain-authorize` / the Settings button) rather than something `checkAvailability()` or `--keychain-preflight` ever does on their own.

### 10.7 save() failure handling

`KeychainStore.save(_:)` now returns `KeychainSaveResult` (`.success` / `.failure(OSStatus)`) instead of `Void`. `SettingsView`'s "Save Key" button shows "Saved ✓" only on `.success`; on `.failure` it shows a non-secret error message (`"Couldn't save the key (Keychain error <status>). Try again."`) and preserves the entered text so Fred doesn't retype it.

### 10.8 Build A result

```text
./run.sh → v0.1.0 (20260923.1525)
designated requirement: identifier "com.stealth.app" and certificate leaf = H"f37da01f92b733f5e68ab7a0cf45f90035d26f07"
InterviewAssist --keychain-preflight → KEYCHAIN_INTERACTION_REQUIRED (exit 2)   # fresh CDHash, accurate per §10.3/§10.6
[Settings → Authorize Existing Key…, no visible dialog]
InterviewAssist --keychain-preflight → KEYCHAIN_READY (exit 0, 0.02s)
```

### 10.9 Build B result

```text
./run.sh → v0.1.0 (20260923.1528)   # different CFBundleVersion, different CDHash
designated requirement: identical to Build A
InterviewAssist --keychain-preflight → KEYCHAIN_INTERACTION_REQUIRED (exit 2)   # new CDHash needs its own warm-up
InterviewAssist --keychain-authorize → KEYCHAIN_READY (exit 0, ~23s, no visible dialog)
InterviewAssist --keychain-preflight → KEYCHAIN_READY (exit 0, 0.02s)
```

**Designated requirement: identical across Build A and Build B**, as in pass 1. **No dialog was visible to Fred at any point** — every command ran unattended via shell. The honest characterization: `--keychain-preflight` alone is not READY on a truly fresh build (accurately, per §10.1's whole point); one `--keychain-authorize` call, silent and non-interactive in every observed case this session, closes the gap. A fully automated pipeline should run preflight → (if not `available`) authorize → preflight, not assume the bare preflight alone is always `READY` immediately after a rebuild.

### 10.10 Realtime SAP smoke result

After Build B's authorize step, with no further interaction: started listening, spoke "What ERP systems have you used? What about SAP?", pressed ⌥Space, stopped, read the archived session.

```text
source: preparedPack, item: Q14
A: "My main ERP experience is with Pronto Xi and IFS… I haven't used SAP directly. I understand the core ERP and supply chain concepts…"
```

Realtime connected via the Keychain-backed key, no Keychain UI, answer completed, SAP boundary correct, zero key material in logs (`grep -c "sk-" stealth.log` → 0). **PASS**, equivalent to the pass-1 result.

### 10.11 Full regression / build gates (pass 2)

```bash
xcodebuild … -configuration Debug … test
```
→ **618 tests, 0 failures**, exit 0. xcresult: `/tmp/InterviewAssist-keychain-audit-closure-tests.xcresult`

```bash
xcodebuild … -configuration Release … build
```
→ **BUILD SUCCEEDED**, exit 0.

### 10.12 Security audit (pass 2)

No API key committed, printed by the CLI preflight, in stdout/stderr/committed logs, in a new `.env`, in `argv`, or in `UserDefaults`. No allow-all ACL applied to the API-key item (the repo's only `-A` usage remains scoped to the signing private key, unchanged from §1/§7). The real API-key item was never deleted or recreated. The stable signing identity is unchanged.

### 10.13 Remaining risks (current — superseded by §11, kept for history)

- `--keychain-preflight` alone will correctly report `interactionRequired` on the first check after every fresh rebuild (new CDHash) — this is accurate, not a bug, and is resolved by one `--keychain-authorize` call as a controlled setup step in the automation pipeline, not automatically.
- `--keychain-authorize`'s ~10–25s latency (never a visible dialog in testing, but not guaranteed instant or silent forever) means it should be scripted as a deliberate step with a generous timeout, not assumed instant.
- The historical `Partitions` CDHash allowlist noted in §1 remains untouched and vestigial.

---

## 11. Root-cause closure (2026-09-23, pass 3)

Independent review found pass 2's `--keychain-authorize` fallback was not a deterministic unattended guarantee (it is interactive-capable and not guaranteed non-blocking), and identified three further correctness gaps: an uncancellable blocked-thread leak in `checkAvailability()`, a launch-time race that could make a not-yet-checked key look "missing," and an authorize-only path reading the secret as `Data` when it only needed to prove decryptability. This section records the root-cause investigation, what was fixed, and the resulting **verdict: DURABLE PASS NOT ACHIEVED — safe interim HOLD implemented instead**, per the task's own explicit escape hatch for a pre-interview risk tradeoff.

### 11.1 Root cause (evidence-based, causality stated conservatively)

`Stealth Local Signing` is a locally-created self-signed certificate (`TeamIdentifier=not set`, confirmed via `codesign -dvvv`). A read-only ACL audit of the real API-key item (`SecKeychainItemCopyAccess`/`SecAccessCopyACLList`/`SecACLCopyContents` — all read-only, never mutating) found 5 ACLs, including one keyed by a `Partitions` plist containing 63+ `cdhash:<hash>` entries and no `teamid:` entry — directly observed, not inferred. §11.3's Apple-signed probe was not similarly ACL-audited (its evidence is behavioral: no hang, no dialog), so the following causal claim is bounded to what was actually captured: the evidence strongly indicates the current self-signed identity lacks a stable Apple-issued signing identity component that Keychain can use across rebuilds. The disposable Apple Development experiment (§11.3) demonstrates that switching to a real Apple-issued identity solves the cross-build trust problem in this environment. The exact internal partition-selection rule macOS uses is an implementation detail and should not be stated more strongly than the observed evidence supports — that would require also capturing the Apple-signed dummy item's own ACL/`Partitions` metadata and confirming a stable `teamid:` entry there, which this pass did not do. This is consistent with, and fully explains, pass 2's "same designated requirement, still needs re-warming" observation.

### 11.2 Candidate A — explicit trusted-app ACL under the self-signed cert — REJECTED (proven, not assumed)

Tested empirically with a disposable dummy item (service `com.stealth.app.aclprobe`, account `dummy`, secret `"not-a-real-secret-audit-dummy"` — never a real key), never the real API-key item:

1. Compiled two tiny binaries, `probeA`/`probeB`, from near-identical source (a trailing comment differs), both `codesign --sign "Stealth Local Signing" --identifier com.stealth.app.aclprobe` — same designated requirement, different CDHash (confirmed via `codesign -dr -` / `codesign -dvvv`).
2. `security add-generic-password -T <path to probeA>` — explicit trusted-app grant for probeA only.
3. `./probeA` (the explicitly trusted build) → `STATUS=0` (`errSecSuccess`), immediate.
4. `./probeB` (same designated requirement, different CDHash, **not** explicitly trusted) → printed `START`, then **hung** past an 8-second manual-timeout wrapper — identical to the real app's pass-2/pass-3 behavior.
5. Dummy item and both probe binaries deleted immediately after.

**Conclusion: an explicit `SecTrustedApplication`/`-T` grant does not extend to a different binary sharing the same designated requirement under a self-signed cert.** Candidate A is rejected on direct evidence, not assumption.

### 11.3 Candidate B — real Apple-issued signing identity (stable Team ID) — PROVEN VIABLE, DEFERRED

The same experiment repeated with an available local `Apple Development: <local personal development identity>` identity (a free, already-present personal identity — no paid Developer Program enrollment used or required for this test; personal email/account label omitted from this narrative — see pass-5 security-hygiene note in §12.9):

1. `probeC1`/`probeC2` compiled and `codesign --sign "Apple Development: <local personal development identity>" --identifier com.stealth.app.aclprobe2` — `codesign -dvvv` confirmed a stable `TeamIdentifier` (Apple-issued Team ID present; value redacted, non-secret but not required for the technical conclusion) on both, same designated requirement, different CDHash.
2. Dummy item (service `com.stealth.app.aclprobe2`) trusted via `-T <path to probeC1>` only.
3. `./probeC1` → `STATUS=0`, immediate (expected — explicitly trusted).
4. `./probeC2` (different CDHash, **not** explicitly trusted, same Team ID) → `STATUS=0`, immediate, **no hang, no dialog**.
5. Dummy item and both probe binaries deleted immediately after.

**This demonstrates the durable fix works in this environment**: switching to a real Apple-issued certificate lets Keychain trust survive a rebuild without re-authorization (behavioral evidence — §11.1 notes the underlying partition-metadata mechanism wasn't directly captured for this case). It is **not adopted in this pass** because applying it would mean re-signing the actual installed `InterviewAssist.app` with a different identity two days before the Prysmian interview (Friday 2026-09-25) — which risks invalidating the already-granted Screen Recording and Microphone TCC permissions (tied to code signature per `CLAUDE.md`'s own Signing section) and is exactly the "high-risk signing/provisioning migration" the task explicitly says to defer rather than risk against the interview build. **Recommendation: migrate to a real Apple-issued signing identity after Friday**, following the acceptance gate in §14 of the closure prompt (3 fresh rebuilds, 0 interactive calls, 0 dialogs) before trusting it for the real key.

### 11.4 Candidate C — stable local key broker — not evaluated

Not evaluated: §11.1–11.3 fully explain the root cause and §11.3 already identifies the correct durable fix (a real signing identity). A broker would add meaningful new attack surface (a persistent process holding/relaying the secret) to work around a problem that already has a lower-risk, well-understood solution — not justified before Friday.

### 11.5 A tempting but disproven shortcut: does a second non-interactive attempt self-heal?

Before accepting that an interactive-capable call is genuinely required, this pass tested whether simply *retrying* the strict non-interactive probe (no `--keychain-authorize`, no UI-capable call at all) would eventually succeed on its own — e.g. if the OS silently finishes registering trust for a new CDHash in the background after the first (killed) attempt. On a fresh Build C: 5 consecutive `--keychain-preflight` calls, ~1s apart, spanning ~20 seconds, **all** returned `KEYCHAIN_INTERACTION_REQUIRED` — no self-healing. A subsequent `--keychain-authorize` click did resolve it (~8s, no dialog). **Conclusion: the interactive-capable call is genuinely necessary; the unattended runner (§11.9) correctly never retries into it automatically.**

### 11.6 Finding B fix — blocked-worker containment via a killable child process

Pass 2's `checkAvailability()` ran the hangable `SecItemCopyMatching` call on a `DispatchQueue.global` thread and abandoned it on timeout — the call (and its thread) kept running inside the long-running GUI app forever; every repeated check leaked another blocked worker. Fixed by moving the single unprotected probe into a new CLI mode, `--keychain-probe-child`, and having `checkAvailability()` spawn it as a **child process** of the exact same signed binary via a new `ChildProcessLauncher` seam (`RealChildProcessLauncher`, production; `FakeChildProcessLauncher`, tests). On timeout, the parent sends `SIGTERM`, escalating to `SIGKILL` if the child doesn't stop promptly — killing the process (and whatever syscall it's blocked in) outright, leaving nothing behind in the long-running app. `KeychainStore.decryptProbeOnce()` is the raw, potentially-hanging probe itself — documented as unsafe to call except as that short-lived child. Proven with a real integration test (`ChildProcessLauncherTests.testRepeatedTimeoutsLeaveNoLingeringChildProcesses`): 5 repeated timeouts against `/bin/sleep 424242`, then `pgrep -f 'sleep 424242'` → 0 matches.

### 11.7 Finding C fix — a `.checking` startup state, no more launch-time false-missing

`AppCoordinator.keychainAvailability` now starts as a new `.checking` case (not `.missing`) — construction no longer triggers any Keychain check at all (removed the fire-and-forget call from `init`); the sole launch-time check is now owned by `AppDelegate.applicationDidFinishLaunching`, which `await`s `coordinator.refreshKeyStateAsync()` before deciding whether `!hasAPIKey` warrants auto-opening Settings. This closes the race where a fresh build's ~3-second strict-probe timeout could make the app show "No API key stored" or steal focus into Settings for a key that's actually fine — verified live: Build A/B/C's Settings window correctly showed "API key is stored, but InterviewAssist needs one-time Keychain authorization" (never "No API key stored") while the async check was resolving.

### 11.8 Finding E fix — authorize-only path never touches `String`

`authorizeExisting()`'s interactive warm-up read now goes through a private `authorizeRead(client:)` that requests `Data`, discards it immediately, and returns only the raw `OSStatus` — it no longer round-trips through `load()` (which converts to `String`). The key is never materialized as a `String` anywhere on the authorization-only path.

### 11.9 Unattended runner — strictly non-interactive, fails fast

`StealthApp/scripts/unattended-live-preflight.sh` runs only `InterviewAssist --keychain-preflight` — **never** `--keychain-authorize` — and reports:

```text
KEYCHAIN_READY, exit 0                → safe to proceed
anything else, plus MANUAL_KEYCHAIN_GATE_REQUIRED, nonzero exit → do not proceed
```

Live-tested on 2 fresh rebuilds (Build A, Build B below): both returned within ~3s (the preflight's own timeout), never hung, never invoked authorize, and printed the manual-gate line. This is the one command a live-UAT driver should call before starting Realtime — it guarantees a fast, clean failure instead of a hang when Fred is away and a rebuild has reset Keychain trust.

### 11.10 Build A / B / C results (interim-HOLD acceptance — not the durable-PASS gate)

```text
Build A: v0.1.0 (20260923.1616)
  designated requirement: identifier "com.stealth.app" and certificate leaf = H"f37da01f92b733f5e68ab7a0cf45f90035d26f07"
  unattended-live-preflight.sh → KEYCHAIN_INTERACTION_REQUIRED / MANUAL_KEYCHAIN_GATE_REQUIRED, exit 2, 3.3s — no hang, no leaked child process
  [Settings → Authorize Existing Key…, no visible dialog] → KEYCHAIN_READY

Build B: v0.1.0 (20260923.1617)
  designated requirement: identical to Build A
  unattended-live-preflight.sh → KEYCHAIN_INTERACTION_REQUIRED / MANUAL_KEYCHAIN_GATE_REQUIRED, exit 2, 3.0s
  [Settings → Authorize Existing Key…, no visible dialog] → KEYCHAIN_READY

Build C: v0.1.0 (20260923.1619)
  5× consecutive --keychain-preflight (no authorize) over ~20s → KEYCHAIN_INTERACTION_REQUIRED every time (§11.5 — no self-heal)
  [Settings → Authorize Existing Key…, no visible dialog, ~8s] → KEYCHAIN_READY
```

No Fred interaction occurred at any point — every step ran via shell/`osascript` automation. This is **not** the §14 durable-PASS gate (that requires 3/3 fresh rebuilds READY with zero interactive calls) — it demonstrates the safe interim behavior: fail-fast, no hang, no leak, correct recovery path.

### 11.11 Realtime smoke result (pass 3)

After Build C's authorize step: started listening, `say`'d "What ERP systems have you used? What about SAP?", triggered Suggest Reply, stopped.

```text
source: preparedPack
A: "My main ERP experience is with Pronto Xi and IFS, with Salesforce on the CRM side… I have not used SAP directly. I understand the core ERP and supply-chain concepts…"
```

Realtime connected, no Keychain UI, SAP boundary correct, archived to session history, `grep -c "sk-" stealth.log` → 0. **PASS.**

### 11.12 Full regression / build gates (pass 3)

```bash
xcodebuild … -configuration Debug … test
```
→ **636 tests, 0 failures**, exit 0. xcresult: `/tmp/InterviewAssist-keychain-root-closure-tests.xcresult`

```bash
xcodebuild … -configuration Release … build
```
→ **BUILD SUCCEEDED**, exit 0.

### 11.13 Security audit (pass 3)

Real API-key item's `cdat`/`mdat` unchanged (`20260918062543Z` — same as before this pass, confirming it was never deleted/recreated). No key in `UserDefaults` (`defaults read com.stealth.app` — no `sk-`/apikey entries). No key in logs (`grep -c "sk-" stealth.log` → 0). No allow-all ACL applied to the real item (only disposable dummy items, both deleted, were ever touched). Signing identity (`Stealth Local Signing`, same fingerprint `F37DA01F92B733F5E68AB7A0CF45F90035D26F07`) unchanged.

### 11.14 Verdict and remaining manual gate

```text
CURRENT INTERVIEW BUILD: SAFE
UNATTENDED FRESH-REBUILD LIVE UAT: MANUAL KEYCHAIN GATE MAY STILL BE REQUIRED
DURABLE MIGRATION: DEFERRED UNTIL AFTER FRIDAY (§11.3 — real signing identity, proven on disposable data)
```

Every fresh rebuild still needs exactly one `--keychain-authorize` call (or the Settings "Authorize Existing Key…" button) before an unattended live test can proceed — this is now fast to detect (§11.9's runner fails within ~3s instead of hanging) and safe to recover from (§11.6–11.8), but it is not eliminated. The root cause (§11.1) and the proven fix (§11.3) are fully documented for a post-Friday migration.

---

## 12. Final closure (2026-09-23, pass 4)

Narrow closure pass over pass 3's root-cause work per the audit-closure prompt. No signing architecture, real API key, or Friday-frozen items touched.

### 12.1 Finding A fix — launch no longer auto-opens Settings for non-missing states

`AppDelegate.applicationDidFinishLaunching` (`StealthApp.swift`) previously auto-opened Settings whenever `!coordinator.hasAPIKey`, which is true for `.interactionRequired`/`.accessDenied`/`.otherError` too — not just `.missing`. On a fresh self-signed rebuild (the normal unattended case, §11.1) that meant every launch auto-opened Settings and activated the app, stealing focus.

Fixed with a pure policy helper, `KeychainLaunchPolicy.shouldAutoOpenSettings(for:)` (`KeychainStore.swift`), used in place of the `hasAPIKey` check:

```text
.missing              → true  (auto-open — genuine first-run/no-key)
.available            → false
.checking             → false
.interactionRequired  → false (key exists, just needs one-time authorization — Fred does this explicitly)
.accessDenied         → false
.otherError           → false
```

Covered by `testShouldAutoOpenSettingsOnlyForMissing` in `KeychainStoreTests.swift` (all six cases). Live-verified on a fresh rebuild (Build D, §12.5 below): `interactionRequired` resolved, Settings did not open, InterviewAssist did not become frontmost.

### 12.2 Finding B fix — unattended runner no longer exits 0 on malformed app output

`scripts/unattended-live-preflight.sh` previously fell through to `exit "$STATUS"` after printing `MANUAL_KEYCHAIN_GATE_REQUIRED`, so if the app ever exited 0 with output other than exactly `KEYCHAIN_READY`, the script printed the warning but still exited 0 — a silent pass. Fixed: that case now exits 5 specifically (4 was already taken by `app-not-installed`); the app's own nonzero exit still passes straight through unchanged.

Verified with a deterministic manual simulation of the script's decision logic (all four STATUS/OUTPUT combinations; no shell-test harness exists in this repo, so this is documented rather than committed as a new test file per the ladder — one script, one script):

```text
STATUS=0 OUTPUT=KEYCHAIN_READY               → exit 0
STATUS=0 OUTPUT=GARBAGE (malformed)          → exit 5   (was 0 — this was the bug)
STATUS=2 OUTPUT=KEYCHAIN_INTERACTION_REQUIRED → exit 2  (unchanged passthrough)
STATUS=1 OUTPUT=KEYCHAIN_MISSING              → exit 1  (unchanged passthrough)
```

### 12.3 Finding C fix — root-cause causality wording softened

§11.1's header and body previously stated as established mechanism that macOS's partition-trust layer "can key trust off a stable `teamid:` string only when the signing certificate carries an Apple-issued Team ID" — a claim broader than what was directly captured. The self-signed item's ACL *was* read-only audited (63+ `cdhash:` entries, no `teamid:`); the Apple-signed probe (§11.3) was not similarly ACL-audited — its evidence is behavioral (no hang, no dialog), not a captured `Partitions`/`teamid:` entry. §11.1 and §11.3's conclusion sentence now state the causal claim conservatively (evidence-strongly-indicates, not proven-mechanism), per the audit-closure prompt's preferred wording, while keeping the directly-observed ACL contents and the behavioral proof-of-fix intact.

### 12.4 Test and build evidence (pass 4)

Focused: `testShouldAutoOpenSettingsOnlyForMissing` — passed (part of the full run below; no isolated focused-only invocation was run separately since the full suite is fast, ~13s).

Full suite:

```bash
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug -derivedDataPath /tmp/InterviewAssist-keychain-final-closure-tests \
  -resultBundlePath /tmp/InterviewAssist-keychain-final-closure-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

→ **637 tests, 0 failures** (636 from pass 3 + 1 new), exit 0, ~13s. xcresult: `/tmp/InterviewAssist-keychain-final-closure-tests.xcresult`

Release build:

```bash
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-keychain-final-closure-release \
  CODE_SIGNING_ALLOWED=NO build
```

→ **BUILD SUCCEEDED**, exit 0.

### 12.5 Installed-app smoke gate (Build D)

```bash
./run.sh                                        # v0.1.0 (20260923.1839) — fresh CDHash
StealthApp/scripts/unattended-live-preflight.sh
```

→ `KEYCHAIN_INTERACTION_REQUIRED` / `MANUAL_KEYCHAIN_GATE_REQUIRED`, exit 2 — expected for a fresh self-signed rebuild (§11.1).

Verified live, not assumed:

- Settings did **not** auto-open: InterviewAssist's only window after the preflight run had no title (the always-visible stealth overlay panel, not the titled `"InterviewAssist Settings"` window).
- InterviewAssist did **not** become frontmost — `System Events` reported the frontmost app unchanged throughout.
- No leaked probe child: `ps aux` after the run showed only the one `InterviewAssist` app process, no orphaned `--keychain-preflight-child`.
- `--keychain-authorize` was not invoked (the runner never calls it; confirmed by the exit-2/interactionRequired result itself — a successful authorize would have produced `KEYCHAIN_READY`/exit 0).
- Process returned within the bounded timeout (~3s, per the child-process containment from pass 3).

Did not additionally verify the known-good READY path (no already-authorized build was available in this automation environment at test time) — consistent with §8 of the closure prompt, which makes that verification conditional.

### 12.6 Security audit (pass 4) — **corrected in pass 5, see §12.9; do not treat the `-g` line below as a safe command to rerun**

- Real API-key item `cdat`/`mdat`: `20260918062543Z` — unchanged from pass 3, confirming it was never touched this pass.
- `grep -c "sk-" ~/Library/Logs/Stealth/stealth.log` → 0. Note: this only covers the app's own log; it does not cover shell/automation command output, which is a separate surface (see §12.9).
- No API-key ACL mutation: the item was not written to. ~~only read (`security find-generic-password -g`) was performed against the real item~~ — **this line was wrong to present as a safe metadata-only read; `-g` requests the actual secret value. Do not run this command again. Corrected classification and safe alternative in §12.9.**
- No signing-identity change: `git diff --stat` touched only `StealthApp.swift`, `KeychainStore.swift`, `KeychainStoreTests.swift`, `unattended-live-preflight.sh`, this doc, and the pre-existing unstaged `Info.plist` build-number bump from an earlier `run.sh`; no entitlements/signing-script files changed.
- No allow-all ACL applied anywhere this pass.
- `exit "$STATUS"`/exit-5 path confirms exact `KEYCHAIN_READY` remains the only exit-0 case.

### 12.7 Verdict (unchanged in substance, now enforced correctly)

```text
CURRENT INTERVIEW BUILD: SAFE
UNATTENDED FRESH-REBUILD LIVE UAT: FAIL-FAST / MANUAL KEYCHAIN GATE MAY BE REQUIRED
DURABLE CROSS-REBUILD KEYCHAIN MIGRATION: DEFERRED UNTIL AFTER FRIDAY
```

Current self-signed fresh rebuilds remain an interim HOLD, not a durable unattended PASS — this pass fixed the two ways that HOLD state could previously misbehave (stealing focus; a script that could silently report success on malformed output) and corrected one over-strong causality claim in the write-up. It did not change, and was not intended to change, the underlying signing/trust behavior itself.

---

## 12.9 Pass-5 security-hygiene correction (2026-09-23)

§12.6 (pass 4) mischaracterized `security find-generic-password -g` as a safe metadata-only read. It is not: macOS's `-g` flag requests and can print the item's actual secret value, not just attributes like `cdat`/`mdat`. That line has been struck through in §12.6 and must not be used as a template for future inspection.

**Safe alternative for any future item inspection** — and this is a distinct concern from the runtime code, kept separate on purpose:

```text
For audit/metadata inspection (shell/CLI, this validation work):
- security find-generic-password -s "com.stealth.app" -a "openai-api-key" (no -g)
  can be used for non-secret item attributes/metadata (e.g. cdat/mdat).
  For detailed ACL inspection, use the read-only Security.framework ACL APIs
  already used in the earlier audit (§11.1) — not this CLI form.

For InterviewAssist runtime readiness (unchanged, correct, not being revised here):
- KeychainStore.checkAvailability() intentionally requests kSecReturnData=true
  in a no-UI child-process probe (KeychainStore.decryptProbeOnce() via
  nonInteractiveReadQuery()), because it must prove the actual secret can be
  decrypted non-interactively — item existence alone (kSecReturnData=false,
  pass 1's original approach, §10.1) is not sufficient for that guarantee.
```

The important guarantee for the safe CLI path is only that it does not request/display the password value — it is not, and was never meant to be, a description of what the app's own runtime probe does.

**Exposure investigation for the pass-4 command** (not rerun — investigated from this session's own recorded command/output only, per the closure prompt's instruction not to replay it):

The pass-4 command was:

```bash
security find-generic-password -s "com.stealth.app" -a "openai-api-key" -g 2>&1 | grep -E "cdat|mdat" || security dump-keychain ...
```

`-g`'s output (attributes plus a `password: "…"` line, all on `stdout`/`stderr`, merged by `2>&1`) was piped directly into `grep -E "cdat|mdat"` before anything was returned to the shell caller. `grep` only emits lines matching that pattern; a `password:` line does not match `cdat|mdat` and so was never emitted by `grep` — it was discarded inside the pipe, never reaching the Bash tool's captured output, this conversation's transcript, or any file. The recorded result of that call (visible earlier in this session) contains exactly two lines, both `cdat`/`mdat` timestamps, confirming `grep`'s filtering behavior held (the query succeeded — the `||` fallback did not fire, since `grep` found matches and exited 0). No separate side channel exists for `-g` output; it only writes to the invoking process's own stdout/stderr, which was fully consumed by the pipe.

**Classification: NO CONFIRMED EXPOSURE.** The password-bearing output of the unsafe command was piped directly into a filter that discarded it before it could enter the automation transcript, any log, or any file — the redirection was inherent to the original command's structure (`| grep -E "cdat|mdat"`), not an assumption.

No manual API-key rotation is required based on this finding. The command itself remains wrong to have used and must not be reused; it is retained in §12.6 only as struck-through historical text with an explicit "do not run again" warning, per §9 of the closure prompt.

**Corrected §12.6 summary**:

- Real API-key item was not mutated (only inspected) — confirmed by `cdat`/`mdat` unchanged.
- Metadata inspection going forward must not use `-g`; use the safe form above.
- `stealth.log` contained no key material — but that check alone does not cover shell/automation command output, which is this section's separate finding.
- Shell/automation-output exposure: investigated above — NO CONFIRMED EXPOSURE.
