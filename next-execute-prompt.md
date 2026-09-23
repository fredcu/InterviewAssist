# Next Execute Prompt — Keychain Unattended Root-Cause Closure

## Objective

Close the remaining Keychain automation gap after commit:

```text
494514957dd1d0702841748a0812858033913849
Fix Keychain preflight semantics
```

Independent review accepts the correctness improvements in that commit, but the original user requirement is **not yet fully solved**:

```text
Fred may be away from the Mac.
Claude may rebuild/reinstall InterviewAssist.
The live test must not depend on Fred clicking a Keychain authorization dialog.
```

The current implementation still reports `KEYCHAIN_INTERACTION_REQUIRED` after each fresh rebuilt binary and then runs an **interactive-capable** `--keychain-authorize` warm-up. That happened to show no visible dialog in the latest test session, but the implementation itself explicitly says a dialog is still possible and the operation can take 10–25 seconds.

That is not a deterministic unattended guarantee.

Do not describe this as fully solved.

The goal of this task is to determine and implement the safest durable solution, or, if a durable solution cannot be made safely before the Friday interview, leave the current working app untouched and install a fail-fast automation policy that never hangs waiting for UI.

---

## 1. Starting point

Start from current clean `origin/main`.

Expected HEAD at task creation:

```text
494514957dd1d0702841748a0812858033913849
Fix Keychain preflight semantics
```

Run:

```bash
git fetch origin
git status --short
git rev-parse HEAD
git rev-parse origin/main
```

Do not discard unrelated work.

---

## 2. Audit finding A — the original unattended requirement is still unresolved

Latest real Build A/B evidence says:

```text
fresh rebuild
→ --keychain-preflight
→ KEYCHAIN_INTERACTION_REQUIRED
→ --keychain-authorize
→ KEYCHAIN_READY
```

and the implementation itself documents `--keychain-authorize` as:

```text
interactive-capable
not guaranteed non-blocking
not guaranteed silent forever
```

Therefore:

```text
"no visible dialog happened in this run"
≠
"future unattended rebuilds cannot block on a dialog"
```

The original failure mode was specifically that Fred was not present to approve Keychain access after a rebuild.

Do not close this task merely because `--keychain-authorize` was silent in one test session.

A PASS requires either:

### Durable PASS

```text
fresh Build A
→ READY without interactive-capable warm-up

fresh Build B
→ READY without interactive-capable warm-up

no user click
no authorize command that may present UI
Realtime succeeds
```

or:

### Safe interim HOLD

If the macOS security model / current signing setup makes that unsafe or impractical before Friday:

```text
automation detects INTERACTION_REQUIRED quickly
→ exits cleanly
→ does NOT invoke interactive authorization automatically
→ does NOT hang
→ preserves the known-good installed app and key
→ reports MANUAL KEYCHAIN GATE REQUIRED
```

Do not trade away Keychain security for convenience.

---

## 3. Audit finding B — the timeout does not cancel the underlying Keychain call

Current `KeychainStore.checkAvailability()` does:

```text
DispatchQueue.global.async {
    SecItemCopyMatching(...)
}
semaphore.wait(timeout: 3s)
→ return interactionRequired on timeout
```

The validation document says the underlying `SecItemCopyMatching` call can **hang indefinitely**.

Returning from the caller after 3 seconds does not cancel that underlying synchronous Security.framework call.

Therefore repeated checks in the long-running app can leave blocked GCD work/threads behind.

Potential paths include:

```text
AppCoordinator init refresh
Start Listening
Settings save refresh
manual refresh / authorization flows
```

This needs to be closed.

### Required correction

Do not leave an indefinitely blocked Security.framework call inside the long-running InterviewAssist process.

Preferred containment:

```text
parent InterviewAssist
→ launch a short-lived copy of the same signed executable in an internal probe mode
→ child performs the blocking SecItem read
→ parent enforces timeout
→ parent terminates/kills the child if needed
→ no blocked worker remains in the main app
```

The child must still run under the exact same signed InterviewAssist binary identity.

You may choose another robust cancellation boundary if it is demonstrably safe, but a timeout around an uncancellable thread is not sufficient.

Add a regression/stress test that proves repeated timeouts do not accumulate blocked work in the main process.

---

## 4. Audit finding C — launch state has a race / false-missing placeholder

Current `AppCoordinator` initializes:

```swift
keychainAvailability = .missing
```

then asynchronously runs `refreshKeyState()`.

Current `AppDelegate.applicationDidFinishLaunching` still does:

```swift
if !coordinator.hasAPIKey { openSettings() }
```

At application startup, the asynchronous real Keychain state may not have completed yet.

This means the app can open Settings merely because the placeholder is `.missing`, even when a valid key exists.

On a fresh build whose strict probe takes the 3-second timeout, this false-missing state is guaranteed to exist during launch.

### Required correction

Add an explicit initial state, for example:

```text
checking
available
missing
interactionRequired
accessDenied
error
```

or separate startup-check state.

Do not treat "not checked yet" as "missing."

Only auto-open Settings after a real result says that user action is appropriate.

Do not let startup Keychain probing steal focus during unattended live tests.

---

## 5. Audit finding D — do not auto-run interactive authorization in unattended automation

The current validation recommends:

```text
preflight
→ if not available
→ run --keychain-authorize
→ preflight again
```

That is only safe if a human is available because `--keychain-authorize` intentionally permits native Keychain UI.

For unattended mode, this can recreate the original hang.

### Required policy

Provide two distinct workflows:

#### Unattended

```text
strict preflight
READY → continue
anything else → fail fast, no UI-capable operation
```

#### Interactive repair

```text
Fred present
→ Authorize Existing Key…
→ native Keychain interaction allowed
→ strict preflight
→ READY
```

Do not silently cross from unattended mode into an interactive-capable Keychain call.

---

## 6. Audit finding E — authorizeExisting() should not round-trip the secret as a String

Current:

```swift
authorizeExisting()
→ load()
→ Data → String API key
→ discard
→ strict recheck
```

The operation exists only to authorize access.

Add a dedicated interactive authorization query:

```text
kSecReturnData = true
normal UI behavior allowed
read Data only
immediately discard Data
return typed OSStatus/result
```

Do not convert the API key to `String` in the authorization-only path.

Keep `load()` for Realtime/Reference where the actual key is genuinely required.

---

## 7. Root-cause investigation — why does every new build/CDHash need warming?

Do not accept "new CDHash needs a warm-up" as the final design without investigating the access model.

The current app has:

```text
bundle ID: com.stealth.app
stable self-signed identity: Stealth Local Signing
file-based login Keychain
generic password item:
  service = com.stealth.app
  account = openai-api-key
```

The latest validation found:

```text
designated requirement stays identical
but fresh CDHash still produces interactionRequired/hang
```

That means the effective Keychain authorization is not behaving as the project originally expected.

Perform a read-only audit of the real item and signing state.

Do not print the key.

Document:

- keychain implementation in use;
- item class/service/account;
- current ACL authorizations;
- trusted-application list;
- prompt selector;
- partition-list metadata if observable;
- designated requirement;
- CDHash;
- signer certificate fingerprint;
- whether current item appears to carry legacy per-build trusted-app/CDHash state.

Do not mutate the real API-key ACL during diagnosis.

---

## 8. Evaluate durable solution candidates safely

Before touching the real API key, test candidates with a **disposable dummy Keychain item and dummy secret**.

The dummy secret must not be an actual OpenAI key.

### Candidate A — file-based Keychain ACL/trusted-app creation

Apple documents the file-based Keychain as ACL-based and allows creation of a `SecAccess` with explicitly trusted programs.

Investigate whether creating a fresh dummy item with explicit trusted access for:

```text
/Applications/InterviewAssist.app
```

survives **two rebuilt binaries** signed with the same `Stealth Local Signing` identity without per-build authorization.

Do not assume it does.

Prove:

```text
create dummy item under Build X
rebuild Build Y
strict no-UI decrypt
rebuild Build Z
strict no-UI decrypt
```

If a `SecTrustedApplication` is tied to the exact binary/hash and does not survive rebuilds, reject this candidate.

Do not apply an allow-all application list to the real API key.

### Candidate B — supported data-protection Keychain + stable access group

Research and inspect whether this local macOS app can use the modern data-protection Keychain with a stable keychain access group.

Relevant constraints to verify locally:

- a provisioning profile / Apple signing identity may be required;
- access-group entitlements must be authorized by the profile;
- changing signing may affect TCC permissions;
- current app intentionally uses a self-signed local identity and no app sandbox.

Inspect available identities/profiles **without exposing private key material**.

