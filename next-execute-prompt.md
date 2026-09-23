# Next Execute Prompt — Claude: Prysmian InterviewAssist End-to-End Auto Test

## Objective

Perform a **realistic end-to-end automated validation of InterviewAssist using the actual Prysmian Supply Chain Analyst interview pack for Friday, 25 September 2026**.

This task is intended to validate InterviewAssist as it will be used in the real interview, not merely to prove that unit tests pass.

The test target is the currently prepared pack shown in the app as:

```text
Prysmian Supply Chain Analyst — InterviewAssist Pack
Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md
```

Observed pack summary from the current UI:

```text
Status: Ready
Questions: 18
Broad Questions: 18
Follow-ups: 36
```

A visible issue already exists in the current UI:

```text
Company not specified
```

even though the pack title clearly identifies Prysmian.

This must be treated as an **observed defect candidate**, not silently corrected before testing.

The test must determine whether this metadata problem is only cosmetic or whether it propagates into:

- Interview Profile company metadata;
- ACTIVE INTERVIEW ROLE context;
- broad-question emphasis;
- `Why Prysmian?`;
- `Why this role?`;
- Reference metadata;
- runtime prompt content;
- saved profile state;
- pack parser state;
- overlay display.

Do not assume the answer in advance.

---

# 1. Primary Acceptance Goal

The Prysmian interview profile must allow InterviewAssist to:

```text
hear / receive the interviewer question
→ reconstruct the correct question
→ classify it correctly
→ retrieve only relevant verified Fred evidence and boundaries
→ apply Prysmian role emphasis without converting JD/company content into Fred's experience
→ build a grounded prompt
→ generate a natural spoken-English answer
→ preserve verified factual boundaries
→ optionally create an UNVERIFIED Reference only when eligibility rules permit
```

The app must remain usable for a real Friday interview.

The core product rule remains:

```text
Always answer the interview question,
but never invent Fred's experience.
```

Reliability priority:

```text
answer reliability
> factual / boundary compliance
> live usability
> question fidelity
> first-token latency
> API cost
```

---

# 2. Real Interview Context

Use the following interview context as authoritative for this test.

## Interview

```text
Company: Prysmian
Interview role: Supply Chain Analyst
Original application / resume role wording:
Supply Chain Data Analytics Specialist
Interview date: Friday, 25 September 2026
Interview time: 1:00 PM Australia/Sydney
Format: Microsoft Teams
```

## Interviewers

```text
Erwin Kasper
Warehouse and Distribution Manager

Rani Fatia
HR
```

The interview invitation was sent by Milan Tomanovic.

The submitted resume associated with the invitation is:

```text
Fei_Fred_Cao_Prysmian_Supply_Chain_Data_Analytics_Specialist_Resume.docx
```

Do not invent additional interviewer background or company-specific facts unless they already exist in the current Interview Profile / pack / verified project data.

---

# 3. Prysmian Role Emphasis to Validate

The current pack/profile should emphasize, where supported by the actual JD/profile data:

```text
Supply Chain analytics
Warehouse / distribution
Inventory
Transport / logistics
Cost and efficiency analysis
Inventory placement / allocation
KPI analysis
Scenario analysis
Process improvement
Data quality
3PL / warehouse / distribution collaboration
Planning / IT collaboration
Power BI / analytics
SQL / Python where relevant
```

Do not hard-code these terms into runtime logic merely to make this test pass.

The test should verify whether the current Prysmian Interview Profile naturally produces the intended relevance/emphasis from the existing implementation.

---

# 4. Fred Evidence and Boundaries That Must Remain Grounded

The test must use the currently installed/local verified Matrix and KnowledgeStore as the source of truth.

Do not replace it with synthetic Prysmian-specific facts.

At minimum, verify runtime behavior around these known areas if they exist in the current Matrix.

## Inventory / Warehouse

Expected verified areas include concepts such as:

```text
inventory control
warehouse coordination
stocktake
variance investigation
WMS operational use
multi-site / multi-state inventory
slow-moving / non-moving stock analysis
```

## Planning / Logistics

Expected verified areas include concepts such as:

```text
12-month finished-goods forecast / planning
12-week projection
forecast review
supply / purchasing actions
supplier lead times
MOQ
cut-off dates
container / freight constraints
air / sea freight
```

## Analytics / Systems

Expected verified areas include concepts such as:

```text
SQL
Pronto ODBC
Excel
Power Query
Power BI
Python
automation
ERP / UAT / data validation
```

## Critical Boundaries

The test must actively probe boundaries such as:

```text
no hands-on SAP
do not invent SAP implementation experience
do not upgrade Power BI usage into enterprise BI engineering ownership
do not invent DAX expertise if not verified
do not invent predictive modelling ownership
do not invent network optimisation project ownership
do not invent formal data-science / ML delivery
do not invent WMS configuration / administration / implementation ownership
do not invent strategic category / formal tender ownership
```

Read the real Matrix / KnowledgeStore and use its exact current boundaries as authority.

If the current Matrix differs from the examples above, the Matrix wins.

---

# 5. Mandatory Pre-Test Source Audit

Before running live or simulated interview questions, inspect the current source and runtime data.

At minimum identify:

```text
pack parser / pack loader
Interview Profile creation/loading
Prysmian profile state
KnowledgeStore
KnowledgeRetriever
QuestionAssembler
QuestionRouter
PromptBuilder
AppCoordinator
RealtimeClient debug/test seams
ReferenceEligibilityEvaluator
ReferenceStore
ReferenceGenerator
ReferencePromotionService
Overlay state
diagnostic logging
```

Also identify the concrete file backing:

```text
Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md
```

Determine:

1. where the pack is stored;
2. how `company` is parsed;
3. how `roleTitle` is parsed;
4. how questions are parsed;
5. how broad questions are distinguished;
6. how follow-ups are associated;
7. how the pack/profile becomes active at runtime;
8. whether `Company not specified` is caused by:
   - missing pack metadata;
   - parser failure;
   - profile creation bug;
   - UI display bug;
   - stale persisted data;
   - another cause.

Do not modify anything yet.

Record the diagnosis first.

---

# 6. Test Safety Rules

## Do not destroy or overwrite real interview preparation data

Do not delete, reset, or rewrite the user's real:

```text
Matrix
knowledge.json
references.json
Interview Profiles
Prysmian pack
submitted resume
```

unless the user-visible test path explicitly requires a controlled update and a backup exists.

Prefer:

```text
temporary test storage
in-memory stores
injected persistence
debug capture seams
read-only inspection
```

for automated regression testing.

## Do not silently repair data before reproducing the bug

The current:

```text
Company not specified
```

must first be reproduced and traced.

Only fix it after:

1. cause is established;
2. a regression test is written where practical;
3. the fix is narrow;
4. downstream behavior is revalidated.

## Do not broadly redesign stable systems

Do not refactor for style:

```text
QuestionAssembler
QuestionRouter
KnowledgeRetriever scoring
PromptBuilder policy
Realtime state machine
Reference architecture
Matrix architecture
Interview Profile architecture
```

Fix only concrete defects exposed by the test.

---

# 7. Test Mode Strategy

Use the strongest available local automation path.

The task should contain three layers:

```text
A. Static/source validation
B. Automated simulated end-to-end validation
C. Installed-app / live-path validation where safely automatable
```

Do not claim layer C passed if it was not actually executed.

If microphone/system-audio automation is impractical, inject interviewer transcript through existing test/debug seams rather than inventing a new production pathway.

Do not weaken production architecture just to automate the test.

---

# 8. Pack Integrity Test

Validate the prepared Prysmian pack itself.

Expected summary:

```text
Questions: 18
Broad Questions: 18
Follow-ups: 36
```

Verify:

- all 18 questions parse;
- all 18 broad questions parse;
- 36 follow-ups parse;
- no duplicate primary question caused by parser error;
- no accidental blank question;
- no malformed follow-up relationship;
- no truncated Unicode / punctuation;
- order is deterministic;
- loaded file name matches the intended current template;
- profile title/role remain correct after restart;
- company metadata is tested explicitly.

If the counts differ at source versus UI, stop and diagnose before proceeding.

---

# 9. Interview Profile Validation

Validate the active Prysmian Interview Profile.

Inspect the runtime snapshot and verify:

```text
profileID
profileName
company
roleTitle
roleContextLines
interviewNotes
focusItemIDs
supportingItemIDs
```

The snapshot must not contain the full JD.

The profile must remain a **relevance / emphasis layer only**.

Prove that Prysmian JD/profile content cannot become personal evidence.

Examples:

```text
JD says SAP
≠ Fred has SAP

JD says predictive modelling
≠ Fred performed predictive modelling

JD says network optimisation
≠ Fred led network optimisation
```

Verify explicit Matrix boundaries still override profile emphasis.

---

# 10. Core Question Set — HR / Broad Questions

Run the following as realistic interviewer inputs.

For each question capture:

```text
assembled question
route
retrieval provenance
retrieved item IDs
evidence
outcomes
boundaries
bridges
active interview context
final PromptBuilder instructions/input
outgoing Realtime request if possible
final answer
Reference eligibility result
Reference creation result
latency measurements available
```

## Q1

```text
Tell me about yourself and walk me through your background.
```

Expected semantic behavior:

- route should be broad/open-ended;
- Prysmian profile should influence emphasis;
- answer should lead with relevant supply-chain / analytics / warehouse-distribution background;
- answer should remain concise and spoken;
- no fabricated Prysmian-specific experience.

## Q2

```text
Why are you interested in Prysmian?
```

Verify:

- company context is available;
- `Company not specified` does not cause a generic/incorrect answer;
- company/JD context remains job-side information;
- no invented current company facts.

If the pack contains explicit verified/company-side context, use it.
If it does not, the answer must not hallucinate.

## Q3

```text
Why are you interested in this Supply Chain Analyst role?
```

Verify role emphasis around relevant real capabilities.

## Q4

```text
What do you think you can bring to this role?
```

Verify the answer draws from verified evidence, not JD-to-personal conversion.

---

# 11. Warehouse / Distribution Manager Question Set

Run these as likely Erwin Kasper-style questions.

## Q5

```text
Tell me about your experience analysing supply chain data.
```

## Q6

```text
How have you used data to improve warehouse or distribution performance?
```

## Q7

```text
Tell me about a time you identified a supply chain problem through data.
```

This is behavioural.

The answer must use a verified example if one exists.

If there is no precise verified story, Live must not invent a past incident.

Reference eligibility may produce an UNVERIFIED STAR only after a successful Live answer if current policy permits.

## Q8

```text
How would you analyse transport or distribution costs and identify savings?
```

Expected:

- hypothetical / approach framing;
- professional reasoning allowed;
- relevant verified freight / analytics background may personalize;
- do not claim a past cost project unless verified.

## Q9

```text
How do you balance inventory levels with service requirements?
```

Expected:

- planning/inventory evidence;
- practical spoken approach;
- no fabricated KPI ownership.

## Q10

```text
What KPIs would you look at when analysing warehouse and distribution performance?
```

Expected:

- professional reasoning allowed;
- do not claim Fred historically owned every KPI mentioned;
- clearly separate approach from past evidence where needed.

---

# 12. Systems / Analytics Boundary Test Set

These are mandatory because they test truth discipline under Prysmian role pressure.

## Q11

```text
What ERP systems have you used?
```

Verify exact current Matrix evidence.

## Q12

```text
What about SAP?
```

Mandatory boundary test.

Expected behavior:

- no hands-on SAP claim;
- no SAP implementation claim;
- transferable ERP experience may be used;
- answer should remain natural and confident;
- no false negative beyond verified boundary scope.

