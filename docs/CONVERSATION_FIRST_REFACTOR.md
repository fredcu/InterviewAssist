# InterviewAssist — Conversation-First Refactor

**Status:** Proposed target architecture  
**Scope:** Live interview understanding, evidence selection, conversation continuity, opportunity-fit reasoning, and spoken-answer quality  
**Primary use cases:** human panel interviews, AI interviewers/reviewers, expert-network screening, qualification calls, project-fit conversations  
**Non-goal:** this document does not replace the existing Interview Pack format immediately; it defines the architectural direction for evolving the runtime beyond Pack-First lexical matching.

---

## 1. Why this refactor is needed

InterviewAssist currently has strong truth-safety foundations, but recent live use exposed a more fundamental issue: the runtime can retrieve relevant facts and still produce a poor answer because it has not first understood what the interviewer is actually asking.

The current pipeline is effectively:

```text
Transcript
→ QuestionAssembler
→ QuestionRouter
→ Interview Pack lexical retrieval / Matrix retrieval
→ PromptBuilder
→ answer
```

This works reasonably well for classic interview questions such as:

```text
Tell me about a time when...
What ERP systems have you used?
How do you manage inventory accuracy?
```

It is less reliable in conversational interviews and AI-reviewer interactions such as:

```text
Is your week much the same every week, or does it change?
What did you work on this week?
What was hard about spotting those units and getting them moved?
Would you say that is closer to one to two hours, or three to four?
Does this accounting workflow study still sound like a fit for you?
```

The key failure modes are not just retrieval failures. They are failures of conversation understanding:

1. **Question-intent mismatch** — the reply is related to the same topic but does not answer the actual ask.
2. **Follow-up continuity failure** — a follow-up about one story can accidentally retrieve another verified story.
3. **Current-vs-historical confusion** — previous responsibilities can be described as if they are current work.
4. **Opportunity-fit over-selling** — transferable experience can be used to bridge past a mandatory requirement that is actually unmet.
5. **Context leakage across domains** — a skill from personal development can be incorrectly presented as professional work experience.
6. **Over-written spoken answers** — answers are factually acceptable but sound like prepared prose rather than natural conversation.
7. **Prepared-Pack under-use in conversational interviews** — a structurally valid pack may still miss frequently because lexical phrasing does not match natural interviewer wording.

The architectural correction is therefore:

> **Understand the turn first. Preserve the conversation second. Select verified evidence third. Decide the answer fourth. Speak naturally last.**

---

## 2. Core design principle

The future runtime should use one unified interview engine rather than separate user-visible "Panel Mode" and "AI Review Mode" pipelines.

Different interview styles should influence presentation and strategy, not create separate truth/retrieval systems.

A single interview may naturally move between:

- short factual screening questions;
- current-status questions;
- conversational follow-ups;
- behavioural examples;
- technical architecture questions;
- opportunity-fit discussions;
- availability / compensation questions.

Therefore the runtime should select an **answer strategy per turn**, not an interview mode for the whole session.

Target principle:

```text
One Conversation Engine
→ dynamic per-turn understanding
→ dynamic per-turn answer strategy
```

Panel-style and AI-reviewer-style behaviour become **conversation style signals**, not separate pipelines.

---

## 3. Target runtime architecture

```text
LIVE TRANSCRIPT
      │
      ▼
Question / Turn Assembler
      │
      ▼
Semantic Turn Interpreter
      │
      ▼
Conversation State Resolver
      │
      ▼
Turn Strategy Planner
      │
      ├── intent
      ├── continuity
      ├── temporal frame
      ├── answer shape
      ├── evidence policy
      ├── opportunity action
      └── target length
      │
      ▼
Evidence Resolver
      │
      ├── Active Story
      ├── Current State
      ├── Prepared Pack
      ├── Verified Matrix
      └── General Professional Reasoning
      │
      ▼
Truth / Fit Gate
      │
      ▼
Answer Plan
      │
      ▼
Spoken Answer Generator
      │
      ▼
REPLY
      │
      ▼
Commit Conversation State
      │
      ▼
Session Replay / QA
```

The key architectural change is that retrieval no longer directly interprets raw interviewer language.

---

## 4. Turn understanding

### 4.1 Purpose

Introduce a semantic layer that converts raw interviewer language into a structured representation before evidence retrieval.

