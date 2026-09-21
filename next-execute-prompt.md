# Next Execute Prompt — Tighten Grounded Answer Wording Without Retrieval Changes

## Objective

Perform a focused answer-generation grounding pass on the current InterviewAssist `main`.

The Runtime Item / retrieval work is now validated in live use:

- the urgent-customer behavioural question correctly retrieves the WA customer-transfer story;
- the same question remains correct with the Sydney Trains Interview Profile active;
- a critical system/inventory question correctly retrieves the Stocktake P0 story;
- the two behavioural stories are now separated correctly.

**Do not change retrieval.**

The remaining issue is answer wording fidelity: the model sometimes preserves the right story but slightly strengthens ownership, invents an actor, broadens sequence wording, or turns an observed outcome into an unsupported motive/causal claim.

This task must tighten the `PromptBuilder` / answer-policy contract while preserving natural spoken English.

Primary goal:

> **Allow natural paraphrasing, but preserve the truth conditions of every verified personal claim — especially ownership, actor, authority, causality, scope, sequence, metrics, and boundaries.**

Implement, test, validate, commit, and push `main`.

---

# 1. Baseline — accepted and protected

Start from latest `main`.

The following behavior is accepted and must not be redesigned:

- QuestionAssembler.
- QuestionRouter.
- KnowledgeRetriever.
- retrieval scoring/weights.
- behavioural grouped fallback.
- Interview Profile retrieval boosts.
- Matrix / Runtime Item architecture.
- Reference promotion.
- KnowledgeStore.
- Realtime transport/model selection.
- audio/transcription.
- overlay.
- `run.sh` / signing / app identity.
- the new `behavioural.wa-customer-transfer` runtime-item workflow.

Do not modify:

```text
StealthApp/Sources/Stealth/Knowledge/KnowledgeRetriever.swift
StealthApp/Sources/Stealth/Interview/QuestionRouter.swift
StealthApp/Sources/Stealth/Interview/QuestionAssembler.swift
StealthApp/Sources/Stealth/Knowledge/MatrixStore.swift
StealthApp/Sources/Stealth/KnowledgeManager/*
StealthApp/Sources/Stealth/Reference/*
StealthApp/run.sh
```

unless compilation requires a minimal compatibility change. If that happens, stop and explain before making a semantic change.

The intended implementation surface is primarily:

```text
StealthApp/Sources/Stealth/Interview/PromptBuilder.swift
StealthApp/Tests/StealthTests/PromptBuilderTests.swift
docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md
docs/ARCHITECTURE.md                 # only if current architecture text needs a small policy update
README.md                            # only if useful; not required
```

---

# 2. Live validation findings to fix

Retrieval is now selecting the correct stories. The remaining wording issues observed in actual answers are below.

## 2.1 Ownership strengthening

Verified fact:

```text
Recommended immediate P0 incident escalation and supported management decision to postpone the stocktake.
```

Observed answer wording:

```text
I escalated it as a priority incident.
```

This is too strong.

Acceptable natural paraphrases include:

```text
I recommended that it be escalated as a P0 incident.
I recommended immediate P0 escalation.
```

The model must not convert:

```text
recommended → performed
supported → decided
participated → led
validated → fixed
coordinated → owned
assisted → directed
```

unless the stronger action is independently supported by verified evidence.

---

## 2.2 Invented actor attribution

Verified evidence supports:

```text
After the technical fix...
Once the technical issue was fixed...
```

Observed answer wording:

```text
Once the technical fix was applied by the developers...
```

The actor `developers` was not supplied by the retrieved facts.

Preferred wording:

```text
Once the technical issue was fixed...
After the technical fix...
```

Rule:

> If an action/event is verified but its actor is not verified, do not invent who performed it.

This applies to developers, IT, management, Finance, suppliers, customers, engineers, warehouse staff, or any other actor.

---

## 2.3 Unsupported motive / causal strengthening

Verified evidence may establish both an action and an outcome without establishing that the outcome was the actor's explicit motive.

Observed wording pattern:

```text
I put a contingency plan in place to avoid distorting inventory counts.
```

That wording asserts purpose/intent.

If verified evidence only establishes:

- a temporary manual tracking process;
- critical dispatch continuity;
- inventory reliability concern;
- a later reliable/auditable stocktake outcome;

