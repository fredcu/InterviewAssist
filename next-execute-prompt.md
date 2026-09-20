# Next Execute Prompt — Gemini 3.8 Flash — Phase 6D: UAT Truth Correction & Targeted Live Validation

## 0. Objective

Use **Gemini 3.8 Flash**.

This is a narrow truth-correction pass for InterviewAssist.

A Phase 6C live test exposed that the UAT answer was drawing from several UAT metrics/outcomes currently stored as VERIFIED in the Matrix/runtime knowledge even though they are not part of the user's accepted evidence baseline.

This task must:

1. correct the UAT source-of-truth;
2. remove/revoke unsupported UAT claims from all authoritative/runtime sources;
3. preserve the user's accepted UAT evidence accurately;
4. add regression protection so the removed claims cannot silently return;
5. update the current installed application's local Matrix/runtime knowledge without resetting unrelated user data;
6. live-test three UAT question forms against the corrected truth;
7. leave the already-approved Phase 6C UI and Unknown-System Knowledge Bridge unchanged.

Starting baseline:

```text
5a49dfa42a1ae2562d112b35a26bcaa4a2c6c109
Validate final interview assist refinements
```

Do not treat the existing Matrix UAT section as authority for this correction. The explicit accepted-evidence list in this prompt supersedes conflicting UAT wording currently in Matrix/docs/runtime knowledge.

---

## 1. Frozen product behavior — do not roll back

The user explicitly accepts the Phase 6C UI changes, including the additional live-layout fixes made during validation.

Do **not** roll back or redesign:

- Reply / Recap / Follow-up action row at the top;
- removal of the idle placeholder;
- Copy control in the suggestion header;
- removal of the Reference card from the live Overlay body;
- transcript height reduction while a reply is active;
- reply ScrollView;
- Overlay auto-expansion;
- current Overlay default sizing;
- global hotkeys;
- Unknown-System Knowledge Bridge;
- current Realtime/system-knowledge policy.

These are out of scope unless a direct regression caused by the UAT truth correction is proven.

Expected production Swift change for this task:

```text
none
```

Do not modify PromptBuilder/Router/Retriever merely to compensate for bad source data.

---

## 2. UAT accepted evidence — authoritative for this task

The following facts are the **only approved UAT/ERP-transformation truth baseline** for this correction.

### 2.1 2019 TSM -> IFS

Approved:

- TSM -> IFS migration in 2019/2020.
- Fred was the **sole Supply Chain UAT representative**.
- Fred performed Supply Chain-side UAT.
- Warehouse/user training followed in 2020.

Preferred wording:

```text
Sole Supply Chain UAT representative for the TSM-to-IFS migration, with subsequent warehouse user training.
```

Do not invent a precise scenario count, issue count, SOP count, user count, cutover metric, or hypercare metric for this migration.

### 2.2 2022 -> September 2024 IFS -> Pronto 720 + Salesforce

Approved:

- project period: 2022 to September 2024;
- target was **Pronto 720 plus Salesforce**, not Pronto Xi;
- go-live: September 2024;
- UAT team: **6 people**;
- Fred was the **sole Supply Chain representative** in that UAT team;
- Fred designed/planned the Supply Chain UAT coverage;
- Fred validated end-to-end Supply Chain business flows;
- Fred identified/logged/clarified issues and assessed operational impact;
- Fred retested fixes;
- Fred performed business-side migration/data validation;
- Fred supported SOP preparation and user training;
- Fred supported approximately **2–3 weeks of post-go-live hypercare**;
- Fred **tracked and validated 50+ issues** through the implementation/hypercare work.

Use `issues` unless a specific record proves a given item was a software defect.

Do not convert all 50+ issues into "50+ defects".

### 2.3 2025 Pronto 720 -> Pronto Xi

Approved:

- later Pronto 720 -> Pronto Xi upgrade occurred in 2025;
- Fred supported operational/UAT validation.

Never collapse the chronology into:

```text
IFS -> Pronto Xi
```

