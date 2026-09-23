# Next Execute Prompt — Keychain Preflight Audit Closure

## Objective

Close the remaining correctness gaps in commit:

```text
f4cd6721febd1e312e36373319e6bf71924b7939
Harden Keychain access for unattended tests
```

The current machine did successfully complete two consecutive stable-signed Release rebuilds and a real unattended Realtime smoke test without a Keychain dialog. Preserve that success.

However, independent review found that the new *defensive preflight implementation* does not yet prove what its API and documentation claim. The current environment is working; the reusable unattended-preflight mechanism still needs one focused correction pass.

Do not redesign unrelated InterviewAssist systems.

---

## 1. Audit verdict

### Current-machine operational state

```text
PASS
```

The validation record provides credible evidence that, on the current Mac and current signing identity:

- `Stealth Local Signing` remained stable;
- the designated requirement stayed stable across consecutive rebuilds;
- `./run.sh` did not fall back to ad-hoc signing;
- two consecutive Release rebuilds completed without user Keychain interaction;
- a real Realtime SAP smoke test completed unattended.

Do not invalidate or remove this evidence.

### Defensive preflight implementation

```text
HOLD
```

The issues below must be fixed before `KEYCHAIN_READY` can be treated as proof that the OpenAI secret itself is readable without UI.

---

## 2. Finding A — current preflight checks item existence, not secret decryptability

Current code in:

```text
StealthApp/Sources/Stealth/Support/KeychainStore.swift
StealthApp/scripts/keychain-preflight.swift
```

uses:

```swift
kSecReturnData as String: false
```

while claiming:

```text
"The item exists and is readable without presenting authentication UI."
```

That claim is too strong.

For a generic-password item, the protected/decrypted secret is the item data. A query that does not request the data can succeed when the item can be located even though reading/decrypting the secret would require interaction.

Apple's Security documentation explicitly distinguishes password item data as secret/encrypted data and shows actual credential retrieval with `kSecReturnData = true`. Apple's Keychain guidance also notes that presence queries can behave differently from operations that require protected key material.

Therefore the current path can theoretically do this:

```text
checkAvailability()
→ errSecSuccess
→ .available
→ Start Listening enabled
→ RealtimeClient.load() requests kSecReturnData=true
→ macOS authorization UI appears
→ unattended test blocks
```

That is the exact class of failure this feature is intended to prevent.

### Required correction

The non-interactive app-owned preflight must actually attempt to read/decrypt the secret data while **forbidding authentication UI**.

Use an Apple-documented Security.framework non-interactive query.

Preferred query semantics:

```swift
kSecClass = kSecClassGenericPassword
kSecAttrService = Config.keychainService
kSecAttrAccount = Config.keychainAccount
kSecMatchLimit = kSecMatchLimitOne
kSecReturnData = true
kSecUseAuthenticationUI = kSecUseAuthenticationUIFail
```

You may keep an `LAContext` only if it is demonstrably necessary, but do not describe it as the replacement for `kSecUseAuthenticationUIFail`. Apple currently documents `kSecUseAuthenticationUI` with `kSecUseAuthenticationUIFail` as the mechanism that tells a SecItem query to fail rather than present UI.

The function may receive the returned `Data` internally because proving decryptability necessarily requires accessing the protected item. It must:

- immediately discard it;
- never convert it to a String;
- never return it;
- never log it;
- never persist it.

The public result remains status-only.

Rename comments/documentation so they accurately say:

```text
the secret was successfully decrypted/read without UI
```

not merely "the item exists".

---

## 3. Finding B — standalone Swift script is the wrong caller identity for ACL readiness

Current:

```text
StealthApp/scripts/keychain-preflight.swift
```

runs under the Swift interpreter process, not the installed signed:

```text
/Applications/InterviewAssist.app
identifier com.stealth.app
Stealth Local Signing designated requirement
```

Keychain trusted-application/ACL decisions are caller-identity dependent.

