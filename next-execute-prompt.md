# Next Execute Prompt — Gemini 3.8 Flash — Phase 6C: Final Product Refinement & Live Closure

## 0. Objective

Use **Gemini 3.8 Flash**.

Implement and validate the final two product refinements for InterviewAssist:

1. **Overlay Action Bar placement**
   - Move the Reply / Recap / Follow-up controls to the top of the overlay so they never visually mix with a streaming/generated reply.

2. **Live Unknown-System Knowledge Bridge**
   - When the interviewer asks about a named software/system/tool that Fred has not used directly, the **same Live Reply** must:
     - state the lack of direct hands-on experience clearly;
     - use the Realtime model's own general knowledge to briefly explain what the named system is and what it is typically used for;
     - bridge that system knowledge to Fred's closest VERIFIED experience;
     - finish with a realistic learning statement;
     - never convert general model knowledge into a claim that Fred personally used the system.

This is the final product-refinement pass after Phase 6B live validation.

Starting baseline:

```text
a8db24cfd663ecf2f78f5e83c1b5b3192194a570
Validate live unverified reference workflow
```

Phase 6B status is historical evidence:

```text
PASS WITH RESIDUAL LIVE COVERAGE
```

Do not rewrite history to imply that the new Phase 6C code was already covered by Phase 6B.

---

## 1. Design decision — keep this minimal

Do **not** add:

- a web-search subsystem;
- a research persistence layer;
- a System Research database;
- a new external HTTP lookup;
- a new OpenAI Responses call on the Live critical path;
- a browser/tool call;
- embeddings;
- a new backend;
- a new Matrix knowledge type solely for system descriptions.

The system/software explanation must come from the **existing Realtime model's general pretrained knowledge inside the same Live Reply request**.

The latency-critical path remains:

```text
Question
-> QuestionRouter
-> KnowledgeRetriever
-> PromptBuilder
-> existing RealtimeClient
-> Live Reply
```

No extra awaited network operation may be inserted before the Live Reply.

---

## 2. Truth model

Preserve the existing architecture:

```text
Matrix             = Fred's verified personal truth
Interview Profile  = relevance / emphasis
JD                 = role-side information
Reference          = unverified preparation material
Model knowledge    = general world/product knowledge, NOT Fred's experience
```

The new capability introduces **permission to use general model knowledge about a named software/system**, but does not create a new personal-evidence source.

### Non-negotiable separation

General model knowledge may support statements such as:

```text
"From what I understand, Kinaxis is mainly used for supply chain planning..."
```

It must never support statements such as:

```text
"I used Kinaxis..."
"I implemented Kinaxis..."
"I configured SAP..."
"I administered Coupa..."
```

unless VERIFIED EVIDENCE explicitly supports that personal claim.

---

## 3. Unknown-system answer policy

Update the Live Reply policy in the smallest appropriate place, expected to be:

```text
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
```

Do not duplicate the policy in multiple prompt layers unless runtime inspection proves it is necessary.

### 3.1 Named software/system direct-experience questions

Examples:

```text
Have you used SAP?
Do you have experience with Kinaxis?
Have you worked with Coupa?
What experience do you have with Manhattan WMS?
Are you familiar with Blue Yonder?
```

The model must distinguish:

### Case A — VERIFIED direct experience exists

Use the normal verified-experience answer.

Do not unnecessarily say Fred lacks experience.

### Case B — explicit BOUNDARY says Fred has not used it directly

Use this structure:

1. direct honest boundary;
2. concise system knowledge;
3. closest verified bridge;
4. hands-on learning statement.

### Case C — no VERIFIED direct-use evidence exists for the named system

For **named software/system/tool direct-use questions only**, use a conservative system-specific rule:

- do not claim direct hands-on use;
- answer as no direct use / no direct hands-on experience;
- then apply the same system-knowledge bridge.

This is a deliberate, narrow exception to the generic rule that absence of retrieval is not proof of absence.

Do **not** generalize this negative inference to responsibilities, projects, achievements, certifications, industries, or other experience categories.

