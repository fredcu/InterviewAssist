# Next Execute Prompt — Unattended Keychain Access Hardening for Automated InterviewAssist Tests

## Objective

Fix the macOS Keychain interaction that can block InterviewAssist automated/live testing after the app is rebuilt and reinstalled.

Current user-observed failure mode:

```text
Claude/test automation rebuilds and installs InterviewAssist
→ the new app launches
→ macOS asks Fred to authorize Keychain access for the OpenAI API key
→ Fred is not at the computer
→ the Realtime test cannot connect
→ the automated validation run fails or stalls
```

The desired end state is:

```text
one intentional setup/migration while Fred is present
→ future Release rebuilds signed with the established stable identity
→ install to /Applications/InterviewAssist.app
→ launch
→ read the existing OpenAI API key without interactive UI
→ connect to Realtime
→ run live/semi-live automated validation unattended
```

Do not weaken secret handling merely to make tests convenient.

The OpenAI API key must remain protected by macOS Keychain. It must not be stored in plaintext in the repository, a .env file, a shell script, launchd environment, test result bundle, log, command-line argument, generated Markdown, or another persistent file.

---

## 1. Starting point

Start from current clean `origin/main`.

Expected current HEAD at task creation:

```text
f183275cf2a77be269a9f1fd177d58698eb47881
Validate Prysmian interview profile end to end
```

Before editing:

```bash
git fetch origin
git status --short
git rev-parse HEAD
git rev-parse origin/main
```

If HEAD/origin-main have advanced, use the current clean main and record the actual starting SHA.

Do not reset or discard unrelated work.

---

## 2. Important existing architecture

Preserve these established constraints unless diagnosis proves one is the actual defect.

### Bundle / product identity

```text
PRODUCT_NAME = InterviewAssist
PRODUCT_MODULE_NAME = Stealth
PRODUCT_BUNDLE_IDENTIFIER = com.stealth.app
```

### API-key Keychain identity

Current config:

```text
service = com.stealth.app
account = openai-api-key
```

Current API key storage implementation:

```text
StealthApp/Sources/Stealth/Support/KeychainStore.swift
```

The current `load()` uses `SecItemCopyMatching` and does not explicitly suppress authentication UI.

### Existing signing workflow

```text
StealthApp/setup-signing.sh
StealthApp/run.sh
```

The established local signing identity is:

```text
Stealth Local Signing
```

The install path is intentionally stable:

```text
/Applications/InterviewAssist.app
```

The stable identity was originally introduced so Screen Recording / Microphone/TCC grants survive rebuilds.

Do not casually replace the bundle ID, signing identity, install path, or TCC model.

---

## 3. First task: identify which Keychain prompt is actually blocking automation

Do not assume the visible Keychain dialog is the API-key item until verified.

There are at least two possible Keychain-related prompts in this workflow:

### A. API key item prompt

The installed InterviewAssist process tries to read:

```text
service: com.stealth.app
account: openai-api-key
```

and macOS asks for access.

### B. signing private-key prompt

`codesign` tries to use the private key associated with:

```text
Stealth Local Signing
```

and macOS asks for access during packaging.

Determine which one occurs in the user's current workflow.

Evidence may include:

- exact process named in the dialog;
- exact Keychain item/certificate named in the dialog;
- whether blocking occurs during `codesign` or only after launch;
- deterministic logging around API-key lookup status;
- non-interactive Keychain probe described below.

Never capture, print, screenshot-log, or echo the API key itself.

Document the result before changing code.

---

## 4. Diagnose code-signing identity stability

The central question is whether consecutive Release rebuilds are recognized as the same trusted application by Keychain.

For the currently installed app capture:

```bash
codesign -dv --verbose=4 /Applications/InterviewAssist.app 2>&1
codesign -dr - /Applications/InterviewAssist.app 2>&1
codesign --verify --deep --strict --verbose=2 /Applications/InterviewAssist.app
```

