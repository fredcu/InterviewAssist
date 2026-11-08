# Next Execute Prompt — Paste review follow-up

## Role and objective

You are the implementation model. Fix the findings from the latest independent review, add focused regression coverage, and return the result for another independent review. Do not self-review or report PASS.

This handoff is the current next step. The Paste feature, history handling, documentation, and initial tests were implemented and committed; do not redo that work.

## Current state and authority

- Repository: `/Users/fredcu/Project/InterviewAssist`.
- Required branch: `main`.
- Current `HEAD`: `e833559b08a7ce350331c18a7278d8a29bac0e91` (`chore: bump build number to 20261106.1249`).
- Feature commit: `b6567bf8a63fb48e505e1035bc52e33a23395e8d` (`feat: paste text without starting a listening session`).
- `origin/main` tracking ref and live remote were both `1329514436616466c6dcbcae4db2e1d33f08add8` when this handoff was updated; local `main` is two commits ahead.
- Every handoff update must be committed and pushed to `origin/main`. Before each push, check the live remote and require a fast-forward; never force-push. If the remote has advanced, stop and report the mismatch.
- At handoff update, the only untracked file is this `next-execute-prompt.md`; the feature and build-number changes are committed. Preserve all existing commits and this handoff.
- The feature commit message reports 84 tests passed. The reviewer did not rerun them; rerun the required tests below.
- Cold-start Paste has not had a new physical-device smoke. Keep that status explicit.
- Before editing, recheck branch, `HEAD`, live `origin/main`, and worktree status. If `main`, the expected `HEAD`, or the worktree differs, stop and report it. Do not reset, clean, stash, or switch branches.

## Review findings to fix

### 1. Prevent overlapping sends and preserve new text

In `OverlayView.sendPasted()`, the async task leaves the editor and Send button active until `submitText` finishes. A fast second ⌘Return captures the same text and commits it again. If the user types a new question while the first send is waiting, the first completion clears that new text and switches away from Paste.

Acceptance:

- Only one Paste submission can be in flight from the UI; guard the action as well as disabling the editor and Send while it runs.
- The UI clears and returns to Live only after acceptance, without clearing text that was not part of the accepted submission.
- Add the smallest regression check supported by the existing test setup. There is no XCUITest target; include a manual double-submit check in the handoff result if UI behavior cannot be tested in XCTest.

### 2. Reload prepared services after API-key changes

`SettingsView` saves or clears the Keychain entry and calls `refreshKeyState()`, but this only refreshes key availability. After a Paste prepares `Translator` and `ReplySuggester`, `servicesReady` remains true. Saving a replacement key therefore leaves later Paste requests using the old cached key until Start re-prepares the services.

Acceptance:

- After a successful Save Key or Clear action, invalidate the prepared-service cache. A failed save must not invalidate a usable cached key.
- The next Paste after saving a replacement key prepares both services again without starting audio.
- Add a deterministic test using the existing injected key-state and service-preparation seams. Do not access the user's Keychain or network in tests.

### 3. Correct the README history claim

`README.md` says everything shown is saved locally. Live partial transcript text is displayed from `onTranscriptDelta`, but only a completed line is recorded by `commitLine`.

Acceptance:

- Say that completed transcript lines and their generated history events are saved; say that in-progress partial text is not recorded.
- Keep the OpenAI and local-history disclosure accurate.

## Allowed files

- `StealthApp/Sources/Stealth/Overlay/OverlayView.swift`
- `StealthApp/Sources/Stealth/Stores/AppCoordinator.swift`
- `StealthApp/Sources/Stealth/Settings/SettingsView.swift` — newly authorized for invalidating prepared services after a successful key change.
- `StealthApp/Tests/StealthTests/AppCoordinatorPasteTests.swift` and other focused tests under `StealthApp/Tests/StealthTests/`.
- `README.md`; update `CLAUDE.md` or `docs/ARCHITECTURE.md` only if the accepted behavior there becomes inaccurate.
- This `next-execute-prompt.md`, to record any newly found review blocker or the next authorized step.
- `StealthApp/Resources/Info.plist` only for a separate `chore: bump build number` commit if the build number changes.

Do not change `HistoryLog` unless a concrete regression requires it. Do not change audio capture, Realtime protocol, Keychain implementation, signing, entitlements, permissions, model prompts, or unrelated behavior. Add no dependency.

## Validation and manual evidence

Run focused tests and then the full macOS test target:

```bash
cd StealthApp
/opt/homebrew/bin/xcodegen generate
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

Also inspect `git diff --check` and the final diff. Do not run `./run.sh`, sign, install, launch, terminate, reset, or alter Keychain/TCC state; no device operation is authorized in this pass.

Give the owner manual steps to check: (a) send once and press ⌘Return again during preparation, confirming one line and one history entry; (b) type a new question during a pending send, confirming it is retained; (c) replace the API key in Settings after one Paste and confirm the next Paste uses the new key without Start. Do not claim these checks were performed unless evidenced.

## Completion and routing

- Keep the fix, tests, README update, and this handoff in a focused commit on `main`.
- Keep any `Info.plist` build-number change in a separate `chore: bump build number` commit. Do not run `./run.sh` to create it because that script signs, installs, and launches the app.
- After every update to this handoff, commit the updated file and push the branch to `origin/main` if the live remote is still a fast-forward ancestor. The current handoff update also requires this push; it will include the two existing Paste commits.
- After implementation, report commit IDs, test results, remaining manual checks, and route the result to a fresh independent reviewer. Do not self-certify PASS.
- If a required fix cannot fit the allowed files, stop and update this handoff with the exact blocker instead of broadening scope silently.

The final report must be concise and Chinese. Its last visible line must be exactly `完成时间：HH:MM`, using the actual `Australia/Sydney` system time read immediately before reporting, in 24-hour format.