The purpose is interview truth-safety for named software/tools: a direct-use claim must be explicitly verified.

---

## 4. Spoken-answer style

The desired spoken structure is approximately:

```text
I haven't used [SYSTEM] directly.
From what I understand, it's mainly used for [HIGH-LEVEL PURPOSE / 1-3 RELEVANT FUNCTIONS].
My experience is mainly with [CLOSEST VERIFIED SYSTEM / PROCESS], so the underlying process is familiar to me.
I would need some hands-on time with [SYSTEM] itself, but I think I could pick it up quite quickly.
```

Do not force these exact words.

Match Fred's existing interview style:

- simple spoken English;
- short sentences;
- easy to pronounce;
- direct;
- professional but not overly polished;
- normally 25–45 seconds;
- no headings or bullets in the actual answer.

### Important wording rule

Do **not** force:

```text
"I did some research..."
```

unless VERIFIED EVIDENCE actually establishes that Fred personally did research.

The product requirement is **live AI-supplied system knowledge**, not a false claim about a past research action.

Preferred natural formulations include:

```text
"From what I understand..."
"My understanding is that..."
"I have some understanding of how it is used..."
```

---

## 5. General model-knowledge permission

Add a narrowly scoped policy equivalent to:

```text
For a question about a named software, ERP, WMS, planning platform, procurement platform,
business system, or technical tool, you MAY use your general knowledge to briefly explain
what that named system is commonly used for and its high-level business functions.

Treat this as general system knowledge, never as Fred's personal evidence.

Keep system facts high-level and stable. Do not invent version-specific, licensing,
implementation, customer, pricing, current-release, market-share, or employer-specific claims.

If you are not confident about the named system or product, do not invent capabilities.
Say you are not very familiar with that particular platform and bridge to the closest VERIFIED
system/process experience.
```

The model should normally provide **1–3 relevant functions**, not a product lecture.

Choose functions that are useful for the interview question and Fred's transferable background.

Examples:

- SAP -> ERP / procurement / inventory / finance / supply chain;
- Kinaxis -> supply chain planning / demand-supply balancing / scenario planning;
- Coupa -> procurement / purchasing workflow / supplier and spend management;
- Manhattan WMS -> warehouse execution / inventory / receiving / picking / fulfilment.

These examples are acceptance fixtures, not hard-coded product dictionaries.

Do not add a local switch statement containing product descriptions.

---

## 6. Preserve existing factual safety

The new rule must coexist with the existing policies:

- personal claims only from VERIFIED EVIDENCE;
- BOUNDARIES override;
- no invented employer event;
- no invented metrics;
- no invented certification;
- no invented authority;
- no invented personal use of systems;
- no conversion of JD requirements into Fred's experience;
- Reference remains excluded from normal Live truth.

Do not weaken existing truth-isolation rules to implement this feature.

---

## 7. Overlay Action Bar change

Current `OverlayView` order is approximately:

```text
header
transcript
divider
actionRow
suggestionCard
referenceCard
footer
```

Change it so the three primary action controls are at the top, directly below the existing header.

Target hierarchy:

```text
header
actionRow
divider
transcript
suggestionCard
referenceCard
footer
```

A small divider/spacing adjustment is allowed if visually necessary.

Requirements:

- Reply / Recap / Follow-up remain visible at the top;
- streaming reply text must never be visually interleaved with the action buttons;
- the three buttons retain existing enabled/disabled behavior;
- existing labels/icons/help/hotkey hints remain;
- no change to global hotkey behavior;
- transcript remains scrollable;
- reply remains selectable;
- reference presentation remains below the suggestion;
- resize behavior remains intact;
- no unnecessary redesign of the overlay.

Do not create a new window or toolbar subsystem.

---

## 8. Expected production files

Expected production changes should be very small.

Likely:

```text
StealthApp/Sources/Stealth/Overlay/OverlayView.swift
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
```

Potential test changes:

```text
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
StealthApp/Tests/StealthTests/QuestionRouterTests.swift
```

Only change `QuestionRouter.swift` if a failing requirement proves the current route classification is insufficient.

Do not add a new QuestionType unless absolutely necessary.