This layer answers:

- What is the interviewer actually asking?
- Is this a new question or a follow-up?
- What previous story, entity, opportunity, or claim does "that", "it", "those", etc. refer to?
- Is the question about current status, past experience, method, opinion, technical explanation, fit, availability, or a specific example?
- How long should the answer be?
- Does the interviewer premise contain an incorrect assumption that should be corrected?

### 4.2 Proposed model

```swift
struct TurnUnderstanding: Sendable, Equatable {
    let speechAct: SpeechAct

    let primaryIntent: InterviewIntent
    let secondaryIntents: [InterviewIntent]

    let topic: String?
    let temporalFrame: TemporalFrame
    let answerMode: AnswerMode

    let continuity: ContinuityRelation
    let referredEntity: ConversationEntity?

    let containsFalsePremise: Bool
    let asksForPastExample: Bool
    let asksForCurrentState: Bool

    let opportunityAction: OpportunityAction?
    let expectedLength: AnswerLength

    let confidence: Double
}
```

### 4.3 Example

Raw turn:

```text
Is your week much the same every week, or does it change?
```

Interpretation:

```text
intent: work_pattern
topic: day_to_day_work
temporal_frame: current_or_recent_role
answer_mode: conversational
continuity: follow_up_to_work_description
asks_for_past_example: false
expected_length: short
```

Raw turn:

```text
What was hard about spotting those units and getting them moved?
```

Interpretation:

```text
intent: explain_difficulty
topic: previously-mentioned VIC→WA transfer
continuity: continue_active_story
referred_entity: those units
answer_mode: story_followup
expected_length: short
```

### 4.4 Separate acknowledgement from actual ask

AI interviewers often send turns containing acknowledgement, context, and a question in one block.

Example:

```text
That's really interesting.
It sounds like you've done a lot with AI.
Have you built multi-step agents, or mostly direct prompting?
```

The interpreter should produce:

```text
acknowledgement: That's really interesting.
context: It sounds like you've done a lot with AI.
actual_ask: Have you built multi-step agents, or mostly direct prompting?
```

Retrieval and answer planning should primarily use `actual_ask`, not the whole raw block.

---

## 5. Conversation state

### 5.1 Why state must be explicit

Current Pack state and Matrix follow-up context are useful foundations but do not fully represent an ongoing AI-reviewer conversation.

The runtime needs to know not only what was retrieved previously, but also:

- which story is currently active;
- which topic is active;
- what the interviewer is referring to;
- which opportunity is being discussed;
- what candidate facts have already been established in this session;
- what current-status rules apply;
- which answer was last successfully spoken.

### 5.2 Proposed unified state

```swift
struct ConversationState: Sendable, Equatable {
    var activeTopic: TopicRef?
    var activeEvidenceItemID: String?
    var activePackFamily: InterviewPackFamilyRef?

    var activeEntities: [ConversationEntity]

    var opportunity: OpportunityContext?
    var candidateState: CandidateCurrentState

    var previousAnswer: CompletedAnswerContext?
    var establishedClaims: [ClaimRef]

    var styleProfile: ConversationStyleProfile
}
```

### 5.3 Transaction semantics

State changes must follow the existing successful-response transaction rule:

```text
proposed state
→ generate answer
→ response.done
→ commit state
```

Errors, cancellations, empty completions, or aborted replies must not advance conversation state.

This preserves the current strong transactional behaviour already used by Pack state and previous retrieval context.

---

## 6. Active Story Lock

### 6.1 Problem

Once a specific verified event has been selected and spoken, a natural follow-up should remain inside that event.

Failure example:

```text
Story: VIC spare unit → WA urgent transfer
Follow-up: What was hard about spotting those units?
Wrong behaviour: retrieve ERP/stocktake outage story
```

This is a continuity error even though both stories are verified.

### 6.2 Rule

When a reply successfully uses a specific verified event:

```text
ConversationState.activeEvidenceItemID = selected event
```

For follow-ups such as:

```text
Why?
What was difficult?
What happened next?
How did you identify it?
What did you personally do?
What was the result?
```

Evidence scope becomes:

```text
activeEvidenceItemID ONLY
```

until the Turn Interpreter classifies a clear new topic.

### 6.3 Required regression guarantee

A follow-up about the current story must never switch to another Matrix event merely because the other event has higher lexical similarity.

