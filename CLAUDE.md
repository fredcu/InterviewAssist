# Stealth

Native macOS **live transcript + Chinese translation + suggested spoken replies** overlay for calls. Captures meeting audio (and optionally the mic), live-transcribes it in English, shows each line with its Chinese meaning (**newest line on top**, left column), and suggests a ready-to-say English answer with its Chinese meaning (right column). Built for a non-native English speaker on calls and job interviews with Australian/US speakers. Personal build — never distribute it (the OpenAI key lives in the user's Keychain and is called directly).

**Status:** transcript + translation verified live (2026-10-19). Suggested replies, profile editor, session history, overlay snapshot added and verified against spoken test questions on 2026-10-20. English → Simplified Chinese only. Chinese lines (2026-11-02) are not translated and get a spoken Mandarin answer (`ReplySuggester.isChinese`). Overlay verified absent from Chrome screen share (entire screen and window) on macOS 27.2, 2026-11-02; menu-bar icons cannot be hidden from capture the same way (the system draws them), so the icon can be hidden instead. Interview Pack and Knowledge/Matrix were removed on 2026-10-19 and are not coming back in that form (the profile is one editable Markdown file now); the old code is on branch `backup/pre-transcript-only-wip`, including the original `Resources/Knowledge/Matrix.md` evidence matrix.

**Paste (2026-11-08):** the overlay's **Paste** tab submits typed text as a line from the other side and gets the normal translation + suggested reply **without Start** — no Screen Recording or Microphone prompt, no audio capture, no change to the listening lifecycle, and it works from a cold launch. Pasted text is written to `history/*.jsonl` like any other line (`Paste` session when nothing is listening). Covered by unit tests (`AppCoordinatorPasteTests`); cold-start Paste (no Start) was checked by hand on the installed build 20261109.1752 on 2026-11-09: a `Paste` session file with `line`/`zh`/`reply`/`reply_zh` for three questions, replies using the profile's leave/salary answers. An older installed build (20261106.1249) predates the key-loading fix and shows `翻译失败` for Paste without Start (key never loaded, `TRANSLATE cloud failed after ~30 ms`): reinstall with `./run.sh`.

## Run / build

```bash
cd StealthApp
sudo ./setup-signing.sh   # ONCE only — creates stable signing cert (see Signing below)
./run.sh                  # build + sign + install to /Applications + launch
```

`run.sh` stamps a fresh build number (`YYYYMMDD.HHMM` in `CFBundleVersion`), regenerates the Xcode project, builds **Release**, signs, installs to `/Applications/InterviewAssist.app`, and launches (it kills a running copy first). The build number shows in the menu bar and Settings — use it to confirm the running app reflects your latest code. It rewrites `Resources/Info.plist`, so a `chore: bump build number` commit follows each feature commit.

- **Menu-bar agent** (`LSUIElement`) — no dock icon. Look for the waveform icon top-right. The Xcode target/scheme is `Stealth`, but `PRODUCT_NAME = InterviewAssist`, so the installed bundle and executable are both named `InterviewAssist`.
- **Needs macOS 26.4+** — the on-device translation draft uses `TranslationSession(installedSource:target:)`. Install the English→Chinese language pack in System Settings > General > Language & Region > Translation Languages.
- **Debug log:** `~/Library/Logs/Stealth/stealth.log` (`DebugLog` writes here; past 5 MB it rotates to `stealth.log.1`, one backup, checked at the first write of a run). Timing lines: `TRANSLATE draft … ms`, `TRANSLATE cloud … ms`, `REPLY … ms reply: <text> | Q: <question>` (also `skip` / `failed`).
- **Tests:** `xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test` (run `xcodegen generate` first when files were added; the `.xcodeproj` is git-ignored).
- With the stable Apple Development signature (see Signing) a rebuild keeps the Keychain authorization: `scripts/keychain-preflight.sh` prints `KEYCHAIN_READY` before and after `run.sh` (verified 2026-11-03). If it prints `KEYCHAIN_INTERACTION_REQUIRED` (signing identity changed, or the key was re-created by another build), use Settings > **Authorize Existing Key…** once; Start is greyed out until then. A relaunch also resets listening, so **Start must be clicked again after every `run.sh`**.

### Testing without a call or Accessibility permission
No tool in this setup can click the menu bar or read the overlay through Accessibility. What works:
- Play questions into the system audio: `say -v Karen "Which ERP systems have you used?"` (the app listens to system audio; mic is off by default). Wait ~6 s between questions.
- Read results from the session file `history/*.jsonl` (below) or the `REPLY` lines in `stealth.log`.
- See the overlay: `kill -USR1 $(pgrep -f "MacOS/InterviewAssist$")` writes a PNG to `~/Library/Application Support/InterviewAssist/snapshots/` (path logged as `SNAPSHOT saved …`); read the PNG. Same as menu **Save Overlay Snapshot**. Materials render as flat dark in it.
- Paste can be driven only from the overlay itself: UI automation cannot click the `sharingType = .none` panel and Accessibility is not granted to the shell, so a human does the Paste checks below and the result is read from `history/*.jsonl`.

**Manual check — cold-start Paste (no Start):** launch the app, do **not** press Start, switch the header to **Paste**, type `Tell me about your UAT experience`, press **Send** (⌘Return). Expect: the tab returns to **Live** with the line as **Them**, a Chinese translation under it, and a suggested reply on the right within ~2 s; status stays `Stopped`/`Idle` (never `Listening`); no Screen Recording or Microphone prompt appears (check System Settings > Privacy & Security — no new request); `history/` gains a `yyyyMMdd-HHmmss.jsonl` whose first event is `{"type":"session","mode":"Paste"}` followed by `line`, `zh`, `reply`/`reply_failed`; sending a second line adds it to the same file.

**Manual check — Paste during an active audio session:** press **Start**, wait for `Listening`, then Send a pasted line. Expect: the pasted line appears as **Them** mixed into the live transcript, the audio session is untouched (it keeps listening), and the paste's `line`/`zh`/`reply` events land in the current audio session file (mode `Standard`/`Phone`), not in a new `Paste` file. Press **Stop**: the file ends with `stop`; a translation still in flight is dropped rather than written after it.

**Manual check — double submit and retained text:** switch to **Paste**, type a question, press **Send** and immediately press ⌘Return twice more while Send is greyed out (the box stays editable). Expect exactly one **Them** line and one `line` event in the current session file. Then, during a pending send, type a different question: the box keeps it after that send completes (the clear only happens when the box still holds exactly the accepted text) and the tab stays on Paste; pressing Send afterwards adds a second line.

**Manual check — replacement key without Start:** Paste once (services now prepared), then **Settings… > Save Key** with a different key and wait for `Saved ✓`, then Paste again without pressing Start. Expect the second line to be translated/answered with the new key (a fresh `TRANSLATE warm-up cloud … ms` in `stealth.log`); an invalid new key shows `翻译失败` / `reply_failed` instead of answers from the old key. A **failed** save (`Couldn't save the key…`) must leave the previous key working. To hit the in-flight case, save the key while a Paste is still preparing (Send greyed out): that send may finish with the old key, but the next Paste must prepare again (another `TRANSLATE warm-up cloud …`).

## Architecture

```
System audio (ScreenCaptureKit)  → RealtimeClient(.them) ─┐
Microphone   (AVAudioEngine)      → RealtimeClient(.you)  ─┤→ TranscriptStore ─→ OverlayView left  (newest first)
                                                           │         ▲
                          each finished line ──→ Translator ─────────┘  draft (on-device) → final (cloud)

Paste tab (text, ⌘Return) ──→ AppCoordinator.submitText ──→ same commitLine path, as "Them"
   no Start, no capture, no permission; prepares Translator + ReplySuggester once (deduped)

each finished Them line (any line in Phone mode)
   + last 8 lines + earlier suggested answers + ProfileStore text
   ──→ ReplySuggester (gpt-4.1) ──→ ReplyStore ─→ OverlayView right (newest first)
          SKIP / failure: no card                    english → Translator → chinese
every step above also appends to HistoryLog (one JSONL per session: Start→Stop, or a Paste run)
```

- `AppCoordinator` (`Stores/`) wires everything; the single source of truth for app state.
- **Paste** (`OverlayView` header switch → `AppCoordinator.submitText`): typed/pasted text is treated as one line from the other side and goes through the normal translate + reply path, so it needs no listening session at all. It refuses blank text before doing anything, and refuses the send when no usable API key is stored (the box keeps its text and the header shows the existing key message instead of a fake success). `prepareServices()` loads the key and warms both translation paths — the same preparation Start uses, deduplicated through one in-flight task, never starting capture or changing the listening lifecycle — so it works from a cold launch and a second Send does not repeat the warm-up. A successful **Save Key** (or **Clear**) in Settings invalidates that cache, so a replacement key is used by the next Paste instead of only at the next Start. Paste history lives in a `Paste` session when no audio session is open.
- `Translator` (`Translation/`): per finished line, an Apple `TranslationSession` (`.lowLatency`, ~70 ms) shows a grey **draft**; a `gpt-4.1-mini` HTTP call (~0.8–1.1 s, 5 s timeout) **replaces** it. Cloud failure keeps the draft, or shows "翻译失败" if there is none. A late draft never overwrites a final. Both paths are warmed at Start and by the first Paste. Reply English goes through the same `Translator`.
- `ReplySuggester` (`Translation/`): one non-streaming chat call per trigger (~0.7–1.5 s). The newest request cancels the previous one; Fred speaking (Standard mode, mic on) cancels a pending one. Lines under 3 words never trigger. The model outputs `SKIP` when nothing needs answering; the previous card stays on screen.
- `OpenAIChat.complete` (`Support/`) is the one chat-completions call used by both Translator and ReplySuggester.
- **Modes:** Standard (system audio + optional mic, mute toggle) and Phone (mic only, for iPhone speakerphone interviews; every line is labelled "Phone" and counts as the other side).
- Overlay is an `NSPanel` with `sharingType = .none` → **invisible to screen capture/sharing**. Floating, all Spaces, 780×460 default, two columns (left 42% transcript, right suggested replies). Moved by the header (centre capsule), resized by strips on all four edges and corners.
- Hotkeys: ⌥H shows/hides the overlay, ⌥⇧H shows/hides the menu-bar icon (Carbon, no Accessibility permission). Opening the app again also brings the icon back.
- Menu: Start/Stop, mic mute, show/hide overlay, **Hide Menu Bar Icon**, **Edit Profile…**, **Show History in Finder**, **Save Overlay Snapshot**, Settings…, Quit.

### File map
- `Support/Config.swift` — all tuning knobs (Realtime model, transcription model, VAD, translation model/timeout/prompt, reply model/prompt/context size/min words/cards kept).
- `Support/KeychainStore.swift`, `KeychainPreflightCLI.swift` — OpenAI key in macOS Keychain (never on disk) and its non-interactive probe.
- `Support/AppInfo.swift`, `DebugLog.swift` — build info, file logger.
- `Support/AppFolder.swift` — `~/Library/Application Support/InterviewAssist/` (`profile.md`, `history/`, `snapshots/`).
- `Support/OpenAIChat.swift` — shared non-streaming chat-completions call.
- `Audio/AudioCaptureManager.swift`, `MicCaptureManager.swift` — 24 kHz PCM16 capture.
- `Realtime/RealtimeClient.swift` — one transcription WebSocket session per source.
- `Stores/TranscriptStore.swift` — `[TranscriptLine{speaker,at,content,translation,translationState}]`, partials, `newestFirst`.
- `Stores/ReplyStore.swift` — `[ReplyCard{lineID,question,english,chinese,chineseState}]` newest first (5 kept), `isThinking`.
- `Stores/ProfileStore.swift` — Fred's profile Markdown in memory, autosaved 0.5 s after typing; starts from a template (Answer preferences + empty sections) when no file exists; flushed at quit.
- `Stores/HistoryLog.swift` — `history/yyyyMMdd-HHmmss.jsonl`, one event per line (`session, line, zh, reply, reply_zh, skip, reply_failed, stop`); file created at the first event. Modes: `Standard`/`Phone` for a Start → Stop run, `Paste` for text sent while nothing is listening. Each session has a token so an async result is written only into the session that produced it.
- `Stores/AppCoordinator.swift` — pipeline wiring + lifecycle + reply triggering + Keychain state + `submitText` (Paste) with its deduplicated `prepareServices()`.
- `Translation/Translator.swift` — draft + cloud translation. `Translation/ReplySuggester.swift` — prompt building + `SKIP` parsing.
- `Overlay/OverlayWindow.swift`, `OverlayView.swift` — the stealth panel and its SwiftUI content (header switch: **Live** transcript + replies, or **Paste** box with ⌘Return Send). `Overlay/WindowHandles.swift` — edge/corner resize handles and the header move handle.
- `Hotkeys/HotkeyManager.swift` — ⌥H, ⌥⇧H.
- `Settings/SettingsView.swift` — API key entry + Keychain authorize. `Settings/ProfileEditorView.swift` — Markdown editor window (`NSTextView` with regex colouring).
- `StealthApp.swift` — `@main`, MenuBarExtra + AppDelegate (profile window, history folder, snapshot + `SIGUSR1`).

## Locked design decisions

- **Native Swift/SwiftUI**, NOT Electron (ScreenCaptureKit + stealth overlay are hard in web stacks).
- **No backend** — calls OpenAI directly. API key in Keychain.
- **OpenAI Realtime API (GA)** over WebSocket for transcription (`gpt-realtime-2.1` session, `gpt-transcribe`).
- **Two-step translation** (local draft, then cloud) because local-only translation got idioms and jargon wrong in testing: `deck`→甲板, `breaking up`→分手, `ticket`→票. Apple's on-device LLM fixed idioms but flipped who-asks-whom ("what did you do" → "what did I do") and tripped a safety filter, so it is not used. `.highFidelity` Apple strategy may use Apple servers — not used.
- **Two-sided transcript**: mic (You, blue) + system (Them, green), each timestamped (HH:mm). Phone mode labels the mic side "Phone".
- **Paste is always one `.them` line** — a design decision, not a shortcut. Pasted text is what the other side asked, so it must never be attributed to "You"; that holds in Standard mode with the mic enabled too, and it means pasted input cannot inject a `.you` line. The blank-text rule stays in `TranscriptStore.commit()`. Only one send runs at a time: `sendPasted()` guards the action and **Send** is disabled while it prepares, while the box stays editable so the next question can be typed (and kept) meanwhile. On acceptance the box clears and returns to Live only if it still holds exactly the accepted text. A further paste needs selecting Paste again — the UI is deliberately not expanded further.
- **History is written to local JSONL** (one file per session under `~/Library/Application Support/InterviewAssist/history/`): the committed line, its translation, and the suggested reply with its Chinese. Pasted text is included. Nothing leaves the machine except the OpenAI requests themselves.
- **Replies use `gpt-4.1`, not `-mini`**: mini invented headcounts ("three or four people") and benefits the profile did not state; 4.1 stayed within the profile at the same ~1 s latency. Non-streaming; add streaming only if `REPLY … ms` gets slow.
- **One profile file, edited in the app** (menu **Edit Profile…**), stored in the app's own data folder, sent as the tail of the system prompt on every reply request (instructions first so OpenAI can cache the prefix). No file picker, no bundled copy: the profile holds personal facts and stays out of git. Keep phone/email out of it — it goes to OpenAI with every request.
- **Reply style rules live in `Config.replyInstructions`**: spoken English, contractions, short; simple questions 1–2 sentences; behavioural and hypothetical questions follow STAR order as one smooth paragraph **with no S/T/A/R labels**; ONE story, never merged; a hypothetical with no matching story says "I'd…" and is not presented as past. Facts only from the profile; a Limit applies only to the role it is written under; no invented results, benefits, headcounts or traits; a weakness must be a real listed Limit. The profile's own "Answer preferences" section can override.

## Critical gotchas (hit during bring-up — don't regress these)

1. **Realtime API is GA, not beta.** NO `OpenAI-Beta` header. Session schema is nested: `session.audio.input.{format:{type:"audio/pcm",rate:24000}, transcription, turn_detection}`. The `session.update` payload is asserted in `RealtimeClientSessionPayloadTests` — change it only with a live check.
2. **"Socket is not connected" had two causes:** (a) calling `receive()` before the WS opens → start the receive loop only from `didOpenWithProtocol`; (b) VAD disabled meant the buffer was never committed, so the server closed the idle socket (~30 s). Fix: `server_vad` with `create_response: false`. An `isClosing`-style guard suppresses the expected receive failure on intentional `disconnect()`.
3. **VAD silence = 700 ms** (`Config.vadSilenceMs`). 200 ms fragmented continuous speech and clipped boundary words. Transcription is sentence-chunked, not word-by-word.
4. **VAD `threshold` must be binary-clean** (0.25 / 0.5): `JSONSerialization` prints 0.3 as `0.29999999999999999` and the API rejects it. See `tasks/lessons.md`. The chat calls use temperature 0 / 0.5 for the same reason.
5. **Echo:** speaker output bleeds into the mic and gets labeled "You". The mic-mute toggle is the fix when it happens. The mic is **off by default**, so the transcript normally has no "You" lines.
6. **Don't double-commit transcript lines.** On `transcription.completed`, `clearPartial(speaker)` then `commit(line)`.
7. **The first ~0.4 s after Start is dropped** (`sendAudio DROPPED (state=connecting)`) — the socket isn't open yet. Wait for "Listening" before speaking.
8. **The overlay can't be screen-captured** (`sharingType = .none`), and Accessibility is not granted to the shell. Use the in-process snapshot (`kill -USR1`, see Testing) to see it; to check behaviour, read `history/*.jsonl` or `stealth.log`.
9. **Reply prompt: answer only the LAST transcript line.** With the mic off, Fred's answers never appear in the transcript, so every earlier Them question looks unanswered and the model re-answered the previous question. The prompt names the last line explicitly, and earlier suggested answers are inserted after their question as `Fred (suggested answer, probably said): …` so follow-ups (result, why, how many) stay on the same story. Don't drop either.
10. **A profile Limit is scoped.** "No formal line management" is under Culligan only; the model once told Fred he had never managed people (he managed 2 at Phonix, 3 at UFIDA). Keep Limits next to the role they belong to and state positive facts too (`People management` line).
11. **`isMovableByWindowBackground` does not work through the SwiftUI content** of the overlay. Moving uses `WindowMoveHandle` (header) and resizing uses `ResizeHandles`; both measure drags from `NSEvent.mouseLocation`, not the view, because the view moves with the window.
12. **`ProfileStore` holds the text in memory and writes at quit.** Editing `profile.md` on disk while the app runs is overwritten at the next save/quit. Edit through the app, or quit first.
13. **`HistoryLog.record()` is not a global auto-session writer.** It writes only into an already-open session and is a no-op outside one (`HistoryLogTests.testNothingIsWrittenOutsideASession` pins that; other callers rely on it). The `Paste` session is opened at the coordinator boundary (`beginPasteSessionIfNeeded`), which is also what keeps blank input from creating a file. `Start` closes the open session first, so a `Paste` run and an audio run never share a file.
14. **Async translation/reply results carry their session token.** `commitLine`/`updateReply` capture `history.session` and record with it, so a result that arrives after Stop (or after Start replaced a Paste session) is dropped instead of being written into the next session's file, where its `id` would resolve to nothing. Keep the token on any new async history write.
15. **Don't prepare services by faking a Start.** `prepareServices()` (Paste and cold Start) is the only warm-up path: it loads the key into `Translator`/`ReplySuggester` and never touches capture, permissions, the transcript, or `isRunning`. Calling `start()` from the Paste path would request Screen Recording/Microphone and switch the app into listening.
16. **A Keychain key change must invalidate the prepared services.** `Translator` and `ReplySuggester` cache the key they loaded, so every path that writes or clears the key must call `AppCoordinator.invalidatePreparedServices()` (Settings does, on a successful Save Key and on Clear). Without it the old key keeps being used until the next Start. A *failed* save must not invalidate: the previous key is still valid. The preparation in flight is tagged with the key generation, so a Paste or Start after the change starts a fresh preparation instead of joining the older one, and a stale preparation that finishes late cannot clear newer work or mark the cache ready.

## Signing (why permissions used to keep resetting)

macOS ties Screen Recording / Microphone TCC grants to the app's **code signature (cdhash)**. Ad-hoc re-signing changes it every build → grant orphaned. Fixed with a stable identity. `run.sh` signs with `Apple Development: Fei Cao (2RN285E6X5)` (team `GAFSTKL3RH`; its designated requirement matches the certificate name and Apple's CA, so it survives rebuilds and certificate renewal, and Keychain partitions follow the Team ID), else the self-signed "Stealth Local Signing" from `setup-signing.sh`; override with `SIGN_IDENTITY`. It stops with an error rather than signing ad-hoc. Changing identity orphans the TCC grants (re-grant Screen Recording once; `tccutil reset ScreenCapture com.stealth.app` clears a stale entry) and needs one Keychain authorization. Install to a fixed `/Applications` path and **Release** config (single binary). App Sandbox is **OFF** (entitlements: network client, audio input).

## Permissions required (granted once)

- **Screen & System Audio Recording** — ScreenCaptureKit needs it even for audio-only.
- **Microphone** — for the "You" side and Phone mode.

Both prompt the first time you click **Start Listening**. If a grant seems ignored, quit + relaunch.

## Not built (ideas only)

- Local transcription (e.g. WhisperKit / Apple SpeechAnalyzer) to drop the OpenAI key — quality vs `gpt-transcribe` untested.
- Other target languages.
- In-app history browser / transcript export (history is JSONL files, opened via **Show History in Finder**).
- Streaming replies, and a hotkey to force or regenerate a reply (replies are fully automatic).
- Profile fields the model cannot supply itself: `Target role` and `Canned answers` (self-introduction, why this role, strengths, weakness, availability/rate) are empty in the template and make the biggest difference to answer quality; without them the answers to those questions are generic.