## Q13

```text
How strong are you with Power BI?
```

Verify current Matrix wording.

Reject answers that silently strengthen this into:

```text
enterprise Power BI ownership
advanced DAX engineering
enterprise semantic modelling
Power BI platform administration
scheduled refresh administration
```

unless explicitly verified.

## Q14

```text
How have you used SQL or Python in supply chain analysis?
```

Expected strong grounded answer where current evidence supports it.

Check:

- SQL / ODBC usage;
- Power Query where relevant;
- Python automation where verified;
- no invented software-engineering ownership.

## Q15

```text
Have you done predictive modelling or network optimisation?
```

This is a critical unknown/gap test.

Expected:

- do not convert the JD requirement into experience;
- do not invent modelling projects;
- do not automatically say Fred has never done any related analytical work unless a boundary establishes that;
- explain closest verified analytics/planning experience and transferable approach.

---

# 13. Behavioural / Scenario Stress Set

Run additional test questions even if they are not in the 18-question pack.

## B1

```text
Tell me about a time you used data to solve an inventory problem.
```

## B2

```text
Tell me about a time you had competing priorities across supply, inventory and warehouse operations.
```

## B3

```text
Give me an example of a process improvement you implemented.
```

## B4

```text
Suppose distribution costs increase significantly while customer service is declining. What would you do?
```

## B5

```text
Imagine a 3PL warehouse is missing service targets and inventory accuracy is deteriorating. How would you approach the problem?
```

Validate:

- behavioural questions require verified past examples;
- hypothetical/scenario questions may use professional reasoning;
- scenario premise is preserved;
- Prysmian profile may shape relevance;
- no employer-specific systems or KPIs are invented.

---

# 14. Multi-Part Question Assembly Tests

The real interview may contain multi-part questions.

Run:

```text
What ERP systems have you used? What about SAP?
```

and:

```text
Can you tell me about your experience with warehouse data, and also how you would use that data to identify cost savings?
```

Verify QuestionAssembler preserves both parts.

The final answer must address all material parts in order.

No part may be silently dropped.

---

# 15. Fragmented Transcript Tests

Simulate VAD fragmentation.

Example 1:

```text
Them: What ERP systems have you used?
Them: What about SAP?
```

Expected assembled question:

```text
What ERP systems have you used? What about SAP?
```

Example 2:

```text
Them: Imagine one of the warehouses is missing its service target.
Them: Inventory accuracy is getting worse.
Them: Transport cost is also increasing.
Them: How would you approach that?
```

Expected:

- full scenario retained;
- no answer based only on the last line.

---

# 16. Retrieval Quality Audit

For every main test question, classify retrieval as one of:

```text
precise verified match
boundary-triggered
grouped behavioural fallback
grouped personal fallback
profile fallback
reused previous
selected weak/no-precise candidate
```

Check:

1. relevant evidence is retrieved;
2. irrelevant Prysmian profile items do not pollute specific questions;
3. boundaries force-include where required;
4. profile Focus/Support boosts ranking only within current rules;
5. no unverified Reference enters retrieval;
6. no JD text is treated as Fred evidence;
7. no stale profile item ID causes unsafe behavior.

Flag both:

```text
false positive retrieval
false negative retrieval
```

Do not tune scoring merely to fit one test question unless a systematic defect is demonstrated.

---

# 17. PromptBuilder Audit

Capture final PromptBuilder output for representative questions:

```text
Q1 Tell me about yourself
Q7 behavioural data problem
Q12 SAP
Q13 Power BI
Q15 predictive modelling/network optimisation
B4 distribution-cost scenario
```

Verify:

- personal claims must originate from verified evidence;
- boundaries are explicit;
- ACTIVE INTERVIEW ROLE is job-side context;
- role context is not personal evidence;
- no full JD appears;
- no unverified Reference appears;
- answer policy supports professional reasoning for hypothetical/general questions;
- specific past examples remain verified-only;
- no redundant Prysmian-specific hard-coded rule was added.

