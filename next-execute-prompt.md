# Next Execute Prompt — Harden Deterministic Interview Intent Routing

## Objective

Harden the local interview QuestionRouter so it generalizes across natural interviewer paraphrases instead of depending on a growing whitelist of exact question openings.

This task is for Gemini 3.8 Flash. Read the current implementation and tests before editing. Do not blindly rewrite the router.

Base state:
- repository: `fredcu/InterviewAssist`
- local repo: `~/Project/InterviewAssist`
- app source: `~/Project/InterviewAssist/StealthApp`
- current main HEAD before this task: `2881285b9bcd8b42f8e87589dcb048b0a73fc7cb`
- known XCTest baseline: 175 test methods total = 170 safe/no-Keychain + 5 AppCoordinatorRegressionTests
- Interview Profile live validation already passed for open-ended tailoring, SAP boundary override, and profile-aware retrieval.
- A real live failure exposed the routing weakness:
  - question: `What would you focus on in your first 90 days in this role?`
  - current route: `factualBackground`
  - desired route: `hypothetical`
  - the final answer happened to remain good only because fallback role context was still supplied.

Primary goal:
- make routing robust to previously unseen wording;
- keep routing fully local, deterministic, synchronous, and very fast;
- preserve the existing one-model answer architecture;
- do not add a classifier LLM call;
- do not turn the regression corpus into a runtime lookup table.

Priority:
factual safety > correct intent permissions > generalization > regression safety > runtime latency > implementation elegance

---

## 1. Core design rule: do NOT build a phrase whitelist

Do NOT solve this by appending dozens of full-sentence strings such as:

```
"what would you focus on"
"what would your priorities be"
"where would you start"
...
```

A few lexical cues are acceptable, but classification must primarily use compositional intent signals.

Think in orthogonal signals such as:

- past-event / verified-example request
- personal-history / experience inquiry
- future-action / prospective reasoning
- role-entry / future-role context
- conditional or imagined scenario premise
- motivation / attraction / fit
- broad self-introduction
- explicit boundary target
- follow-up wording

The exact internal names are your choice, but the implementation must make the logic readable and testable.

The key architecture principle is:

```
Router = local intent hints / retrieval bias / context sizing
Router != ultimate factual truth authority
```

Explicit Matrix boundaries and verified-evidence policy remain authoritative.

---

## 2. Preserve the current public routing contract unless a tiny additive helper is clearly useful

Current downstream code uses:

```swift
QuestionRoute {
    primary: QuestionType
    secondary: Set<QuestionType>
}
```

Preserve this public contract.

You MAY add a small internal/private `QuestionIntentSignals` value type or equivalent helper inside `QuestionRouter.swift` if it materially improves clarity and compositional reasoning.

Do NOT require downstream changes in PromptBuilder, Retriever, Profile code, Realtime, or AppCoordinator for this task.

Do NOT introduce a new network/model/embedding dependency.

---

## 3. Intended routing semantics

Preserve current QuestionType values.

The desired conceptual precedence is:

```
scenario
-> behavioural
-> gapBridge
-> hypothetical / future-role
-> personalExperience
-> openEnded
-> factualBackground
```

However, do not implement precedence as a substitute for good signal detection. A question can still carry secondary intents.

Examples:
- `How would you use your previous experience to add value in this role?`
  - primary: hypothetical
  - secondary should include personalExperience if supported by current API semantics.
- `What experience do you have with SAP?`
  - primary: gapBridge
  - secondary: personalExperience.
- `Tell me about a time you handled conflicting priorities.`
  - primary: behavioural.
- `Suppose two managers gave you conflicting priorities. How would you handle it?`
  - primary: scenario.

---

## 4. Behavioural / verified-past-example detection

Goal: identify requests for a real past event or specific historical example.

Do not depend only on exact starters such as `tell me about a time`.

Use combinations of cues such as:
- example / occasion / situation / time / instance
- past-event wording: did, handled, dealt with, faced, happened, had to, encountered, resolved, managed
- explicit recall prompts: recall, think of, walk me through, talk me through
- historical framing: `when have you...`, `have you ever had to...`

