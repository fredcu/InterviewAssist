# Stealth

Native macOS **live transcript + Chinese translation** overlay for calls. Captures meeting audio (and optionally the mic), live-transcribes it in English, and shows each line with its Chinese meaning, **newest line on top**. Built for a non-native English speaker on calls with Australian/US speakers. Personal build — never distribute it (the OpenAI key lives in the user's Keychain and is called directly).

**Status:** transcript + translation working end to end (verified live, 2026-10-19). English → Simplified Chinese only. Everything else the app used to do (reply suggestions, Interview Pack, Knowledge/Matrix, History) was removed on 2026-10-19; the last version with those is in git history and on branch `backup/pre-transcript-only-wip`.

## Run / build

```bash
cd StealthApp
sudo ./setup-signing.sh   # ONCE only — creates stable signing cert (see Signing below)
./run.sh                  # build + sign + install to /Applications + launch
```

`run.sh` stamps a fresh build number (`YYYYMMDD.HHMM` in `CFBundleVersion`), regenerates the Xcode project, builds **Release**, signs, installs to `/Applications/InterviewAssist.app`, and launches (it kills a running copy first). The build number shows in the menu bar and Settings — use it to confirm the running app reflects your latest code.

- **Menu-bar agent** (`LSUIElement`) — no dock icon. Look for the waveform icon top-right. The Xcode target/scheme is `Stealth`, but `PRODUCT_NAME = InterviewAssist`, so the installed bundle and executable are both named `InterviewAssist`.
- **Needs macOS 26.4+** — the on-device translation draft uses `TranslationSession(installedSource:target:)`. Install the English→Chinese language pack in System Settings > General > Language & Region > Translation Languages.
- **Debug log:** `~/Library/Logs/Stealth/stealth.log` (`DebugLog` writes here). Translation timing lines: `TRANSLATE draft … ms`, `TRANSLATE cloud … ms`.
- **Tests:** `xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test`
- After a rebuild the Keychain key may need one-time re-authorization: Settings > **Authorize Existing Key…** (`scripts/keychain-preflight.sh` prints `KEYCHAIN_INTERACTION_REQUIRED` when it does).

## Architecture

```
System audio (ScreenCaptureKit)  → RealtimeClient(.them) ─┐
Microphone   (AVAudioEngine)      → RealtimeClient(.you)  ─┤→ TranscriptStore → OverlayView (newest first)
                                                           │         ▲
                          each finished line ──→ Translator ─────────┘  draft (on-device) → final (cloud)
```

- `AppCoordinator` (`Stores/`) wires everything; the single source of truth for app state.
- `Translator` (`Translation/`): per finished line, an Apple `TranslationSession` (`.lowLatency`, ~70 ms) shows a grey **draft**; a `gpt-4.1-mini` HTTP call (~0.8–1.1 s, 5 s timeout) **replaces** it. Cloud failure keeps the draft, or shows "翻译失败" if there is none. A late draft never overwrites a final. Both paths are warmed at Start.
- **Modes:** Standard (system audio + optional mic, mute toggle) and Phone (mic only, for iPhone speakerphone interviews).
- Overlay is an `NSPanel` with `sharingType = .none` → **invisible to screen capture/sharing** (so you can't screenshot it either). Floating, all Spaces, draggable, resizable.
- Hotkey: ⌥H shows/hides the overlay (Carbon, no Accessibility permission).

### File map
- `Support/Config.swift` — all tuning knobs (Realtime model, transcription model, VAD, translation model/timeout/prompt).
- `Support/KeychainStore.swift`, `KeychainPreflightCLI.swift` — OpenAI key in macOS Keychain (never on disk) and its non-interactive probe.
- `Support/AppInfo.swift`, `DebugLog.swift` — build info, file logger.
- `Audio/AudioCaptureManager.swift`, `MicCaptureManager.swift` — 24 kHz PCM16 capture.
- `Realtime/RealtimeClient.swift` — one transcription WebSocket session per source.
- `Stores/TranscriptStore.swift` — `[TranscriptLine{speaker,at,content,translation,translationState}]`, partials, `newestFirst`.
- `Stores/AppCoordinator.swift` — pipeline wiring + lifecycle + Keychain state.
- `Translation/Translator.swift` — draft + cloud translation.
- `Overlay/OverlayWindow.swift`, `OverlayView.swift` — the stealth panel and its SwiftUI content.
- `Hotkeys/HotkeyManager.swift` — ⌥H.
- `Settings/SettingsView.swift` — API key entry + Keychain authorize.
- `StealthApp.swift` — `@main`, MenuBarExtra + AppDelegate.

## Locked design decisions

- **Native Swift/SwiftUI**, NOT Electron (ScreenCaptureKit + stealth overlay are hard in web stacks).
- **No backend** — calls OpenAI directly. API key in Keychain.
- **OpenAI Realtime API (GA)** over WebSocket for transcription (`gpt-realtime-2.1` session, `gpt-transcribe`).
- **Two-step translation** (local draft, then cloud) because local-only translation got idioms and jargon wrong in testing: `deck`→甲板, `breaking up`→分手, `ticket`→票. Apple's on-device LLM fixed idioms but flipped who-asks-whom ("what did you do" → "what did I do") and tripped a safety filter, so it is not used. `.highFidelity` Apple strategy may use Apple servers — not used.
- **Two-sided transcript**: mic (You, blue) + system (Them, green), each timestamped (HH:mm). Phone mode labels the mic side "Phone".

## Critical gotchas (hit during bring-up — don't regress these)

1. **Realtime API is GA, not beta.** NO `OpenAI-Beta` header. Session schema is nested: `session.audio.input.{format:{type:"audio/pcm",rate:24000}, transcription, turn_detection}`. The `session.update` payload is asserted in `RealtimeClientSessionPayloadTests` — change it only with a live check.
2. **"Socket is not connected" had two causes:** (a) calling `receive()` before the WS opens → start the receive loop only from `didOpenWithProtocol`; (b) VAD disabled meant the buffer was never committed, so the server closed the idle socket (~30 s). Fix: `server_vad` with `create_response: false`. An `isClosing`-style guard suppresses the expected receive failure on intentional `disconnect()`.
3. **VAD silence = 700 ms** (`Config.vadSilenceMs`). 200 ms fragmented continuous speech and clipped boundary words. Transcription is sentence-chunked, not word-by-word.
4. **VAD `threshold` must be binary-clean** (0.25 / 0.5): `JSONSerialization` prints 0.3 as `0.29999999999999999` and the API rejects it. See `tasks/lessons.md`.
5. **Echo:** speaker output bleeds into the mic and gets labeled "You". The mic-mute toggle is the fix when it happens.
6. **Don't double-commit transcript lines.** On `transcription.completed`, `clearPartial(speaker)` then `commit(line)`.
7. **The first ~0.4 s after Start is dropped** (`sendAudio DROPPED (state=connecting)`) — the socket isn't open yet. Wait for "Listening" before speaking.
8. **The overlay can't be screenshotted** (`sharingType = .none`). To check how it looks, look at the screen yourself; to check behaviour, read `stealth.log`.

## Signing (why permissions used to keep resetting)

macOS ties Screen Recording / Microphone TCC grants to the app's **code signature (cdhash)**. Ad-hoc re-signing changes it every build → grant orphaned. Fixed with a **stable self-signed cert** "Stealth Local Signing" (login keychain) created by `setup-signing.sh`, plus install to a fixed `/Applications` path and **Release** config (single binary). App Sandbox is **OFF** (entitlements: network client, audio input).

## Permissions required (granted once)

- **Screen & System Audio Recording** — ScreenCaptureKit needs it even for audio-only.
- **Microphone** — for the "You" side and Phone mode.

Both prompt the first time you click **Start Listening**. If a grant seems ignored, quit + relaunch.

## Not built (ideas only)

- Local transcription (e.g. WhisperKit / Apple SpeechAnalyzer) to drop the OpenAI key — quality vs `gpt-transcribe` untested.
- Other target languages.
- Saving/exporting transcripts.