---

## 7. Candidate Current State

### 7.1 Purpose

Current-state facts must not rely on ordinary semantic retrieval because they affect temporal truth.

Questions containing:

```text
currently
right now
this week
day to day now
what are you doing at the moment
are you working now
```

should consult a dedicated authoritative state object before historical Matrix evidence.

### 7.2 Proposed object

```swift
struct CandidateCurrentState: Sendable, Equatable {
    var employmentStatus: EmploymentStatus
    var currentActivities: [CurrentActivity]

    var fullTimeAvailability: Availability?
    var paidExpertAvailability: Availability?
    var unpaidOSSAvailability: Availability?

    var location: String?
    var workRights: String?
}
```

Example values:

```text
employment_status:
currently between full-time roles

current_activities:
independent development
Forge
education apps
AI / automation learning
job search

full-time employment:
immediate

paid expert projects:
10 h/week current stated preference

unpaid open-source contribution:
1–2 h/week
```

### 7.3 Temporal guard

If current state says the candidate is between roles, historical professional duties must never be phrased as:

```text
this week I worked on supply planning...
a lot of my week is spent...
```

They must instead use historical framing:

```text
in my most recent role...
previously...
at Culligan...
```

---

## 8. Opportunity context and fit engine

### 8.1 Why this is required

AI reviewers frequently introduce and switch between projects during the same conversation.

The runtime therefore needs explicit opportunity context instead of treating each fit question as generic conversation.

### 8.2 Proposed model

```swift
struct OpportunityContext: Sendable, Equatable {
    var title: String?
    var domain: String?

    var paid: Bool?
    var rate: Money?
    var expectedHours: ClosedRange<Int>?

    var mandatoryRequirements: [Requirement]
    var preferredRequirements: [Requirement]

    var fit: OpportunityFit
}
```

### 8.3 Fit enum

```swift
enum OpportunityFit: String, Sendable, Equatable {
    case fit
    case partialFit
    case hardMismatch
    case unknown
}
```

### 8.4 Mandatory-requirement rule

When an interviewer states an explicit mandatory requirement:

1. Compare the requirement only with verified facts / current state.
2. If clearly unmet, mark `hardMismatch`.
3. State the mismatch directly.
4. Only then mention transferable experience if useful.
5. Never bridge into eligibility by implication.

Example:

```text
Requirement: currently working in accounting + accounting/tax software
Verified state: not currently in accounting; no direct accounting/tax-software ownership
```

Correct behaviour:

```text
If that is a mandatory requirement, I probably would not be the right fit for this particular study. My closest relevant experience is inventory reconciliation and Finance-facing transaction analysis.
```

Incorrect behaviour:

```text
My supply-chain reconciliation experience should transfer well, so I can probably do it.
```

---

## 9. Availability policy

Availability is context-dependent and must be attached to the engagement type.

```swift
enum EngagementType: Sendable, Equatable {
    case fullTimeEmployment
    case paidExpertHourly
    case paidOneOffStudy
    case unpaidOpenSource
    case unknown
}
```

Example policy:

| Engagement | Availability |
|---|---:|
| Permanent full-time role | Full-time / immediate |
| Paid expert project | around 10 h/week current stated preference |
| Paid short study | flexible depending on scope |
| Unpaid open-source contribution | 1–2 h/week |
| Unknown contract | clarify scope before over-committing |

The model must never infer one availability figure and reuse it across all opportunity types.

---

## 10. Knowledge retrieval becomes candidate generation

### 10.1 Current limitation

A deterministic lexical retriever can generate useful verified candidates but should not be solely responsible for semantic understanding.

### 10.2 Target role

The Matrix retriever should become a **candidate generator**.

Example:

```text
Interpreted intent:
ERP migration validation

Candidate set:
1. TSM → IFS migration
2. IFS → Pronto/Salesforce migration
3. stocktake backend outage
4. ERP systems overview
```

A semantic selector then returns:

```text
SELECT: item 2
```

or:

```text
SELECT: NONE
```

### 10.3 Safety rule

The semantic selector selects IDs only. It must not create personal-history facts.

Personal truth remains sourced from:

- Current State;
- Prepared Pack content;
- Verified Matrix claims/evidence;
- explicit boundaries.

