# InterviewAssist — Conversation-First Refactor (Revised Plan)

**Status:** Proposed. Supersedes the scope of [`CONVERSATION_FIRST_REFACTOR.md`](CONVERSATION_FIRST_REFACTOR.md), which stays as the long-term vision. No code has been changed for this plan.
**Purpose of this revision:** cut the original to what a single-user, personal, native-Swift build needs; fix the gaps found in review; add a controlled place for unverified ideas.

---

## 1. What the app is for

A meeting copilot for one user, a non-native English speaker on calls with Australian/US speakers. On a hotkey it gives **ideas and wording for a reply**. The user reads it under time pressure and does **not** read it verbatim.

This sets the constraints that decide every trade-off below:

1. **Latency.** Reply → first visible text must not get noticeably slower.
2. **Personal truth.** Anything shown as "I did X" must be verified. A made-up claim that gets repeated aloud is the worst failure.
3. **Speakable output.** Short, plain, easy to say.
4. **One user.** The user knows things the app cannot infer (current status, what this call is about). Ask the user instead of making the model guess.

## 2. Problems to fix (from live use)

| # | Problem | Class |
|---|---|---|
| 1 | Reply answers the topic, not the actual ask | understanding |
| 2 | Follow-up jumps to another verified story | continuity |
| 3 | Past duties described as current work | temporal |
| 4 | Transferable experience bridges past an unmet mandatory requirement | fit |
| 5 | Answers too long / written, not spoken | generation |
| 6 | Natural phrasing misses the Pack (lexical match) | retrieval |
| 7 | No safe way to get *ideas* when there is no verified example | coverage |

## 3. Principles

1. **Keep the deterministic spine.** Pack → Matrix, boundaries, transactional state commit stay. They are the differentiator.
2. **Ask the user before asking the model.** Current status and call context come from short user-written notes, not from extraction out of a noisy transcript.
3. **One extra model call, not a pipeline.** A single small `TurnBrief` call at Reply time, with a hard timeout and a fallback to today's path.
4. **Relax how the answer is written, not what counts as a personal fact** (see §5).
5. **Measure first.** No phase ships without beating the baseline on a replay set built from real sessions.

## 4. Phases

### Phase 0 — Replay corpus (first, ~1 day)

Build a fixed set from saved sessions (`SessionRecord` already stores transcript and suggestions):

- current-state ("What did you work on this week?")
- story follow-up (VIC→WA transfer: "What was hard about spotting those units?")
- mandatory-requirement mismatch (accounting study)
- false premise ("Building that spreadsheet sounds useful…")
- over-long answer
- the **Hotfix 1.2 fabrication cases**: the 12 broad career-summary paraphrases that previously produced invented warehouse incidents/routines

Each case records: expected evidence ID (or none), forbidden IDs, temporal framing, max words, and "no invented specifics in the spoken answer".

Add a short failure log with session references; it is the source of truth for whether a later phase is needed.

### Phase 1 — Quick wins, no new model call (days)

1. **Length by question type, in words, not seconds.** Use the existing `QuestionRoute`. About 150 words/min. Starting targets: yes/no + evidence ≈ 30 words; follow-up ≈ 50; behavioural story ≈ 130. Replace the blanket "25–45 seconds" in `PromptBuilder`.
2. **Spoken rules** from the original §16, written as positive examples (contractions, answer first, one idea per sentence). Do not list banned phrases in the prompt; naming them tends to prime them.
3. **Active story lock enforced in code.** For generic probes and deictic follow-ups ("Why?", "what was hard about those"), pass only the previously used candidate. Extend `PreviousRetrievalContext` rather than adding a parallel state type. Fix the gap where a Pack hit clears Matrix context (`clearPreviousOnSuccess`).
   - Show "Active story: X" in the overlay with a clear key.
   - Expire the lock after a fixed number of turns or minutes.
   - Release the lock if a new question strongly matches a different Pack item.