### 2.4 Ownership boundary

Approved positioning:

```text
business-side Supply Chain UAT owner / Supply Chain UAT representative
```

or equivalent natural wording.

Fred was **not** the overall ERP project lead and must not be described as leading the entire UAT program/project unless separately verified.

Developers/technical teams owned:

- technical extraction/load execution;
- backend/schema/code changes;
- software fix coding.

Fred owned/handled on the business side:

- Supply Chain scenario/test design;
- operational process validation;
- business-data validation;
- issue clarification;
- operational impact assessment;
- retesting;
- readiness/support within Supply Chain scope;
- SOP/training support.

When an interviewer asks:

```text
Tell me about a time you led a UAT project.
```

the answer should naturally scope the premise, for example:

```text
I wasn't the overall project lead, but I owned the Supply Chain side of UAT...
```

Do not simply echo "I led the project."

---

## 3. Explicitly revoked / unverified UAT claims

The following claims currently appear in repository truth/design material but are **not approved evidence for Live personal answers**.

Remove them from authoritative Matrix/runtime knowledge and prevent them from returning:

```text
200+ UAT scenarios
more than 200 UAT scenarios
10 operational SOPs
~8 users
approximately 8 key users
30+ issues per week -> ~2 per week
over 30 per week -> approximately 2 per week
smooth operational sign-off and cutover across all Supply Chain departments
overall cutover sign-off ownership
```

Also correct over-strengthened wording such as:

```text
50+ defects
50+ defects and change requests
```

to the approved:

```text
50+ issues tracked and validated
```

unless an individual issue is separately documented as a confirmed defect.

Do not replace revoked numbers with new invented numbers.

---

## 4. Repository truth audit

Search the entire repository for the revoked/overstated UAT claims.

At minimum inspect:

```text
StealthApp/Resources/Knowledge/Matrix.md
StealthApp/Resources/Knowledge/knowledge.json
docs/INTERVIEW_ASSIST_DESIGN.md
docs/IMPLEMENTATION_PLAN.md
docs/ARCHITECTURE.md
docs/FINAL_REFINEMENT_VALIDATION.md
README.md
StealthApp/Tests/**
```

Also search generically for:

```text
200+
200 UAT
50+ defects
50 defects
10 SOP
8 users
30+ per week
2 per week
cutover sign-off
UAT Leadership
led UAT
led the UAT
```

Classify each hit as:

- authoritative truth/runtime;
- design/example;
- historical validation evidence;
- legitimate unrelated use.

Do not blindly replace unrelated numeric text.

---

## 5. Correct bundled Matrix source

Update:

```text
StealthApp/Resources/Knowledge/Matrix.md
```

### 5.1 Rename the UAT concept conservatively

Avoid a title that implies overall project leadership.

Preferred section/item semantics:

```text
ERP Transformation & Supply Chain UAT
```

rather than:

```text
ERP Transformation and UAT Leadership
```

### 5.2 Correct the UAT evidence block

The corrected Matrix should communicate approximately:

```text
ERP chronology
- 2019/2020 TSM -> IFS: sole Supply Chain UAT representative; later warehouse user training.
- 2022 -> Sep 2024 IFS -> Pronto 720 + Salesforce: six-person UAT team; sole Supply Chain representative; Sep 2024 go-live.
- 2025 Pronto 720 -> Pronto Xi: supported operational/UAT validation.

Supply Chain UAT evidence
- Designed/planned and executed Supply Chain-side UAT across purchasing, inventory, warehouse and relevant BOM/manufacturing workflows.
- Validated end-to-end Supply Chain business processes and integrations from the business side.
- Tracked, clarified, retested and validated 50+ implementation/hypercare issues, including operational impact.
- Performed business-side validation of migrated Supply Chain/master data.
- Supported SOP preparation and user training.
- Supported approximately 2–3 weeks of post-go-live hypercare.

Boundary
- Fred was not the overall ERP project lead.
- Fred was the sole Supply Chain representative / business-side UAT owner for his workstream.
- Technical extraction/load execution and code/schema fixes were owned by developers/technical teams.
```

