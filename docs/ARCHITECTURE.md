# Architecture

The app is a menu-bar agent that turns call audio into a live English transcript with a Chinese translation under each line. See `../CLAUDE.md` for the file map, gotchas, and decisions; this page is the data flow.

## Flow

1. **Capture.** `AudioCaptureManager` (ScreenCaptureKit, system audio) and `MicCaptureManager` (AVAudioEngine) deliver 24 kHz PCM16 chunks.
2. **Transcribe.** Each source feeds its own `RealtimeClient` (WebSocket, `server_vad`, `gpt-transcribe`). Deltas become a dim *partial*; `transcription.completed` clears the partial and commits one line.
3. **Translate.** `AppCoordinator` hands each committed line to `Translator`:
   - on-device draft (`TranslationSession`, `.lowLatency`) → `TranslationState.draft`;
   - cloud result (`gpt-4.1-mini`, 5 s timeout) → `.final`, replacing the draft;
   - cloud failure → keep the draft, or `.failed` if none.
4. **Show.** `OverlayView` renders `TranscriptStore.newestFirst`: partials on top, then lines newest to oldest, each followed by its translation.

## State rules

- `TranscriptStore.setTranslation` ignores results for lines that were cleared or trimmed, never lets a draft replace a final, and never lets a failure erase a draft.
- Stop keeps the transcript on screen; the next Start or the trash button clears it. Nothing is written to disk.
- Phone mode skips system audio and keeps only the mic session, so a mic error ends the session. In Standard mode a mic error only updates the status line.
- An audio error (`systemAudio.onError`, or the mic in Phone mode) calls `AppCoordinator.abort`, which stops capture and sockets and keeps the transcript.

## Timing (measured 2026-10-19, warm connection)

| Step | Time after the line is committed |
|---|---|
| Apple draft | ~70 ms |
| Cloud translation | ~0.8–1.1 s |
| Cold first request | ~1.9 s (hence the warm-up at Start) |

Transcription itself adds the 700 ms VAD silence wait plus the model's time; that part is unchanged.