Must correctly recognize paraphrases such as:
- Tell me about a time you had to manage competing priorities.
- Can you think of an example where two stakeholders disagreed?
- Walk me through an occasion when you had to solve an urgent operational issue.
- I'd like to hear about a situation where something went wrong.
- Have you ever had to influence someone without authority?
- What happened when you found a serious systems issue?

Do NOT classify broad non-event questions as behavioural merely because they contain `experience`.

Examples that are NOT behavioural:
- What ERP systems have you used?
- Tell me about your demand planning experience.
- How would you use your experience in this role?
- What is your leadership style?

Behavioural remains more restrictive because a behavioural route can imply a need for a verified historical example.

---

## 5. Scenario detection

Goal: detect an imagined/conditional problem with a concrete premise that asks the candidate to respond.

Generalize beyond the current domain-word list such as supplier/inventory/shortage/delay.

Useful premise cues include combinations such as:
- imagine
- suppose
- let's say / lets say
- given that
- if / what if
- you're given / you are given
- you notice
- you discover
- a situation where
- assume
- hypothetically
- two stakeholders / a manager / a warehouse / finance / customer etc. may appear, but domain nouns must NOT be required.

Pair the premise with an action request such as:
- what would you do
- how would you handle/respond/approach/manage
- what steps would you take
- how would you decide
- where would you start

Examples that should route scenario:
- Suppose a supplier misses a critical delivery. What would you do?
- Two managers give you conflicting priorities. How would you handle that?
- You notice the freight allocation does not reconcile with Finance. What do you do next?
- Imagine the warehouse reports an urgent stock issue just before dispatch. How would you respond?
- If the data in an urgent report is incomplete, how would you manage the situation?

Do not require exact punctuation or a question mark.

---

## 6. Hypothetical / future-role detection

This is the main hardening area.

Goal: detect prospective questions asking what the candidate would do, prioritize, learn, deliver, contribute, achieve, improve, or focus on in the target role.

Do NOT treat the token `would` alone as hypothetical.

Use compositional signals such as:

### Prospective/modal cues
- would
- will
- could
- can
- plan
- intend
- expect

### Role-entry / future-role context
- this role / this position / the role
- if you joined / when you join / once you join
- if selected / if successful
- joining the team
- when you start / starting here / getting started
- with us / here / our team
- your first days/weeks/months
- early stages / initially

### Future action/outcome cues
- focus
- priority / priorities / prioritise / prioritize
- approach
- start / begin
- learn / understand
- assess / review
- improve
- build / establish
- deliver
- contribute / add value
- achieve
- manage
- measure success / success look like
- make an impact

### Future time horizon
Support general patterns, not only hard-coded numbers:
- first N days/weeks/months/year
- first few days/weeks/months
- next N days/weeks/months
- 30/60/90
- 90-day / six-month / first-year style expressions

Use lightweight regex/token logic where useful.

Must route hypothetical:
- What would you focus on in your first 90 days in this role?
- What would your priorities be if you joined us?
- How would you get started in this position?
- What would you want to achieve in the first six months?
- If you were successful, where would you begin?
- How do you see yourself contributing to the team?
- What would success look like after six months?
- What can you bring to this role?
- How would you add value here?
- What areas would you look at first?
- If I handed you this role tomorrow, where do you think you'd make the earliest contribution?
- Imagine you've been here for six months and things are going well. What do you think you would have accomplished?

Important negative:
- `Would you tell me about your ERP experience?`
  must NOT become hypothetical merely because it begins with `would`.
  It is personalExperience.

Important mixed intent:
- `How would you use your ERP experience in this role?`
  should be hypothetical primary with personalExperience secondary.

---

## 7. Personal experience detection

Goal: identify questions asking what the candidate has actually done, used, owned, managed, or been exposed to.

Examples:
- What ERP systems have you used?
- What is your forecasting experience?
- Tell me about your warehouse background.
- How much procurement experience do you have?
- Have you worked with WMS?
- Which reporting tools have you used?
- Would you tell me about your ERP experience?

Do not let generic occurrences of `experience` override a stronger future-role/hypothetical intent.

Example:
- `How would you use your previous experience to improve reporting in this role?`
  -> hypothetical primary, personalExperience secondary.

---

## 8. Gap-bridge / explicit boundary detection

Preserve and harden existing boundary-aware behavior.