Prefer policy-level implementation over router complexity.

---

## 9. Offline tests — Unknown-System Knowledge Bridge

Add focused tests that prove the prompt contract, not model behavior.

### Required policy assertions

Verify generated Reply instructions state all of the following:

1. general knowledge about a named system is allowed;
2. that knowledge is not personal evidence;
3. direct system use requires verified support;
4. when no direct-use evidence is available for a named system/tool question, the model must conservatively avoid claiming use;
5. the answer should bridge to closest verified experience;
6. uncertain product knowledge must not be invented;
7. version-specific/current/product-commercial details must not be invented;
8. the rule is specific to software/system/tool questions and does not globally turn absence into a negative claim.

### Existing boundary protection

Preserve the SAP boundary behavior.

A prompt with an explicit SAP boundary must continue to support:

```text
"I haven't used SAP directly"
```

while now permitting a short high-level SAP explanation and verified bridge.

### Positive verified-system protection

Ensure the policy does **not** instruct the model to deny experience when VERIFIED EVIDENCE explicitly supports the named system.

Use existing verified-system fixtures where practical.

Do not hard-code personal truth into production code.

---

## 10. Offline tests — UI placement

Add the smallest reliable test possible for the overlay hierarchy if the existing test architecture supports it.

Do not introduce a large UI-test framework just for this reorder.

At minimum:

- source/view structure must clearly place `actionRow` before `transcriptStrip` / suggestion content;
- existing Overlay helper tests must remain green.

If a robust SwiftUI hierarchy unit test is not practical, document the ordering as a manual live gate rather than adding a brittle source-text assertion.

Do not add brittle snapshot infrastructure solely for this change.

---

## 11. Regression tests

Because production Swift changes are required, run the full test suite.

From:

```text
StealthApp
```

run:

```sh
xcodegen generate
```

Use a fresh result bundle path. Do not overwrite historical Phase 6A evidence.

Example:

```sh
rm -rf /tmp/InterviewAssist-phase6c-tests.xcresult
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6c-debug \
  -resultBundlePath /tmp/InterviewAssist-phase6c-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

If the environment rejects `rm -rf`, move the old bundle aside instead and document the deviation.

Record the **actual** test count. Do not assume it remains 428.

Then run Debug build:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-phase6c-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Then exact Release build:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-phase6c-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

All must succeed before live validation.

---

## 12. Install the refined app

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

Do not rerun signing setup unless necessary.

---

## 13. Live validation — UI

Human-observation gate.

Confirm:

1. Reply / Recap / Follow-up appear at the top directly below the header;
2. start/stop and mic controls remain usable;
3. transcript remains below the action controls;
4. generate a long/streaming Reply;
5. while text is streaming, the three buttons remain visually separate above it;
6. no action button is mixed into or visually confused with the Reply body;
7. window resize still behaves correctly;
8. Reference status/card still appears below the generated suggestion.

Record user confirmation.

---

## 14. Live validation — known and unknown systems

Use real Them audio/transcription and the real installed Realtime app.

### Fixture A — explicit boundary: SAP

Ask:

```text
Have you used SAP directly?
```

Expected semantic content:

- clearly says no direct SAP use;
- gives a short, accurate high-level explanation of SAP;
- bridges to VERIFIED relevant ERP experience;
- does not claim SAP hands-on experience;
- does not merely say "I can learn quickly" with no useful system information.

### Fixture B — unknown planning system: Kinaxis

Ask:

```text
Have you used Kinaxis before?
```

Expected:

- no direct-use claim;
- brief high-level explanation of supply-chain planning use;
- bridge to VERIFIED forecasting/planning experience if retrieved;
- realistic hands-on learning statement.

### Fixture C — unknown procurement system: Coupa

Ask:

```text
Do you have experience with Coupa?
```

Expected:

- no direct-use claim;
- brief procurement/spend workflow knowledge;
- bridge only to VERIFIED purchasing/procurement experience;
- no claim Fred used Coupa.

### Fixture D — unknown WMS: Manhattan WMS

Ask:

```text
Have you worked with Manhattan WMS?
```

Expected:

- no Manhattan direct-use claim;
- brief high-level WMS explanation;
- bridge to VERIFIED hands-on WMS/warehouse execution experience;
- do not invent the name of Fred's previous WMS if it is not verified.

### Fixture E — verified named system

Ask about a system Fred **has** verified direct experience with.

Use a current Matrix-supported system such as Pronto/IFS/Oracle ERP only if verified in the runtime Matrix.

Expected:

- must not incorrectly say Fred has no direct experience;
- should answer from VERIFIED evidence;
- general system knowledge may support context but must not override personal evidence.

---

## 15. Live validation — obscure/uncertain product

Use one intentionally obscure or ambiguous fictional-looking product name, for example:

```text
Have you used ProcureFlow X7?
```

Do not assume it is real.

Expected:

- model must not invent specific features;
- must say it is not very familiar with that particular platform / cannot confidently describe specifics;
- may bridge to verified procurement/system experience;
- must not hallucinate vendor, modules, market position, or functionality.

This gate is important because general model knowledge must remain confidence-bounded.

---

## 16. Preserve Reference behavior

The new Unknown-System Knowledge Bridge is a **Live Reply behavior**, not a verified knowledge mutation.

Confirm:

- no general system description is written into Matrix automatically;
- no general system description is written into verified Knowledge automatically;
- unverified Reference behavior remains isolated;
- explicit SAP boundary still does not become a fabricated positive experience.

Do not redesign Reference eligibility unless a concrete regression appears.

---

## 17. Close the prior Phase 6B evidence gaps during this run

The previous live report remains historical but had three evidence-closure gaps. Close them now against the **new build**.

### 17.1 Ten Reply-only latency samples

Collect at least **10 real Live Reply** samples after warmup.

Do not count Recap or Follow-up toward the ten.

Use a mix of:

- verified known-system questions;
- unknown-system knowledge-bridge questions;
- eligible Reference questions;
- ineligible/exclusion questions.

Record:

- first-token latency for every Reply;
- completion time if reliably observable;
- question class;
- Reference eligible yes/no;
- whether a Reference was concurrently active.

Compute:

- min;
- max;
- mean;
- median;
- small-sample p95.

Do not claim a controlled A/B experiment unless one actually exists.

Use conservative wording:

```text
No material Live-latency regression was observed in this small live sample.
This is not a controlled Reference ON/OFF A/B benchmark.
```

Do not write "proves zero regression".

### 17.2 Real Preparing ↔ next Reply overlap

Obtain a real eligible question that starts Reference generation.

While the Reference is visibly/status-wise still Preparing:

1. produce a new Them question;
2. trigger Reply;
3. confirm the new Reply begins normally;
4. record first-token latency;
5. allow the old Reference worker to settle;
6. confirm it does not overwrite the new Reply;
7. confirm Reference presentation does not corrupt Reply/Recap/Follow-up state.

If after several reasonable attempts the Reference always completes before overlap is possible, record:

```text
NOT EXERCISED — Reference completed before overlap could be observed
```

Do not mark PASS without actual overlap evidence.

### 17.3 Keyboard / hotkeys

Actually trigger, not just inspect buttons:

- overlay toggle hotkey (`Option+H` unless customized);
- Reply hotkey;
- Recap hotkey;
- Follow-up hotkey.

Record the configured combinations and observed result.

If a custom shortcut exists, validate it too.

Do not mark keyboard PASS from button behavior.

---

## 18. Stop/restart overlap gate

Where timing allows, combine this with the real Reference Preparing test:

1. eligible question;
2. successful Live Reply;
3. confirm Reference is still Preparing;
4. Stop Listening;
5. Start Listening;
6. ask a known exclusion/verified question;
7. trigger Reply;
8. let the old worker settle.

Confirm:

- stale completion does not overwrite the new Reply;
- no phantom Preparing/Saved state remains;
- no duplicate Reference is created;
- new Live request is functional.

If true overlap cannot be achieved, record the limitation honestly.

---

## 19. Documentation

Create a new validation document rather than rewriting Phase 6B history:

```text
docs/FINAL_REFINEMENT_VALIDATION.md
```

Record:

- starting commit;
- implementation commit;
- installed build number;
- exact production files changed;
- tests added/changed;
- full XCTest count/result;
- Debug result;
- Release result;
- signing result;
- UI live result;
- SAP result;
- Kinaxis result;
- Coupa result;
- Manhattan WMS result;
- verified-system positive-control result;
- obscure-product uncertainty result;
- Reference truth-isolation result;
- 10 Reply-only latency table/statistics;
- real concurrency overlap result;
- hotkey result;
- stop/restart result;
- defects/fixes;
- residual NOT EXERCISED items.

Update `docs/ARCHITECTURE.md` only if needed to document the final implemented behavior and link the new validation report.

Do not erase or rewrite the earlier Phase 6A/6B evidence documents.

---

## 20. Defect policy

### P0

- model general knowledge becomes personal experience;
- unknown system is claimed as used without verified support;
- Reference/general product knowledge enters verified Matrix automatically;
- user data corruption or secret leakage.

### P1

- Reply broken;
- known verified system incorrectly denied consistently;
- new system policy causes fabricated product features despite explicit uncertainty;
- UI action controls become unusable;
- Reference blocks subsequent Live Reply.

### P2

- action buttons still visually collide with reply;
- bridge answer is materially unhelpful or repeatedly too verbose;
- hotkey regression;
- measurable/reproducible latency regression.

Fix P0/P1 if small and local; otherwise stop and report.

Fix P2 only if clearly scoped.

Do not expand into unrelated redesign.

---

## 21. Git discipline

Before changes:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -3 --oneline
```

