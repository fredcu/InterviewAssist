## Task (independent review): Paste key refresh and pending-send behavior

### Role, state, and authority

- Role: fresh independent reviewer. Status: implementation is pushed; independent review is pending.
- Branch: `main`. Review base: `0888a06256ea82c873d6820a6d40a478c4ef6f77`. Implementation commit: `77a134d035cfce4740cfef04fe22608227b8b190`.
- Verify `main`, a clean worktree, local/remote parity, and that the implementation commit is an ancestor of `HEAD`. The handoff/policy update commit may follow it. Stop if branch, ancestry, remote, or worktree checks fail.
- The implementation commit reports 86 tests passing and a regression test that fails against the previous stale-preparation behavior; verify this independently.
- Cold-start physical-device smoke and owner UI checks have not been run. No device operation is authorized.

### Review scope

1. Confirm a Paste started after Save Key or Clear cannot join a service preparation started before the key change. Check that late completion cannot mark stale services ready or clear a newer preparation. Inspect `testPasteAfterAKeyChangeDoesNotJoinAStalePreparation` and its failure behavior.
2. Confirm the Paste editor stays enabled while a send is pending, while Send is disabled and the action guard prevents duplicate submissions. Confirm accepted text is cleared only when the editor still contains that exact text; otherwise the draft stays in Paste.
3. Check `CLAUDE.md` matches the behavior and lists the owner checks. Treat implementation commit test totals as unverified until rerun.

### Verification and boundaries

Review the diff from the base through the implementation commit. Run:

```bash
cd StealthApp
/opt/homebrew/bin/xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO -only-testing:StealthTests/AppCoordinatorPasteTests test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

Also run `git diff --check 0888a06256ea82c873d6820a6d40a478c4ef6f77..77a134d035cfce4740cfef04fe22608227b8b190`. Do not edit implementation files, sign, install, launch, reset, or alter Keychain/TCC state. Record the verdict and next task in this handoff, then commit and push per `AGENTS.md`.

Report owner manual steps for: double-submit during preparation (one line and history entry); type a new question during a pending send, confirm it remains and can be sent; replace the key during preparation, then confirm the next Paste uses it without Start. Do not claim these checks ran without evidence.

The final report must be concise and Chinese. Its last visible line must be exactly `完成时间：HH:MM`, using the actual `Australia/Sydney` system time read immediately before reporting, in 24-hour format.

下一步：本 handoff 由全新的独立审核会话执行；若 FAIL，交回原实现会话做限定整改；若 PASS，交给产品负责人执行上述手工检查。
