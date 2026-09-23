# Next Execute Prompt — Keychain Fail-Safe Final Audit Closure

## Objective

Perform one narrow final closure pass on the Keychain fail-safe work in:

```text
7313780b20f6cd43f0fe4b16715a6672548bc9b6
Make Keychain automation fail safe
```

The root-cause pass is substantially correct and the Friday interview build must now be treated as **frozen except for these small correctness/UX fixes**.

Do not reopen the signing architecture, do not migrate the real API key, and do not change the real signing identity before the Prysmian interview.

---

## 1. Audit verdict on 7313780

Accepted and must be preserved:

- strict decryptability probe uses the signed InterviewAssist binary;
- potentially hanging Security.framework read is contained in a killable child process;
- parent timeout kills the child rather than leaking blocked GCD workers;
- `.checking` is distinct from `.missing`;
- authorization-only path reads/discards Data and does not materialize the key as String;
- unattended runner never invokes `--keychain-authorize`;
- current self-signed build is honestly classified as interim HOLD, not durable unattended PASS;
- disposable experiments show an Apple-issued signing identity can provide cross-rebuild Keychain continuity;
- durable signing migration is deferred until after Friday;
- 636 tests / 0 failures and Release build evidence must remain intact.

Do not redesign these areas.

---

## 2. Finding A — AppDelegate can still steal focus after a fresh rebuild

Current launch logic in `StealthApp.swift` effectively does:

```swift
await coordinator.refreshKeyStateAsync()
if !coordinator.hasAPIKey {
    openSettings()
}
```

The new `.checking` state fixed the **false-missing** race, but this still auto-opens Settings when the real result is:

```text
interactionRequired
accessDenied
otherError
```

A fresh rebuild under the current self-signed identity is expected to resolve to `.interactionRequired`.

Therefore an unattended rebuild can still:

```text
launch InterviewAssist
→ wait for strict preflight
→ resolve interactionRequired
→ automatically open Settings
→ activate InterviewAssist
→ steal focus
```

That violates the intended unattended fail-safe behavior.

### Required fix

Auto-open Settings only for a genuine first-run/no-key condition:

```text
missing → auto-open Settings
available → do nothing
checking → do nothing
interactionRequired → do not auto-open
accessDenied → do not auto-open
otherError → do not auto-open
```

For non-missing failures, keep the safe status in the menu/status message and let Fred explicitly open Settings when present.

Do not automatically trigger `Authorize Existing Key…`.

### Testability

Extract a tiny pure policy helper if useful, for example:

```swift
KeychainLaunchPolicy.shouldAutoOpenSettings(for:)
```

Add tests proving:

- `.missing` → true;
- every other state → false.

Do not claim the focus-stealing issue is covered merely by testing that construction starts in `.checking`.

---

## 3. Finding B — unattended shell runner can theoretically return exit 0 on malformed output

Current `scripts/unattended-live-preflight.sh` does:

```bash
if [[ "$STATUS" -eq 0 && "$OUTPUT" == "KEYCHAIN_READY" ]]; then
  exit 0
fi

echo "MANUAL_KEYCHAIN_GATE_REQUIRED"
exit "$STATUS"
```

If the app ever exits 0 but stdout is malformed/contaminated/not exactly `KEYCHAIN_READY`, the script prints the manual-gate warning but then exits 0.

That violates the fail-safe contract:

```text
anything other than exact READY
→ nonzero exit
```

### Required fix

Preserve the app's nonzero status when it is already nonzero.

But when:

```text
STATUS == 0
OUTPUT != KEYCHAIN_READY
```

return a dedicated nonzero error, e.g. 4 or 5.

Example behavior:

```bash
if [[ "$STATUS" -eq 0 && "$OUTPUT" == "KEYCHAIN_READY" ]]; then
    exit 0
fi

echo "MANUAL_KEYCHAIN_GATE_REQUIRED"

if [[ "$STATUS" -eq 0 ]]; then
    exit 4
fi

exit "$STATUS"
```

Add a shell-level or pure-script test if the repository has a suitable script-test convention. Otherwise document a deterministic manual command simulation.

---

## 4. Finding C — soften the root-cause wording to match what was actually proven

The disposable experiments strongly support:

```text
self-signed Stealth Local Signing build
→ explicit trusted-app access did not survive different-CDHash rebuild

Apple Development identity
→ explicit trusted-app access did survive different-CDHash rebuild
```

That is valuable direct evidence.

However, public Apple documentation clearly establishes:

- file-based macOS Keychain uses ACLs/trusted applications;
- trusted-application identity includes cryptographic app identity information;
- data-protection Keychain uses signing entitlements/access groups and Team-ID-derived app identifiers.

