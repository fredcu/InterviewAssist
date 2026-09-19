# Next Execute Prompt — Interview Profile Hardening Before Live Test

## Objective

Audit-driven hardening for the Interview Profile implementation in:

```text
b195267338f91273c9cb6001ea72ebb87a86c6bd
```

Do not redesign the feature. Keep the architecture from:

- `docs/INTERVIEW_PROFILE_DESIGN.md`
- `docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md`

The goal is to fix a small number of correctness/reliability issues before the first live A/B interview-profile test.

Priority remains:

```text
answer reliability
> factual / boundary compliance
> live usability
> first-token latency
> cost
```

No new model call, no embeddings, no network-based JD analysis.

---

## 1. Fix PromptBuilder "fallback-only" detection

Current `PromptBuilder.activeRoleSection(...)` uses:

```swift
let isFallbackOnly = retrieved.itemIDs.contains("profile.core")
```

That is too broad.

A result can contain `profile.core` **and** a real specific item. In that case the request is not fallback-only, but the current code may inject the full Role Context/Interview Notes into a direct personal-experience or gap question.

Required fix:

- define fallback-only as a result with no substantive retrieved item beyond `profile.core`;
- do not use plain `.contains("profile.core")` as the fallback test;
- a direct specific retrieval such as `["profile.core", "erp.systems.core"]` must be treated as strong/specific, not fallback-only.

Add tests for:

```text
personalExperience + [profile.core, erp.systems.core]
-> ACTIVE INTERVIEW ROLE header allowed
-> ROLE CONTEXT omitted
-> INTERVIEW NOTES omitted
```

and:

```text
personalExperience + [profile.core] only
-> fallback behavior may include compact role context
```

Do not change the verified-evidence/boundary behavior.

---

## 2. Tighten role-context inclusion for factualBackground

Current implementation includes the longer role context for **every** `.factualBackground` route.

That is broader than the design's "factualBackground when useful" requirement and unnecessarily grows prompts for specific factual/domain questions.

Required behavior:

### Always eligible for compact full role context

```text
openEnded
hypothetical
scenario
```

### factualBackground

Include the longer role context only when it is actually a fallback / weak-context case.

For a specific factual question with substantive retrieved evidence, keep only the small Company/Role header.

Examples:

```text
"What is cycle counting?"
+ substantive inventory evidence
-> no long Role Context

unknown factual/domain question
+ profile.core-only fallback
-> compact Role Context allowed
```

Keep the existing ~1,200 character total budget.

Add tests for both cases.

---

## 3. Make the 1,200-character role-context cap structurally safe

Current code builds the whole section and then does:

```swift
String(text.prefix(maxRoleContextChars))
```

That can cut a role-context line or note mid-sentence, and with pathological oversized header fields can cut before/inside the "NOT PERSONAL EVIDENCE" labeling.

Refactor the section builder so:

- the header is constructed from validated fields;
- the job-side/non-personal-evidence label is never partially truncated;
- context is appended line-by-line within the remaining budget;
- notes are appended only if their label + useful content fit;
- no arbitrary mid-label truncation;
- total returned section remains <= `maxRoleContextChars`.

It is acceptable to omit later context lines/notes when the budget is exhausted.

Do not increase the cap.

---

## 4. Enforce InterviewProfile storage limits

The model currently declares limits such as:

```text
name <= 120
company <= 160
roleTitle <= 160
fullJobDescription <= 50,000
roleContextLines <= 8
each role-context line <= 300
interviewNotes <= 1,500
```

but the current save path does not enforce them.

Add centralized profile validation before persistence.

Requirements:

- do not silently discard a user's whole draft;
- invalid data must not be persisted;
- keep the editor draft intact on validation failure;
- expose a clear nonfatal error to the Interview Profiles UI;
- Focus-wins-over-Support and boundary-item stripping must still happen;
- trim surrounding whitespace where harmless, but do not rewrite JD wording;
- reject over-limit values rather than silently truncating the stored full JD.