Existing targets include SAP, Oracle, Dynamics, S&OP, IBP, production/factory scheduling, tender/RFP/RFT, MAPE/WAPE/forecast bias, WMS configuration/implementation/admin, etc.

Do not broaden factual claims.

Examples:
- What experience do you have with SAP?
  -> gapBridge + personalExperience
- Have you led formal tenders?
  -> gapBridge
- What about S&OP?
  -> gapBridge
- Have you configured a WMS?
  -> gapBridge + personalExperience
- How would you get up to speed with SAP?
  -> boundary-sensitive future question; gapBridge must retain precedence so the no-hands-on-SAP boundary cannot be lost.
- The role uses SAP. How comfortable would you be learning it?
  -> keep the SAP boundary active; do not infer SAP experience.

Do not remove the current explicit boundary protections.

---

## 9. Open-ended motivation / fit / introduction detection

Generalize beyond the current exact strings.

### Broad introduction
Examples:
- Tell me about yourself.
- Walk me through your background.
- Give me a quick overview of your career.
- How would you describe your professional background?
- Can you introduce yourself?

### Motivation / fit
Examples:
- Why are you interested in this role?
- What attracted you to this opportunity?
- What appealed to you about the position?
- Why Komatsu?
- Why do you think this role suits you?
- What makes this opportunity interesting to you?
- How does this role fit with what you're looking for?
- What are you hoping to get from your next role?
- Why should we hire you?

These should remain openEnded unless a stronger boundary/behavioural/scenario/future-role intent clearly dominates.

Do not add company-specific names as permanent runtime rules.

---

## 10. Factual background fallback

`factualBackground` must remain the last fallback when no stronger intent is detected.

Do not try to classify every possible English sentence into a detailed subtype.

The goal is safe useful routing, not perfect linguistic taxonomy.

Unknown wording must still flow through to the single answer model with the complete original question.

---

## 11. Regression corpus: 50–100 cases, TEST ONLY

Create an approximately 70–90 case paraphrase regression corpus in `QuestionRouterTests.swift` (or a tiny adjacent test-only helper if strongly justified).

The corpus is NOT a production knowledge base.

Hard prohibition:
- do not load it at app runtime;
- do not implement nearest-phrase matching;
- do not implement a whitelist;
- do not implement string similarity against test examples;
- do not copy the entire corpus into production code;
- do not use embeddings;
- do not use an LLM;
- do not use disk/network at classification time.

Recommended balance:

- ~12 behavioural / past-event
- ~10 scenario
- ~12 hypothetical / future-role
- ~10 motivation / fit / broad intro
- ~10 personal experience
- ~10 gap-bridge / boundary
- ~10 ambiguous/adversarial contrast cases
- ~6 short/follow-up style cases where current QuestionRouter semantics support them

Exact total does not matter; semantic coverage matters.

Use table-driven cases where practical.

For every case, verify at least:
- expected primary route;
- important expected secondary route when relevant;
- important forbidden primary route for adversarial cases when useful.

Include contrast pairs such as:

```
What ERP systems have you used?
-> personalExperience

How would you use your ERP experience in this role?
-> hypothetical + personalExperience secondary
```

```
Tell me about a time you handled conflicting priorities.
-> behavioural

How would you handle conflicting priorities?
-> hypothetical

Suppose two managers gave you conflicting priorities. How would you handle it?
-> scenario
```

```
What experience do you have with SAP?
-> gapBridge + personalExperience

How would you get up to speed with SAP?
-> gapBridge remains primary because the explicit boundary must survive
```

```
Would you tell me about your ERP experience?
-> personalExperience, NOT hypothetical
```

The corpus should include wording that does NOT literally appear in production signal lists, so the tests measure composition/generalization rather than rote phrase matching.

---

## 12. Runtime latency constraints

This task must add effectively negligible runtime overhead.

Required:
- local only;
- deterministic;
- synchronous;
- no model call;
- no network;
- no embedding;
- no file read;
- no runtime test-corpus lookup;
- compile regex statically/precompute where sensible;
- avoid pathological regex.

Do not add a flaky wall-clock unit-test threshold.

Instead, keep the production operation bounded to lightweight normalization + token/substring/regex checks over one short interviewer question.

The existing live system typically showed local retrieval around 5–13 ms and answer TTFT around 584–714 ms in successful tests. This router hardening should not materially change that.