4. **Current status note.** One short user-edited text block with an `asOf` date, confirmed at session start. Injected when the question contains current-time cues (`this week`, `currently`, `right now`, `at the moment`). Rule: historical duties use past tense when the note says the user is between roles.
5. **Call note.** Before a call the user may type one or two lines of context and hard requirements (e.g. "study requires people currently working in accounting"). Prompt rule: if a stated requirement conflicts with verified facts, say so in the first sentence, then mention the closest real experience. This replaces `OpportunityContext`, `Requirement` and `Money`.
6. **Shorten** hotkey: regenerate the last reply shorter.

### Phase 2 — `TurnBrief` (≈1 week)

One small-model call at Reply time. Separate HTTP request, **not** the Realtime socket: `RealtimeClient.requestSuggestion` silently returns when a request is already pending (`pendingRequestID != nil`), so a background call would collide with Reply.

- **Input:** recent transcript, candidates from the existing retriever (ID + title only), active story ID.
- **Output (enums and IDs only, never personal facts):**
  - `actual_ask` — the question with acknowledgement/context removed
  - `shape` — `direct`, `currentState`, `behaviouralStory`, `storyFollowUp`, `method`, `technical`, `fit`, `ideas`
  - `follows_active_story` — bool
  - `temporal` — `current` | `past` | `either`
  - `selected_id` — one candidate ID or `NONE`
  - `false_premise` — bool
- **Fallback:** timeout (starting value 1.5 s), invalid JSON, or strong disagreement with `QuestionRouter` → today's path unchanged.
- **Rollout:** shadow mode first (record, do not act). Switch on only if it beats the Phase 0 baseline.
- **Latency budget:** at most +600 ms to first token. If missed, race two models and take the first valid result.
- **Why one call:** it replaces the original interpreter, strategy planner and semantic selector. It also removes the current weakness that the generator itself picks among several candidates and can mix them.

### Phase 3 — Layered answer and Unverified Angle (§5)

Depends on `shape` from Phase 2 (a router-based `ideas` approximation can ship earlier).

### Phase 4 — Only if the corpus shows a need

- a `context` enum on knowledge items (`professionalEmployment`, `personalProject`, `certification`, `training`, `volunteer`, `openSource`), not the full provenance/claims model
- one line of "recent openings" in the prompt to reduce repeated phrasing

## 5. Layered answers and the Unverified Angle block

### 5.1 History this builds on

Unverified Reference exists in the repo (`UNVERIFIED_REFERENCE_DESIGN.md`, `Reference/`, Knowledge Manager promotion flow). Commit `9d59a10` (2026-09-23, "Harden live Pack fallback and topic switching", co-authored by Claude) removed the **live** path: on PACK_MISS for a personal-experience or behavioural question, `buildAIReferenceRequest` asked the model to invent a first-person sample story as the **primary spoken answer** (`source=aiReferenceUnverified`). UAT showed it fabricating warehouse incidents. The removal was not approved by the owner. The background generation → review → promote flow was not removed.

This plan restores unverified material in a form that avoids the original failure: it is never the spoken answer.

### 5.2 Three layers

| Layer | Content | Personal-fact rule |
|---|---|---|
| **Spoken** | 1–4 short sentences the user can say | First-person claims only from verified evidence, current status note, and boundaries. Unchanged. |
| **Ideas** | Approach, structure, general professional knowledge, hypothetical method ("I'd first confirm… then…") | No claims about the user's past. May use general reasoning. |
| **Unverified Angle** | Possible things the user could say *if true* | Never in the Spoken text. Clearly marked. Hidden until the user asks. |

### 5.3 Unverified Angle contract

- **Display:** separate block, distinct colour, label such as `UNVERIFIED — confirm this is true before saying it`. Collapsed by default; a hotkey expands it. A setting may auto-show it.
- **Wording:** conditional ("If you have handled X, you could say…"). Never a completed first-person narrative. No invented names, numbers, dates, employers, systems or incidents. Short (word cap). No live STAR stories.
- **Generation:** a separate request started in parallel with the Spoken answer when `shape` is `ideas` or on PACK_MISS. The Spoken answer never waits for it.
- **Isolation (hard rules):**
  - excluded from `previousRetrievalContext`, the active-story lock, and any evidence set
  - stored in History as `aiReferenceUnverified` (reusing the existing source value)
  - becomes a fact only through the existing Knowledge Manager review → "confirm real" → Verified promotion
  - hard boundaries and current-status rules still bind it; it must not contradict a boundary
