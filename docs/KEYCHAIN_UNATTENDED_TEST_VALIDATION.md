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

## 9. Remaining risks

- No one-time manual authorization was required or performed in this pass — the existing setup already satisfied the unattended requirement.
- The historical `Partitions` CDHash allowlist on the API-key item (from before the stable-identity migration) was left untouched; it is vestigial, not load-bearing, and removing it was out of scope (would require a write operation on Fred's real item for no behavioral benefit).
