# Next Execute Prompt — Final Security Hygiene Closure Before Friday Freeze

## Objective

Perform one final **non-functional security/documentation cleanup** after:

```text
736dc87b2f690b1157ef49ffd8912ca4ac2a1030
Close Keychain fail-safe audit
```

Do not reopen Keychain architecture, signing strategy, Realtime, Interview Pack, Matrix, prompt logic, or any Friday-critical runtime path.

The current Friday interview build is functionally acceptable and should be frozen after this cleanup.

---

## 1. Audit verdict on 736dc87

Accepted and must be preserved:

- Settings auto-opens only for genuine `.missing`;
- `.interactionRequired` no longer steals focus;
- unattended preflight only exits 0 for exact `KEYCHAIN_READY`;
- root-cause wording was softened appropriately;
- 637 tests / 0 failures;
- Release build succeeded;
- installed-app smoke confirmed fail-fast behavior;
- no signing migration was performed;
- durable Apple-issued-signing migration remains deferred until after Friday.

Do not modify those behaviors.

---

## 2. Critical security-audit wording issue: do not use `security find-generic-password -g`

The current validation document states:

```text
No API-key ACL mutation: only read (security find-generic-password -g) was performed against the real item.
```

This command is unsafe for a "metadata-only" audit.

On macOS, the `security find-generic-password` command's `-g` option requests/display the generic password value. Therefore it can emit the actual API secret to command output/stderr.

That conflicts with the project's security requirement:

```text
never print/log/expose the API key during diagnostics
```

### Required handling

Do **not** execute `security find-generic-password -g` again.

Do not print the real key while investigating.

Update the validation record so it no longer presents that command as a safe metadata-only read.

Use a safe metadata-only command/process for any future item inspection, e.g. a `find-generic-password` query **without `-g`**, or a Security.framework attributes-only read that does not request `kSecValueData`.

Document the exact safe command/API used.

---

## 3. Determine whether the pass-4 command actually exposed the key

Do not read or display the secret.

Use only safe evidence to determine whether the command was invoked with its password output redirected/discarded.

Acceptable evidence may include:

- shell command history showing redirection on the original invocation;
- Claude's own execution record if it can be inspected without replaying secret output;
- an existing safe transcript that records the command line but not command output.

Do not run the command again.

### Classification

If you can prove the password output was explicitly redirected/discarded before it could enter the automation transcript:

```text
NO CONFIRMED EXPOSURE
```

If you cannot prove that:

```text
POTENTIAL API KEY EXPOSURE
```

Do not claim "no secret was printed" merely because `stealth.log` contains no `sk-`.

The app log does not cover shell/automation output.

---

## 4. Manual credential action if exposure cannot be ruled out

Do **not** attempt to rotate/revoke/create OpenAI API keys automatically.

Do not scrape an OpenAI dashboard.

If exposure cannot be ruled out, end the task with a clear manual action for Fred:

```text
MANUAL SECURITY ACTION RECOMMENDED:
Rotate the current OpenAI API key, save the replacement in InterviewAssist Settings,
verify the current installed build can connect, then revoke the old key.
```

Do not include the old or new key in any report.

Do not alter the current real Keychain item unless Fred explicitly performs the replacement.

---

## 5. Validation-document correction

Update:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

Correct §12.6 so it accurately says:

- the real item was not mutated;
- metadata inspection must not use `-g`;
- `stealth.log` contained no key material;
- shell/automation-output exposure is a separate surface;
- exposure classification is either:
  - NO CONFIRMED EXPOSURE, with evidence; or
  - POTENTIAL API KEY EXPOSURE, with manual rotation recommendation.

Do not erase historical evidence. Add a small correction note if appropriate.

---

## 6. Accidental Info.plist commit

Commit `736dc87` includes:

```text
StealthApp/Resources/Info.plist
CFBundleVersion: 20260921.2358 → 20260923.1839
```

The validation document itself describes this as:

```text
the pre-existing unstaged Info.plist build-number bump from an earlier run.sh
```

and the project has already documented the convention:

```text
Info.plist build-number stamp is left uncommitted per project convention
```

So the file was accidentally included in the final closure commit.

### Required correction

Restore only `StealthApp/Resources/Info.plist` to its exact value from the parent of `736dc87`:

```text
7fae00a30cc68ed2614cd61f7db23f3d61d0e500
```

Do not manually guess the prior build number; restore the file from that parent commit.

Do not run `./run.sh` afterward, because that will stamp it again.

The final cleanup commit should leave no build-number-only production-file change.

---

## 7. Personal signing-identity details in committed validation text

The Keychain validation document currently contains specific personal Apple Development identity details that are not required for the technical conclusion.

Do not remove evidence that an Apple-issued development identity with a stable Team ID was tested.

But reduce unnecessary personally identifying details where possible.

Preferred form:

```text
Apple Development: <local personal development identity>
TeamIdentifier: <redacted/non-secret identifier omitted from public-facing narrative>
```

or another form that preserves:

```text
Apple-issued identity
stable Team ID present
different CDHash rebuild succeeded
```

without preserving the personal email/account label in the validation narrative.

Do not alter actual signing configuration or Keychain state.

---

## 8. No further live rebuilds before Friday

This task is documentation/security hygiene plus the accidental Info.plist restore.

Do not:

- run `./run.sh`;
- re-sign the app;
- change the real Keychain item;
- trigger another fresh-CDHash Keychain cycle;
- rerun live Realtime UAT;
- migrate to Apple Development signing.

The already-recorded runtime validation is sufficient.

---

## 9. Verification

Because this task must not change runtime code, do not run a new full XCTest/build cycle solely for documentation cleanup.

Instead run:

```bash
git diff --check
git diff --stat
git status --short
```

Verify the final diff contains only:

- `docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md`;
- `StealthApp/Resources/Info.plist` restoration to the parent value;
- optionally a narrowly relevant security/operator doc if genuinely required.

No Swift/runtime/script behavior should change in this pass.

Also search tracked files for the unsafe diagnostic pattern:

```text
security find-generic-password -g
```

Expected final result:

- no documentation recommends it;
- if retained as historical text, it must be explicitly marked unsafe and never to be rerun.

Do not run the command itself.

---

## 10. Security audit

Confirm:

- real API key not printed during this task;
- no Keychain value data read during this task;
- no real API-key ACL mutation;
- no signing change;
- no `run.sh`;
- no new logs containing secrets;
- no secret committed;
- no personal Apple-account email added to new text;
- Info.plist restored to the parent commit version.

---

## 11. Commit and push

Work on `main`.

Suggested commit:

```text
Close Keychain security hygiene audit
```

Push `origin/main`.

Do not amend/rewrite the historical commits.

---

## 12. Completion report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. whether `security find-generic-password -g` was previously run with output safely suppressed;
5. exposure classification:
   - NO CONFIRMED EXPOSURE; or
   - POTENTIAL API KEY EXPOSURE;
6. manual rotation recommendation if applicable;
7. validation-doc correction;
8. personal signing-identity redaction performed;
9. Info.plist restoration result;
10. confirmation no runtime Swift/script logic changed;
11. `git diff --check` result;
12. `git status --short` result;
13. HEAD/origin-main sync;
14. Friday interview build status;
15. durable signing migration status;
16. deviations.

Final status should remain:

```text
FRIDAY INTERVIEW RUNTIME: FROZEN / SAFE
UNATTENDED FRESH-REBUILD UAT: FAIL-FAST, MANUAL KEYCHAIN GATE MAY BE REQUIRED
POST-FRIDAY DURABLE SIGNING MIGRATION: DEFERRED
```

Stop after this security-hygiene closure.