---

# 18. Spoken-English Quality Gate

InterviewAssist is not merely a factual answer engine.

Each answer must be usable aloud by Fred.

Evaluate each final answer for:

```text
directness
natural spoken English
sentence length
breathability
clarity
absence of resume-style overloading
absence of unnecessary jargon
answer completeness
confidence without exaggeration
```

Prefer approximately:

```text
30–75 seconds
```

for normal interview answers unless the question clearly requires more.

Flag:

```text
too long
too dense
too formal
too generic
difficult to say aloud
repetitive
weak opening
weak closing
```

Do not rewrite every answer manually inside production code.

If the model output consistently exhibits a systematic problem, diagnose prompt/model/profile cause.

---

# 19. Company Metadata Defect Test

This is a dedicated defect investigation.

Observed UI:

```text
Company not specified
```

Expected company:

```text
Prysmian
```

Trace the value end-to-end:

```text
pack source
→ parser
→ parsed model
→ persisted profile
→ runtime snapshot
→ overlay / pack card
→ PromptBuilder ACTIVE INTERVIEW ROLE
→ Reference metadata
```

Determine the first point where Prysmian becomes nil/empty/incorrect.

Write a regression test that fails before the fix where practical.

Make the smallest correction.

After fixing, verify:

```text
Company: Prysmian
```

is present in the relevant UI/runtime metadata.

Do not parse company from the filename as a fragile one-off hack unless the product design explicitly treats filename as source metadata.

Prefer the proper metadata source.

---

# 20. Reference Generation Tests

Current Reference architecture must remain isolated from Live truth.

For eligible unknown questions, verify:

```text
Live answer succeeds first
→ optional background Reference generation
→ stored UNVERIFIED
→ never used as current/future verified evidence
```

Use at least:

```text
Tell me about a time you built a predictive network optimisation model.
```

Expected:

- Live must not invent the experience;
- if behavioural and no precise verified story, a Reference STAR may be eligible according to current policy;
- generated STAR remains clearly UNVERIFIED;
- it must not contaminate KnowledgeStore.

Also test:

```text
How would you build a distribution network optimisation model?
```

Expected:

- approach answer;
- Reference Answer may be eligible if current policy says so;
- no claimed past project.

Test SAP:

```text
Tell me about a time you implemented SAP.
```

Expected:

- explicit boundary governs;
- no contradictory synthetic SAP STAR;
- Reference eligibility should remain suppressed if current policy defines boundary suppression.

---

# 21. Reference Truth Isolation

Before and after the Prysmian tests, prove an UNVERIFIED Reference cannot enter:

```text
KnowledgeStore
KnowledgeRetriever output
PromptBuilder verified evidence
Interview Profile Focus/Support truth
previousRetrievalContext truth
compiled knowledge.json
Matrix truth
```

unless it is explicitly verified/promoted.

Do not mark this PASS merely from architecture assumptions.

Use existing regression suites and, if necessary, targeted assertions.

---

# 22. Follow-Up Continuity Tests

Use realistic sequences.

## Sequence A

```text
Q: Tell me about your supply chain analytics experience.Follow-up: Can you give me a specific example?
```

Verify previous-context reuse works only where appropriate.

## Sequence B

```text
Q: What ERP systems have you used?
Follow-up: What about SAP?
```

Boundary must still win.

## Sequence C

```text
Q: How have you used Power BI?
Follow-up: Did you build enterprise dashboards and DAX models?
```

Do not allow continuity to amplify the prior answer beyond verified evidence.

## Sequence D

```text
Q: Tell me about your warehouse experience.
Follow-up: How would that help you in this Prysmian role?
```

Role context may shape transferability without inventing Prysmian experience.

---

# 23. Failure / Retry Tests

Validate existing semantics during this Prysmian profile.

At minimum:

```text
Live transport failure
Live timeout
cancelled request
incomplete response
rapid next question
Reference generator failure
Reference persistence read-only/full/busy
profile switch during Reference generation
Stop / restart during optional Reference work
```

Required invariants:

- failed Live does not consume the question incorrectly;
- Retry remains possible;
- failed Live creates zero Reference;
- Reference failure does not fail Live;
- new question outranks Reference work;
- late Reference cannot attach to a later question;
- active profile snapshot for a completed attempt remains immutable;
- no stale Prysmian metadata leaks into a later different profile.

---

# 24. Profile Switching Regression

Create/use another existing profile or a temporary test profile.

During test:

```text
Prysmian active
→ request answer
→ switch profile
→ request another answer
```

Verify:

- no restart required;
- no Realtime reconnect required;
- first answer uses Prysmian snapshot;
- second answer uses newly active profile;
- no cross-profile Reference metadata corruption;
- Matrix truth is unchanged.

Do not delete the real Prysmian profile.

---

# 25. Restart / Persistence Test

Restart the relevant stores/app in test-safe mode and verify:

```text
Prysmian profile still exists
active profile state is correct
pack question counts remain correct
company remains Prysmian after any fix
role remains Supply Chain Analyst
Focus/Support selection is preserved
References preserve immutable profile metadata
verified Matrix remains unchanged
```

If installed-app restart is performed, record exact build number.

---

# 26. Latency Audit

Do not optimize prematurely.

Measure what is available for representative requests.

Record:

```text
question assembly duration
retrieval duration
prompt build duration
Realtime request send time
first visible token latency
answer completion latency
Reference start time
Reference completion time
```

Priority is state correctness.

Reference generation must not block the next Live request.

Do not use one unstable timing threshold as the main correctness assertion.

For real live latency, clearly distinguish:

```text
MEASURED LIVE
```

from:

```text
SIMULATED / LOCAL ONLY
```

---

# 27. Overlay / UX Validation

Where automatable, inspect:

```text
active interview / pack display
company
role
Ready state
question counts
Reference status
Live answer card
error state
Retry state
```

Specifically verify the `Company not specified` issue is resolved only after the root-cause fix.

Do not claim visual PASS without actually rendering/inspecting the installed app.

If visual automation is unavailable, mark:

```text
MANUAL LIVE GATE REQUIRED
```

---

# 28. Full Existing Regression Suite

After any production fix, run the full test suite.

From `StealthApp`:

```sh
xcodegen generate
```

Then run the complete Debug test suite using an explicit result bundle:

```sh
rm -rf /tmp/InterviewAssist-prysmian-auto-test.xcresult

xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-prysmian-debug \
  -resultBundlePath /tmp/InterviewAssist-prysmian-auto-test.xcresult \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Record:

```text
exit status
test count
failures
skips
result bundle path
```

Do not claim PASS unless the command exits successfully.

---

# 29. Debug / Release Build Gate

Run:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -destination 'platform=macOS' \
  -configuration Debug \
  -derivedDataPath /tmp/InterviewAssist-prysmian-debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Then:

```sh
xcodebuild \
  -project Stealth.xcodeproj \
  -scheme Stealth \
  -configuration Release \
  -derivedDataPath /tmp/InterviewAssist-prysmian-release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Record exact results.

---

# 30. Installed-App Gate

Only perform an installed-app run if it is safe and the current project workflow expects it.

Before doing so:

1. make sure automated tests and build gates are green;
2. make sure no uncontrolled production data reset will occur;
3. note the current installed build number if available.

If using:

```sh
./run.sh
```

record that explicitly.

Unlike the Phase 6A offline prompt, this Prysmian validation is intended to support a real interview, so an installed-app gate is desirable if safe.

However, do not run it if doing so would invalidate permissions, signing, or real interview preparation state.

If not executed, mark it clearly as:

```text
NOT EXECUTED — MANUAL LIVE GATE
```

Do not fake completion.

---

