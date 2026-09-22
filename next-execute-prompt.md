# Next Execute Prompt — Interview Pack Phase 3: Pack-First Live Runtime + Safe Miss Fallback

Baseline: latest clean origin/main. Phase 2.2 is accepted.

This phase wires the already-tested Interview Pack subsystem into the real Reply path. The approved lookup order is:

current-parent follow-up
-> Questions
-> Broad Questions
-> PACK_MISS
-> verified fallback / generated reference

Read first:
- docs/INTERVIEW_PACK_DESIGN.md
- docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md
- docs/ARCHITECTURE.md
- AppCoordinator.swift
- PromptBuilder.swift
- SuggestionStore.swift
- OverlayView.swift
- InterviewPack/*
- KnowledgeRetriever.swift
- QuestionRouter.swift
- ReferenceEligibilityEvaluator.swift
- existing AppCoordinator / PromptBuilder / UnverifiedReference isolation tests

Work directly on main. Do not create a branch.

## 1. Preserve the accepted Phase 2.2 contract

Do not change:
- exactly two prepared search layers: Questions then Broad Questions;
- parent-scoped follow-ups only;
- Possible phrasings as the prepared paraphrase index;
- Q/B families only;
- STAR Library supporting evidence only;
- no direct STAR search;
- no global follow-up search;
- PACK_EXACT / PACK_FOLLOWUP / PACK_MISS;
- no combined Q/B ranking;
- a miss is valid and intentional.

Do not loosen Phase 2.2 retrieval thresholds merely to reduce misses.

## 2. Wire InterviewPackStore into AppCoordinator

Add an InterviewPackStore dependency/property to AppCoordinator, injectable for tests, with a production default.

The live Reply path must take one active-pack snapshot per answer request.

If there is no active pack:
- preserve the existing production path exactly.

If there is an active pack:
- create/use InterviewPackRetriever for that pack;
- retrieve using the current InterviewPackRuntimeState;
- branch on PACK_EXACT / PACK_FOLLOWUP / PACK_MISS before normal Matrix story retrieval.

Do not add Active Interview management UI in this phase. Phase 4 owns import/activate/replace UI.

## 3. Transactional pack runtime state

Do not mutate the committed pack family as soon as a request is sent.

Maintain:
- committed InterviewPackRuntimeState;
- pending proposed pack state for the current streaming reply.

Rules:
- successful response.done -> commit proposed pack state;
- realtime error / failed suggestion -> discard pending proposed state;
- active pack ID changes -> reset committed and pending pack state;
- stop/reset session -> clear conversational pack state;
- retry after an error must behave as though the failed answer never advanced the family.

This should mirror the existing transactional consumed-marker / retrieval-context behavior.

Add DEBUG inspection helpers only where tests need them; do not expose internal IDs in spoken text.

## 4. Pack hit must bypass normal Matrix story competition

For PACK_EXACT or PACK_FOLLOWUP:

Do NOT run the normal KnowledgeRetriever personal-story selection / Interview Profile Focus-Support augmentation to decide the answer.

The selected Q/B/follow-up is already the answer source.

Construct a pack-specific prompt context from only:

### Q/B exact hit
- CURRENT INTERVIEWER QUESTION
- selected parent ID/title
- selected prepared Answer
- selected block Primary evidence STAR only if explicitly linked and useful
- pack global Do Not Overclaim boundaries
- narrow applicable VERIFIED global hard boundaries
- optional presentation/tone context that cannot become evidence

### explicit follow-up hit
- CURRENT INTERVIEWER QUESTION
- parent ID/title
- exact prepared follow-up question + answer
- parent prepared Answer only if useful for coherence
- linked Primary evidence STAR only if useful
- boundaries

### contextual follow-up
- CURRENT INTERVIEWER QUESTION
- current parent Answer
- that parent's follow-ups
- linked Primary evidence STAR
- boundaries

Instruction:
- answer the exact current turn;
- natural shortening/reordering is allowed;
- prepared content is primary;
- no new personal facts;
- no changed metrics, systems, actors, ownership or causality;
- no switching to another story/block;
- do not repeat the whole STAR unless the follow-up asks for it.

Do not pass the whole Matrix on a pack hit.

## 5. Narrow global boundary protection on pack hits

Pack Do Not Overclaim applies on every pack hit.

Also preserve relevant VERIFIED Matrix hard boundaries without invoking unrestricted story competition.

Implement the smallest clean boundary-only mechanism:
- reuse/extract existing deterministic boundary-trigger logic where possible;
- return boundary text/IDs only;
- it must never return ordinary evidence as an alternate answer source;
- it must never alter which Q/B block was selected.

Tests must prove:
- Q13/SAP pack hit still receives the no-direct-SAP boundary;
- technical-ownership wording still receives the ownership boundary where applicable;
- a pack hit never gains an unrelated Matrix story.

Do not use Unverified Reference records as boundary or evidence sources.

## 6. Add pack-specific PromptBuilder path

Prefer a typed context rather than pretending pack content is RetrievedKnowledge.

A reasonable shape is a new value such as InterviewPackPromptContext containing:
- packID;
- parentID;
- matchKind;
- parent title;
- prepared answer;
- exact follow-up answer when applicable;
- optional parent follow-ups for contextual continuation;
- optional linked STAR evidence;
- boundaries.

Add a PromptBuilder entry point/overload that returns the existing AnswerRequest so RealtimeClient integration remains simple.

The pack-specific system instruction must preserve the existing spoken-English/tone behavior but explicitly make the prepared pack the primary source.

Pack hit input must not contain:
- Interview Profile Focus/Support items;
- unrelated Matrix evidence;
- unrestricted Matrix example candidates;
- Unverified Reference content.

## 7. PACK_MISS cascade

If active pack retrieval returns PACK_MISS:

1. Continue into the existing QuestionRouter + VERIFIED Matrix retrieval path.
2. Let verified evidence answer when there is a usable real match/candidate.
3. If the question requires personal past experience and there is no usable verified example, generate an AI reference answer rather than leaving Fred with a blank/gap-safe non-answer.
4. Scenario/hypothetical/general questions may use professional reasoning/general knowledge plus boundaries.

This is still one live answer request. Do not first call one model for selection and then another model for the answer.

### Usable verified personal fallback

Use existing retrieval structure rather than inventing a new global search.

For behavioural/personal-history routes:
- a selected verified primary example is usable;
- bounded verified example candidates already returned by the existing retriever are usable if existing PromptBuilder rules can answer from exactly one without blending;
- generic profile fallback/background with no event-level example is not enough to pretend a past event exists.

Do not weaken Matrix truth rules.

## 8. AI REFERENCE — UNVERIFIED live mode

When:
- Questions misses;
- Broad Questions misses;
- the current question asks for past personal experience;
- and no usable verified Matrix example exists;

the LLM may generate a plausible fictional/hypothetical reference story so Fred has something useful to adapt instead of freezing.

This is intentionally different from normal verified answering.

Requirements:
- mark the live suggestion with source metadata equivalent to AI REFERENCE — UNVERIFIED;
- show a compact visible badge/label in the existing suggestion card;
- do NOT put the warning text into the answer body itself;
- Copy continues to copy only the answer text, not the badge;
- output may be ready-to-speak first-person sample wording because the badge makes its status clear to Fred;
- prompt must explicitly say the story is a private sample for adaptation, not verified history;
- avoid unnecessary invented employer names, exact metrics, named systems, authority/ownership or claims that conflict with known boundaries;
- prefer a realistic concise structure over elaborate fiction;
- never insert it automatically into Matrix, STAR Library, Interview Pack, or verified knowledge;
- never treat it as verified evidence on the next turn merely because it was generated;
- do not use existing Unverified Reference records as live retrieval evidence.

For scenario/hypothetical/general PACK_MISS answers:
- generate a direct professional reference answer;
- do not fabricate a past event unless the interviewer explicitly asks for one.

## 9. Suggestion source metadata

Add the minimum source metadata needed for runtime safety, for example:

- preparedPack
- verifiedFallback
- aiReferenceUnverified
- normal / none as needed for compatibility

The exact names are implementation choices.

Requirements:
- source is set before streaming begins;
- new request/reset/error cannot leave a stale AI-reference badge on a later verified/prepared answer;
- Recap and Follow-up hotkey modes retain their current behavior and must not inherit a stale Reply source badge;
- pack/Matrix internal IDs must not be shown to the user.

Do not implement full History provenance in this phase; Phase 5 owns persisted diagnostics/history.

## 10. Interaction with existing Unverified Reference subsystem

Keep the existing ReferenceStore / ReferenceGenerator truth isolation intact.

Critical:
- ReferenceStore content remains outside KnowledgeStore, InterviewPackRetriever and live prompt evidence.
- Do not make saved unverified references searchable by live Reply.
- A live aiReferenceUnverified answer must not automatically promote/save itself into Matrix or Pack.
- Avoid duplicate post-success reference generation for an answer already produced in aiReferenceUnverified mode.
- Existing reference generation behavior for ordinary verified/legacy paths should not regress unless a test proves a necessary change.

## 11. PreviousRetrievalContext isolation

On a pack hit:
- do not reuse previous Matrix retrieval context as evidence;
- clear or suppress stale PreviousRetrievalContext transactionally so a later turn cannot blend old Matrix stories into the prepared pack family.

On PACK_MISS:
- normal Matrix fallback may use existing PreviousRetrievalContext rules only when those rules are appropriate for the current non-pack fallback question.

Pack family state and Matrix PreviousRetrievalContext are separate concepts.

Tests must prove a previous Matrix story cannot leak into a pack hit.

## 12. Required integration tests

Add focused tests for at least:

### No active pack
- existing Reply path remains byte/semantics compatible where practical;
- representative existing AppCoordinator regressions stay green.

### Pack exact
- Q13 ERP/SAP wording -> prepared Q13 answer context;
- Q hit bypasses Matrix story selection/profile augmentation;
- linked STAR support is limited to Primary evidence;
- pack boundaries included.

### Broad fallback
- "Tell me about a challenge you faced." -> Questions misses -> B01;
- uses B01 prepared answer;
- no Matrix story competition.

### Follow-up
- Q08 then "How much did you save?" -> Q08.Fxx;
- B01 then "What did you learn?" -> B01.Fxx;
- generic "Why?" stays current parent;
- family advances only after successful response.done.

### Topic switch
- Q06 current -> "SAP?" -> prepared Q13;
- prepared broad question switches Q family -> B family;
- failed realtime answer does not commit the switch.

### Pack miss
- unprepared question searches Questions then Broad then enters existing fallback;
- miss clears pack family only on successful fallback completion;
- verified Matrix example available -> verified fallback, not AI reference;
- no usable verified personal example -> aiReferenceUnverified;
- scenario/general miss -> professional answer mode, not fictional past story.

### AI reference safety
- visible suggestion source metadata/badge is unverified;
- answer body does not include internal warning boilerplate;
- Copy payload remains answer text only;
- no Matrix/Pack mutation;
- no ReferenceStore live retrieval;
- no second post-success Reference generation for an already-aiReference answer;
- next prepared/verified reply clears the badge.

### Active pack switch
- changing active pack resets Q/B family immediately for the next request;
- no old pack family leaks.

### Boundaries
- no-direct-SAP and technical-ownership guard remain effective on pack hits;
- global boundaries override generated reference content.

## 13. Diagnostics

Add developer diagnostics sufficient to tell:
- active pack ID;
- PACK_EXACT / PACK_FOLLOWUP / PACK_MISS;
- selected Q/B/follow-up ID;
- source class: preparedPack / verifiedFallback / aiReferenceUnverified;
- whether Matrix fallback ran.

Do not expose these internal diagnostics in spoken answer text.

## 14. Scope exclusions

Do NOT:
- build the Active Interview import/management UI yet;
- remove Interview Profile UI/code yet;
- remove legacy Profile tests yet;
- add vector search/embeddings;
- make ReferenceStore searchable for live answers;
- redesign audio/transcription;
- change model/provider/API unless required by existing runtime contract;
- start Phase 4/5/6.

## 15. Documentation

Update docs/ARCHITECTURE.md to describe the live Pack-First path only after implementation is green.

The target design remains docs/INTERVIEW_PACK_DESIGN.md.

If implementation reveals a product contradiction rather than a coding detail, stop and report it instead of silently changing target design.

## 16. Gates

Before editing:

git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD

Expected starting HEAD is the actual latest clean origin/main.

Run focused:
- InterviewPack parser/store/retriever/state tests;
- new pack PromptBuilder tests;
- new AppCoordinator Pack-First tests;
- existing PromptBuilder / AppCoordinator / KnowledgeRetriever / UnverifiedReference isolation regressions.

Then:
- cd StealthApp
- xcodegen generate
- full Debug xcodebuild test with fresh DerivedData/result bundle: exit 0, 0 failures
- Release build with CODE_SIGNING_ALLOWED=NO: exit 0
- git diff --check

Do not stage build stamps, DerivedData, result bundles or local artifacts.

## 17. Commit/push

Work directly on main.
No branch.

Only commit/push after all gates pass.

Suggested commit:
Wire Interview Pack into live answer routing

Stop after Phase 3. Do not start Active Interview UI.

## 18. Final report

Report:
1. starting/final SHA;
2. changed files;
3. AppCoordinator pack-store/state integration;
4. transactional pack-state behavior;
5. exact Questions -> Broad Questions -> PACK_MISS runtime path;
6. pack-specific PromptBuilder contract;
7. Matrix-story bypass proof on pack hit;
8. boundary-only Matrix guard behavior;
9. PACK_MISS verified fallback behavior;
10. AI REFERENCE — UNVERIFIED trigger rule;
11. suggestion source/badge behavior;
12. Unverified Reference isolation result;
13. previous Matrix context isolation result;
14. active-pack switch/reset result;
15. focused test count/result;
16. full Debug total/failures;
17. Release build result;
18. git diff --check;
19. confirmation no branch;
20. confirmation Phase 4 UI was not started.

Stop after the report.
