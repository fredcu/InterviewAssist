# Next Execute Prompt — Paste review remediation

## Role and objective

You are the implementation agent. Fix the review findings below, add focused regression coverage, update the behavior notes, and return the result for a fresh independent review. Do not self-review or report PASS.

This handoff replaces the completed Paste follow-up. The history claim and sequential key-cache invalidation have already been fixed; do not redo them.

## Current state and authority

- Repository: `/Users/fredcu/Project/InterviewAssist`.
- Required branch: `main`.
- Code under review: `0888a06256ea82c873d6820a6d40a478c4ef6f77` (`fix: one paste send at a time and reload the key after a change`).
- At this handoff update, local `main` and live `origin/main` both pointed to that code commit. This handoff and the model-neutral wording changes in the archived review documents are committed and pushed on `main`.
- Before editing, verify `main`, a clean worktree, local/remote parity, and that the code-under-review commit above is an ancestor of `HEAD`. If the branch or ancestry differs, the remote has advanced, or the worktree is dirty, stop and report it. Do not reset, clean, stash, switch branches, or force-push.
- The new code changes have no physical-device smoke. Keep that status explicit.
- The active handoff uses “independent reviewer”; do not name a specific review model.

## Review findings to fix

### 1. Reprepare services after a key change during preparation

`prepareServices()` shares an in-flight task. If Settings saves or clears the key while that task is running, `invalidatePreparedServices()` advances the generation but leaves the old task available. A Paste started after the key change can join that task and proceed without preparing services from the new key.

Acceptance:

- A Paste started after a successful Save Key or Clear cannot use a preparation that began before that key change.
- A stale preparation cannot mark the cache ready or clear a newer preparation.
- Add a deterministic concurrency test with the injected service-preparation seam: hold the first preparation, invalidate the key, start another Paste, then release the first preparation. Prove the post-change Paste waits for a fresh preparation before it is accepted. Do not access the user's Keychain or network in tests.

### 2. Allow staging the next question while one Paste is pending

`OverlayView` disables the `TextEditor` while a send is in flight, but the handoff's manual check requires typing a new question during that wait and confirming it is retained. The action guard and disabled Send button already prevent duplicate submissions; keeping the editor enabled lets the user stage the next question.

Acceptance:

- Keep the Paste editor enabled while a submission is pending; keep the Send button disabled and keep the `sendPasted()` in-flight guard.
- After acceptance, clear the editor and return to Live only if it still contains exactly the submitted text. If the user typed a different question while waiting, keep that text and stay on Paste. On refusal, keep the text.
- Update `CLAUDE.md` if it still says the editor is disabled during a send.
- No XCUITest target exists. Include owner steps for the double-submit and retained-text checks; do not claim they were run without evidence.

## Allowed files

- `StealthApp/Sources/Stealth/Overlay/OverlayView.swift`
- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift`
- `StealthApp/Sources/Stealth/Settings/SettingsView.swift` only if the accepted key-change behavior requires it.
- Focused tests under `StealthApp/Tests/StealthTests/`.
- `CLAUDE.md` for accurate behavior notes and owner manual checks.
- This `next-execute-prompt.md` to record blockers or the next authorized step.

Do not change `HistoryLog`, audio capture, Realtime protocol, Keychain implementation, signing, entitlements, permissions, model prompts, README history wording, or unrelated behavior. Add no dependency.

## Validation and manual evidence

Run the focused Paste tests, then the full macOS test target:

```bash
cd StealthApp
/opt/homebrew/bin/xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO -only-testing:StealthTests/AppCoordinatorPasteTests test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

Also inspect `git diff --check` and the final diff. Do not run `./run.sh`, sign, install, launch, terminate, reset, or alter Keychain/TCC state; no device operation is authorized in this pass.

Report owner manual steps to: (a) send once and press ⌘Return again during preparation, confirming one line and one history entry; (b) type a different question while the first send is pending, confirm it stays in Paste after acceptance, then send it and confirm a second line; (c) replace the API key during an in-flight preparation, then confirm the next Paste uses the new key without Start. Do not claim these checks were performed unless evidenced.

## Completion and routing

- Keep the implementation, focused tests, behavior-note update, and any necessary handoff update in a focused commit on `main`.
- Before pushing an updated handoff, check live `origin/main` and require a fast-forward. Preserve existing commits; never force-push.
- Report commit IDs, test results, remaining owner checks, and route the result to a fresh independent reviewer. The review model is not fixed. Do not self-certify PASS.
- If a required fix cannot fit the allowed files, stop and record the exact blocker here instead of broadening scope silently.

The final report must be concise and Chinese. Its last visible line must be exactly `完成时间：HH:MM`, using the actual `Australia/Sydney` system time read immediately before reporting, in 24-hour format.
