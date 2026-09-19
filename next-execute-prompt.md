# Next Execute Prompt — Final Router Boundary Micro-Fix

## Objective

Apply one final micro-fix to QuestionRouter after post-implementation review of commit:

`367488a724779de25c2575a4c6e222865803302e`

This is intentionally small. Do NOT redesign the router, add new architecture, or broaden scope.

The current router already passes:
- original 83-case paraphrase corpus;
- 16-case generalization follow-up corpus;
- contraction normalization;
- future-role generalization;
- scenario generalization;
- SAP/WMS boundary tests.

The remaining issue is a matcher-boundary bug in `containsPhrase()`, plus one unnecessary company-specific literal.

Priority:
correct phrase-boundary semantics > regression safety > minimal diff

---

## 1. Scope

Modify ONLY:

- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`
- `StealthApp/Tests/StealthTests/QuestionRouterTests.swift`

Do not modify any other production or test file.

If another file appears necessary, STOP and report why.

Do not modify:
- TextNormalizer.swift
- KnowledgeRetriever.swift
- PromptBuilder.swift
- QuestionAssembler.swift
- RealtimeClient.swift
- Config.swift
- Interview Profile code
- Matrix code
- audio/VAD code
- run.sh
- signing/TCC/Keychain files
- model/transcription settings

---

## 2. Fix `containsPhrase()` whole-phrase semantics

Current implementation effectively does:

```swift
let canonicalPhrase = QuestionRouter.canonicalize(phrase)
return padded.contains(" \(canonicalPhrase) ") || norm.contains(canonicalPhrase)
```

The second fallback:

```swift
norm.contains(canonicalPhrase)
```

reintroduces raw substring matching and can violate phrase/token boundaries.

Example:
- searching for canonical phrase `"if"`
- text containing `"different"`
- raw substring matching can treat `different` as containing `if`

That can incorrectly activate conditional/scenario logic.

Required fix:
- make `containsPhrase()` use true whole-phrase matching only;
- keep question text and rule literal in the same canonicalized space;
- remove the unsafe raw substring fallback;
- preserve multi-word phrase matching;
- preserve single-word whole-token matching;
- preserve `s&op` handling through existing canonicalization/TextNormalizer behavior.

A simple padded whole-phrase check is acceptable if correct:

```swift
let canonicalPhrase = QuestionRouter.canonicalize(phrase)
guard !canonicalPhrase.isEmpty else { return false }
return padded.contains(" \(canonicalPhrase) ")
```

Use the smallest correct implementation.

Do NOT add regex for every phrase.
Do NOT add a runtime phrase index.
Do NOT add fuzzy matching.

---

## 3. Remove company-specific runtime literal

Current `fitPhrases` includes:

```
"why komatsu"
```

Remove it.

The generic short-company matcher already exists:

```
shortWhyCompanyRegex
```

The router must remain company-agnostic.

These must still route `.openEnded`:

```
Why Komatsu?
Why Amazon?
Why Stryker?
Why Acme Corp?
```

Do not add replacement company names.

---

## 4. Add focused adversarial regression tests

Add a small focused test set, not another large corpus.

At minimum include:

### Substring-boundary regression

```
How would you manage different urgent priorities in this role?
```

Expected:
- primary = `.hypothetical`
- NOT `.scenario`

Reason:
- `different` must not accidentally satisfy `if`.

Also:

```
How would you prioritize different urgent tasks in this position?
```

Expected:
- primary = `.hypothetical`
- NOT `.scenario`

Add at least one direct matcher-level or route-level case demonstrating that a token containing the letters `if` does not satisfy an `if` phrase test.

### Generic company motivation

```
Why Komatsu?
Why Amazon?
Why Acme Corp?
```

Expected:
- all `.openEnded`
- no company-specific production literal required.

### Preserve existing intended conditional behavior

Include at least one real conditional scenario that must remain scenario, for example:

```
If the supplier misses the shipment, how would you respond?
```

Expected:
- `.scenario`

And one role-entry conditional that must remain hypothetical:

```
If you joined us tomorrow, what would you focus on first?
```

Expected:
- `.hypothetical`
- NOT `.scenario`

Do not copy large test corpora into production.

---

## 5. Preserve all existing behavior

The existing 99 routing corpus cases must remain green.

In particular preserve:

- `What would you focus on in your first 90 days in this role?` -> hypothetical
- `Would you tell me about your ERP experience?` -> personalExperience, not hypothetical
- `How would you use your ERP experience in this role?` -> hypothetical + personalExperience
- `Tell me about a time you handled conflicting priorities.` -> behavioural
- `Suppose two managers gave you conflicting priorities. How would you handle it?` -> scenario
- `What experience do you have with SAP?` -> gapBridge + personalExperience
- `How would you get up to speed with SAP?` -> gapBridge primary + hypothetical secondary
- `Have you configured a WMS?` -> gapBridge
- `Have you worked with WMS?` -> personalExperience, not gapBridge
- contraction / curly-apostrophe cases from the previous follow-up

Do not change precedence.

Do not change QuestionType.

Do not change QuestionRoute API.

---

## 6. Runtime requirements

Must remain:
- synchronous
- local
- deterministic
- no LLM
- no network
- no embeddings
- no disk I/O
- no runtime corpus lookup

Do not claim a specific microsecond latency unless you actually benchmark it.

It is sufficient to state that no meaningful new runtime dependency or algorithmic cost was introduced.

---

## 7. Test and build

Run focused QuestionRouter tests first.

Then run the safe suite:

```bash
cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test
```

Then run Debug and Release builds with:

```
CODE_SIGNING_ALLOWED=NO
```

Do NOT:
- run `./run.sh`
- launch/install Stealth.app
- run live OpenAI tests
- change Keychain/TCC
- run AppCoordinatorRegressionTests in this task

---

## 8. Diff review before commit

Before committing, verify:

1. only QuestionRouter.swift and QuestionRouterTests.swift changed;
2. `containsPhrase()` no longer uses unsafe raw substring fallback;
3. whole-phrase semantics still support multi-word phrases;
4. `different` does not accidentally satisfy `if`;
5. `why komatsu` is removed from production literals;
6. generic `Why <Company>?` still routes openEnded;
7. original 99 corpus cases still pass;
8. SAP/WMS boundary behavior still passes;
9. no new model/network/disk dependency exists.

---

## 9. Commit

Commit message:

```
Fix router phrase boundaries
```

Push to `main`.

---

## 10. Completion report

Report:

1. commit SHA;
2. changed files;
3. exact `containsPhrase()` change;
4. confirmation that raw substring fallback is gone;
5. confirmation `why komatsu` was removed;
6. new adversarial test cases added;
7. exact result for:
   - `How would you manage different urgent priorities in this role?`
   - `How would you prioritize different urgent tasks in this position?`
   - `Why Komatsu?`
   - `Why Amazon?`
   - `If the supplier misses the shipment, how would you respond?`
   - `If you joined us tomorrow, what would you focus on first?`
8. focused QuestionRouter test result;
9. safe-suite result and final XCTest method count;
10. Debug build result;
11. Release build result;
12. confirmation original 99 corpus cases still pass;
13. confirmation SAP/WMS boundary tests still pass;
14. runtime dependency status;
15. protected-file status;
16. HEAD/origin-main sync;
17. any deviation from this prompt.

Do not make unrelated changes.