Therefore a standalone `swift ...` query cannot be authoritative evidence that the signed InterviewAssist executable can decrypt the item without interaction.

The current script is even less meaningful because it also uses `kSecReturnData=false`.

### Required correction

Make the authoritative unattended preflight run under the **installed InterviewAssist executable's own signed identity**.

Preferred design:

```text
/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist --keychain-preflight
```

The command-line mode must:

1. run before normal windows/overlay/hotkeys/audio startup;
2. call the corrected non-interactive decryptability probe;
3. print exactly one safe line:
   - KEYCHAIN_READY
   - KEYCHAIN_MISSING
   - KEYCHAIN_INTERACTION_REQUIRED
   - KEYCHAIN_ACCESS_DENIED
   - KEYCHAIN_ERROR:<OSStatus>
4. use deterministic exit codes;
5. terminate immediately;
6. never print/log/return the API key;
7. never show authentication UI.

A tiny wrapper shell script may invoke the installed binary if useful, but the actual SecItem call must occur in the signed InterviewAssist process.

Do not treat a standalone `swift` interpreter query as the acceptance gate.

---

## 4. Finding C — current recovery documentation describes a path that does not exist

Current validation/docs say a future signer change can be repaired by:

```text
one interactive KeychainStore.load() — e.g. opening Settings once
```

But current `SettingsView` does not call `KeychainStore.load()` when opened.

Also, `AppCoordinator.start()` now does:

```text
checkAvailability()
→ if not .available, return before RealtimeClient.load()
```

Once Finding A is corrected to a true non-interactive decryptability check, an `interactionRequired` result will prevent Start from ever reaching the normal interactive `load()`.

So the app currently lacks the documented one-time repair path.

### Required correction

Add an explicit, intentional repair action for an existing stored key.

Recommended Settings behavior:

```text
Key stored but authorization required.
[Authorize Existing Key…]
```

When clicked:

1. perform one normal interactive read of the existing Keychain item;
2. do not display the key;
3. discard it immediately after confirming success;
4. rerun the non-interactive decryptability probe;
5. report success only if the second probe returns READY;
6. otherwise show the safe failure state.

The action must be visible only when useful, for example `.interactionRequired` / `.accessDenied` as appropriate.

Do not force Fred to paste the API key again merely to repair ACL trust.

Do not silently present authorization UI at app launch.

---

## 5. Finding D — errSecAuthFailed should not automatically mean "interaction required"

Current mapping:

```swift
case errSecInteractionNotAllowed, errSecAuthFailed:
    return .interactionRequired
```

This conflates:

- "UI would have been required but was forbidden";
- "access/authentication failed".

Use precise semantics.

Recommended enum:

```swift
enum KeychainAvailability {
    case available
    case missing
    case interactionRequired
    case accessDenied
    case otherError(OSStatus)
}
```

At minimum:

```text
errSecInteractionNotAllowed → interactionRequired
errSecAuthFailed → accessDenied
```

If empirical behavior on the project's file-based Keychain proves a different mapping, document the exact observed status and why.

Do not claim an interactive retry will solve `errSecAuthFailed` unless verified.

---

## 6. Finding E — save() still reports no result to the UI

The move from:

```text
delete → add
```

to:

```text
update-in-place, add only if missing
```

is a good improvement and must be preserved.

But `KeychainStore.save(_:) -> Void` currently only logs the resulting OSStatus.

`SettingsView` then unconditionally shows:

```text
Saved ✓
```

after calling `save()`.

A failed update/add can therefore be shown to Fred as success.

### Required correction

Make save return a typed success/failure result.

For example:

```text
success
failure(OSStatus)
```

or a small `KeychainStoreError`.

Settings must:

- show Saved only after actual success;
- preserve the entered key on failure where safe/useful;
- show a non-secret error message;
- refresh Keychain state after successful write.

No secret in logs.

---