Add unit tests for each limit category, including too many context lines and an overlong context line.

The live prompt still keeps its independent 1,200-char cap.

---

## 5. Make profile save/activate/delete persistence-consistent

Current `InterviewProfileStore` mutates published in-memory state first and then calls persistence.

If disk persistence fails, the live in-memory profile state can differ from the on-disk state while only `lastError` indicates failure.

Harden this.

Required semantics:

### save

```text
validate/normalize candidate
-> persist candidate document
-> only then publish profiles / clear error
```

If persistence fails:

- previous in-memory profiles remain active;
- activeProfileID remains unchanged;
- draft remains in the editor;
- lastError explains the failure.

### activate

Persist the candidate activeProfileID first, then publish it.

If persistence fails, keep the previous active profile.

### delete

Persist the candidate document first, then publish deletion.

If deleting the active profile, candidate activeProfileID becomes nil only on successful persistence.

Add a small persistence failure injection seam and tests for save/activate/delete failure rollback.

Do not add any disk I/O to `requestSuggestion`; this concerns editor/menu mutations only.

---

## 6. Surface profile persistence/load warnings in UI

Malformed/unsupported profile files must still fail safe to an empty profile set.

But do not make such failures invisible except in DebugLog.

Expose a nonfatal warning/error from `InterviewProfileStore` so the Interview Profiles window can show that profile data could not be loaded or saved.

Do not block app startup or Matrix-only answering.

---

## 7. Preserve the fast live path

Do not change:

```text
QuestionAssembler
QuestionRouter
RealtimeClient
Config
audio/VAD/transcription
Option+Space behavior
Matrix/Knowledge persistence
Keychain
signing
bundle identifiers
```

Live request path must still be:

```text
question
-> local route
-> in-memory profile snapshot
-> local retrieval
-> compact prompt
-> ONE response.create
```

No extra disk read on hotkey.
No extra network call.
No full JD in runtime snapshot or prompt.

---

## 8. Regression tests

Keep every existing profile and pre-profile regression green.

Specifically re-run:

- InterviewProfilePromptTests
- InterviewProfileRetrievalTests
- InterviewProfileStoreTests
- InterviewProfilePersistenceTests
- JDProfileAnalyzerTests
- existing PromptBuilderTests
- existing KnowledgeRetrieverTests
- RealtimeClientSessionPayloadTests

The repository currently contains:

```text
144 total XCTest test methods
5 AppCoordinatorRegressionTests
139 safe/no-Keychain tests
```

The prior completion report's "41 new tests" was a reporting mismatch. The current repository actually has **39 Interview Profile test methods**:

```text
InterviewProfilePersistenceTests  6
InterviewProfileStoreTests        6
JDProfileAnalyzerTests            9
InterviewProfileRetrievalTests   11
InterviewProfilePromptTests       7
-----------------------------------
total                            39
```

Do not treat this reporting mismatch as a code bug.

While the user is away, do not run `./run.sh` or alter Keychain/TCC.

Run the safe suite with `AppCoordinatorRegressionTests` excluded if needed, then Debug and Release builds with signing disabled.

---

## 9. Protected files

Do not modify:

```text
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
```

Keep unchanged:

```text
target/module       Stealth
executable          Stealth
bundle ID           com.stealth.app
Keychain service    com.stealth.app
signing identity    Stealth Local Signing
```

---

## 10. Commit

Commit message:

```text
Harden Interview Profile context and persistence
```

Push to `main`.

---

## 11. Completion report

Report:

1. commit SHA;
2. changed files;
3. exact fallback-only logic;
4. exact factualBackground role-context gating;
5. safe 1,200-char role-context construction behavior;
6. profile validation behavior and UI error handling;
7. save/activate/delete rollback behavior on persistence failure;
8. new/updated test counts;
9. safe test-suite result;
10. Debug build result;
11. Release build result;
12. AppCoordinator regression status;
13. protected-file status;
14. HEAD/origin-main sync;
15. any deviation from this prompt.

Do not make unrelated changes.
