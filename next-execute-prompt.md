# Next Execute Prompt — Interview Pack Phase 6B: Retire Legacy Markdown Pack Compatibility

Baseline: latest clean origin/main.

Accepted state:
- Phase 3 / 3.1 Pack-First runtime: ACCEPTED.
- Phase 4 Active Interview UI: FINAL ACCEPTED.
- Phase 5 / 5.1 History provenance: ACCEPTED.
- Phase 6A Interview Profile / JD runtime retirement: FINAL ACCEPTED.
- Current main when this prompt was authored: d04dbcb267e98cf2f3781c8c1fb2dfe2e324fb28.

Phase 6B is the final Pack-format migration cleanup.

Current normative searchable format:

    ## Questions
    ### Q01...
    **Possible phrasings:** ...
    #### Answer
    #### Follow-ups
    ##### Q01.F01...

    ## Broad Questions
    ### B01...
    **Possible phrasings:** ...
    #### Answer
    #### Follow-ups
    ##### B01.F01...

Frozen runtime search order:

    current-parent follow-up
    -> Questions
    -> Broad Questions
    -> PACK_MISS

The older FINAL Markdown compatibility parser is no longer needed. Current interview packs have been regenerated into the normative two-section format.

Work directly on main.
Do not create a branch.

---

## 1. Read first

Read before editing:
- docs/INTERVIEW_PACK_DESIGN.md
- docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md
- docs/README.md
- docs/ARCHITECTURE.md
- README.md
- StealthApp/Sources/Stealth/InterviewPack/InterviewPack.swift
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackParser.swift
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackPersistence.swift
- StealthApp/Sources/Stealth/InterviewPack/InterviewPackStore.swift
- StealthApp/Sources/Stealth/InterviewPack/ActiveInterviewView.swift
- all InterviewPack parser/store/persistence/view-model tests

Treat INTERVIEW_PACK_DESIGN.md and INTERVIEW_PACK_AUTHORING_TEMPLATE.md as product authority.

---

# Part A — Strict normative import contract

## 2. New imports accept only the two-section format

A successfully imported Pack must use the normative searchable sections:
- ## Questions
- ## Broad Questions

A valid Q/B block must continue to require:
- correct Qxx/Bxx namespace;
- canonical question;
- non-empty **Possible phrasings:**;
- #### Answer;
- parent-scoped ##### Qxx.Fnn / Bxx.Fnn follow-ups;
- global normalized wording ownership;
- existing Primary-evidence STAR validation.

Do not relax any existing normative validation.
Do not introduce YAML/frontmatter.

## 3. Retire legacy parsing instead of silently migrating it

Remove parser behavior that currently interprets old FINAL syntax, including:
- top-level ## Q01. ... question sections;
- **Likely variants:** as an alias for Possible phrasings;
- ### Spoken answer;
- legacy ### Likely follow-ups question parsing;
- ## Technical Quick Answers;
- automatic conversion of Technical Quick Answers into synthetic Q blocks;
- the old “parse successfully with one legacyFormat warning” behavior.

Delete legacy-only parser helpers when no longer used.
Do not remove helpers still required by normative STAR/supporting-section parsing.

## 4. Give old-format users one clear fatal diagnostic

Do not let old Packs fail only with a confusing cascade such as:
- No questions found
- Missing Answer
- Unknown section

Detect recognizable old FINAL-format syntax structurally and return one clear fatal error telling the user to regenerate/re-import using the current template with ## Questions and ## Broad Questions.

Recommended meaning:

    This interview pack uses the retired legacy Markdown format.
    Re-generate it using the current template with ## Questions
    and ## Broad Questions, then import it again.

The diagnostic-code name is an implementation choice, for example unsupportedLegacyFormat.

It must be fatal: result.pack == nil.

Detect structural old syntax such as:
- ^## Qnn.
- ^## Technical Quick Answers
- ^**Likely variants:**
- ^### Spoken answer
- ^### Likely follow-ups

Do not reject a normative Pack because ordinary answer prose mentions similar words.

---

# Part B — Persisted old packs

## 5. Old persisted legacy packs must not remain live after upgrade

Removing import compatibility alone is insufficient. A Pack imported before Phase 6B must not remain Ready from its compiled pack.json.

On persistence load:
- detect a persisted Pack known to be legacy;
- do not publish it into Recent Packs;
- do not restore it as Active Interview;
- add a human-readable nonfatal warning telling the user to regenerate/re-import in the current two-section format;
- if it was active, active selection resolves to nil safely.

Do not delete the legacy Pack directory or source.md automatically.
Upgrade behavior must be non-destructive.

## 6. Preserve old normative two-section recovery

Keep compatibility for an older valid two-section persisted Pack whose sourceFormat field is missing:

    valid two-section source
    + sourceFormat missing
    + source.md fingerprint valid
    -> strict parser reparses successfully
    -> Pack loads Ready