It does **not**, by itself, establish the project's stronger universal statement:

```text
"no Team ID is inherently the sole reason macOS must record trust per CDHash"
```

unless the pass also directly captured the Apple-signed dummy item's resulting partition metadata and showed a stable `teamid:` entry replacing the per-build cdhash behavior.

### Required documentation correction

Keep the empirical result, but phrase causality conservatively unless directly proven.

Preferred wording:

```text
The evidence strongly indicates the current self-signed identity lacks a stable
Apple-issued signing identity component that Keychain can use across rebuilds.
The disposable Apple Development experiment demonstrates that switching to a real
Apple-issued identity solves the cross-build trust problem in this environment.
The exact internal partition-selection rule is an implementation detail and should
not be stated more strongly than the observed evidence supports.
```

If you already captured the Apple-signed dummy item's ACL/Partitions and it explicitly contains a stable `teamid:` entry, record that evidence and then the stronger statement is acceptable.

Do not modify the real API-key ACL to prove this.

---

## 5. Friday freeze rule

Do not change before Friday:

```text
Stealth Local Signing
bundle identifier
real API-key Keychain item
Screen Recording permission model
Microphone permission model
Prysmian pack
Realtime protocol
Question/answer pipeline
Matrix
Reference truth policy
```

No Apple Development migration in this task.

The post-Friday durable migration remains a separate future task.

---

## 6. Tests

Run focused tests for:

- launch auto-open policy;
- existing `.checking` state behavior;
- child-process timeout containment;
- Keychain CLI mapping;
- unattended runner strict success criteria.

Then run the full suite:

```bash
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-keychain-final-closure-tests \
       /tmp/InterviewAssist-keychain-final-closure-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-keychain-final-closure-tests \
  -resultBundlePath /tmp/InterviewAssist-keychain-final-closure-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Required:

```text
exit 0
0 failures
```

Record exact count/skips/xcresult.

---

## 7. Release gate

Run:

```bash
rm -rf /tmp/InterviewAssist-keychain-final-closure-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-keychain-final-closure-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Required: exit 0.

Do not run a signing migration.

---

## 8. Installed-app smoke gate

Because this closure changes only launch policy / script behavior / documentation, keep live work minimal.

If safe, run:

```bash
./run.sh
StealthApp/scripts/unattended-live-preflight.sh
```

Expected on a fresh self-signed build:

```text
KEYCHAIN_INTERACTION_REQUIRED
MANUAL_KEYCHAIN_GATE_REQUIRED
nonzero exit
```

Verify:

- Settings does **not** automatically open/activate;
- no native Keychain authorization UI appears;
- no `--keychain-authorize` is invoked;
- process returns in the bounded timeout;
- no leaked probe child remains.

Then, only if Fred is present / the current automation environment has an already-authorized build, optionally verify the known-good READY path.

Do not automatically invoke the interactive authorization path merely to turn the smoke test green.

---

## 9. Documentation

Update only the narrow relevant material in:

```text
docs/ARCHITECTURE.md
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
README.md only if its operator instructions are affected
```

Append a final closure note to the validation document covering:

- auto-open Settings policy correction;
- strict shell exit correction;
- root-cause wording correction;
- test/build evidence;
- current verdict.

Final verdict must remain:

```text
CURRENT INTERVIEW BUILD: SAFE
UNATTENDED FRESH-REBUILD LIVE UAT: FAIL-FAST / MANUAL KEYCHAIN GATE MAY BE REQUIRED
DURABLE CROSS-REBUILD KEYCHAIN MIGRATION: DEFERRED UNTIL AFTER FRIDAY
```

Do not label current self-signed fresh rebuilds a durable unattended PASS.

---

## 10. Security audit

Confirm:

- real API key unchanged;
- no API key printed/logged/committed;
- no real API-key ACL mutation;
- no signing identity change;
- no allow-all ACL;
- unattended runner cannot invoke interactive authorization;
- exact READY is the only exit-0 case.

---

## 11. Commit / push

Work on `main`.

Suggested commit:

```text
Close Keychain fail-safe audit
```

Push `origin/main` after tests/build pass.

---

## 12. Completion report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. AppDelegate auto-open policy before/after;
5. proof interactionRequired no longer steals focus;
6. unattended script malformed-output fix;
7. root-cause wording change;
8. whether any real Keychain ACL was modified;
9. focused test results;
10. full XCTest count/result;
11. xcresult path;
12. Release result;
13. installed-app smoke result;
14. exact unattended runner exit behavior;
15. current Friday interview safety status;
16. durable migration status;
17. HEAD/origin-main sync;
18. working-tree status;
19. deviations.

Stop after this final closure report.
