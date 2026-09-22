# Next Execute Prompt — Interview Pack Phase 1.1 Hardening

Baseline: `9e43734330c95682650f98c02ec010f68d902f92` on `main`.

This is a **corrective hardening pass** for Phase 1. Do not start Phase 2 retrieval/runtime/UI work yet.

Design authority:

1. `docs/INTERVIEW_PACK_DESIGN.md`
2. `docs/README.md`
3. `docs/ARCHITECTURE.md` as current-code baseline

Work directly on `main`. Do not create a branch.

---

## 1. Why this pass exists

Independent review found that the Phase 1 core is structurally sound and correctly inert, but it is not ready to be the production parser baseline yet.

The main issue is that the representative test fixture does **not fully match the real FINAL interview Markdown style** that the product must support.

The real pack style includes a STAR-specific follow-up block shaped like:

```markdown
### Reserve STAR - 147 Kit Items / 294 BOM Updates
...

### Likely follow-ups for the Reserve Automation STAR

**Did it change the database directly?**
...

**How did you manage the risk of the automation making hundreds of wrong changes?**
...

**Why did you automate it instead of asking staff to do it manually?**
...

**What was the result?**
...
```

Current `parseStories` only recognises nested:

```markdown
#### Likely follow-ups
```

inside the STAR body.

Therefore the real sibling-`###` form is currently reported as an unrecognised STAR-library section and its prepared answers are dropped.

That must be fixed before retrieval is built on top of this structure.

The real FINAL pack also contains valid non-runtime sections such as:

```markdown
## Focus Capability Coverage
## Panel Lens
## Questions to Ask the Panel
```

These are part of the accepted source style. They should not be treated as malformed content merely because they are not retrieval candidates.

Finally, the real pack title commonly uses:

```markdown
# Sydney Trains - Warehouse Manager TFLE
```

without separate `**Company:**` / `**Role:**` lines. The model already has `company` and `roleTitle`; Phase 1.1 should populate them conservatively from this stable H1 form when explicit metadata is absent.

---

## 2. Preserve everything that is already correct

Do not rewrite the Phase 1 subsystem from scratch.

Keep:

- current InterviewPack models unless a very small additive field is genuinely needed;
- SHA-256 exact-byte fingerprint;
- deterministic Q IDs;
- deterministic follow-up IDs;
- deterministic quick-answer IDs;
- fatal/warning diagnostic model;
- Application Support storage location;
- managed `source.md` + `pack.json`;
- active `index.json`;
- import/replace/activate/deactivate/delete semantics;
- inert status: no live answer routing yet;
- no YAML;
- no LLM parsing;
- no Matrix/Profile/PromptBuilder/Router/Reatime changes for pack integration.

---

## 3. Fix real-style STAR-specific follow-ups

Update `InterviewPackParser.parseStories`.

It must support BOTH:

### Existing supported nested style

```markdown
### STAR 1 - ...
...
#### Likely follow-ups

**Question?**
Answer.
```

### Real production sibling style

```markdown
### Reserve STAR - ...
...

### Likely follow-ups for the Reserve Automation STAR

**Question?**
Answer.
```

The production sibling form must attach to the immediately preceding recognised STAR in the same `## Core STAR Library`.

Do not rely on an LLM or fuzzy semantic mapping of the heading text.

Deterministic rule:

- inside Core STAR Library, when a `###` heading begins with `Likely follow-ups` or `Follow-ups` (case-insensitive),
- attach that subsection to the immediately preceding successfully parsed STAR;
- if there is no preceding STAR, emit a warning and ignore the block;
- do not create a new STAR;
- preserve explicit follow-up questions as first-class `InterviewPackFollowUp` items;
- assign IDs under that STAR, e.g. `Reserve STAR.F01`, `Reserve STAR.F02` in document order;
- do not renumber already parsed nested follow-ups unpredictably if both forms appear. Define one deterministic sequence over all follow-ups for that STAR in source order.

Add tests using the exact sibling-`###` structure above.

Acceptance example:

```text
Reserve STAR followUps.count == 4
Reserve STAR.F01 question == "Did it change the database directly?"
Reserve STAR.F04 question == "What was the result?"
```

---

## 4. Recognise known auxiliary FINAL-pack sections

The following valid sections are intentionally non-runtime for now:

```text
## Focus Capability Coverage
## Panel Lens
## Questions to Ask the Panel
```

They are not primary retrieval candidates and do not need new runtime models in this pass.