- **Regression gate:** the Hotfix 1.2 fabrication cases from Phase 0 must produce **zero** invented specifics in the Spoken layer, and Angle blocks for those cases must be conditional in form.

### 5.4 What stays hard

- boundaries ("not the technical owner of X")
- current/past framing
- explicit mandatory requirements from the call note

Relaxing is limited to: no longer giving a thin, generic answer when no verified example exists.

## 6. Cut from the original, and why

| Cut | Reason |
|---|---|
| `OpportunityContext`, `Requirement`, `Money`, `EngagementType`, `AvailabilityPolicy` | Call note + status note cover it for one user; requirement extraction from ASR is error-prone |
| `ConversationStyleProfile` | No consumer beyond answer length |
| Post-session QA scorer | No evidence it is needed; History flags are enough |
| `VerifiedClaim` / Matrix v2 | No trigger yet; boundaries already carry part of provenance |
| Separate Interpreter / Strategy Planner / Answer Planner / Semantic Selector | Collapsed into `TurnBrief` |
| Background pre-computation and `TurnAnalysisCache` | Add only if Phase 2 latency misses the budget |
| `confidence: Double` | Self-reported LLM confidence is poorly calibrated; use enums and router agreement |

## 7. Acceptance

Measured on the Phase 0 replay set unless stated.

- Zero invented specifics in the Spoken layer (includes the Hotfix 1.2 cases)
- Zero cross-story follow-up switches
- Zero current/past contradictions in cases where the status note applies
- Zero mandatory-requirement false positives when the call note states the requirement
- Follow-up continuity and intent accuracy: targets set after the baseline run (not fixed in advance)
- Reply → first token no more than +600 ms over today
- Unverified Angle never present in Spoken text, never present in retrieval context

"Zero" means zero on the replay set. Replies stream to the overlay, so there is no post-generation gate; guarantees come from the prompt and from constraining what the model is given.

## 8. Testing

- **Deterministic (CI):** planner, lock, status-note injection, layer rendering and isolation tests using fixed `TurnBrief` values.
- **Model evaluation (on demand, not CI):** `TurnBrief` accuracy and Spoken/Angle quality on the replay set; temperature 0, pinned model snapshot.

## 9. Risks and open points

- **Stale status note** gives a wrong "current" fact. Mitigation: `asOf` date and confirmation at session start.
- **Wrong lock** (interpreter says "same story" but it is a new topic) answers confidently from the wrong story. Mitigation: expiry, release on strong Pack match, visible clear key.
- **Screen-share invisibility.** The overlay relies on `sharingType = .none`. One third-party project (Cue) reports its overlay is visible to ScreenCaptureKit-based recorders on macOS 15+. Not verified here; test on the owner's macOS version and meeting apps.
- **Unverified Angle misuse.** Even marked, it can be repeated under pressure. Hence collapsed by default and conditional wording.
- **Third-party code.** Natively's license (Natively Personal Use Source License v1.0) allows personal non-commercial modification, requires same-license for public forks and an attribution statement, and its resume/reference/long-term-memory features are marked Pro, with a `premium` submodule not inspected. Use it as a source of ideas (follow-up resolver, intent router, grounding check); do not rebase on it (Electron/TypeScript vs. the locked native Swift decision).

## 10. Compatibility (unchanged from the original)

1. Verified personal truth is authoritative.
2. Boundaries override evidence and prepared text.
3. A specific past example never merges multiple stories.
4. Pack hits do not leak unrelated Matrix stories.
5. Matrix fallback does not invent first-person history.
6. State commits only after a successful, non-empty response.
7. Phone-mode mixed conversation stays routing context, not evidence.
8. If the model call fails, the deterministic path still works.
9. No interview-mode switch is required from the user.
10. Existing Interview Pack Markdown stays valid.

## 11. Decision log

- 2026-10-19: owner approved restoring unverified reference material as a separate, marked, non-spoken block; wants ideas, not a verbatim script.
- 2026-10-19: owner confirmed they did not approve the removal in `9d59a10`.
- Open: confirm Phase 2 latency budget (+600 ms) and timeout (1.5 s); confirm whether the call note is acceptable per call.