---

## 13. Scope guard

Expected production change:
- `StealthApp/Sources/Stealth/Interview/QuestionRouter.swift`

Expected test change:
- current `QuestionRouterTests.swift` path in the repo

If the actual paths differ, locate the existing files and use those exact files.

Do NOT modify unless compilation absolutely requires it:
- RealtimeClient.swift
- Config.swift
- AudioCaptureManager.swift
- MicCaptureManager.swift
- OverlayWindow.swift
- QuestionAssembler.swift
- KnowledgeRetriever.swift
- PromptBuilder / answer policy code
- InterviewProfileStore.swift
- InterviewProfilePersistence.swift
- JDProfileAnalyzer.swift
- MatrixPersistence.swift
- MatrixStore.swift
- Resources/Info.plist
- run.sh
- setup-signing.sh
- Stealth.entitlements

Do not redesign Interview Profiles.
Do not change active Profile data.
Do not change Matrix evidence.
Do not change model names.
Do not change transcription settings.
Do not change answer length policy.
Do not change signing or permissions.

If robust implementation truly requires a change outside Router + Router tests, STOP and report why instead of widening scope silently.

---

## 14. Preserve known working behavior

Existing routes that already work must continue to pass, including at minimum:

- `Tell me about yourself.` -> openEnded
- `Why are you interested in this role?` -> openEnded
- `What ERP systems have you used? What about SAP?` -> gapBridge + personalExperience
- `What experience do you have with SAP?` -> gapBridge + personalExperience
- `Tell me about a time you had to manage multiple priorities.` -> behavioural
- genuine scenario questions still route scenario
- generic WMS experience does not become WMS configuration gap
- WMS configuration/implementation/admin questions do trigger the WMS gap
- generic `configuration` or `implementation` without WMS does not trigger WMS gap.

Do not weaken existing boundary target matching.

---

## 15. Tests and build

First inspect the existing test file and retain all current cases.

Run the focused router tests first.

Then run the safe suite:

```bash
cd ~/Project/InterviewAssist/StealthApp
/opt/homebrew/bin/xcodegen generate
rm -rf build-test
xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO -skip-testing:StealthTests/AppCoordinatorRegressionTests test
```

Then run Debug and Release builds with `CODE_SIGNING_ALLOWED=NO`.

Do NOT run `./run.sh`.
Do NOT launch/install `/Applications/Stealth.app`.
Do NOT run live OpenAI tests.
Do NOT change Keychain/TCC.
Do NOT touch the existing stable signing setup.

If the safe suite fails because of an unrelated environment issue, report the exact failure; do not mask it with unrelated changes.

---

## 16. Self-review before commit

Before committing, inspect your diff and explicitly verify:

1. The solution is compositional, not a phrase whitelist.
2. The regression corpus exists only in tests.
3. No second LLM/model call was added.
4. No runtime disk/network/embedding lookup was added.
5. `What would you focus on in your first 90 days in this role?` routes hypothetical.
6. `Would you tell me about your ERP experience?` routes personalExperience, not hypothetical.
7. `How would you use your ERP experience in this role?` routes hypothetical with personalExperience secondary.
8. `Tell me about a time...` remains behavioural.
9. Scenario premise questions remain scenario.
10. SAP/gap questions preserve gapBridge precedence.
11. Existing QuestionRoute API remains compatible.
12. No protected file changed.

If any item fails, fix it before commit.

---

## 17. Commit

Commit message:

```
Harden interview intent routing
```

Push to `main`.

Do not amend or squash unrelated history.

---

## 18. Completion report

Report only after implementation/tests/builds are complete:

1. commit SHA;
2. changed files;
3. concise description of the compositional signal design;
4. final precedence;
5. regression corpus case count, broken down by category;
6. key contrast/adversarial cases covered;
7. focused QuestionRouter test result;
8. full safe-suite result and final XCTest method count;
9. Debug build result;
10. Release build result;
11. AppCoordinatorRegressionTests status (not run in this task unless already run separately; do not claim otherwise);
12. confirmation that no LLM/network/embedding/disk runtime dependency was added;
13. confirmation that the corpus is test-only;
14. protected-file status;
15. HEAD/origin-main sync status;
16. any deviation from this prompt.

Do not make unrelated changes.