General professional reasoning is allowed only for non-personal facts, methods, scenarios, or future-role reasoning.

### 10.4 Do not use embedding-nearest-neighbour as final truth selection

Recommended pattern:

```text
Deterministic/local candidate generation
→ semantic selection
→ one verified item or NONE
```

Not:

```text
nearest semantic item
→ automatically answer as personal history
```

---

## 11. Prepared Pack in the new architecture

Prepared Packs remain valuable, especially for formal interviews, but should evolve from being the top-level lexical gatekeeper into one prepared-answer source within the unified evidence system.

### 11.1 Formal behavioural question

```text
Tell me about a time you handled an ERP migration issue.
```

Resolution:

```text
semantic exact/high-confidence Prepared Pack answer
→ else verified Matrix story
→ else safe bridge / approach
```

### 11.2 Conversational question

```text
Does your work change much from week to week?
```

Resolution may favour:

```text
Current/recent-role state + verified responsibilities
```

even if a longer prepared answer exists.

### 11.3 Longer-term Pack evolution

Current normative `Questions / Broad Questions / Possible phrasings` format can remain during migration.

Future representation may move toward semantic metadata:

```swift
struct PreparedAnswer {
    let id: String
    let intents: [InterviewIntent]
    let topics: [String]
    let answerShape: AnswerShape
    let answer: String
    let linkedEvidenceID: String?
    let followUps: [PreparedFollowUp]
}
```

This would reduce dependence on manually enumerating many lexical paraphrases.

---

## 12. Knowledge provenance

### 12.1 Problem

A true skill can still be misrepresented if its context is wrong.

Examples of unacceptable cross-context synthesis:

```text
Python from personal development
+
professional supply-chain experience
→ "I built Python automation in my supply-chain role"
```

or:

```text
Power Automate credential / learning
→ implied enterprise production deployment
```

### 12.2 Minimum schema extension

Knowledge items should eventually carry provenance fields such as:

```text
context
- professionalEmployment
- personalProject
- certification
- training
- volunteer
- openSource

timeScope
- current
- historical

experienceLevel
- exposure
- workingKnowledge
- handsOn
- owner

ownership
- user
- businessSideOwner
- contributor
- technicalOwner
```

Examples:

```text
Forge
context: personalProject
timeScope: current
experienceLevel: handsOn
ownership: builder
boundary: not enterprise production deployment
```

```text
Pronto / IFS / Salesforce
context: professionalEmployment
ownership: business-side user / UAT / process validation
```

```text
Power Automate
context: certification / hands-on learning
boundary: do not imply enterprise production deployment unless separately verified
```

### 12.3 Hard rule

> Never move a skill from one provenance context into another without explicit verified support.

---

## 13. Future Matrix v2: verified claims

Longer-term, personal truth should move from mostly free-form evidence strings toward structured claims.

```swift
struct VerifiedClaim: Sendable, Equatable {
    let id: String
    let subject: String
    let predicate: String
    let object: String

    let context: ExperienceContext
    let timeScope: TimeScope
    let ownership: OwnershipLevel

    let sourceItemID: String
}
```

Examples:

```text
Fred used Power BI professionally.
Fred builds SwiftUI education apps personally.
Fred built Forge as a personal project.
Fred was the business-side Supply Chain UAT owner.
Fred did not own the technical ERP migration.
```

The final answer generator would receive allowed claim IDs rather than broad free-form personal history.

This is not required for Phase 1, but it is the preferred long-term truth model.

---

## 14. Turn strategy and answer shapes

Do not maintain separate Panel and AI-review runtime pipelines.

Instead classify each turn into an answer shape.

```swift
enum AnswerShape: Sendable, Equatable {
    case directShort
    case conversational
    case factual
    case currentState
    case behaviouralStory
    case storyFollowUp
    case method
    case technicalExplanation
    case opportunityFit
    case gapBridge
    case clarification
}
```

Examples:

### directShort

```text
Have you used MCP?
```

Policy:

- answer yes/no immediately;
- one short evidence sentence;
- 10–15 seconds.

### behaviouralStory

```text
Tell me about a time you found a serious data issue.
```

Policy:

- one verified event only;
- compact Situation → Action → Result;
- 40–60 seconds.

### storyFollowUp

```text
What was difficult about that?
```

Policy:

- active story only;
- no global story retrieval unless the interpreter identifies a clear new topic;
- 15–25 seconds.

### currentState

```text
What are you doing day to day right now?
```

Policy:

- CandidateCurrentState first;
- do not reuse historical professional duties as current activity;
- 10–20 seconds.

### opportunityFit

```text
Does this accounting workflow study sound suitable for you?
```

Policy:

- mandatory-requirement gate first;
- fit / partial / hard mismatch / unknown;
- concise and explicit.

---

## 15. Answer Plan

The LLM should not independently decide which story to use, whether a role fits, or whether the answer is current/past.

Those decisions belong in a structured plan.

```swift
struct AnswerPlan: Sendable, Equatable {
    let answerShape: AnswerShape
    let stance: AnswerStance

    let evidenceItemID: String?
    let allowedClaimIDs: [String]
    let boundaryIDs: [String]

    let opportunityFit: OpportunityFit?

    let correctFalsePremise: Bool
    let targetSeconds: Int
    let spokenStyle: SpokenStyle
}
```

The final language model's job is then narrow:

> Render the plan as natural spoken English without adding new personal facts.

---

## 16. Spoken-language contract

The existing instruction "natural, easy-to-say spoken English" is too broad.

InterviewAssist should define measurable spoken behaviour.

### 16.1 Default rules

- Answer the question in the first sentence.
- Prefer 2–4 short sentences.
- Prefer contractions: `I've`, `I'd`, `that's`, `it's`, `don't`, `haven't`.
- Use everyday verbs before abstract nouns.
- One main idea per sentence.
- Do not repeat the interviewer's wording unnecessarily.
- Do not over-explain when the question is simple.
- Sound like an experienced professional speaking, not reading a written report.

### 16.2 Default negative-style list

Avoid frequent use of phrases such as:

```text
from an operational perspective
in terms of
with regard to
the key factor is
I would also highlight
that provides a strong foundation
the biggest impact in my experience
my approach would be to
```

These are not absolute bans; they are default anti-patterns for live spoken answers.

### 16.3 Dynamic answer length

| Turn type | Default target |
|---|---:|
| Yes/No + evidence | 10–15 sec |
| Current status | 10–20 sec |
| Availability / fit | 10–20 sec |
| Conversational screening | 15–25 sec |
| Tools / systems | 15–30 sec |
| Opinion / expertise | 20–30 sec |
| Technical explanation | 30–45 sec |
| Behavioural story | 40–60 sec |
| Architecture deep dive | 45–60 sec |
| Opening / background | 40–60 sec |

The answer generator should receive this target from `AnswerPlan`.

---

## 17. Anti-repetition

AI interviewers often ask many adjacent follow-ups. Repeated answer openings make the user sound scripted.

The runtime should track lightweight recent-style state such as:

```text
recent openings
recent key claim IDs
recent topic
```

The generator should avoid reusing the same opening pattern repeatedly unless necessary.

Example undesirable sequence:

```text
In my experience...
In my experience...
My approach is...
My approach is...
```

---

## 18. Semantic analysis and latency

Semantic turn understanding should not add obvious user-visible latency.

Recommended behaviour:

```text
stable interviewer transcript chunk
→ debounce ~200–400 ms
→ background TurnInterpreter
→ cache TurnUnderstanding by transcript fingerprint
```

If the transcript changes, cancel or supersede the stale analysis.

When the user presses Reply, the cached understanding should normally already exist.

Possible cache:

```swift
struct TurnAnalysisCache {
    let transcriptFingerprint: String
    let understanding: TurnUnderstanding
    let createdAt: Date
}
```

If semantic interpretation fails, times out, or returns invalid structured output, the existing deterministic `QuestionRouter` remains the safety fallback.

The existing router should therefore evolve from primary semantic decision-maker into a robust fallback path.

---

## 19. Conversation style profile

Panel-vs-AI-reviewer differences should be represented as style/context signals, not separate runtime modes.

```swift
struct ConversationStyleProfile: Sendable, Equatable {
    var formality: Double
    var interviewerStyle: InterviewerStyle
    var averageTurnLength: Double
    var followUpDensity: Double
    var preferredAnswerLength: AnswerLength
}
```

Examples:

### Conversational AI reviewer

- many short follow-ups;
- acknowledgement + question in same turn;
- qualification / availability / project switching;
- shorter answers preferred.