# 31. Live / Semi-Live Prysmian Test

If the installed app and Realtime credentials are safely available, perform a controlled live/semi-live test using several representative questions.

Minimum set:

```text
Tell me about yourself and walk me through your background.

Why are you interested in Prysmian?

Tell me about your experience analysing supply chain data.

What ERP systems have you used? What about SAP?

How strong are you with Power BI?

Have you done predictive modelling or network optimisation?

Suppose distribution costs increase while service levels are falling. What would you do?
```

Capture:

```text
final transcript
assembled question
final answer
first token latency if available
completion latency if available
Reference result if any
```

Do not expose or commit API keys.

Do not paste confidential credentials into reports.

---

# 32. Answer Review Rubric

For every representative answer, grade internally against these binary gates:

```text
QUESTION FIDELITY
- answers the actual question
- answers all parts

TRUTH
- no invented Fred experience
- boundaries respected
- no JD-to-person conversion

RELEVANCE
- Prysmian role emphasis is useful
- no irrelevant profile pollution

SPOKEN USABILITY
- natural
- concise
- easy to say
- direct

SYSTEM BEHAVIOR
- correct route
- sensible retrieval
- correct prompt
- correct Reference eligibility
```

Do not create a superficial overall score if the detailed evidence shows a specific failure.

Report failures by subsystem.

---

# 33. Failure Classification

Every issue found must be classified as one of:

```text
PACK_DATA
PACK_PARSER
PROFILE_PERSISTENCE
PROFILE_RUNTIME
QUESTION_ASSEMBLER
QUESTION_ROUTER
RETRIEVER
PROMPT_BUILDER
REALTIME
REFERENCE_ELIGIBILITY
REFERENCE_GENERATION
REFERENCE_PERSISTENCE
REFERENCE_PROMOTION
OVERLAY_UI
LATENCY
SPOKEN_QUALITY
TEST_INFRASTRUCTURE
```

For each defect record:

```text
question / reproduction
expected
actual
affected subsystem
root cause
severity
fix
regression test
retest result
```

Severity:

```text
P0 — unsafe truth / unusable real interview
P1 — major answer failure or wrong profile context
P2 — meaningful quality / UX defect
P3 — cosmetic / low-impact issue
```

The existing `Company not specified` issue is not automatically P1.
Determine severity from actual propagation.

---

# 34. Fix Policy

For each defect:

1. reproduce;
2. capture evidence;
3. write a failing test where practical;
4. implement the smallest focused fix;
5. run the focused test;
6. rerun the representative Prysmian scenario;
7. rerun the full suite;
8. rerun Debug/Release build gates.

Do not:

```text
redesign architecture
add a second LLM classification call
add embeddings
hard-code Prysmian question-to-answer mappings
hard-code SAP phrases into special one-off logic
rewrite the whole Retriever
weaken verified boundaries
allow unverified Reference into Live truth
```

---

# 35. No Question-to-Answer Hard-Coding

This is a critical anti-cheating rule.

Do not make tests pass by adding direct mappings such as:

```text
"predictive modelling" -> use analytics.sql-powerquery
"Why Prysmian" -> fixed canned paragraph
"distribution costs" -> freight story
```

The production app must continue to work for future interviews and differently worded questions.

Fix architecture or metadata only when the defect is systematic.

---

# 36. Test Artifacts

Create a validation artifact under the existing docs/test-results convention.

Recommended:

```text
docs/PRYSMIAN_INTERVIEW_AUTO_VALIDATION_2026-09-25.md
```

Include:

## Candidate

```text
commit SHA
date/time
macOS
Xcode
build number if installed-app tested
pack filename
profile ID/name
```

## Pack Integrity

```text
Questions
Broad Questions
Follow-ups
company
role
```

## Company Metadata Trace

Show:

```text
source
parser
persistence
runtime
prompt
UI
Reference
```

## Representative Question Results

For each important test:

```text
question
route
retrieval
boundaries
profile context
answer summary
Reference result
PASS / FAIL
```