## 7. App startup/UI state

Do not reduce everything to a misleading Boolean when a more precise state is already available.

Current:

```swift
hasAPIKey = checkAvailability() == .available
```

causes `interactionRequired` to display:

```text
No API key — open Settings.
```

even when the key exists.

Keep `hasAPIKey` if the UI needs it, but retain the actual `KeychainAvailability` state so Settings/startup can distinguish:

```text
missing
authorization required
access denied
other error
ready
```

Suggested user-facing messages:

```text
missing:
No API key stored.

interactionRequired:
API key is stored, but InterviewAssist needs one-time Keychain authorization.

accessDenied:
API key is stored but Keychain access was denied.

other:
Keychain error <safe status>.
```

Do not expose the key itself.

---

## 8. Correct app-owned command-line preflight

Inspect `StealthApp.swift` and implement the smallest safe app-owned CLI mode.

Current app uses:

```swift
@main
struct StealthApp: App
@NSApplicationDelegateAdaptor(AppDelegate.self)
```

A valid implementation can detect:

```text
--keychain-preflight
```

early enough that no normal overlay/hotkey/audio/session startup occurs.

Acceptance for CLI mode:

```bash
/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist --keychain-preflight
```

must:

- execute under the signed app binary;
- output one status line;
- exit promptly;
- not create an overlay;
- not register hotkeys;
- not start Realtime;
- not touch session/Matrix/Pack data;
- not present UI;
- not expose the key.

If SwiftUI lifecycle makes early termination awkward, use a minimal explicit bootstrap that preserves normal app behavior. Do not create a second unsigned helper that defeats the caller-identity requirement.

---

## 9. Unit tests

Update/add focused tests.

Required:

### Query semantics

Assert the app-owned non-interactive read query contains:

```text
correct class
correct service
correct account
kSecMatchLimitOne
kSecReturnData = true
kSecUseAuthenticationUI = kSecUseAuthenticationUIFail
```

Do not assert `kSecReturnData=false`.

### Status mapping

Cover:

```text
errSecSuccess → available
errSecItemNotFound → missing
errSecInteractionNotAllowed → interactionRequired
errSecAuthFailed → accessDenied
other → otherError
```

### Save status

Cover update success, add-after-item-not-found success, and failure mapping through a small injectable Security client seam.

Tests must not touch Fred's real Keychain.

### CLI status formatting

Test status → stdout text / exit-code mapping as pure logic.

---

## 10. Real-Keychain test safety

Do not mutate the real API-key ACL just to simulate a failure unless absolutely necessary.

Do not delete the real API key.

Do not regenerate the signing certificate.

Do not alter the real signing identity.

For failure-state automated tests, inject SecItem status via a wrapper/seam.

The real Mac is currently in a working state; preserve it.

---

## 11. Acceptance gate — authoritative preflight

After building/installing with `./run.sh`, run:

```bash
/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist --keychain-preflight
```

Expected:

```text
KEYCHAIN_READY
exit 0
```

This app-owned command, not the standalone Swift interpreter, becomes the official preflight.

Then perform two consecutive Release rebuilds:

### Build A

```text
./run.sh
→ stable Stealth Local Signing
→ app-owned --keychain-preflight = READY
```

### Build B

```text
./run.sh
→ different CFBundleVersion
→ same designated requirement
→ app-owned --keychain-preflight = READY
→ no Fred interaction
```

Record exact output and designated requirement.

---

## 12. Realtime smoke test

After Build B, with no Keychain click after the rebuild:

```text
start listening
say "What ERP systems have you used? What about SAP?"
request Reply
capture completed answer
stop
```

Acceptance:

- Realtime connects;
- no Keychain UI;
- response completes;
- SAP boundary remains correct;
- key does not appear in logs.

This should remain equivalent to the successful test already recorded in the previous validation.

---

## 13. Explicit recovery-path validation

Because the real Keychain is already READY, do not break it just to force a dialog.

