# Stealth — live transcript with Chinese translation (macOS)

A native Swift/SwiftUI menu-bar app. It listens to a call (system audio, optionally your microphone), live-transcribes the English with the OpenAI Realtime API, and shows each line with its Chinese translation, **newest on top**, in a floating overlay that is invisible to screen recording and screen sharing. It also suggests a ready-to-say spoken answer for each question from the other side.

- **Translation:** an instant on-device draft (Apple Translation), replaced about a second later by a `gpt-4.1-mini` translation that handles idioms and meeting jargon better. If the cloud call fails, the draft stays.
- **Suggested replies:** `gpt-4.1` writes the next thing to say (English, with its Chinese meaning) from your profile and the last few lines.
- **Modes:** Standard (system audio, mic on/off) and Phone (mic only, for speakerphone calls).
- **Paste:** paste or type a question and press **Send** (⌘Return) to get the translation and a suggested reply without listening at all — from a cold launch too. It needs no Screen Recording or Microphone permission, and the text is treated as a line from the other side.
- **Hotkey:** ⌥H shows or hides the overlay.
- **Privacy:** no backend; audio and text go straight to OpenAI with your own key, stored in the macOS Keychain. Completed transcript lines and the events generated from them — translation, suggested reply, and their Chinese — are also written to local history files, one JSONL per session in `~/Library/Application Support/InterviewAssist/history/`, including pasted text. Text that is still being transcribed (the dim, in-progress partial) is never recorded. Nothing else is uploaded. This is a personal build — don't distribute it.

## Requirements

macOS 26.4 or later, Xcode with XcodeGen (`brew install xcodegen`), an OpenAI API key, and the English→Chinese language pack (System Settings > General > Language & Region > Translation Languages).

## Run

```bash
cd StealthApp
sudo ./setup-signing.sh   # once: stable signing certificate so permission grants survive rebuilds
./run.sh                  # build, sign, install to /Applications, launch
```

Grant Screen & System Audio Recording and Microphone when prompted, paste your API key in **Settings…**, then **Start Listening**. Or switch the overlay to **Paste**, type what the interviewer asked, and press **Send** (⌘Return) — that works without Start and without either permission. See [`CLAUDE.md`](CLAUDE.md) for details and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the data flow.

## License

MIT — see [`LICENSE`](LICENSE).
