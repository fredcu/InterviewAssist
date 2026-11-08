# Architecture

The app is a menu-bar agent that turns call audio into a live English transcript with a Chinese translation under each line. See `../CLAUDE.md` for the file map, gotchas, and decisions; this page is the data flow.

## Flow

1. **Capture.** `AudioCaptureManager` (ScreenCaptureKit, system audio) and `MicCaptureManager` (AVAudioEngine) deliver 24 kHz PCM16 chunks.
2. **Transcribe.** Each source feeds its own `RealtimeClient` (WebSocket, `server_vad`, `gpt-transcribe`). Deltas become a dim *partial*; `transcription.completed` clears the partial and commits one line.
3. **Translate.** `AppCoordinator` hands each committed line to `Translator`:
   - on-device draft (`TranslationSession`, `.lowLatency`) → `TranslationState.draft`;
   - cloud result (`gpt-4.1-mini`, 5 s timeout) → `.final`, replacing the draft;
   - cloud failure → keep the draft, or `.failed` if none.
4. **Reply.** Each finished line from the other side (any line in Phone mode) sends the last few lines, the earlier suggested answers and the profile to `ReplySuggester`; a card appears in the right column, and its English is translated the same way.
5. **Show.** `OverlayView` renders `TranscriptStore.newestFirst`: partials on top, then lines newest to oldest, each followed by its translation.

## Paste path

`OverlayView`'s **Paste** tab sends typed or pasted text to `AppCoordinator.submitText`:

1. Blank text is refused before anything else: no line, no history session, no Keychain probe.
2. `refreshKeyStateAsync()` reports the real Keychain state. Without a usable key the text is refused, the box keeps its content, and the header shows the existing key message — no false success.
3. `prepareServices()` loads the key into `Translator`/`ReplySuggester` and warms both translation paths. It is the same preparation Start uses, deduplicated through one in-flight `Task`, and it **never** starts audio capture, requests a permission, clears the transcript, or touches the listening lifecycle. So Paste works from a cold launch and after Stop, and pasting twice does not repeat the warm-up.
4. With no audio session open, a `Paste` history session is opened; when audio is listening the events join that session instead.
5. The rest is the normal path: `commitLine` commits the line as `Them`, translates it, and asks for a reply.

## History

`HistoryLog` writes one JSONL file per session to `~/Library/Application Support/InterviewAssist/history/`: `Standard`/`Phone` for a Start → Stop run, `Paste` for text submitted while nothing is listening. Events carry the line or reply `id`, so a translation (`zh`) and a reply (`reply`, `reply_zh`) always resolve inside the file that holds their `line`.

Each session has a token. Asynchronous results are recorded with the token of the session that produced them, so a translation that arrives after Stop (or after a Paste turned into a Start) is dropped instead of being misfiled into the next session's file. `HistoryLog.record()` without a token only writes into the currently open session and is a no-op outside one — callers rely on that.

## State rules

- `TranscriptStore.setTranslation` ignores results for lines that were cleared or trimmed, never lets a draft replace a final, and never lets a failure erase a draft.
- Stop keeps the transcript on screen; the next Start or the trash button clears it. History files stay on disk.
- Phone mode skips system audio and keeps only the mic session, so a mic error ends the session. In Standard mode a mic error only updates the status line.
- An audio error (`systemAudio.onError`, or the mic in Phone mode) calls `AppCoordinator.abort`, which stops capture and sockets and keeps the transcript.
- Paste always commits a `.them` line, in Standard mode too, so pasted text can never inject a `.you` line.

## Timing (measured 2026-10-19, warm connection)

| Step | Time after the line is committed |
|---|---|
| Apple draft | ~70 ms |
| Cloud translation | ~0.8–1.1 s |
| Cold first request | ~1.9 s (hence the warm-up at Start) |

Transcription itself adds the 700 ms VAD silence wait plus the model's time; that part is unchanged.