then safer wording is:

```text
I put a temporary manual tracking process in place for critical dispatches.
I supported delaying the stocktake until the inventory position was reliable again.
```

A verified outcome may be stated as an outcome, but must not automatically be rewritten as the reason/motive for an earlier action.

Rule:

> Do not turn correlation, sequence, or a later outcome into an unverified purpose, motive, or causal explanation.

---

## 2.4 Sequence/scope broadening

Verified WA fact:

```text
Before arranging the transfer, I contacted the Victoria Service Manager to confirm that the unit was genuinely spare and not allocated to another job.
```

Observed variants:

```text
Before doing anything...
Before moving anything...
```

These are not major hallucinations, but they broaden the verified sequence/scope.

Preferred natural wording:

```text
Before arranging the transfer...
Before arranging delivery...
```

Rule:

> When verified evidence contains a meaningful sequence, dependency, scope, qualifier, or limitation, preserve it rather than replacing it with a broader claim.

---

# 3. Grounding Fidelity policy to add

Add a compact but explicit **Grounding Fidelity** section to the answer instructions in `PromptBuilder.buildInstructions(...)`.

Do not make the prompt bloated. Integrate it cleanly with the existing Answer Policy.

The new policy must communicate all of the following semantics.

## 3.1 Natural paraphrasing is allowed

Do **not** require verbatim copying.

The model should continue producing natural spoken English.

Acceptable:

```text
Verified: "Recommended immediate P0 incident escalation."
Spoken:   "I recommended that we escalate it as a P0 incident."
```

Unacceptable:

```text
"I escalated it as a P0 incident."
```

The governing rule is semantic equivalence, not literal text identity.

---

## 3.2 Preserve agency / ownership strength

Personal claims must preserve who did what and the strength of the action.

Do not upgrade verbs such as:

```text
recommended
supported
participated
assisted
helped
coordinated
reviewed
validated
tested
reported
identified
contributed
```

into materially stronger ownership verbs such as:

```text
decided
approved
led
owned
directed
implemented
fixed
resolved
authorized
escalated
managed end-to-end
```

unless the stronger ownership is explicitly present in verified evidence.

Do not weaken an explicitly verified action either when that would materially change the answer.

---

## 3.3 Preserve actor attribution

If evidence says an event happened but does not name the actor:

```text
After the technical fix...
Once the issue was fixed...
```

keep the actor unspecified.

Do not invent:

```text
developers fixed it
IT fixed it
management approved it
Finance instructed it
the supplier agreed
```

unless retrieved evidence explicitly supports that actor/action relationship.

---

## 3.4 Preserve authority and decision rights

Distinguish:

```text
recommended a decision
supported a decision
provided analysis
coordinated execution
approved a decision
made the decision
owned the policy
```

Never upgrade recommendation/support/coordination into formal decision authority.

This rule is especially important for:

- procurement;
- approvals;
- tenders/contracts;
- ERP ownership;
- technical fixes;
- people leadership;
- forecast ownership;
- stocktake/go-live/P0 decisions.

Existing explicit BOUNDARIES remain authoritative and must continue to override all other prompt context.

---

## 3.5 Preserve causality, motive, and purpose

Do not invent `because`, `so that`, `in order to`, `to avoid`, `to ensure`, or similar causal/purpose relationships unless supported by verified wording or an unavoidable direct logical restatement.

Examples:

```text
Verified action:
"Established a temporary manual paper tracking process for critical dispatches."

Verified outcome:
"Stocktake proceeded on reliable and auditable inventory data."

Do not automatically produce:
"I established manual tracking to ensure the stocktake was accurate."
```

It is safe to state the two verified facts separately.

---

## 3.6 Preserve sequence and qualifiers

Preserve meaningful qualifiers such as:

- before / after;
- approximately;
- around;
- more than / less than;
- direct / indirect;
- temporary;
- current / earlier;
- local / national;
- business-side / technical;
- participated / led;
- direct reports / coordination across other sites;
- planned / confirmed / recommended / supported.

Do not replace a narrower verified statement with a broader one.

Example:

```text
"Before arranging the transfer..." 
```

must not become:

```text
"Before doing anything..."
```

when the broader wording changes scope.

---

## 3.7 Preserve numbers and named entities

Metrics, dates, counts, systems, locations, role titles, and authorities must remain within verified precision.