Record only non-secret signing metadata such as:

```text
Identifier
Authority
TeamIdentifier if any
designated requirement
CDHash
entitlements summary
```

Then perform a second normal `./run.sh` rebuild with a different build number and capture the same data again.

Expected:

- CDHash may change with code/resources;
- bundle identifier must remain `com.stealth.app`;
- the stable signing certificate must remain `Stealth Local Signing`;
- the designated requirement used to recognize the application should remain semantically stable across rebuilds.

If the designated requirement unexpectedly changes in a way that explains the Keychain re-prompt, diagnose why before changing KeychainStore.

Do not hide an unstable-signing defect with an insecure Keychain workaround.

---

## 5. Add a non-interactive API-key probe

The current `KeychainStore.load()` may trigger an authentication dialog.

Add a way to query API-key availability **without presenting authentication UI**.

Use the appropriate Security.framework option for non-interactive lookup, for example the modern equivalent of:

```text
kSecUseAuthenticationUI = kSecUseAuthenticationUIFail
```

or the correct API available on the current macOS deployment target.

Return a typed result that distinguishes at minimum:

```text
available
missing
interactionRequired
otherError(OSStatus)
```

Do not return or log the secret from the preflight API.

Normal production connection may continue to use the actual key-loading path.

The purpose of the non-interactive probe is:

1. tests can detect whether a build is safe to launch unattended;
2. `run.sh`/automation can fail fast rather than hanging behind an invisible dialog;
3. the one-time migration can be verified objectively.

Add focused unit tests for status mapping/query construction using dependency injection or a small Security-client seam. Do not make unit tests touch Fred's real Keychain.

---

## 6. Secure remediation goal

After one intentional authorization/migration while Fred is present, every future app rebuild signed with the same trusted identity should be able to read the existing API key without asking again.

Do not implement any of these insecure shortcuts:

```text
plaintext API key in source
plaintext API key in .env
plaintext API key in UserDefaults
plaintext API key in Application Support
OPENAI_API_KEY stored persistently in launchctl environment
API key passed as a command-line argument
logging the API key
committing a test key
turning off Keychain security
allowing every application to read the API-key item
using a global -A / "Allow all applications" ACL for the API-key item
```

The API key remains a Keychain secret.

---

## 7. Preferred remediation hierarchy

Use evidence from the diagnosis and choose the smallest secure solution.

### Preferred A — stable signed-app ACL / trusted-application migration

If the current item ACL is the cause, provide a one-time migration that re-authorizes the existing API-key item for the stable signed InterviewAssist application.

Because this is an unsandboxed personal macOS app using the login/file-based Keychain, it is acceptable to investigate the macOS Keychain ACL / trusted-application APIs, including:

```text
SecAccess
SecTrustedApplication
SecKeychain item access APIs
```

even if some are deprecated, provided they still work on the project's macOS 14+ deployment target and are narrowly used for this local-build workflow.

The ACL must trust InterviewAssist as the intended application, not arbitrary applications.

If the trusted-application representation relies on the app's designated code requirement, verify that the requirement remains stable across two consecutive rebuilds.

The migration may require one final user approval. That is acceptable.

The requirement is:

```text
one-time approval
not approval after every rebuild
```

### Preferred B — fix unstable designated requirement/signing workflow

If Keychain sees each build as different because the designated requirement is unstable, fix the signing workflow first.

Possible areas to investigate:

- how `codesign` derives the designated requirement;
- whether the self-signed certificate is consistently used;
- whether the executable/bundle identifier is stable;
- whether an explicit designated requirement is necessary;
- whether `run.sh` is sometimes falling back to ad-hoc signing;
- whether multiple "Stealth Local Signing" identities exist;
- whether certificate/private-key trust differs between login and System Keychain.

Do not change to a new signing model unless necessary because doing so may invalidate TCC grants before Friday.

### Preferred C — signing private-key access fix