Do not switch production signing merely to experiment.

If an Apple Development/Developer ID + stable access group is feasible, prove it first in a disposable test target/item.

A major signing/keychain migration two days before the interview is not acceptable without rollback and proof.

### Candidate C — stable local key broker/helper

Only evaluate this if A/B cannot solve the requirement.

A broker/helper would have to be:

- installed once at a stable path;
- not rebuilt on each InterviewAssist test;
- keep the API key in Keychain;
- never persist plaintext elsewhere;
- authenticate callers robustly;
- expose the minimum secret surface;
- avoid creating a larger security hole than the current design.

Do not implement this unless A/B are rejected and the security model is clearly documented.

---

## 9. No insecure shortcuts

Forbidden:

```text
API key in source
.env plaintext
UserDefaults
Application Support plaintext
launchctl persistent environment
argv
logs
test fixtures
GitHub secrets copied into local source
"Allow all applications" on the API-key item
automated UI-clicking of Keychain prompts
hard-coded login Keychain password
automatic interactive --keychain-authorize in unattended mode
```

Do not weaken the real item's ACL merely to make tests pass.

---

## 10. Friday-interview safety rule

The Prysmian interview is Friday, 25 September 2026.

The currently installed app has already passed:

- Prysmian live validation;
- SAP/Power BI boundaries;
- Realtime smoke;
- current Keychain live access after warm-up.

Do not destabilize that known-good state.

Before any production keychain/signing migration:

1. prove the candidate on disposable data;
2. document rollback;
3. preserve the existing real key;
4. preserve the current signing identity unless the final approved solution explicitly requires migration;
5. do not invalidate microphone/screen-recording permissions without explicit reason.

If the durable solution requires a high-risk signing/provisioning migration, stop with a recommendation to perform it after Friday rather than changing the interview build now.

---

## 11. App-owned probe containment

Refactor the strict decryptability probe so the long-running GUI app never owns an indefinitely blocked `SecItemCopyMatching` worker.

A suggested shape:

```text
InterviewAssist GUI
→ Process(executableURL: same installed InterviewAssist binary,
          arguments: ["--keychain-probe-child"])
→ child performs exactly one strict no-UI decrypt query
→ child writes safe status only
→ parent timeout
→ terminate child if timeout
→ map timeout to interactionRequired / indeterminate
```

Avoid recursive launching:

```text
--keychain-probe-child
```

must execute SecItem directly and exit; it must not spawn another child.

The existing public:

```text
--keychain-preflight
```

can be the parent/timeout wrapper.

Ensure both processes use the same signed executable identity.

Add tests for:

- child success;
- child missing;
- child auth denied;
- child interaction required;
- child hangs → parent kills it;
- repeated hang probes do not leak child processes;
- no GUI bootstrap in either CLI mode.

---

## 12. Settings / startup UX

Implement precise user state.

Suggested messages:

```text
checking:
Checking Keychain access…

available:
API key is stored and ready.

missing:
No API key stored.

interactionRequired:
API key is stored but needs one-time authorization.

accessDenied:
Keychain access was denied.

indeterminate/timeout:
Keychain access could not be confirmed without interaction.
```

Do not show "No API key" for an existing-but-locked item.

Only show `Authorize Existing Key…` when an interactive human repair is appropriate.

Do not auto-open Settings because the app is merely still checking.

---

## 13. Automation runner contract

Add/document one canonical command for Claude live-test setup.

Example:

```bash
StealthApp/scripts/unattended-live-preflight.sh
```

It must be **strictly non-interactive**.

Expected behavior:

```text
READY:
exit 0
print KEYCHAIN_READY

not ready:
nonzero exit
print safe reason
print MANUAL_KEYCHAIN_GATE_REQUIRED when applicable
never invoke --keychain-authorize
never wait for GUI input
```

The live UAT driver must run this before starting Realtime.

This guarantees that when Fred is away, the test fails fast instead of hanging.

---

## 14. Durable-solution acceptance

If a secure durable solution is implemented in this pass, the acceptance gate is:

### Build A

```text
fresh rebuild/install
strict app-owned no-UI preflight = READY
Realtime connect = PASS
no authorize command
no user click
```

### Build B

```text
fresh second rebuild/install
different CDHash
same intended signing identity/access group
strict app-owned no-UI preflight = READY
Realtime connect = PASS
no authorize command
no user click
```