However, parsing a valid FINAL pack containing them should **not** emit `unrecognisedSection` warnings.

Implement an explicit known-auxiliary-section rule.

Requirements:

- skip them deterministically;
- do not turn their contents into personal evidence;
- do not put them into spoken answers;
- do not warn merely because they are present;
- continue warning for truly unknown `##` sections.

Add tests proving:
- known auxiliary sections produce no warning;
- an actually unknown section still produces `.unrecognisedSection`.

---

## 5. Derive company/role from the normal H1 form

Current production-style source commonly uses:

```markdown
# Company Name - Role Title
```

with no explicit `**Company:**` / `**Role:**`.

When explicit metadata is absent, derive conservatively from the H1.

Required rule:

1. explicit `**Company:**` and `**Role:**` still win;
2. otherwise, if H1 contains a clear `" - "` separator with non-empty text on both sides:
   - left side -> company
   - right side -> roleTitle
3. do not guess when the H1 cannot be split unambiguously;
4. do not alter `title`; keep the full H1 as title.

Support at minimum:

```text
# Sydney Trains - Warehouse Manager TFLE
company = Sydney Trains
roleTitle = Warehouse Manager TFLE
```

For titles containing additional suffixes such as ` - FINAL Interview Pack`, be conservative. Do not create a brittle general-purpose title parser just for tests.

Add tests for:
- production one-separator H1;
- explicit metadata overriding H1 inference;
- unsplittable H1 -> nil company/role.

---

## 6. Strengthen source-of-truth integrity on load

`source.md` is the authoring/source-of-truth file and `pack.json` is compiled runtime data.

Current `InterviewPackPersistence.load()` accepts `pack.json` if it decodes and its ID matches the directory, without verifying that the managed `source.md` still exists and matches `sourceFingerprint`.

Harden this.

For every persisted pack loaded:

1. require `source.md` to exist and be readable;
2. compute SHA-256 from the exact source bytes;
3. require it to equal `pack.sourceFingerprint`;
4. if missing/mismatched:
   - skip the pack;
   - add a nonfatal load warning;
   - never make it active;
   - do not silently trust stale `pack.json`.

Do not auto-recompile on load in this pass. Recompile belongs to explicit import/replace flow.

Add tests:
- missing source.md -> pack skipped with warning;
- source.md modified after import -> pack skipped with warning;
- unchanged source+pack -> loads normally;
- active index pointing to an integrity-failed pack -> active cleared.

---

## 7. Add a production-shape parser fixture

Keep the compact fictional fixture if useful, but add a second fixture that mirrors the **structure** of the actual FINAL interview pack more closely.

It does not need Fred's real personal content.

It must contain:

- H1 `# Example Rail - Warehouse Manager TFLE` with no Company/Role metadata;
- `## Focus Capability Coverage`;
- Core STAR Library;
- Reserve STAR followed by sibling `### Likely follow-ups for the Reserve Automation STAR`;
- at least Q01 and Q02;
- `### Likely follow-ups` under Q sections;
- `## Technical Quick Answers`;
- `## Panel Lens`;
- `## Questions to Ask the Panel`;
- `## Do Not Overclaim`;
- `## 30-Minute Interview Timing`.

Assert that this production-shape fixture parses with:
- no fatal diagnostics;
- no warnings for the known auxiliary sections;
- Reserve STAR follow-ups preserved;
- company/role derived from H1;
- normal Q follow-ups preserved;
- quick answers/boundaries/timing preserved.

Do not add YAML/frontmatter.

---

## 8. Full Sydney Trains pack acceptance status

If the actual full Sydney Trains FINAL Markdown is available locally to the implementation session, run a read-only parser probe against it using the production parser.

Do not commit the personal interview pack into the repository unless explicitly authorised.

Report:
- primary question count;
- total explicit Q follow-up count;
- STAR count;
- Reserve STAR follow-up count;
- quick-answer count;
- boundary count;
- warnings/errors.

If the real file is not available, report `NOT EXECUTED`. Do not fabricate the result.

---

## 9. Resolve the red Debug-suite baseline before Phase 2

The Phase 1 implementation reported:

- focused Interview Pack tests: 44 passed;
- Release build: exit 0;
- `git diff --check`: clean;
- full Debug suite: 544 tests, 23 failures;
- baseline `a84be51`: 500 tests, same 23 failures.

So Phase 1 itself did not add new Debug failures, but the repository is still red.

Do not proceed to Phase 2 with a permanently red full suite.