Do not require re-import solely because Phase-4 metadata is absent.

## 7. Source-format model: prefer safe decode compatibility

Do not create a persisted-data decoding regression merely to remove one enum case.

Preferred implementation:
- current parser/import always produces .twoSection;
- InterviewPackSourceFormat.legacy may remain only as a decode-only retired tombstone if needed to decode/detect old pack.json;
- it must never be produced by the current parser;
- it must never be shown Ready;
- it must never be activated or used by the live answer path.

If .legacy can be removed entirely while safely detecting/skipping old persisted data, that is also acceptable. Do not worsen migration behavior for cosmetic cleanup.

Explain the final choice in the report.

---

# Part C — Active Interview UI

## 8. Remove “Ready — Legacy Format”

Remove the user-facing state:

    Ready — Legacy Format

A usable Pack is simply Ready.
There must be no path where a retired legacy Pack gets a green ready state.

## 9. Fix stale no-Pack wording

Current empty-state text still says:

    Replies will use fallback knowledge and legacy runtime behavior.

That is stale after Phase 6A.

Replace it with accurate behavior, e.g.:

    Replies will use global verified Matrix fallback.

Do not mention legacy runtime behavior.

## 10. Failed old-format import preserves current Active Pack

Preserve this invariant:

    valid Pack A active
    -> user imports retired old-format Markdown
    -> import fails clearly
    -> Pack A remains active and unchanged

Add a focused regression for this exact case.

---

# Part D — Tests

## 11. Delete the legacy-success compatibility suite

Delete:

    StealthApp/Tests/StealthTests/InterviewPackLegacyFormatTests.swift

Its entire purpose is behavior Phase 6B intentionally removes.
Do not port its 500+ lines into another test file.

## 12. Replace it with compact rejection coverage

Add/update tests covering at least:

Parser:
1. normative current two-section fixture parses successfully;
2. current Pack source format is .twoSection;
3. old top-level ## Q01. format is rejected with retired-format diagnostic;
4. ## Technical Quick Answers legacy Pack is rejected;
5. **Likely variants:** is not accepted as Possible phrasings;
6. old ### Spoken answer syntax is rejected;
7. Possible phrasings remains required;
8. duplicate Q/B wording ownership remains fatal;
9. parent-scoped follow-up validation remains unchanged.

Store / persistence:
10. importing old-format Markdown creates no persisted Pack;
11. failed old-format replacement leaves existing Pack unchanged;
12. persisted .legacy Pack is skipped on reload with a clear warning;
13. active persisted legacy Pack is not restored active;
14. skipping it does not delete its directory/source;
15. older valid two-section Pack missing sourceFormat still recovers and loads.

Active Interview ViewModel:
16. current Pack summary is Ready;
17. there is no legacy Ready status;
18. importing old format while Pack A is active leaves Pack A active;
19. import error clearly tells the user to regenerate/current-template re-import;
20. no-Pack helper text reflects global Matrix fallback.

---

# Part E — Fixture cleanup

## 13. Remove obsolete old-format fixtures only when unused

Audit InterviewPackFixtures.final and other old FINAL-format fixtures.

Delete them if their only consumers were legacy-success tests.
Do not delete normative retrieval fixtures or Pack fixtures used by unrelated regression tests.
Do not rewrite unrelated tests merely to remove the word FINAL from filenames.

---

# Part F — Frozen runtime invariants

## 14. Do not change live answer behavior

Phase 6B is parser/persistence/UI compatibility cleanup only.

Do not alter:
- parent-scoped follow-up behavior;
- Questions -> Broad Questions -> PACK_MISS;
- retrieval scores or thresholds;
- Pack family-state transaction semantics;
- Primary-evidence STAR exact-ID linking;
- Matrix retrieval;
- boundaries;
- AI Reference policy;
- PromptBuilder Pack prompt;
- standard-mode recent-context isolation;
- Phone mode;
- audio capture;
- VAD;
- Realtime model/provider;
- History provenance;
- Reference generation/promotion.

A normative Pack must have the same runtime answer-path behavior before and after Phase 6B.

---

# Part G — Documentation

## 15. Update current-authority docs

README.md:
- remove wording that older FINAL Markdown remains usable;
- remove Ready — Legacy Format;
- state Active Interview accepts the current two-section template.

docs/ARCHITECTURE.md:
- remove legacy Pack compatibility as current behavior;
- remove Technical Quick Answers migration behavior;
- describe parser as strict two-section parser.

docs/README.md:
- remove the sentence saying legacy Markdown compatibility still exists temporarily / is deferred to Phase 6B.