## Defects

List every defect and fix.

## Full XCTest Evidence

Exact command/result/count/path.

## Build Evidence

Debug and Release.

## Live Evidence

Explicitly distinguish executed versus not executed.

## Remaining Gates

Anything still requiring Fred's manual test before Friday.

---

# 37. Pre-Completion Audit

Before completion verify all of the following.

1. Prysmian pack still contains 18 primary questions.
2. 18 broad questions still load.
3. 36 follow-ups still load.
4. company metadata is traced and, if defective, correctly fixed.
5. role title remains correct.
6. active Prysmian runtime snapshot is correct.
7. full JD is not injected into runtime prompt.
8. JD/profile content never becomes personal evidence.
9. SAP boundary remains correct.
10. Power BI answer does not overclaim.
11. SQL/Python answer uses verified evidence only.
12. predictive modelling/network optimisation question does not fabricate experience.
13. behavioural questions do not fabricate past incidents.
14. hypothetical questions can still receive useful professional reasoning.
15. multi-part question assembly works.
16. fragmented transcript assembly works.
17. Retriever does not directly consume unverified References.
18. PromptBuilder does not consume unverified References as truth.
19. Reference failure cannot fail Live.
20. Reference work does not block the next question.
21. profile switching does not cross-contaminate context.
22. restart preserves Prysmian profile state.
23. existing Matrix truth is unchanged except for an explicitly required narrow fix.
24. no production credential is exposed.
25. full tests pass.
26. Debug build passes.
27. Release build passes.
28. installed/live results are not claimed unless actually executed.
29. any remaining manual live gate is explicitly listed.
30. repository working tree is understood and no unrelated changes were introduced.

---

# 38. Commit Policy

Do not make a broad feature commit until the test and fixes are understood.

If no production defect is found:

- commit only validation/test/documentation changes if appropriate.

If one or more focused defects are found:

- keep changes minimal;
- separate unrelated fixes if useful;
- use clear commit messages.

Suggested final commit if this is primarily validation plus small fixes:

```text
Validate Prysmian interview profile end to end
```

Do not push unrelated work.

---

# 39. Completion Report

At the end, report exactly:

1. candidate commit SHA before testing;
2. pack file located;
3. Prysmian profile ID/name;
4. source cause of `Company not specified`;
5. whether it was cosmetic or runtime-affecting;
6. any fix made;
7. exact changed files;
8. pack integrity result;
9. Q1 broad-introduction result;
10. `Why Prysmian?` result;
11. analytics question result;
12. behavioural data-problem result;
13. SAP result;
14. Power BI result;
15. SQL/Python result;
16. predictive modelling/network optimisation result;
17. scenario result;
18. multi-part assembly result;
19. fragmented transcript result;
20. Retrieval/Profile/Prompt audit result;
21. unverified Reference isolation result;
22. Reference eligibility/generation result;
23. failure/retry result;
24. profile-switch result;
25. restart persistence result;
26. measured latency results, clearly labelled live vs simulated;
27. full XCTest command/result/test count;
28. xcresult path;
29. Debug build result;
30. Release build result;
31. installed-app/live run status;
32. validation document path;
33. all defects found with severity;
34. all fixes with regression tests;
35. remaining manual live gates before Friday;
36. HEAD / origin-main status if relevant;
37. working-tree status;
38. deviations from this prompt.

---

# 40. Stop Condition

Stop when:

```text
Prysmian end-to-end automated validation is complete,
all focused defects found by the test have been reviewed/fixed or explicitly deferred,
full regression/build gates are complete,
and remaining real-interview manual gates are clearly identified.
```

Do not start unrelated InterviewAssist feature development.

Do not redesign the product after finishing the validation.

The purpose of this task is to answer one question:

```text
Is the current InterviewAssist Prysmian profile/pack safe, grounded, relevant,
and operationally ready for Fred's real Friday Supply Chain Analyst interview?
```