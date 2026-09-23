# Next Execute Prompt — Final Keychain Documentation Correction

## Objective

Make one documentation-only correction after:

```text
0dcccbcd0b2fc61a9af44bd55bc1963a7a43be23
Close Keychain security hygiene audit
```

Do not change runtime code, scripts, signing, Keychain state, API keys, build numbers, or Friday interview behavior.

---

## 1. Preserve the accepted pass-5 results

Keep these conclusions unchanged:

```text
NO CONFIRMED EXPOSURE
FRIDAY INTERVIEW RUNTIME: FROZEN / SAFE
UNATTENDED FRESH-REBUILD UAT: FAIL-FAST, MANUAL KEYCHAIN GATE MAY BE REQUIRED
POST-FRIDAY DURABLE SIGNING MIGRATION: DEFERRED
```

The pass-5 evidence that the unsafe historical `security find-generic-password -g` output was piped through a filtering `grep` before reaching captured output is sufficient for the current "NO CONFIRMED EXPOSURE" classification.

Do not rerun that command.

---

## 2. Correct one factual contradiction in §12.9

Current text in:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
§12.9
```

says, in substance:

```text
A metadata-only SecItemCopyMatching query can omit kSecReturnData,
"as KeychainStore.checkAvailability()'s own non-interactive probe already does".
```

That parenthetical is incorrect.

The current runtime implementation intentionally does the opposite:

```text
KeychainStore.checkAvailability()
→ child process
→ KeychainStore.decryptProbeOnce()
→ nonInteractiveReadQuery()
→ kSecReturnData = true
```

because the runtime preflight must prove **secret decryptability**, not merely item existence.

This was the entire reason pass 2 replaced the earlier `kSecReturnData=false` existence check.

### Required replacement

Make the distinction explicit:

```text
For audit/metadata inspection:
- use security find-generic-password without -g, or
- use a separate Security.framework attributes-only query that does not request kSecValueData.

For InterviewAssist runtime readiness:
- KeychainStore.checkAvailability intentionally requests kSecReturnData=true
  in a no-UI child-process probe, because it must prove the actual secret can
  be decrypted non-interactively.
```

Do not imply the runtime decryptability probe is a metadata-only query.

---

## 3. Tighten the safe CLI wording

The current §12.9 sentence says the no-`-g` command returns:

```text
attributes only (cdat, mdat, acct, svce, ACL info)
```

Do not promise "ACL info" from that command unless it was directly observed and documented.

Prefer:

```text
security find-generic-password -s "com.stealth.app" -a "openai-api-key"
(without -g) can be used for non-secret item attributes/metadata.
For detailed ACL inspection, use the read-only Security.framework ACL APIs
already used in the earlier audit.
```

The important guarantee is that the safe metadata path does not request/display the password value.

---

## 4. No runtime activity

Do not run:

```text
./run.sh
xcodebuild
codesign
security find-generic-password -g
--keychain-authorize
Realtime live tests
```

Do not touch:

```text
StealthApp/Sources/**
StealthApp/scripts/**
StealthApp/Resources/Info.plist
real Keychain item
signing identities
Prysmian pack
```

This is documentation-only.

---

## 5. Verification

Run only:

```bash
git diff --check
git status --short
git diff --stat
```

Final diff should contain only:

```text
docs/KEYCHAIN_UNATTENDED_TEST_VALIDATION.md
```

Verify the document no longer contains the false statement that the current runtime `checkAvailability()` omits `kSecReturnData`.

Historical discussion of pass 1 using `kSecReturnData=false` should remain because it is valid history.

---

## 6. Commit and push

Suggested commit:

```text
Correct Keychain validation wording
```

Push `origin/main`.

---

## 7. Completion report

Report:

1. starting SHA;
2. final SHA;
3. changed files;
4. exact corrected statement;
5. confirmation runtime preflight remains documented as `kSecReturnData=true`;
6. confirmation metadata-only inspection is clearly separated from runtime decryptability testing;
7. confirmation no unsafe `-g` command was rerun;
8. confirmation no runtime/build/signing/Keychain action occurred;
9. `git diff --check`;
10. HEAD/origin-main sync;
11. working-tree status.

Stop after this documentation correction.