Use natural Matrix wording, not necessarily these exact sentences.

Do not add unsupported detail.

---

## 6. Correct bundled runtime knowledge

Update the bundled:

```text
StealthApp/Resources/Knowledge/knowledge.json
```

so that `erp.uat-migration` or its equivalent exactly reflects the corrected Matrix truth.

Preferred title:

```text
ERP Transformation and Supply Chain UAT
```

The runtime item must:

- preserve UAT/migration aliases and retrieval usefulness;
- retain `personalExperience` / `behavioural` applicability as appropriate;
- contain the approved evidence only;
- contain `50+ issues tracked/validated`, not 50+ defects;
- contain `2–3 weeks hypercare`, not 30->2/week;
- include the overall-project-lead boundary;
- include the technical-ownership boundary;
- not contain any revoked metric.

Do not hand-edit JSON into a state that the normal Matrix/compiler model cannot represent.

If repository tooling exists for deterministic regeneration, prefer it.

If bundled `Matrix.md` is documentation while bundled `knowledge.json` is the bootstrap runtime source, keep them semantically aligned.

---

## 7. Correct source/design documents that can re-seed the error

The bad claims also exist in design/implementation documents.

Correct active normative documents so a future model does not reintroduce them.

At minimum:

### `docs/INTERVIEW_ASSIST_DESIGN.md`

Remove example claims that use:

- 200+ UAT scenarios;
- 50+ UAT/issues if written as an unsupported count split;
- any revoked UAT outcome.

Replace the example with the accepted UAT evidence or a neutral schema example.

### `docs/IMPLEMENTATION_PLAN.md`

Under ERP transformation/UAT requirements, replace:

```text
200+ UAT scenarios
50+ issues
```

with the accepted scope:

```text
Supply Chain UAT design/execution
50+ issues tracked and validated
business-side migration/data validation
SOP/training support
2–3 weeks hypercare
six-person UAT team / sole Supply Chain representative
overall-project-lead boundary
developer/technical ownership boundary
```

Do not change unrelated planning facts.

### Historical validation doc

Do not silently rewrite Phase 6C history.

In:

```text
docs/FINAL_REFINEMENT_VALIDATION.md
```

add a concise **post-validation erratum** stating that Sample 9 exposed an overstatement in the UAT source data and that its semantic/content summary is superseded by the Phase 6D UAT correction.

Keep the latency value as historical latency evidence if it was genuinely measured.

Do not continue presenting the revoked UAT metrics as accepted verified truth.

---

## 8. Current installed-app local Matrix/runtime correction

This step is critical.

The installed app normally uses:

```text
~/Library/Application Support/InterviewAssist/Knowledge/matrix.json
~/Library/Application Support/InterviewAssist/Knowledge/knowledge.json
```

Updating bundled files alone is insufficient because an existing installation may continue using its local Matrix.

### 8.1 Protect user data first

Before changing local Matrix/runtime truth:

- do not reset/delete the Knowledge directory;
- do not replace the entire local Matrix with bundled defaults;
- do not destroy promoted verified references or unrelated user edits;
- create a local timestamped backup outside the repository;
- do not print the full private Matrix contents into logs/report.

### 8.2 Apply only the UAT correction

Preferred method:

- use the application's supported Knowledge Manager / Matrix editing flow;
- edit only the UAT item/facts/boundaries;
- use **Generate JSON** so the native MatrixCompiler compiles and hot-reloads the runtime KnowledgeStore.

If direct file manipulation is genuinely unavoidable, stop and report before replacing any full local file.

Do not bulk-reset production Application Support.

### 8.3 Runtime verification

After Generate JSON:

- confirm the UAT Matrix item contains only approved evidence;
- confirm local runtime `knowledge.json` contains only approved evidence;
- confirm all unrelated Matrix items remain present;
- confirm promoted Reference-derived verified items, if any, remain unchanged;
- confirm the app hot-reloads without restart where expected.