If the blocker is actually `codesign` accessing the signing private key, fix only that ACL/partition-list problem.

Do not modify the API-key item if it is not the source.

The existing `setup-signing.sh` already imports the signing identity for `codesign`/`security`; verify what is missing before adding another command.

---

## 8. One-time repair UX

If a one-time migration is required, make it explicit and safe.

Acceptable product shapes include:

### Option 1 — Settings action

A Settings control such as:

```text
Repair Keychain access for rebuilt app
```

Behavior:

1. show a concise explanation;
2. load/authorize the existing API key once;
3. rewrite/update only the Keychain access control;
4. verify with the non-interactive probe;
5. show success/failure without displaying the key.

### Option 2 — explicit local setup command

A repository script or installed-app command that performs the same one-time migration.

If using a script, the secret must never appear in:

```text
argv
stdout
stderr
shell history
temporary files
environment variables
```

Prefer the app itself performing the Keychain migration through Security.framework.

Do not make migration happen silently on every launch.

---

## 9. Do not delete the API key accidentally

Current `KeychainStore.save()` does:

```text
delete existing item
→ add replacement
```

Before changing this path, account for failure between delete and add.

A Keychain ACL migration must not risk losing Fred's only stored API key.

Prefer one of:

- updating the existing item/access metadata in place;
- safely reading into process memory, adding/updating atomically where supported;
- creating a rollback-safe migration sequence.

Never write the key to disk as backup.

If the existing API is retained, add precise error handling rather than silently ignoring `OSStatus`.

---

## 10. Improve KeychainStore observability without leaking secrets

Current methods mostly collapse failure to `nil`.

Introduce enough internal result/error detail to distinguish:

```text
errSecSuccess
errSecItemNotFound
errSecInteractionNotAllowed
errSecAuthFailed
other OSStatus
```

Logging may include:

```text
operation
OSStatus numeric value
safe status name
whether interaction was allowed
```

Logging must never include:

```text
API key
Authorization header
secret Data bytes
full request headers
```

Do not make verbose security logging permanent unless it is useful and safe.

---

## 11. AppCoordinator startup behavior

Review these existing accesses:

```text
@Published var hasAPIKey: Bool = KeychainStore.load() != nil
start() -> KeychainStore.load()
RealtimeClient.connect() -> KeychainStore.load()
ReferenceGenerator -> KeychainStore.load()
```

Avoid multiple unnecessary interactive reads of the same secret during one app launch/session.

A good design may load once at the correct trust boundary and pass the in-memory key to the clients that need it, but do not perform a broad architecture rewrite merely for elegance.

At minimum ensure:

- app construction itself does not unexpectedly trigger a hidden Keychain dialog during an unattended preflight;
- one Live session does not cause redundant authorization dialogs;
- Realtime and Reference paths still receive the same secret securely;
- the key is not persisted outside Keychain.

If changing secret flow would be broad/risky, keep the current flow and fix the ACL instead.

---

## 12. Unattended preflight integration

Enhance the local test/install workflow so automation can determine readiness before attempting live validation.

A suitable result is a command or mode that returns only a safe status such as:

```text
KEYCHAIN_READY
KEYCHAIN_MISSING
KEYCHAIN_INTERACTION_REQUIRED
KEYCHAIN_ERROR:<OSStatus>
```

with meaningful exit codes.

This preflight must not display an authentication dialog.

Integrate it into the automated live-test workflow.

If `run.sh` itself is changed:

- preserve existing build-number stamping;
- preserve Release build;
- preserve stable /Applications install;
- preserve stable signing identity;
- preserve TCC behavior;
- do not make ordinary interactive user launch unnecessarily fail.

A dedicated `scripts/...` preflight may be cleaner than coupling all of this into `run.sh`; choose the smallest maintainable design.

---

## 13. Consecutive rebuild acceptance test

This is the main acceptance gate.

After the one-time migration/repair has been performed, execute two consecutive real Release rebuild/install cycles.

### Build A