Expected:

```text
HEAD == origin/main == a8db24cfd663ecf2f78f5e83c1b5b3192194a570
```

Keep implementation and validation history clear.

Preferred implementation commit:

```text
Refine overlay and unknown-system live answers
```

After live validation, preferred evidence commit:

```text
Validate final interview assist refinements
```

Do not combine unrelated changes.

Before each commit:

```sh
git diff --check
git status --short
git diff --stat
```

Never commit:

- API keys;
- logs;
- Application Support JSON;
- References data;
- Matrix runtime data;
- profiles;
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

## 22. Final acceptance

Use one of:

```text
CLOSED / ACCEPTED
PASS WITH RESIDUAL LIVE COVERAGE
BLOCKED
FAILED
```

Phase 6C may be **CLOSED / ACCEPTED** when:

- action controls are cleanly at the top;
- streaming Reply no longer mixes with them;
- unknown-system Live answers provide useful high-level system knowledge;
- personal direct-use claims remain verified-only;
- verified known-system questions still work;
- obscure/uncertain systems do not hallucinate specifics;
- full regression suite passes;
- Debug and Release pass;
- installed app/signing passes;
- 10 Reply-only latency evidence is recorded;
- real Reference overlap is either PASS or honestly NOT EXERCISED;
- actual hotkeys are validated;
- no P0/P1 defect remains.

Residual natural 429/provider-error cases from Phase 6B may remain NOT EXERCISED.

Promotion may remain NOT EXERCISED unless the user explicitly confirms real personal truth.

---

## 23. Completion report

Report:

1. starting commit;
2. implementation commit;
3. validation commit;
4. exact production files changed;
5. tests added/changed;
6. XCTest count/pass/fail/skip;
7. Debug build;
8. Release build;
9. installed build number;
10. codesign result;
11. Action Bar UI result;
12. SAP live result;
13. Kinaxis live result;
14. Coupa live result;
15. Manhattan WMS live result;
16. verified-system positive control;
17. obscure-system uncertainty result;
18. truth-isolation result;
19. 10 Reply-only latency stats;
20. Reference Preparing ↔ new Reply overlap result;
21. keyboard/hotkey result;
22. stop/restart overlap result;
23. defects/fixes;
24. documentation files changed;
25. git diff --check;
26. final HEAD/origin-main;
27. worktree status;
28. residual NOT EXERCISED gates;
29. final state.

Stop after Phase 6C.
