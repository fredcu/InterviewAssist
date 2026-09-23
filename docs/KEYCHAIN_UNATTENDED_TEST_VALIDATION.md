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

### 10.13 Remaining risks (current)

- `--keychain-preflight` alone will correctly report `interactionRequired` on the first check after every fresh rebuild (new CDHash) — this is accurate, not a bug, and is resolved by one `--keychain-authorize` call as a controlled setup step in the automation pipeline, not automatically.
- `--keychain-authorize`'s ~10–25s latency (never a visible dialog in testing, but not guaranteed instant or silent forever) means it should be scripted as a deliberate step with a generous timeout, not assumed instant.
- The historical `Partitions` CDHash allowlist noted in §1 remains untouched and vestigial.