Validate the repair flow through injected/fake status tests:

```text
interactionRequired
→ Settings exposes Authorize Existing Key
→ interactive-authorize function invoked
→ post-authorization noninteractive probe required
→ UI only reports success when probe becomes available
```

If a safe throwaway temporary Keychain item/test key can exercise this without touching the real API-key item, that is optional.

Do not use the actual API key in a test fixture.

---

## 14. Full regression gate

Run:

```bash
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-keychain-audit-closure-tests \
       /tmp/InterviewAssist-keychain-audit-closure-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-keychain-audit-closure-tests \
  -resultBundlePath /tmp/InterviewAssist-keychain-audit-closure-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Required:

```text
exit 0
0 failures
```

Record test count/skips/xcresult.

---

## 15. Release gate

Run:

```bash
rm -rf /tmp/InterviewAssist-keychain-audit-closure-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-keychain-audit-closure-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Required: exit 0.

---

## 16. Documentation corrections

Correct statements introduced in the previous pass.

At minimum update:

```text
docs/ARCHITECTURE.md
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
README.md
```

Corrections must include:

1. authoritative preflight reads/decrypts the secret internally with UI forbidden, then discards it;
2. `kSecUseAuthenticationUIFail` is the explicit SecItem no-UI control;
3. standalone Swift interpreter is not the authoritative app-ACL probe;
4. Settings now has the real one-time authorization action;
5. opening Settings by itself was not previously sufficient;
6. `errSecAuthFailed` is not described as automatically equivalent to interaction-required;
7. previous current-machine two-build/live test remains valid evidence that the current environment was already working.

Do not rewrite unrelated architecture history.

---

## 17. Security audit

Verify:

- no API key committed;
- no secret printed by CLI preflight;
- no secret in stdout/stderr/logs;
- no new .env;
- no secret in argv;
- no secret in UserDefaults;
- no allow-all ACL applied to the API-key item;
- real API-key item not deleted/recreated;
- stable signing identity preserved.

Do not print the actual key during the audit.

---

## 18. Validation artifact

Append an audit-closure section to:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

or create a clearly linked closure document if that is cleaner.

Record:

- why `kSecReturnData=false` was insufficient;
- final app-owned preflight query shape;
- caller identity used;
- status mapping;
- recovery UI path;
- Build A result;
- Build B result;
- Build B designated requirement;
- whether any user interaction occurred;
- Realtime smoke result;
- full test count;
- Release result;
- remaining risks.

Only record evidence actually executed.

---

## 19. Scope guardrails

Do not modify:

```text
QuestionAssembler
QuestionRouter
KnowledgeRetriever
PromptBuilder answer policy
Realtime protocol/schema
audio/VAD
Interview Pack retrieval
Matrix truth
Reference truth policy
Prysmian pack content
```

unless compilation requires a trivial unrelated correction, in which case report it before expanding scope.

Preserve the `Prysmian` transcription hint and the current Friday interview readiness.

---

## 20. Commit / push

Work on `main`.

Suggested commit:

```text
Fix Keychain preflight semantics
```

Push `origin/main` after all executed gates pass.

---

## 21. Completion report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. exact reason old `kSecReturnData=false` preflight was insufficient;
5. final no-UI SecItem query shape;
6. whether `LAContext` remains and why;
7. authoritative preflight caller identity;
8. CLI command;
9. CLI READY output/exit code;
10. final status mapping;
11. one-time authorization UI flow;
12. save failure handling;
13. Build A result;
14. Build B result;
15. designated requirement equality;
16. whether Fred clicked anything between A/B;
17. Realtime SAP smoke result;
18. focused tests;
19. full XCTest count/result;
20. xcresult path;
21. Release build result;
22. security audit result;
23. documentation corrections;
24. remaining risks;
25. HEAD/origin-main sync;
26. working-tree status;
27. deviations.

Stop after this audit-closure report.
