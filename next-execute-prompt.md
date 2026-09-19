# Next Execute Prompt — Fix GPT-Transcribe Realtime Schema and Validate Session Payload

## Objective

Fix the confirmed Realtime transcription configuration bug in current `main` after commit:

```text
c82e8e032b7c9138dd8a5ae62e920a80c4bba401
```

Keep scope deliberately small. Do not redesign the runtime pipeline.

---

## Confirmed issue

Current `RealtimeClient.configureSession()` sends:

```json
"transcription": {
  "model": "gpt-transcribe",
  "language": "en",
  "keywords": [...]
}
```

This is not the current documented schema for `gpt-transcribe`.

OpenAI's current transcription documentation states that `gpt-transcribe` and `gpt-live-transcribe` use the plural:

```json
"languages": ["en"]
```

rather than the legacy singular:

```json
"language": "en"
```

Official references:

- https://developers.openai.com/api/docs/guides/transcription
- https://developers.openai.com/api/docs/guides/realtime-transcription
- https://developers.openai.com/api/docs/models/gpt-transcribe

The current implementation compiled because this is a dynamic JSON dictionary, but compile/unit tests do not prove the server will accept the payload.

---

## Required code change

Change the transcription configuration to:

```json
"transcription": {
  "model": "gpt-transcribe",
  "languages": ["en"],
  "keywords": [...]
}
```

Do not send both `language` and `languages`.

Keep the current compact keyword list unless the official schema rejects one of the literal terms.

Keep:

```text
answer model = gpt-realtime-2.1
reasoning effort = low
output = text only
PCM16 mono 24 kHz
server_vad
silence_duration_ms = 700
prefix_padding_ms = 500
current speaker-specific thresholds
create_response = false
interrupt_response = false
```

Do not change audio capture, VAD tuning, QuestionAssembler, retrieval, Answer Policy, Matrix, overlay, Keychain, signing, or bundle identifiers in this fix.

---

## Add payload regression test

The live session-update payload is currently assembled as an untyped dictionary and had no schema-shape regression test.

Refactor only as much as needed to make the session configuration inspectable in tests, for example a pure/internal helper that returns the session-update dictionary.

Add tests that prove:

1. Realtime URL uses `gpt-realtime-2.1`.
2. `session.reasoning.effort == "low"`.
3. `session.audio.input.transcription.model == "gpt-transcribe"`.
4. transcription contains `languages == ["en"]`.
5. transcription does **not** contain the singular `language` key.
6. transcription contains the configured compact `keywords`.
7. `output_modalities == ["text"]`.
8. existing VAD values remain unchanged.
9. `create_response == false`.

Do not make network calls from unit tests.

---

## Documentation correction

Update README / architecture snippets if they show the singular `language` field for `gpt-transcribe`.

Do not make unrelated documentation edits.

---

## Validation

Run:

- full Swift test suite;
- Debug build;
- Release build.

If a real API key/session is available without changing Keychain or security permissions, also do one live smoke test and confirm:

```text
session.updated
transcription completed
Option+Space answer streamed
no schema error for languages/keywords/reasoning
```

If live testing requires user interaction, do not change Keychain, permissions, or security settings. Report it as pending.

---

## Commit

Commit message:

```text
Fix gpt-transcribe realtime language schema
```

Push to `main`.

---

## Completion report

Report:

1. commit SHA;
2. exact Realtime transcription payload after the fix;
3. new payload tests;
4. total test result;
5. Debug build;
6. Release build;
7. live API result or clearly state not run;
8. protected file status;
9. HEAD/origin-main sync.

Do not make any unrelated changes.