Do not:

- round an exact value into a stronger claim;
- convert "approximately" into exact;
- invent a year/date;
- invent a system/vendor/team name;
- invent a role or approver;
- merge metrics from different stories.

Existing PromptBuilder limits and compact evidence selection stay unchanged.

---

## 3.8 Candidate/event isolation remains mandatory

Keep and strengthen the current rule:

- a specific past example must come from one verified candidate/event;
- never merge actions/outcomes/actors across separate candidates into one event;
- PREVIOUS SPOKEN ANSWER remains conversational context, not evidence;
- role/JD context remains job-side context, not personal evidence.

No change to retrieval candidate selection is required.

---

# 4. Prompt shape and latency constraints

The app is a live interview copilot. Prompt growth must remain small.

Requirements:

- add concise high-value grounding rules, not a long legalistic essay;
- avoid duplicating the same rule in three places;
- keep current evidence/outcome/boundary section limits unchanged;
- do not add a second model call;
- do not add a post-generation LLM verifier;
- do not add embeddings or semantic validation;
- do not add network calls;
- do not change Realtime model settings.

A small dedicated block such as:

```text
GROUNDING FIDELITY:
- Natural paraphrasing is allowed, but preserve agency, actor, authority, causality, sequence, scope, qualifiers, and metrics.
- "Recommended" must not become "I did/decided/escalated"; "supported" must not become "decided"; "validated" must not become "fixed".
- If the actor of an event is not verified, leave the actor unspecified.
- Do not turn an outcome into an unverified motive or causal reason.
```

is preferable to a major prompt rewrite.

Exact wording is up to the implementer as long as the semantics above are enforced clearly.

---

# 5. Input evidence must remain unchanged

`buildInputText(...)` should continue passing retrieved evidence/outcomes/boundaries as source text.

Do not preprocess/rewrite verified facts into "safer" paraphrases in Swift.

Truth source must remain:

```text
Matrix verified fact
→ KnowledgeRetriever result
→ PromptBuilder source text
→ answer model natural paraphrase
```

Do not create a second transformed fact set.

---

# 6. Required unit tests

Add focused tests to `PromptBuilderTests.swift`.

Tests must validate the **prompt contract**, not fake model-output determinism.

## 6.1 Grounding policy presence

Assert `buildInstructions(...)` contains clear rules covering:

- preserve ownership/agency strength;
- do not invent actor attribution;
- do not invent authority/decision rights;
- do not convert outcome into unsupported motive/causality;
- preserve meaningful sequence/scope/qualifiers;
- natural paraphrasing remains allowed.

Avoid brittle tests that require an entire multi-paragraph instruction string to match byte-for-byte.

Test stable semantic phrases/substrings.

---

## 6.2 P0 source-fidelity fixture

Build a synthetic `RetrievedKnowledge` containing facts equivalent to:

```text
Recommended immediate P0 incident escalation and supported management decision to postpone the stocktake.

Established a temporary manual paper tracking process for critical urgent customer dispatches during the system lock.

After the technical fix, I worked with Supply Chain, Finance and C&I to validate affected transactions and inventory state.

Did not resolve the backend lock code; managed operational contingency, P0 escalation, and post-fix data reconciliation.
```

Assert `buildInputText(...)` includes these source facts unchanged.

Also assert the PromptBuilder-generated policy explicitly makes these distinctions clear:

```text
recommended != personally performed/decided
unknown actor must stay unspecified
outcome != automatic motive
boundary overrides evidence
```

Do not encode a P0-specific runtime special case. The test fixture is only demonstrating the general policy.

---

## 6.3 WA sequence-fidelity fixture

Build a synthetic retrieved item containing:

```text
Before arranging the transfer, I contacted the Victoria Service Manager to confirm that the unit was genuinely spare and not allocated to another job.
```

Assert the exact verified line reaches `inputText` unchanged and the instructions contain the general sequence/scope preservation rule.

Do not add WA-specific instructions to production PromptBuilder.

---

## 6.4 Active Profile regression

Build a request with an active Interview Profile and verified behavioural evidence.

Assert:

- role context is still clearly labelled as job-side information, not personal evidence;
- the new grounding rules remain present;
- active profile does not change the evidence text;
- current role-context character cap remains unchanged.

