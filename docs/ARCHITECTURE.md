# Stealth — Architecture & Developer Reference

> **Refactor status / document authority:** this file describes the **current implementation baseline**, including the legacy Interview Profile runtime that still exists in code. It is **not** the target design for the next implementation pass. The approved target is [INTERVIEW_PACK_DESIGN.md](INTERVIEW_PACK_DESIGN.md); the executable work order is [../next-execute-prompt.md](../next-execute-prompt.md). Where the legacy Profile-first flow below conflicts with the Interview Pack design, the Interview Pack design wins for new work.

This is the technical companion to the [README](../README.md). It covers the data flow, the module map, key design decisions, and the hard-won gotchas from the first live bring-up. **Read the [gotchas](#critical-gotchas) before changing audio, VAD, or signing** — several settings look wrong but are deliberate.

- [Overview](#overview)
- [Data flow](#data-flow)
- [Module map](#module-map)
- [Realtime session schema](#realtime-session-schema)
- [Suggestion pipeline](#suggestion-pipeline)
- [Build & signing](#build--signing)
- [State & concurrency](#state--concurrency)
- [Critical gotchas](#critical-gotchas)
- [Locked design decisions](#locked-design-decisions)

## Overview

Stealth is a **menu-bar macOS agent** (`LSUIElement` — no dock icon) that captures both sides of a call, transcribes them live via the **OpenAI Realtime API**, and suggests spoken replies on a hotkey. It's native **Swift/SwiftUI**, has **no backend**, and stores the API key in the **macOS Keychain**.

Standard Mode uses two audio sources, each with its own Realtime WebSocket session:

- **System audio** (what the other people say) → `ScreenCaptureKit` → `RealtimeClient(speaker: .them)` — also owns reply suggestions.
- **Microphone** (what you say) → `AVAudioEngine` (+ optional AEC) → `RealtimeClient(speaker: .you)` — transcription only.

Phone Mode leaves the call on the iPhone with speakerphone enabled. It skips `AudioCaptureManager`/ScreenCaptureKit, requires the existing mic path, and treats every `.you` mic line as mixed room conversation. A narrow latest mic chunk is used only as a local routing/retrieval hint, while the bounded mixed conversation is sent to the final model, which identifies the latest interviewer prompt. No diarization, speaker identification, or second model call is used. Matrix evidence and boundaries remain authoritative.

## Data flow

```
┌─────────────────────────┐        24kHz PCM16         ┌───────────────────────────────┐
│ AudioCaptureManager     │ ─── onPCM16(Data) ───────▶ │ RealtimeClient(.them)         │
│ (ScreenCaptureKit)      │                            │  • WebSocket → OpenAI Realtime│
└─────────────────────────┘                            │  • live transcription         │
                                                       └───────────────┬───────────────┘
┌─────────────────────────┐        24kHz PCM16                          │ deltas / completed
│ MicCaptureManager       │ ─── onPCM16(Data) ───────▶ ┌────────────────┴──────────────┐
│ (AVAudioEngine + AEC)   │                            │ RealtimeClient(.you)          │
└─────────────────────────┘                            │  • transcription only         │
                                                       └───────────────┬───────────────┘
                                                                       │
                               ┌───────────────────────────────────────┴───────────────┐
                               ▼                                                       │
                     ┌──────────────────┐                                              │
                     │ TranscriptStore  │ ◀────────────────────────────────────────────┘
                     │ (You/Them lines) │
                     └────────┬─────────┘
                              │ completed lines
                              ▼
                     ┌────────────────────┐
    ⌥Space  ───────▶ │ QuestionAssembler  │ (turn & scenario reconstruction)
                     └────────┬───────────┘
                              ▼
                     ┌────────────────────┐
                     │   QuestionRouter   │ (rule-based intent classification)
                     └────────┬───────────┘
                              ▼
                     ┌────────────────────┐     in-memory     ┌────────────────────────┐
                     │ KnowledgeRetriever │ ◀──────────────── │ KnowledgeStore (RAM)   │
                     └────────┬───────────┘    deterministic  │ (local, else bundled)  │
                              ▲                                └────────────▲───────────┘
                              │ runtimeSnapshot()                          │ reload(from:)
                     ┌────────┴───────────┐                  ┌─────────────┴───────────┐
                     │ InterviewPackStore │                  │ MatrixStore → Compiler  │
    Active Interview │ (active Markdown   │ Knowledge Manager│ → matrix/knowledge.json │
    … (menu) ───────▶│ pack + recent list)│ … (menu) ───────▶│                          │
                     └────────────────────┘                  └──────────────────────────┘
                              │
                              ▼
                     ┌────────────────────┐
                     │   PromptBuilder    │ (grounded compact prompt + boundaries +
                     │                    │  compact Active Interview Role section)
                     └────────┬───────────┘
                              ▼ requestSuggestion(instructions, inputText)
                     ┌────────────────────┐
                     │ RealtimeClient     │
                     └────────┬───────────┘
                              ▼ deltas
                     ┌────────────────────┐
                     │  SuggestionStore   │ ───▶ OverlayView (NSPanel, stealth)
                     └────────────────────┘
```

`AppCoordinator` is the **single source of truth** and the wiring hub — it owns the stores, knowledge engine, interview pipeline, capture managers, and Realtime clients.

## Module map

All source lives under `StealthApp/Sources/Stealth/`.

| Path | Responsibility |
|---|---|
| `StealthApp.swift` | `@main`. `MenuBarExtra` + `AppDelegate` (owns the overlay panel, global hotkeys, settings window). |
| **Knowledge/** | |
| `KnowledgeItem.swift` | Core models: `QuestionType`, `KnowledgeItem`, `KnowledgeDocument`, `RetrievedKnowledge`. |
| `KnowledgeStore.swift` | Loads knowledge into RAM at startup — local Application Support copy first, falling back to the bundled copy — and builds in-memory indexes. Exposes `reload(from:)` for hot reload after Generate JSON. |
| `KnowledgeRetriever.swift` | Deterministic in-memory evidence scoring, boundary force-inclusion, diversity selection. |
| `TextNormalizer.swift` | Pure shared normalization and tokenization helper. |
| `EditableMatrixDocument.swift` | Editable Matrix model (`MatrixRuntimeItem`, `MatrixFact`, `KnowledgePayloadKind`) plus `bootstrap(from:)` — one-time exact-text-merge migration from a bundled `KnowledgeDocument`. |
| `MatrixCompiler.swift` | Deterministic, native Swift compile of `EditableMatrixDocument` → `KnowledgeDocument`. No LLM, no network call, no rewriting. |
| `MatrixPersistence.swift` | Reads/writes `matrix.json` and `knowledge.json` under `~/Library/Application Support/InterviewAssist/Knowledge/`, atomically. Never touches the signed app bundle. |
| `MatrixStore.swift` | `@MainActor` `ObservableObject` backing Knowledge Manager fact and runtime-item metadata drafts. Both save paths compile → prevalidate → atomically persist → hot reload; neither saves the other dirty draft. |
| **KnowledgeManager/** | SwiftUI Knowledge Manager window (`Knowledge Manager…`) with Verified Facts, Runtime Items, and References. Runtime items can be added or edited locally; existing IDs are read-only and deletion is not offered. |
| **Reference/** | Unverified post-success preparation content, its separate `references.json` persistence/store, presentation and verification UI, and the explicit promotion service. Reference data is not an input to normal retrieval or prompt construction. |
| **InterviewProfile/** | |
| `InterviewProfile.swift` | Models: `InterviewProfileDocument`, `InterviewProfile` (name/company/role, stored JD, editable role-context lines, Focus/Support `KnowledgeItem` IDs), and `ActiveInterviewContext` — the compact runtime snapshot that deliberately excludes the full JD. |
| `InterviewProfilePersistence.swift` | Reads/writes `interview-profiles.json` under `~/Library/Application Support/InterviewAssist/Profiles/`, independent of Matrix/Knowledge persistence. Missing/malformed file → safe empty document; never stops app launch. |
| `InterviewProfileStore.swift` | `@MainActor` `ObservableObject`: profiles, active profile, save/activate/delete, and `runtimeSnapshot()` — the one in-memory snapshot taken per answer request. |
| `JDProfileAnalyzer.swift` | Deterministic, local, offline JD analysis: scores `KnowledgeItem` metadata (title/category/topics/aliases only — never evidence/outcomes/boundaries/bridges) against the JD text, and extracts up to 6 role-context lines as exact JD wording, restored to source order. No LLM, no embeddings, no network. |
| **InterviewProfile/ UI** | `InterviewProfileManagerView`, `InterviewProfileEditorView`, `ProfileItemSelectorView` — the `Interview Profiles…` window and its tri-state (None/Focus/Support) Matrix-item selector. |
| **InterviewPack/** | **Live and user-facing (Phase 4).** `ActiveInterviewView` imports, activates, deactivates and deletes persisted packs, shows Q/B/follow-up counts and warnings, and locks active-pack changes while listening. With no active pack the Reply path keeps legacy compatibility. |
| `InterviewPack.swift` | Codable models: `InterviewPack` (`questions` = `## Questions` Qxx, `broadQuestions` = `## Broad Questions` Bxx, supporting `starStories`), persisted `sourceFormat` / import warnings for UI status, `InterviewPackQuestion`, `InterviewPackFollowUp`, `InterviewPackStory`. IDs (`Q01`, `B02`, `Q02.F01`, `STAR 1`) derive from source text only. Missing Phase-4 format metadata stays unknown until persistence checks the saved Markdown. |
| `InterviewPackParser.swift` | Deterministic offline parser for the two-section template (`docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`); no YAML, no LLM. SHA-256 source fingerprint. Errors (no pack): duplicate Q/B/STAR ID, Q/B ID in the wrong section, missing Answer, missing/empty Possible phrasings on a two-section block, the same normalised title/phrasing owned by two blocks anywhere in the pack, follow-up ID not `<parent>.Fnn` or repeated, malformed block heading, no questions, non-UTF-8. Warnings: empty follow-up, malformed metadata, unresolved STAR link, unrecognised content/section. The older FINAL format still parses (Technical Quick Answers become Q blocks after the last Q, without invented phrasings; no broad entries inferred) with one `legacyFormat` warning. |
| `InterviewPackPersistence.swift` | `~/Library/Application Support/InterviewAssist/InterviewPacks/` → `index.json` (active ID) + `<UUID>/source.md` + `<UUID>/pack.json`. Each pack directory is staged then moved/swapped in. Unreadable pack → skipped; bad index → no active pack; never blocks launch. Missing Phase-4 metadata is recovered with the existing parser from fingerprint-checked Markdown, without rewriting files or changing prepared answers. Unreadable packs show a re-import warning without internal IDs. |
| `InterviewPackStore.swift` | `@MainActor` `ObservableObject`: `importMarkdown(url:)`, `replace(packID:with:)` (keeps identity), `activate`/`deactivate`/`delete`, `activePack()`, `recentPacks()` (newest `importedAt`, then ID). |
| `InterviewPackRuntimeState.swift` | Conversational pack state: `activePackID`, `currentFamily` (`.question(Qxx)` / `.broad(Bxx)`; STAR is never a family), `lastMatchedItemID`, `lastMatchKind`. Resets on active-pack change. |
| `InterviewPackRetriever.swift` | Deterministic local lookup (`TextNormalizer` + small stemmer + in-pack IDF; no Matrix, STAR search, network, embeddings or LLM). With a current parent it first resolves that parent's own explicit follow-ups, generic probes and cued probes ("personally", "tell me more", "about that" + the parent's topic); word overlap alone never keeps a new question there. Otherwise the cascade is `Questions` → `Broad Questions` → `PACK_MISS`, each layer with its own score and margin gates and no combined ranking. `shadowedBroadWordings()` lists Broad wordings the Questions layer would capture first. Outcomes `PACK_EXACT` / `PACK_FOLLOWUP` / `PACK_MISS`; thresholds in `InterviewPackRetrievalTuning`. |
| **Interview/** | |
| `QuestionAssembler.swift` | Reconstructs conversational turns and multi-line scenarios across VAD transcript chunks. |
| `QuestionRouter.swift` | Rule-based classifier mapping question intent to `QuestionRoute` with strict precedence. |
| `PromptBuilder.swift` | Centralized prompt construction. `buildRequest` uses only retrieved evidence, boundaries and transferable bridges; `buildPackRequest` uses only an `InterviewPackPromptContext` (prepared answer / follow-up, linked Primary-evidence STAR, pack + VERIFIED boundaries, timing); `buildAIReferenceRequest` uses only the turn, target role and boundaries. |
| **Stores/** | |
| `AppCoordinator.swift` | Pipeline wiring + lifecycle. Reply takes one active-pack snapshot: pack follow-up → Questions → Broad Questions (`InterviewPackRetriever`), and on a hit answers from the pack alone. Active-Pack PACK_MISS runs global VERIFIED Matrix retrieval with `interviewContext: nil`, so a stored legacy Profile cannot inject Focus/Support. With no active Pack, the legacy Profile snapshot remains available. Pack family state commits only on `response.done`. |
| `TranscriptStore.swift` | `[TranscriptLine{speaker, at, content}]` plus per-speaker streaming partials. Updated immutably. |
| `SuggestionStore.swift` | Latest suggested reply + loading / error state + `SuggestionSource` (`none` / `preparedPack` / `matrixFallback` / `aiReferenceUnverified`), set before streaming and cleared by any new request, reset or error. |
| `SessionStore.swift` / `SessionRecord.swift` / `SessionSuggestionRecord.swift` | Local history of past listening sessions: the speaker-labelled transcript, one `SessionInterviewSnapshot` (company/role/source filename only, snapshotted once at session start), and archival `SessionSuggestionRecord`s for successful suggestions (`SessionSuggestionSource`: `preparedPack` / `matrixFallback` / `aiReferenceUnverified` / `legacyOrGeneral` / `recap` / `followUp`). Older transcript-only session files decode safely (`interviewSnapshot` → nil, `suggestions` → `[]`). |
| **Audio/** | |
| `AudioCaptureManager.swift` | System audio via ScreenCaptureKit → 24 kHz PCM16, emitted via `onPCM16`. |
| `MicCaptureManager.swift` | Mic via AVAudioEngine (+ optional AEC / voice processing) → 24 kHz PCM16. |
| **Realtime/** | |
| `RealtimeClient.swift` | WebSocket transport: connect, configure transcription, stream audio, emit transcript and suggestion deltas, measure first-token latency. |
| **Overlay/** | |
| `OverlayWindow.swift` | The stealth `NSPanel` — `sharingType = .none`, floating, all Spaces, draggable, resizable. |
| `OverlayView.swift` | SwiftUI: scrollable transcript + suggestion card + resize handle. |
| **Hotkeys/** | |
| `HotkeyManager.swift` | Global Carbon hotkeys. |
| `HotkeyStore.swift` | Persisted per-mode key combos. |
| **Settings/** | |
| `SettingsView.swift` | API key entry + tone toggle + mic toggle. |
| `HistoryView.swift` | Browse saved sessions. |
| `KeyRecorderView.swift` | Record a custom hotkey combo. |
| **Support/** | |
| `InterviewDiagnostics.swift` | Structured diagnostic logging (KNOWLEDGE loaded, QUESTION assembled/routed, RETRIEVAL, latency). |
| `Config.swift` | All tuning knobs (model, sample rate, VAD, limits, prompts). |
| `KeychainStore.swift` | OpenAI key in the macOS Keychain (never on disk). |
| `AppInfo.swift` | Reads version/build from the bundle (the build number shown in the UI). |
| `DebugLog.swift` | File logger → `~/Library/Logs/Stealth/stealth.log`. |

## Realtime session schema

The OpenAI Realtime API is **GA** — this trips people up. The session config is **nested**, and the model/header names differ from the old preview:

```jsonc
// session.update  (GA schema — note the nesting)
{
  "session": {
    "audio": {
      "input": {
        "format": { "type": "audio/pcm", "rate": 24000 },
        "transcription": { "model": "gpt-transcribe", "keywords": [...] },
        "turn_detection": {
          "type": "server_vad",
          "silence_duration_ms": 700,
          "prefix_padding_ms": 500,
          "threshold": 0.25,          // per-speaker; see Config.vadThreshold
          "create_response": false     // auto-commit (→ transcription) but never auto-reply
        }
      }
    },
    "output_modalities": ["text"],     // GA name — NOT "modalities"
    "reasoning": { "effort": "low" }   // Config.realtimeReasoningEffort
  }
}
```

- Model in the URL: `wss://api.openai.com/v1/realtime?model=gpt-realtime-2.1` — **not** `gpt-4o-realtime-preview`.
- **No** `OpenAI-Beta: realtime=v1` header (that was the beta).
- Text deltas arrive as `response.output_text.delta`.
- Transcription completions arrive as input-audio transcription events; on completion the coordinator `clearPartial(speaker)` then `commit(line, speaker)`.

## Suggestion pipeline

Only `systemRealtime` (`handlesSuggestions: true`) generates suggestions, including in Phone Mode where it carries no system audio.

1. User presses a hotkey (`⌥Space` for Reply; other combos for Recap / Follow-up).
2. Standard Reply assembles new `.them` lines. Phone Reply extracts a narrow latest `.you` mic chunk for local routing/retrieval hints, and bounded new `.you` mic lines as mixed conversation for the answer model, with a separate success-only consumed marker.
3. The client sends a `response.create` with `instructions` from `Config.suggestionInstructions(mode:tone:)` and tracks the response id (`pendingSuggestionResponseID`) so suggestion output isn't confused with background activity.
4. Text deltas stream into `SuggestionStore`; the overlay card renders them live.

Modes (`SuggestionMode`): **reply**, **recap**, **followUp**. Tone (`ReplyTone`): **professional**, **casual**.

Phone requests add a mode-only instruction clarifying that the routing hint is a local relevance hint only, and instructing the model to identify the latest interviewer prompt from the mixed conversation. Matrix evidence and boundaries remain authoritative; the mixed transcript is context only. Automatic Unverified Reference generation is disabled in Phone Mode because the source segment does not provide a clean interviewer question.

## Interview Pack First (live Reply path)

When `InterviewPackStore` has an active pack, each Reply request takes one snapshot of it:

1. `InterviewPackRetriever` resolves the turn against the committed `InterviewPackRuntimeState`: the current Q/B parent's own follow-ups or probes, else `## Questions`, else `## Broad Questions`, else PACK_MISS.
2. **Hit (PACK_EXACT / PACK_FOLLOWUP):** `PromptBuilder.buildPackRequest` gets the prepared answer (or exact prepared follow-up), the block's Primary-evidence STAR only (resolved by exact story ID, never a prefix), the pack's `Do Not Overclaim`, and VERIFIED hard-boundary lines from `KnowledgeRetriever.boundaryGuard(for:)` (dedicated `boundaries.*` items fired by `boundaryTriggers`; never evidence). No Matrix story selection, Interview Profile Focus/Support, previous Matrix context, rolling recent transcript (standard mode) or Unverified Reference is involved. Source `preparedPack`.
3. **Miss:** global VERIFIED Matrix retrieval runs without legacy Interview Profile Focus/Support. If the route asks for personal past experience (behavioural / personalExperience), the turn fires no explicit VERIFIED boundary trigger and is not a gapBridge route, and `InterviewPackMissFallback` finds no usable VERIFIED example, `buildAIReferenceRequest` produces a clearly badged sample story from the turn, target role and boundaries only (`aiReferenceUnverified`). Otherwise the normal verified / professional-reasoning prompt answers (`matrixFallback`).
4. The proposed pack state (and a clear of `previousRetrievalContext` for pack hits and AI references) commits only on `response.done`; errors discard it. Changing the active pack or its source, or stopping the session, resets the family. AI references never trigger post-success Unverified Reference generation and are never saved to the Matrix, pack or reference store.

Diagnostics: `PACK answer pack=… decision=… item=… source=… matrix_fallback=…` in the debug log (never in answer text).

On a successful non-empty completion (never on a partial, failed, cancelled, or empty one), the same runtime source — plus the interviewer question and, for `preparedPack`, the selected Q/B/follow-up item ID — is archived as a `SessionSuggestionRecord` and saved with the session on Stop. Recap and Follow-up hotkey answers are archived the same way, outside pack family state. This is History provenance only: an archived record, including an archived `AI REFERENCE — UNVERIFIED` one, is never read back as evidence by retrieval, the Matrix, or reference generation.

## Interview Profiles — Legacy Current Implementation

> This section documents code that still exists today. It is retained as migration context only. The approved target removes Interview Profiles from the primary user workflow and makes the imported Active Interview Markdown Pack the first live retrieval domain.

The Matrix stays role-neutral (it's Fred's verified truth). An **Interview Profile** is a separate relevance/emphasis layer so the same Matrix supports different interviews without duplication:

```
Matrix              = truth
Interview Profile   = relevance / emphasis
JD                  = role-side source material
Answer Policy       = grounding permissions
Model               = natural spoken formulation
```

- `InterviewProfileStore` owns profiles and the active selection, persisted to `interview-profiles.json`. The editor remains under **Legacy / Advanced**; it no longer labels or drives the primary Active Interview menu workflow.
- Each answer request takes one `ActiveInterviewContext` snapshot, which never contains the full JD.
- `KnowledgeRetriever.retrieve(question:route:interviewContext:)` uses the profile only as a small tie-break boost (+4 Focus / +2 Support) on top of normal candidacy for specific questions — it can never make an irrelevant item cross the relevance threshold — and as a bounded top-up (`profile.core` + up to 3 Focus/Support items) for `openEnded` questions and for `hypothetical`/`scenario` questions with genuinely no lexical match. Explicit boundary triggers always win regardless of the active profile.
- `PromptBuilder` adds a compact `ACTIVE INTERVIEW ROLE` section capped at `PromptBuilder.maxRoleContextChars` (1,200 chars). Company/Role and non-evidentiary Interview Notes are available on every active-profile reply so an interview can carry presentation-only guidance such as STAR timing; the longer extractive `ROLE CONTEXT` remains limited to broad/no-match routes. Profile notes may change presentation, never truth: JD/profile text cannot become Fred's personal experience or override verified boundaries.
- Normal retrieval also preserves ordered per-item structure without changing ranking. A precise behavioural answer exposes one `PRIMARY VERIFIED EXAMPLE`; secondary selected events stay out of that answer, while grouped fallback candidates keep their existing multi-candidate follow-up semantics.
- `Analyse JD Locally` (in `Interview Profiles…`) runs `JDProfileAnalyzer` entirely offline — no OpenAI call — to suggest Focus/Support items and extract draft role-context lines from the JD text.

## Unverified References and verified promotion

The normal Live path remains `KnowledgeStore -> KnowledgeRetriever -> PromptBuilder -> RealtimeClient`. It reads VERIFIED Matrix knowledge and explicit BOUNDARY facts only; it does not read `ReferenceStore` or `references.json`.

After a successful eligible Live reply, `AppCoordinator` may start background Reference generation. The result is unverified preparation material (`Answer` or `STAR`) stored separately in `references.json` and shown through the overlay and Knowledge Manager References UI. Failed, cancelled, incomplete, or transport-failed Live requests do not generate a Reference. Background generation does not block assembly or sending of a later Live request.

An unverified Reference becomes runtime truth only through explicit verification:

1. The user edits the verification draft and confirms it.
2. `ReferencePromotionService` maps only the confirmed draft fields to a deterministic `verified-reference.<reference UUID>` Matrix item and facts.
3. `MatrixStore` compiles and prevalidates the candidate, atomically persists Matrix/runtime knowledge, and activates it in `KnowledgeStore`.
4. The Reference status/linkage is updated as cleanup after verified runtime activation. If that cleanup fails, the verified Matrix truth remains active and the status update can be retried without rebuilding it.

These concepts remain distinct: VERIFIED knowledge is allowed personal truth; BOUNDARY is verified negative/limiting truth; an unverified Reference is preparation material only; a promoted Reference is an ordinary verified Matrix item. Offline validation is recorded in [UNVERIFIED_REFERENCE_VALIDATION.md](UNVERIFIED_REFERENCE_VALIDATION.md); live installed-app, provider traffic, latency, visual, and semantic-quality evidence is recorded in [UNVERIFIED_REFERENCE_LIVE_VALIDATION.md](UNVERIFIED_REFERENCE_LIVE_VALIDATION.md).

## Final Product Refinements (Phase 6C)

Phase 6C closed the remaining product experience refinements:
- **Overlay Action Bar Placement**: Primary action buttons (`Reply`, `Recap`, `Follow-up`) are placed at the top directly under the header, visually isolated from the transcript and streaming reply.
- **Dynamic Space & Window Auto-Expansion**: Idle placeholder clutter was removed. `transcriptStrip` caps to 100px when a reply is active, and `OverlayWindow` dynamically expands height downward up to 680px for long replies, wrapping the text in a `ScrollView` with `.layoutPriority(1)`.
- **Live Unknown-System Knowledge Bridge**: `PromptBuilder` instructs the Realtime model to briefly explain 1–3 high-level business functions using general model knowledge when asked about an unverified or unknown named software/system (e.g. Kinaxis, Coupa, Manhattan WMS), without claiming personal hands-on use. The answer bridges to Fred's closest verified experience and concludes with a realistic learning statement. Fictional or obscure platforms (e.g. `ProcureFlow X7`) are confidence-bounded to prevent capability hallucination.
- Evidence and live closure are recorded in [FINAL_REFINEMENT_VALIDATION.md](FINAL_REFINEMENT_VALIDATION.md).

## Build & signing

- **`run.sh`** stamps a fresh build number (`YYYYMMDD.HHMM` in `CFBundleVersion`), runs `xcodegen generate`, builds **Release**, installs to `/Applications/InterviewAssist.app` (a stable path), signs inside-out, and launches. The build number is visible in the menu bar / overlay footer / settings — use it to confirm the running app is your latest code.
- **`setup-signing.sh`** (run once, with `sudo`) creates a self-signed **"Stealth Local Signing"** identity in the login keychain, trusted for code signing. Why: macOS TCC keys permission grants to the code signature (cdhash). Ad-hoc signing changes the cdhash every build → grants orphaned → endless re-prompts. A stable cert fixes this.
- **Release, not Debug:** Release links the installable product used by `run.sh`. The Xcode target/scheme remains `Stealth`, while `PRODUCT_NAME = InterviewAssist` produces `InterviewAssist.app` with the `InterviewAssist` executable.
- **App Sandbox is OFF** for the MVP (`Resources/Stealth.entitlements`: network client + audio input only). Unsandboxed is the most reliable combo for ScreenCaptureKit system-audio + a raw WebSocket in a personal build. Re-enable the sandbox in Phase 2 for distribution.

The Xcode project (`Stealth.xcodeproj`) is **generated** from `project.yml` and is `.gitignore`d — always regenerate with `xcodegen generate` (or just run `./run.sh`).

## State & concurrency

- `AppCoordinator`, `TranscriptStore`, `SuggestionStore`, and `RealtimeClient` are all `@MainActor` `ObservableObject`s. UI state mutations happen on the main actor.
- Audio capture callbacks (`onPCM16`) fire off the main thread; the coordinator hops back to `@MainActor` before touching a Realtime client.
- Stores follow the repo's **immutability** rule — new arrays/values, no in-place mutation of published state.

## Critical gotchas

These were all hit during the first live bring-up. **Don't regress them.**

1. **Realtime API is GA, not beta.** Model `gpt-realtime-2.1`; no `OpenAI-Beta` header; nested `session.audio.input.*` schema; `output_modalities` (not `modalities`); text deltas as `response.output_text.delta`.
2. **"Socket is not connected" had two causes:** (a) calling `receive()` before the WS opened — start the receive loop only from `didOpenWithProtocol`; (b) with VAD disabled the audio buffer was never committed, so the server closed the idle socket (~30 s). Fix: `server_vad` with `create_response: false` — auto-commits (→ transcription fires) but never auto-replies. On intentional `disconnect()`, an `isClosing` flag suppresses the expected receive failure.
3. **VAD silence = 700 ms** (`Config.vadSilenceMs`). At 200 ms ("snappy") natural sub-second pauses between words triggered mid-sentence commits and **clipped/dropped boundary words**. 700 ms waits for a real sentence pause; `prefix_padding_ms = 500` keeps the lead-in so the first word isn't clipped. Transcription is **sentence-chunked, not word-by-word** — that's `gpt-transcribe` behavior. True live word streaming needs a different model.
4. **VAD threshold floats must be exactly representable.** `JSONSerialization` prints `0.3` as `0.29999999999999999` (17 dp) and the Realtime API rejects >16 dp. Use multiples of `0.25`/`0.5` only. Mic side runs at `0.25` (AEC lowers your post-processed voice level, so a higher threshold never fires `speech_stopped` → "You side doesn't appear"); system side at `0.5` to avoid latching onto background noise.
5. **Echo:** speaker output bleeds into the mic and gets labeled "You". Mitigated by mic AEC (`micEchoCancellation`), but AEC can over-suppress a quiet voice → "You" captures silence and VAD never fires. Trade-off tuned via `micEchoCancellation` + `vadThreshold(.you)`; a mic-disable toggle also exists.
6. **Don't double-commit transcript lines.** On `transcription.completed`: `clearPartial(speaker)` **then** `commit(line)`. Committing the partial too duplicates the line.

## Locked design decisions

- **Native Swift/SwiftUI, not Electron** — ScreenCaptureKit + a screen-share-invisible overlay are hard in web stacks.
- **No backend for the MVP** — the app calls OpenAI directly. A Laravel backend (ephemeral tokens to hide the key) is Phase 2 and is the prerequisite for distribution.
- **OpenAI Realtime API (GA)** over WebSocket. Model `gpt-realtime-2.1`; transcription `gpt-transcribe`.
- **API key in the Keychain**, direct connection. **Personal build — never distribute** (the key would leak).
- **Manual suggestion hotkey** (`⌥Space`), not auto question-detection. `⌥H` toggles the overlay.
- **Standard transcript**: mic (You, blue) + system (Them, green). **Phone transcript**: mic-only mixed room audio labeled Phone. Each line is timestamped `HH:mm`.

---

See also: [README](../README.md) · [`Config.swift`](../StealthApp/Sources/Stealth/Support/Config.swift) · [`CLAUDE.md`](../CLAUDE.md)