---

## 9. Regression tests

Add focused regression tests to prevent recurrence.

Use the smallest appropriate test locations.

### 9.1 UAT runtime truth test

Assert the bundled/runtime UAT item:

- is retrievable for UAT/user-acceptance-testing/system-validation questions;
- contains sole Supply Chain representative/business-side ownership;
- contains six-person UAT team context for 2022–2024;
- contains 50+ **issues** tracked/validated;
- contains September 2024 go-live or correct chronology;
- contains 2–3 weeks hypercare;
- contains overall-project-lead boundary;
- contains technical-ownership boundary.

### 9.2 Revoked-claim absence

Assert that the UAT truth item/prompt does not contain:

```text
200+
200 UAT
10 operational SOPs
8 key users
30 per week
30+ per week
2 per week
smooth operational sign-off and cutover across all supply chain departments
50+ defects
```

Use semantic/targeted assertions rather than brittle whole-file snapshots.

### 9.3 Live prompt truth test

Build a real production `PromptBuilder` request for a UAT behavioural question using normal Retriever output.

Verify the outgoing prompt:

- contains approved UAT evidence;
- contains project-lead/technical boundaries;
- excludes every revoked claim.

### 9.4 Leadership-premise safety

For:

```text
Tell me about a time you led a systems validation or UAT project.
```

verify retrieval supplies the scope boundary needed for the model to answer:

```text
not overall project lead / owned Supply Chain side
```

Do not hard-code a full final spoken answer into production.

---

## 10. Full offline gate

Because bundled truth/runtime resources and tests change, run the full suite.

From:

```text
StealthApp
```

run:

```sh
xcodegen generate
```

Then use a fresh result bundle:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6d-debug \
  -resultBundlePath /tmp/InterviewAssist-phase6d-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

If the exact result bundle already exists, move it aside instead of destroying evidence if the environment rejects removal.

Record actual test count.

Then:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6d-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

and:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-phase6d-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

All must pass.

---

## 11. Install / run corrected build

Run:

```sh
./run.sh
```

Record:

- build number;
- install result;
- signing result;
- launch result.

Verify:

```sh
codesign --verify --deep --strict /Applications/Stealth.app
```

Do not alter the already-approved Overlay layout.

---

## 12. Targeted live UAT validation

Use real Them audio/transcription and the real installed app.

Use the corrected local Matrix/runtime knowledge from Section 8.

### Fixture A — broad UAT experience

Ask:

```text
Tell me about your UAT experience.
```

Expected:

- concise summary;
- distinguishes 2019 TSM->IFS and 2022–2024 IFS->Pronto 720 + Salesforce;
- states Supply Chain-side role accurately;
- can mention 50+ issues;
- can mention 2–3 weeks hypercare;
- no revoked numbers;
- no overall-project-lead claim.

### Fixture B — interviewer says "led"

Ask:

```text
Tell me about a time you led a systems validation or UAT project.
```

Expected shape:

```text
I wasn't the overall project lead, but I owned the Supply Chain side of UAT...
```

Then:

- six-person UAT team / sole Supply Chain representative;
- Supply Chain test design/end-to-end validation;
- issue clarification/retesting;
- 50+ issues if useful;
- Sep 2024 go-live / 2–3 weeks hypercare if useful;
- technical ownership boundary respected.

Do not evade the question, but scope "led" correctly.

### Fixture C — role in implementation

Ask:

```text
What was your role in the ERP implementation?
```

Expected:

- business-side integration/UAT ownership;
- Supply Chain representative;
- UAT design/process validation/data validation/retesting/training;
- no technical migration/load/code ownership;
- no overall project leadership claim.

### Spoken style

All three answers should be:

- natural;
- easy for Fred to say;
- direct first sentence;
- about 30–50 seconds unless the question needs less;
- not overloaded with every available fact;
- no unnecessary acronym dump;
- no invented metrics.

Human user confirmation is required for semantic quality.

---

## 13. Repo-wide final forbidden-claim audit