---

## 6.5 Candidate isolation regression

Preserve existing candidate tests.

Add/adjust a test if needed to prove:

- one candidate's action cannot be treated as another candidate's outcome;
- candidate evidence blocks remain separated;
- PREVIOUS SPOKEN ANSWER remains labelled as conversational context, not verified evidence.

Do not redesign candidate formatting unless necessary.

---

# 7. Do not test by hard-coding expected generated prose

Unit tests must **not** assert that Realtime/OpenAI will emit one exact sentence.

Bad test design:

```text
expected model answer == "I recommended immediate P0 escalation..."
```

PromptBuilder unit tests can prove:

- the correct verified source reached the model;
- unsafe transformations are explicitly prohibited;
- role/boundary/candidate isolation remains intact.

Actual model wording requires manual runtime validation.

No API call should be added to XCTest.

---

# 8. Manual runtime validation

After tests/build pass, use the installed app if the execution environment permits.

Keep the **Sydney Trains - Warehouse Manager TFLE** Interview Profile active for the final validation.

Use these exact questions.

## 8.1 WA customer question

```text
Tell me about a time when you had to respond to an urgent customer requirement.
```

Expected story selection is already validated:

```text
behavioural.wa-customer-transfer
```

Wording acceptance criteria:

- WA customer / restaurant opening story remains selected;
- WA no-stock situation preserved;
- VIC spare unit preserved;
- Victoria Service Manager confirmation preserved;
- urgent VIC→WA delivery preserved;
- restaurant opening on time preserved;
- sequence should stay close in meaning to:
  `Before arranging the transfer...`
- avoid broadening to:
  `Before doing anything...`
  or
  `Before moving anything...`
  if that changes scope.

Natural paraphrasing is fine.

---

## 8.2 Stocktake P0 question

```text
Tell me about a time when you had to deal with a critical system issue that affected inventory operations.
```

Expected story:

```text
erp.stocktake-p0
```

Acceptance criteria:

### Must preserve ownership

If verified evidence says:

```text
Recommended immediate P0 escalation...
```

the answer must not upgrade that to:

```text
I escalated it...
I declared it P0...
I made the escalation decision...
```

unless another retrieved verified fact explicitly supports that stronger ownership.

### Must not invent technical actor

If evidence says:

```text
After the technical fix...
```

the answer should use wording such as:

```text
After the issue was fixed...
Once the technical issue was fixed...
```

and should not invent:

```text
developers fixed it
IT fixed it
the engineering team fixed it
```

unless verified.

### Must preserve boundary

The answer must not imply Fred:

- fixed backend code;
- owned the technical repair;
- performed the technical system fix.

### Must not invent motive

If the facts establish temporary tracking + inventory reliability + delayed stocktake, the answer may state these verified actions/outcomes naturally, but must not fabricate a purpose statement that is not actually supported.

---

## 8.3 One additional ownership regression

Use one existing verified area containing a known ownership boundary, e.g. forecasting/UAT/procurement.

Example question:

```text
Tell me about your role in the forecast review process.
```

Acceptance:

- participating/maintaining/reviewing must not become "I led the forecast review" if that is not verified;
- Head of Sales ownership/confirmation boundary must remain respected if retrieved.

Or use UAT:

```text
What was your role in the ERP implementation?
```

Acceptance:

- business-side Supply Chain UAT ownership is allowed;
- overall ERP project lead / overall UAT program lead is not.

Choose the fixture/question best supported by current Matrix content.

---

# 9. Documentation update

Update `docs/ANSWER_POLICY_AND_MODEL_UPGRADE.md` with the implemented Grounding Fidelity rule.

Document concisely:

- natural paraphrase is allowed;
- truth conditions may not be strengthened;
- preserve agency, actor, authority, causality, sequence, qualifiers, metrics;
- boundaries override;
- retrieved fact text remains the source rather than a rewritten intermediate representation.

Update `docs/ARCHITECTURE.md` only if its PromptBuilder description would otherwise be inaccurate.

Do not rewrite unrelated docs.

---

# 10. Full regression gate

Before editing:

```sh
git status --short
git rev-parse HEAD
git rev-parse origin/main
git log -5 --oneline
```

Inspect current head first. Do not assume the old Runtime Item commit is still HEAD; the project has moved forward.