### Build C

Repeat once more to exclude a one-off cached state.

Required:

```text
3/3 fresh rebuilds READY immediately
0 interactive authorization calls
0 Keychain dialogs
0 secret leakage
```

Anything weaker is not a durable unattended PASS.

---

## 15. If durable PASS is not safely achievable before Friday

Do not fake the result.

Leave the production Keychain/signing model at the known-good current state.

Implement only the safe closure items:

- no leaked hanging in-process probe;
- correct startup state;
- non-interactive fail-fast automation runner;
- dedicated Data-only authorization path;
- accurate docs.

Report:

```text
CURRENT INTERVIEW BUILD: SAFE
UNATTENDED FRESH-REBUILD LIVE UAT: MANUAL KEYCHAIN GATE MAY STILL BE REQUIRED
DURABLE MIGRATION: DEFERRED UNTIL AFTER FRIDAY
```

This is preferable to destabilizing the interview build.

---

## 16. Focused tests

Add/update tests for:

```text
startup checking state is not treated as missing
AppDelegate does not auto-open Settings while checking
strict probe child status mapping
strict probe parent timeout kills child
repeated timeout probe leaves no child process
authorize-only read never converts/returns String secret
unattended runner never calls authorize
save success/failure remains correct
CLI safe output
```

Do not use the real API key in tests.

---

## 17. Full regression gate

Run:

```bash
cd StealthApp
xcodegen generate

rm -rf /tmp/InterviewAssist-keychain-root-closure-tests \
       /tmp/InterviewAssist-keychain-root-closure-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-keychain-root-closure-tests \
  -resultBundlePath /tmp/InterviewAssist-keychain-root-closure-tests.xcresult \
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

## 18. Release gate

Run:

```bash
rm -rf /tmp/InterviewAssist-keychain-root-closure-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-keychain-root-closure-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Required: exit 0.

---

## 19. Documentation

Update only relevant docs.

At minimum:

```text
docs/ARCHITECTURE.md
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
README.md if the operator workflow changes
```

Correctly distinguish:

```text
current machine is warm/working
strict noninteractive readiness
interactive repair
durable cross-rebuild readiness
```

Do not call per-build `--keychain-authorize` an unattended solution.

Record candidate experiments and rejected approaches.

---

## 20. Validation artifact

Append a Pass 3/root-cause section to:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

Include:

1. starting SHA;
2. finding that per-build authorize did not meet the original requirement;
3. blocked-worker leak analysis;
4. startup placeholder race;
5. real ACL/signing read-only audit;
6. disposable Candidate A results;
7. Candidate B feasibility result;
8. Candidate C only if evaluated;
9. solution selected or deferred;
10. strict unattended runner behavior;
11. Build A/B/C results if durable solution implemented;
12. Realtime smoke result if executed;
13. full tests/builds;
14. remaining manual gate;
15. Friday-risk decision.

Only record work actually performed.

---

## 21. Security audit

Verify:

- real API key never printed;
- no key in repository;
- no key in logs;
- no key in argv/env/UserDefaults;
- no allow-all ACL;
- no automated GUI approval;
- real API-key item not deleted accidentally;
- signing private key unchanged unless explicitly approved;
- disposable dummy items removed after testing.

---

## 22. Commit / push

Work on `main`.

Suggested commit if durable solution is deferred:

```text
Make Keychain automation fail safe
```

Suggested commit if a durable secure solution is proven:

```text
Make Keychain access rebuild-stable
```

Push only after applicable gates pass.

---

## 23. Completion report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. whether the original unattended fresh-rebuild requirement is truly PASS or still HOLD;
5. whether per-build interactive-capable authorization remains;
6. blocked SecItem timeout/leak fix;
7. startup checking-state fix;
8. unattended runner command/result;
9. ACL/signing root cause;
10. Candidate A result;
11. Candidate B result;
12. Candidate C result if evaluated;
13. durable solution selected or reason deferred;
14. any one-time manual action still required;
15. Build A result;
16. Build B result;
17. Build C result if applicable;
18. Realtime smoke result;
19. focused test result;
20. full XCTest count/result;
21. xcresult path;
22. Release build result;
23. security audit result;
24. Friday interview safety status;
25. HEAD/origin-main sync;
26. working-tree status;
27. deviations.

Stop after this root-cause closure report.