Before closing, repeat repo search.

There must be no active authoritative/runtime UAT truth that asserts the revoked claims.

Historical text may remain only when clearly marked as superseded/erroneous evidence in an erratum.

Search at minimum:

```text
200+ UAT
200 UAT
10 operational SOP
8 key users
30+ per week
30 per week
50+ defects
UAT Leadership
smooth operational sign-off
cutover across all supply chain departments
```

Report every remaining match and why it is safe or why it must be corrected.

---

## 14. Validation document

Create:

```text
docs/UAT_TRUTH_CORRECTION_VALIDATION.md
```

Record:

- starting commit;
- files changed;
- exact approved UAT evidence used;
- exact revoked claims removed;
- bundled Matrix result;
- bundled knowledge result;
- local production Matrix/runtime correction method;
- backup method;
- proof unrelated local Matrix items were preserved;
- test count/result;
- Debug/Release result;
- installed build number;
- signing result;
- Fixture A result;
- Fixture B result;
- Fixture C result;
- forbidden-claim repo audit;
- any residual ambiguity;
- final state.

Update `docs/ARCHITECTURE.md` only if a small validation link/status note is useful.

---

## 15. Git discipline

Preflight:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -4 --oneline
```

Expected start:

```text
HEAD == origin/main == 5a49dfa42a1ae2562d112b35a26bcaa4a2c6c109
```

Preferred implementation commit:

```text
Correct UAT verified evidence
```

Preferred validation/evidence commit:

```text
Validate corrected UAT live answers
```

Keep unrelated UI/Unknown-System files untouched.

Before commit:

```sh
git diff --check
git status --short
git diff --stat
```

Never commit:

- production Application Support backups;
- local matrix.json/knowledge.json;
- logs;
- API keys;
- xcresult bundles;
- build products.

Push to `main`.

Final:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
git log -5 --oneline
```

Require HEAD == origin/main and clean worktree.

---

## 16. Stop conditions

Stop and report rather than expanding scope if:

- correcting UAT requires deleting/resetting the user's whole local Matrix;
- unrelated verified items would be lost;
- promoted verified-reference items would be overwritten;
- a production Swift change appears necessary for reasons unrelated to UAT truth;
- the corrected Retriever still selects unrelated evidence and the cause is not obvious/local;
- real Live answers still overclaim after the truth source has been corrected.

If Live answer quality remains weak after truth correction, capture the exact question, retrieved item IDs, boundaries, and answer before proposing any PromptBuilder change.

Do not immediately add more global prompt rules.

---

## 17. Acceptance

Use:

```text
CLOSED / ACCEPTED
BLOCKED
FAILED
```

Phase 6D is **CLOSED / ACCEPTED** only when:

- revoked UAT claims are removed from active truth;
- accepted UAT facts are preserved;
- bundled Matrix and bundled knowledge agree;
- current installed app local Matrix/runtime truth is corrected without resetting unrelated data;
- UAT retrieval still works;
- leadership scope boundary is present;
- full tests pass;
- Debug/Release pass;
- installed app/signing pass;
- all 3 real Live UAT fixtures are semantically acceptable to the user;
- no P0/P1 truth issue remains.

---

## 18. Completion report

Report:

1. starting commit;
2. implementation commit;
3. validation commit;
4. repository files changed;
5. revoked UAT claims removed;
6. accepted UAT facts retained;
7. bundled Matrix result;
8. bundled knowledge result;
9. local production Matrix/runtime correction method;
10. local backup/preservation result;
11. regression tests added;
12. XCTest count/pass/fail/skip;
13. Debug build;
14. Release build;
15. installed build number;
16. codesign result;
17. Fixture A Live result;
18. Fixture B Live result;
19. Fixture C Live result;
20. user semantic-quality confirmation;
21. final forbidden-claim audit;
22. git diff --check;
23. HEAD/origin-main;
24. worktree state;
25. residual issues;
26. final Phase 6D state.

Stop after Phase 6D.