```text
./run.sh
→ stable signing identity
→ /Applications/InterviewAssist.app
→ non-interactive API-key preflight = READY
→ Realtime connection succeeds
```

### Build B

Make a new build number without changing Keychain state manually:

```text
./run.sh
→ different CFBundleVersion
→ same stable signing identity
→ same stable designated requirement
→ non-interactive API-key preflight = READY
→ no user Keychain approval
→ Realtime connection succeeds
```

For Build B Fred must not touch the computer to authorize Keychain access.

Capture exact evidence.

Do not claim this gate passed if a dialog appeared or the test operator clicked Allow/Always Allow.

---

## 14. Unattended live semantic smoke test

After Build B, without user authorization interaction:

1. launch InterviewAssist;
2. start the Realtime session;
3. inject/speak one safe test question through the existing system-audio path, for example:

```text
What ERP systems have you used? What about SAP?
```

4. request Reply;
5. capture the response/provenance;
6. stop cleanly.

Acceptance:

- Realtime connected using the Keychain-backed key;
- no Keychain UI appeared;
- answer completed;
- no secret leaked to logs;
- SAP boundary remained correct.

This proves the solution fixes the real automation blocker rather than only a synthetic Keychain query.

---

## 15. Signing private-key unattended gate

Separately prove packaging itself does not need user interaction.

Run a fresh `./run.sh` from an unattended-compatible shell context and verify:

```text
codesign completes
no signing-key Keychain dialog
exit 0
```

If signing still prompts, fix that independently and record it as a separate root cause.

Do not conflate signing-key access with API-key access.

---

## 16. Unit/regression tests

Add focused tests for new code.

At minimum cover:

```text
non-interactive query includes authentication-UI-fail behavior
errSecSuccess → available
errSecItemNotFound → missing
errSecInteractionNotAllowed → interactionRequired
errSecAuthFailed mapping
other OSStatus mapping
normal load still returns the key on success
no test logs/fixtures contain a key
```

If ACL construction is implemented behind a wrapper, test the safe pure/query-building pieces without touching the user's real login Keychain.

Do not put an actual OpenAI key in XCTest.

---

## 17. Full regression gate

From `StealthApp`:

```bash
xcodegen generate

rm -rf /tmp/InterviewAssist-keychain-hardening-tests \
       /tmp/InterviewAssist-keychain-hardening-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-keychain-hardening-tests \
  -resultBundlePath /tmp/InterviewAssist-keychain-hardening-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Required:

```text
exit 0
0 failures
```

Record test count/skips and xcresult path.

---

## 18. Release build gate

Run:

```bash
rm -rf /tmp/InterviewAssist-keychain-hardening-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-keychain-hardening-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Required: exit 0.

---

## 19. Security audit

Before completion search the changed repository for accidental secret handling regressions.

Verify:

- no `OPENAI_API_KEY=` value committed;
- no hard-coded `sk-` secret;
- no API key in docs;
- no API key in fixtures;
- no API key in logs committed;
- no `.env` added;
- no generic-password command containing a plaintext `-w <key>`;
- no `-A` / allow-all applied to the API-key generic-password item;
- no API key in command arguments;
- no API key in process environment by design.

Do not print the real key while auditing.

---

## 20. Documentation

Update the narrow relevant documentation.

At minimum document:

1. why the prompt happened;
2. whether it was API-key ACL or signing private key;
3. the stable designated-requirement result;
4. the one-time repair/setup procedure;
5. the unattended preflight command;
6. what future Claude automated tests should run before live UAT;
7. the security constraints;
8. what to do if the signing identity changes in future.

Likely files:

```text
README.md
docs/ARCHITECTURE.md
```

Only modify what is relevant.

Create a validation record:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

Record only commands/results actually executed.

---

## 21. Audit of the just-completed Prysmian validation

Do not regress the current interview-ready changes from:

```text
f183275cf2a77be269a9f1fd177d58698eb47881
```

