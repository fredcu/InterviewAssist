# Next Execute Prompt — Final Interview Profile State-Consistency Fixes

## Objective

Apply a very small, focused hardening pass to current main at commit b9bc905081b0c68c1497127e3de4c0196ab0cb3c.

This is the final pre-live fix. Do not redesign Interview Profiles, retrieval, JD analysis, PromptBuilder policy, Realtime, audio, VAD, or Matrix architecture.

Priority:
correct state > preserve user draft > visible failure > no runtime latency impact

## 1. Mutation APIs must return success/failure

Current InterviewProfileStore.save(...), activate(...), and delete(...) persist safely at the store layer, but the UI cannot reliably know whether the operation succeeded.

Change these mutation APIs to return Bool or a similarly small Result.

Required semantics:
- validation/persistence failure -> return failure;
- success -> return success;
- lastError still carries the user-visible message;
- no async/network behavior.

## 2. Save failure must preserve the editor draft

Current UI can overwrite a failed edited draft with the previously persisted profile because it reloads stored state immediately after calling save.

Required behavior:
- Save succeeds -> refresh draft from the persisted/normalized profile.
- Save fails -> keep the user's current draft exactly available for correction.
- Show lastError.
- Do not replace the draft with old stored data.

Gate the post-save draft refresh on the mutation success result.

## 3. Save & Activate must not activate after a failed save

Current flow calls save and then activate regardless of whether save succeeded.

Preferred implementation: add one store operation such as saveAndActivate(profile, boundaryItemIDs:) that:
1. validates and normalizes the candidate profile;
2. builds candidateProfiles;
3. sets candidate activeProfileID to profile.id;
4. persists one candidate InterviewProfileDocument exactly once;
5. only on successful persistence publishes both profiles and activeProfileID.

This is preferred because profile content + active selection become one document-level transaction and avoid a second write.

Failure semantics:
- draft remains unchanged;
- previous profiles remain unchanged;
- previous activeProfileID remains unchanged;
- lastError remains visible;
- a failed save must never be followed by activate;
- validation error must not be cleared by a later activate call.

Add tests for invalid edited existing profile + Save & Activate, and for injected persistence failure.

## 4. Delete failure must not clear/select a new draft

Current UI calls delete and then selects a new draft even when persistence fails.

Required behavior:
- delete succeeds -> if the deleted profile is currently edited, selectNew().
- delete fails -> keep current draft/selection, stored profile, and active ID unchanged; show lastError.

Use the mutation success result to gate UI clearing.

## 5. Validate profiles loaded from disk

InterviewProfilePersistence.loadWithWarning() currently validates JSON/schema/duplicate IDs/active ID but does not enforce InterviewProfile.validated() on decoded profiles.

A hand-edited or older file can therefore contain structurally valid but over-limit fields.

Required behavior:
- run each decoded profile through validated();
- preserve normal harmless trimming from validated();
- normalize Focus-wins-over-Support where possible without requiring live KnowledgeItem metadata;
- preserve stale IDs for later runtime-safe ignoring/UI warning;
- do not attempt boundary-ID filtering here unless metadata is actually available.

If any persisted profile fails declared limits:
- fail safely to an empty profile document, consistent with malformed-file behavior;
- return a nonfatal warning explaining profile data is invalid;
- log a compact diagnostic;
- app launch continues;
- Matrix-only answering continues;
- do not silently truncate JD/notes/context.

Add tests for overlong name, JD, notes, too many context lines, overlong context line, and valid whitespace-normalized persisted profiles.

## 6. Preserve current hardening

Do not regress:
- fallback-only means no substantive item beyond profile.core;
- profile.core + erp.systems.core is not fallback-only;
- long role context always allowed only for openEnded/hypothetical/scenario;
- factualBackground gets long role context only on fallback-only;
- role-context section <= 1,200 chars;
- labels never cut mid-label;
- full JD absent from ActiveInterviewContext;
- full JD never sent in live prompt;
- persist-before-publish store semantics;
- UI surfaces lastError;
- JD analyzer stays local/deterministic/no-network;
- profile switching adds no live model call or hotkey-time disk read.

## 7. Protected runtime areas

Do not modify:
RealtimeClient.swift
Config.swift
AudioCaptureManager.swift
MicCaptureManager.swift
OverlayWindow.swift
QuestionAssembler.swift
run.sh
setup-signing.sh
Stealth.entitlements
Resources/Info.plist
KnowledgeRetriever.swift
JDProfileAnalyzer.swift
MatrixPersistence.swift
MatrixStore.swift

Expected changes should stay around:
InterviewProfilePersistence.swift
InterviewProfileStore.swift
InterviewProfileManagerView.swift
InterviewProfile.swift
profile tests

Keep unchanged:
target/module = Stealth
executable = Stealth
bundle ID = com.stealth.app
Keychain service = com.stealth.app
signing identity = Stealth Local Signing

Do not run ./run.sh while the user is away.
Do not change Keychain/TCC.

## 8. Tests

Add focused tests for:
- save success/failure return semantics;
- save validation failure;
- save persistence failure;
- activate persistence failure;
- delete persistence failure;
- saveAndActivate success, validation failure, persistence failure, and previous-active rollback;
- valid persisted-profile validation/normalization;
- invalid persisted over-limit fields -> safe empty document + warning.

Avoid screenshot/UI automation. Test result-driven behavior through store/helper logic where practical.

Previous safe suite:
156 tests, 0 failures, with AppCoordinatorRegressionTests excluded.

Repository count before this change:
161 XCTest methods total = 156 safe/no-Keychain + 5 AppCoordinatorRegressionTests.

After this task, safe count should increase by newly added tests.

Run:

cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test

Then run Debug and Release builds with CODE_SIGNING_ALLOWED=NO.

Do not run live OpenAI tests yet.

## 9. Commit

Commit message:
Fix Interview Profile mutation consistency

Push to main.

## 10. Completion report

Report:
1. commit SHA;
2. changed files;
3. mutation API return semantics;
4. exact Save failure UI behavior;
5. exact Save & Activate implementation and whether it uses one persistence write;
6. exact Delete failure UI behavior;
7. persisted-profile validation behavior;
8. new/updated tests and counts;
9. safe test-suite result;
10. Debug build result;
11. Release build result;
12. AppCoordinator regression status;
13. protected-file status;
14. HEAD/origin-main sync;
15. any deviation from this prompt.

Do not make unrelated changes.