docs/INTERVIEW_PACK_DESIGN.md:
- remove migration-era permission for legacy parsing;
- remove the old exception allowing missing Possible phrasings for legacy migration;
- update Phase 6 wording to reflect completed Profile + legacy Pack compatibility retirement where appropriate.

Do not rewrite historical validation documents simply because they mention old behavior.

---

# Part H — Residue audit

## 16. Search current production/test/current-authority docs

Run:

    grep -R "Ready — Legacy Format" README.md docs StealthApp/Sources StealthApp/Tests
    grep -R "Technical Quick Answers" README.md docs/README.md docs/ARCHITECTURE.md docs/INTERVIEW_PACK_DESIGN.md StealthApp/Sources StealthApp/Tests
    grep -R "legacyFormat" StealthApp/Sources StealthApp/Tests
    grep -R "parseLegacyQuestion" StealthApp/Sources StealthApp/Tests
    grep -R "Likely variants" StealthApp/Sources StealthApp/Tests
    grep -R "Spoken answer" StealthApp/Sources StealthApp/Tests

Expected:
- no live parser migration code;
- no success tests for retired legacy syntax;
- no Ready — Legacy Format UI;
- Technical Quick Answers may remain in normative docs only as an explicit statement that it is not supported, if useful;
- a decode-only persisted legacy marker may remain only if justified by Part B;
- historical validation docs outside current-authority scope may still mention old behavior.

Report intentional remaining InterviewPack “legacy” occurrences.

---

# Part I — Gates

## 17. Before editing

Run:

    git checkout main
    git pull --ff-only origin main
    git status --short
    git rev-parse HEAD

Use actual latest clean origin/main.
Do not reset newer intentional work.

## 18. Focused tests

Run at minimum:
- InterviewPackParserTests
- InterviewPackStoreTests
- ActiveInterviewViewModelTests
- InterviewPackRetrieverTests
- InterviewPackAnswerPathTests
- InterviewPackCoordinatorTests
- SessionHistoryProvenanceTests
- any new strict-format/persistence migration suite

Required: 0 failures.
Record exact focused test count/results.

## 19. Full Debug gate

From StealthApp:

    xcodegen generate

    rm -rf /tmp/InterviewAssist-phase6b-tests /tmp/InterviewAssist-phase6b-tests.xcresult
    xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' \
      -configuration Debug \
      -derivedDataPath /tmp/InterviewAssist-phase6b-tests \
      -resultBundlePath /tmp/InterviewAssist-phase6b-tests.xcresult \
      CODE_SIGNING_ALLOWED=NO test

Required:

    exit 0
    0 failures

## 20. Release gate

    rm -rf /tmp/InterviewAssist-phase6b-release
    xcodebuild -project Stealth.xcodeproj -scheme Stealth \
      -configuration Release \
      -derivedDataPath /tmp/InterviewAssist-phase6b-release \
      CODE_SIGNING_ALLOWED=NO build

Required: exit 0.

Then:

    git diff --check
    git status --short

Do not stage DerivedData, xcresult, build artifacts, personal interview Markdown, user InterviewPacks directories, History, or unrelated files.

---

# Part J — Manual smoke

## 21. Short format-migration smoke

If practical:
1. launch app;
2. confirm current normative Sydney Trains or JasonL Pack still shows Ready;
3. import another valid two-section Pack -> succeeds;
4. attempt old legacy FINAL Pack -> clear failure;
5. previous Active Pack remains active;
6. no Ready — Legacy Format appears;
7. deactivate Active Interview -> helper text refers to global Matrix fallback.

Do not repeat the full Phase-4 ten-item gate.

If an old legacy fixture is not conveniently available, report that item not executed rather than recreating personal data.

---

# Part K — Commit / push

## 22. Commit only when green

Work directly on main.
Do not create a branch.

Suggested commit:

    Retire legacy Interview Pack format

Push origin/main.

Stop after Phase 6B.
Do not start unrelated product features.

---

# Part L — Final report

## 23. Report

Report:
1. starting/final SHA;
2. production files changed;
3. deleted test/fixture files;
4. final strict parser contract;
5. retired-format diagnostic behavior;
6. Technical Quick Answers behavior;
7. persisted legacy Pack upgrade behavior;
8. whether InterviewPackSourceFormat.legacy remains as a decode-only tombstone and why;
9. confirmation old legacy Pack files are not deleted automatically;
10. missing-sourceFormat normative Pack recovery result;
11. Active Interview UI status/empty-state result;
12. failed old-format import preserves current active Pack;
13. runtime Pack retrieval regressions;
14. documentation updates;
15. residue grep results;
16. focused test count/result;
17. full Debug total/failures;
18. Release result;
19. git diff --check;
20. manual smoke result;
21. confirmation no personal interview Markdown was committed;
22. confirmation no branch;
23. confirmation no unrelated feature work was started.

Stop after the report.