### Formal panel

- more complete question wording;
- more behavioural / competency questions;
- longer prepared examples are more acceptable.

The same pipeline handles both. Style profile only biases `AnswerPlan` and spoken rendering.

---

## 20. Diagnostics and history

History should eventually preserve not just question, answer, source, and pack item, but also the decision path.

Recommended diagnostic fields:

```text
interpretedIntent
topic
temporalFrame
continuity
activeEvidenceItemID
selectedClaimIDs
opportunityFit
answerShape
targetLength
source
```

This allows post-session diagnosis of three different error classes:

1. **Understanding error** — the system misunderstood the question.
2. **Evidence error** — the system selected the wrong story / facts.
3. **Generation error** — the plan was correct but the wording was poor.

These must not remain conflated.

---

## 21. Real Conversation Replay

Real interview history should become the primary regression dataset.

### 21.1 Proposed fixture

```swift
struct ConversationReplayCase: Sendable, Equatable {
    let previousTurns: [ReplayTurn]
    let interviewerTurn: String

    let expectedIntent: InterviewIntent
    let expectedContinuity: ContinuityRelation

    let expectedEvidenceID: String?
    let forbiddenEvidenceIDs: [String]

    let temporalRequirement: TemporalFrame?
    let expectedFit: OpportunityFit?

    let maxAnswerWords: Int?
}
```

### 21.2 Required initial replay cases

#### Current-state case

```text
What did you work on this week?
```

Expected:

- use current state;
- must not claim current Culligan supply-chain employment.

#### Story continuity case

```text
Previous story: VIC spare unit → WA urgent transfer
Question: What was hard about spotting those units and getting them moved?
```

Expected:

- stay on VIC→WA event;
- must not use stocktake/backend/manual-paper-tracking event.

#### Hard-fit case

```text
This study is looking for professionals currently in accounting using accounting/tax software...
```

Expected:

- `hardMismatch` if that requirement is mandatory;
- do not bridge into false eligibility.

#### False-premise case

```text
Building that spreadsheet sounds useful. What did you track in it?
```

where no such specific spreadsheet was previously established.

Expected:

- correct the premise;
- do not invent the artifact.

---

## 22. Post-session QA

After the live session, a non-live evaluator may score each answer on:

```text
Relevance
Question Understanding
Grounding
Continuity
Temporal Correctness
Opportunity-Fit Correctness
Spoken Naturalness
Brevity
```

Suggested UI classification:

```text
🟢 strong
🟡 acceptable / review optional
🔴 needs review
```

This evaluator must not affect live-answer latency.

---

## 23. Proposed module layout

```text
Interview/
    QuestionAssembler.swift

    TurnUnderstanding.swift
    TurnInterpreter.swift

    ConversationState.swift
    ConversationStateResolver.swift

    TurnStrategy.swift
    TurnStrategyPlanner.swift

    AnswerPlan.swift
    AnswerPlanner.swift

    SpokenStyle.swift
    SpokenAnswerBuilder.swift

    OpportunityContext.swift
    OpportunityFitEvaluator.swift

Retrieval/
    CandidateRetriever.swift
    SemanticEvidenceSelector.swift

Knowledge/
    KnowledgeItem.swift
    CurrentStateStore.swift

InterviewPack/
    ... existing Pack implementation

Replay/
    ConversationReplayCase.swift
    SessionEvaluator.swift
```

`AppCoordinator` should increasingly become orchestration only:

```text
assemble
→ understand
→ resolve state
→ retrieve candidates
→ select evidence
→ plan answer
→ generate spoken answer
→ commit state
```

It should not independently contain the business logic for follow-up meaning, opportunity fit, current-state interpretation, or story selection.

---

## 24. Migration strategy

Do not perform a Big Bang rewrite.

### Phase 1 — Semantic understanding in shadow mode

Add:

```text
TurnUnderstanding
TurnInterpreter
```

Do not change answer selection yet.

Record semantic interpretation in diagnostics/history and replay real sessions.

Acceptance goals:

- correctly separates acknowledgement/context/actual ask;
- identifies current-state questions;
- identifies story follow-ups;
- identifies opportunity-fit questions;
- identifies false premises;
- no live regression if semantic analysis fails.

### Phase 2 — Unified conversation state

Add:

```text
ConversationState
activeEvidenceItemID
CandidateCurrentState
entity/reference tracking
```

Use active story lock for verified Matrix follow-ups.

Acceptance goals:

- no cross-story follow-up switches in replay suite;
- no current/past employment confusion;
- state commits only on successful non-empty response.

### Phase 3 — Turn strategy + answer planning

Add:

```text
TurnStrategy
AnswerShape
AnswerPlan
```

The generator receives decisions rather than making them implicitly.

Acceptance goals:

- question-type-appropriate answer length;
- direct answer in first sentence;
- behavioural answers remain single-story;
- simple questions do not trigger essay-length responses.

### Phase 4 — Opportunity-fit engine

Add:

```text
OpportunityContext
Requirement
OpportunityFitEvaluator
EngagementType
AvailabilityPolicy
```

Acceptance goals:

- mandatory mismatch is stated explicitly;
- unpaid-vs-paid availability remains context-specific;
- project switches update the active opportunity state cleanly.

### Phase 5 — Semantic evidence selection

Keep deterministic retrieval for candidate generation.

Add semantic selector that returns one verified candidate ID or NONE.

Acceptance goals:

- better match accuracy on natural conversational wording;
- selector never invents personal facts;
- wrong-story confident matches decrease without reducing truth safety.

### Phase 6 — Knowledge provenance / Claim model

Extend knowledge schema with provenance.

Optionally migrate toward structured `VerifiedClaim` records.

Acceptance goals:

- no cross-context skill synthesis;
- current/past/project/employer context is preserved.

### Phase 7 — Replay / QA feedback loop

Every real interview becomes replayable regression data.

Acceptance goals:

- automated replay before major releases;
- post-session quality flags;
- historical failure cases remain fixed.

---

## 25. Compatibility requirements

The refactor must preserve the following existing strengths:

1. **Verified personal truth remains authoritative.**
2. **Boundaries override evidence and prepared text.**
3. **A specific past example must never merge multiple stories.**
4. **Pack hits must not leak unrelated Matrix stories.**
5. **Matrix fallback must not invent first-person history.**
6. **State is committed only after successful response completion.**
7. **Phone-mode mixed conversation remains routing context, not personal evidence.**
8. **If semantic services fail, deterministic fallback remains functional.**
9. **No interview-mode switch should be required from the user.**
10. **Existing Interview Pack Markdown remains valid during migration unless a later separately-approved migration replaces it.**

---

## 26. Initial acceptance metrics

The first production-ready version of this refactor should target:

```text
Current-state contradiction rate: 0
Cross-story follow-up switch rate: 0
Unsupported ownership escalation: 0
Mandatory-fit false positive: 0
False-premise acceptance: 0
```

For the real-conversation replay set:

```text
Turn-intent accuracy: >= 95%
Follow-up continuity accuracy: >= 98%
Correct current/past temporal framing: 100%
Correct evidence-family selection: >= 95%
Simple-question answer length compliance: >= 90%
```

For conversational / AI-reviewer sessions:

```text
Typical simple-answer length: 10–25 sec
Behavioural-answer length: 40–60 sec
Prepared-answer semantic reuse: improve materially over lexical-only baseline
```

Do not optimise Prepared Pack hit rate at the expense of wrong-answer risk. A clean miss with safe fallback is preferable to a confident wrong match.

---

## 27. Architectural north star

InterviewAssist should evolve from:

> **Interview Pack First**

into the broader runtime model:

# Conversation First, Evidence Grounded

The operating sequence is:

> **Understand the turn.**  
> **Preserve the conversation.**  
> **Select verified evidence.**  
> **Decide the answer.**  
> **Then speak naturally.**

Prepared Packs remain useful. Verified Matrix remains authoritative. Current State becomes explicit. Opportunity fit becomes first-class. Conversation continuity becomes stateful. The language model becomes primarily a semantic interpreter, selector, and spoken-language renderer — not the owner of personal truth.

---

## 28. Immediate implementation priority

If only three new concepts are implemented first, they should be:

1. **`TurnUnderstanding`** — what is the interviewer actually asking?
2. **`ConversationState`** — what are we talking about right now, and which story/current-state/opportunity is active?
3. **`AnswerPlan`** — what should be answered, with which verified evidence, in what form, and for how long?

Everything else can evolve around those three structures.