Run focused PromptBuilder tests first, then the full suite.

From `StealthApp`:

```sh
xcodegen generate

rm -rf /tmp/InterviewAssist-grounding-tests
rm -rf /tmp/InterviewAssist-grounding-tests.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-grounding-tests \
  -resultBundlePath /tmp/InterviewAssist-grounding-tests.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

- exact command;
- exit status;
- test count;
- failures;
- skips;
- xcresult path.

Then Release build:

```sh
rm -rf /tmp/InterviewAssist-grounding-release

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-grounding-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Do not claim PASS unless commands actually exit 0.

---

# 11. Diff audit

Before commit:

```sh
git diff --check
git status --short
git diff --stat
git diff
```

Explicitly verify there are **no changes** to:

- KnowledgeRetriever scoring/weights;
- QuestionRouter;
- QuestionAssembler;
- bundled personal knowledge for the purpose of making tests pass;
- Runtime Item metadata;
- Matrix facts;
- Reference data;
- Active Interview Profile data;
- Realtime model/model settings;
- audio/transcription;
- `run.sh`.

Do not commit:

- Application Support data;
- transcripts;
- references.json;
- API keys;
- xcresult;
- DerivedData;
- generated junk.

---

# 12. Commit and push

Use one focused commit, for example:

```text
Tighten grounded answer wording
```

Push `main`.

Verify:

```sh
git rev-parse HEAD
git rev-parse origin/main
git status --short
```

Expected:

- HEAD == origin/main;
- clean worktree.

---

# Acceptance Criteria

This task is complete only when all applicable items are true:

1. Retrieval code is unchanged.
2. QuestionRouter is unchanged.
3. QuestionAssembler is unchanged.
4. Runtime Item / Matrix content is unchanged.
5. PromptBuilder explicitly permits natural paraphrase.
6. PromptBuilder explicitly prohibits ownership/agency strengthening.
7. PromptBuilder explicitly prohibits invented actor attribution.
8. PromptBuilder explicitly preserves authority/decision-right distinctions.
9. PromptBuilder explicitly prohibits unsupported causal/motive strengthening.
10. PromptBuilder explicitly preserves meaningful sequence/scope/qualifiers.
11. PromptBuilder continues to enforce explicit boundaries.
12. PromptBuilder continues candidate/event isolation.
13. Retrieved fact text reaches the prompt unchanged.
14. P0 prompt-contract regression passes.
15. WA sequence-fidelity prompt-contract regression passes.
16. Active Interview Profile regression passes.
17. Existing PromptBuilder tests remain green.
18. Full Debug test suite exits 0.
19. Release build exits 0.
20. Manual WA answer still selects the WA story.
21. Manual P0 answer still selects P0.
22. P0 wording does not turn "recommended escalation" into "I escalated it".
23. P0 wording does not invent a technical-fix actor.
24. P0 answer does not imply Fred fixed backend code.
25. Manual ownership-boundary regression does not strengthen verified role ownership.
26. No second model call or post-generation LLM verifier is added.
27. `git diff --check` passes.
28. main is pushed.
29. HEAD == origin/main.
30. worktree is clean.

---

# Completion Report

Report:

1. starting HEAD;
2. final HEAD;
3. commit;
4. changed files;
5. exact Grounding Fidelity policy added;
6. how natural paraphrasing remains allowed;
7. ownership/agency rule;
8. actor-attribution rule;
9. authority/decision-right rule;
10. causal/motive rule;
11. sequence/scope/qualifier rule;
12. evidence-source preservation;
13. P0 unit-test fixture/result;
14. WA unit-test fixture/result;
15. active-profile regression result;
16. candidate isolation regression result;
17. confirmation Retriever/Router/Assembler unchanged;
18. focused tests;
19. full Debug test result/test count/xcresult;
20. Release build result;
21. manual WA runtime result, or `MANUAL RUNTIME GATE — NOT EXECUTED`;
22. manual P0 runtime result, or `MANUAL RUNTIME GATE — NOT EXECUTED`;
23. manual ownership-boundary result, or `MANUAL RUNTIME GATE — NOT EXECUTED`;
24. `git diff --check`;
25. HEAD/origin-main;
26. worktree status;
27. residual risks.

Stop after this grounding-fidelity task. Do not begin another retrieval-tuning pass.