Preserve:

- `Prysmian` transcription domain hint;
- pack parser strict nil-safe behavior;
- current Prysmian pack/company fix in the user's source pack;
- truth-safe PACK_MISS behavior;
- SAP/Power BI/predictive-modelling boundaries.

After Keychain changes, run at least the existing full suite and one Prysmian/SAP live smoke test.

---

## 22. Scope guidance

Expected production files may include:

```text
StealthApp/Sources/Stealth/Support/KeychainStore.swift
StealthApp/Sources/Stealth/Stores/AppCoordinator.swift   # only if truly needed
StealthApp/Sources/Stealth/Settings/SettingsView.swift  # if one-time repair UI is chosen
StealthApp/run.sh                                        # if preflight/install integration is needed
StealthApp/setup-signing.sh                              # only if signing-key diagnosis requires it
StealthApp/Tests/StealthTests/...
README.md
docs/ARCHITECTURE.md
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

Do not modify unrelated Retriever, Pack, Matrix, Realtime protocol, audio/VAD, or Reference truth-policy code.

Do not alter API models or prompts for this task.

---

## 23. Important stopping rule for a required human authorization

If the secure fix logically requires one final macOS authorization from Fred, do not replace it with an insecure bypass.

Implement everything up to that point, then report exactly:

```text
ONE-TIME MANUAL AUTHORIZATION REQUIRED
action:
reason:
expected dialog:
what Fred should choose:
what Claude will verify immediately afterward:
```

After Fred performs that one-time step, continue automatically and prove two future rebuilds work without interaction.

The target is not "zero authorization ever."

The target is:

```text
authorize once intentionally
→ never block ordinary automated rebuild testing again while signer/identity remains stable
```

---

## 24. Final repository gate

Run:

```bash
git diff --check
git status --short
git diff --stat
git rev-parse HEAD
git rev-parse origin/main
```

Do not commit:

- API keys;
- Keychain dumps containing secret data;
- logs with credentials;
- build products;
- xcresult bundles;
- local Interview Packs;
- personal session-history data.

---

## 25. Commit and push

Work directly on `main`, consistent with the current project workflow.

Suggested commit message:

```text
Harden Keychain access for unattended tests
```

Push `origin/main` only after the secure acceptance gates that can be executed are complete.

If a one-time Fred authorization remains pending, do not falsely report the unattended two-build gate as passed.

---

## 26. Completion report

Report:

1. starting SHA;
2. final SHA;
3. whether the blocking prompt was API-key access, signing-key access, or both;
4. exact Keychain item involved, without secret value;
5. designated requirement before/after consecutive builds;
6. whether `run.sh` ever fell back to ad-hoc signing;
7. root cause;
8. implementation chosen and why;
9. changed files;
10. one-time migration/authorization required, if any;
11. non-interactive preflight API/command;
12. Build A preflight result;
13. Build B preflight result;
14. whether Build B required any user click;
15. Build B Realtime connection result;
16. unattended SAP smoke-test result;
17. signing private-key unattended result;
18. focused test results;
19. full XCTest count/result;
20. xcresult path;
21. Release build result;
22. security audit result;
23. confirmation no API key was logged/committed/persisted outside Keychain;
24. documentation/validation artifact path;
25. remaining risks;
26. HEAD/origin-main sync;
27. working-tree status;
28. any deviations from this prompt.

---

## 27. Stop condition

Stop when the Keychain blocker has been diagnosed and either:

### PASS

```text
two consecutive stable-signed Release rebuilds
→ API-key non-interactive preflight READY
→ no user Keychain interaction on second rebuild
→ Realtime connects
→ unattended live smoke test completes
→ key remains Keychain-only
```

or:

### MANUAL ONE-TIME GATE

all code/setup changes are complete and the only remaining action is one clearly documented one-time Fred authorization, after which the two-build unattended acceptance test must still be run.

Do not begin unrelated InterviewAssist development.