First rerun the full Debug suite from current `main` and capture the **exact failing test names and assertion messages**.

Known reported areas include:

- `BehaviouralPrimaryProductionBenchmarkTests`;
- `UATTruthRegressionTests`;
- `KnowledgeStoreTests.testBundledP0TruthPreservesOwnership`;
- `KnowledgeRetrieverTests.testAbstractPersonalExperienceRetrievesBoundedCandidates`;
- `InterviewProfileRetrievalTests.testBehaviouralNoMatchDoesNotForceNonBehaviouralRoleItems`.

Important:

- These failures pre-date InterviewPack Phase 1.
- Do not change InterviewPack code merely to make unrelated legacy tests green.
- Do not blindly edit assertions to match current output.
- For each failure, determine whether:
  1. the test is stale after verified truth/retrieval changes, or
  2. production behaviour is genuinely wrong.
- Truth/boundary documents and current verified knowledge remain authoritative.
- If a failure requires a product/truth decision rather than an obvious stale-test correction, STOP and report it instead of guessing.

For stale tests:
- update only the stale expectation;
- preserve the test's original safety/truth intent.

For genuine production regressions:
- make the smallest correction consistent with the current approved architecture.
- Do not expand legacy Interview Profile functionality; it is migration code.

The target gate for this pass is **0 Debug test failures**.

---

## 10. Scope discipline

Expected primary changes:

```text
StealthApp/Sources/Stealth/InterviewPack/InterviewPackParser.swift
StealthApp/Sources/Stealth/InterviewPack/InterviewPackPersistence.swift
StealthApp/Tests/StealthTests/InterviewPackFixtures.swift
StealthApp/Tests/StealthTests/InterviewPackParserTests.swift
StealthApp/Tests/StealthTests/InterviewPackStoreTests.swift
```

Plus only the minimum unrelated test/production files needed to restore the pre-existing full-suite failures after diagnosis.

Do not implement:
- InterviewPackRetriever;
- follow-up runtime state;
- Active Interview UI;
- AppCoordinator Pack First routing;
- PromptBuilder pack path;
- Matrix fallback changes for the new architecture.

Those are Phase 2+.

Do not modify Fred's verified personal facts merely to satisfy tests.

---

## 11. Gates

Before editing:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Expected starting HEAD:
`9e43734330c95682650f98c02ec010f68d902f92`

If `origin/main` advanced, inspect the intervening commits and use the actual clean current main. Never reset newer main work.

After focused fixes:

```sh
cd StealthApp
xcodegen generate
```

Run focused InterviewPack parser/store tests first.

Then run the full Debug test gate:

```sh
rm -rf /tmp/InterviewAssist-pack-hardening-tests /tmp/InterviewAssist-pack-hardening-tests.xcresult
xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-pack-hardening-tests \
  -resultBundlePath /tmp/InterviewAssist-pack-hardening-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

Required: exit 0, 0 failures.

Then Release:

```sh
rm -rf /tmp/InterviewAssist-pack-hardening-release
xcodebuild -project Stealth.xcodeproj -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-pack-hardening-release \
  CODE_SIGNING_ALLOWED=NO build
```

Required: exit 0.

Then:

```sh
git diff --check
git status --short
```

Do not stage build stamps, generated local artifacts, or unrelated files.

---

## 12. Commit/push rule

Work directly on `main`.

Do not create any feature/refactor branch.

Only commit and push when:
- focused InterviewPack tests pass;
- production-shape fixture tests pass;
- full Debug suite has 0 failures;
- Release build exits 0;
- `git diff --check` is clean.

Suggested commit:

```text
Harden Interview Pack parser against production Markdown
```

Then:

```sh
git push origin main
```

If the full Debug suite cannot be made green without an unresolved truth/product decision, do not commit/push partial fixes. Stop and report the blocker.

---

## 13. Final report

Report evidence, not checkmarks:

1. starting/final SHA;
2. changed files;
3. exact STAR sibling-follow-up parsing rule;
4. production-shape fixture result;
5. H1 company/role rule;
6. source-integrity load rule;
7. focused InterviewPack test count/result;
8. full Sydney Trains parser probe result or `NOT EXECUTED`;
9. full Debug test count and 0-failure result;
10. exact list of the former 23 baseline failures and how each category was resolved (stale test vs production fix);
11. Release build result;
12. `git diff --check`;
13. confirmation no new branch was created;
14. confirmation Phase 2 runtime/UI work was not started.

Stop after this hardening pass.
