# Stealth — live transcript with Chinese translation (macOS)

A native Swift/SwiftUI menu-bar app. It listens to a call (system audio, optionally your microphone), live-transcribes the English with the OpenAI Realtime API, and shows each line with its Chinese translation, **newest on top**, in a floating overlay that is invisible to screen recording and screen sharing.

- **Translation:** an instant on-device draft (Apple Translation), replaced about a second later by a `gpt-4.1-mini` translation that handles idioms and meeting jargon better. If the cloud call fails, the draft stays.
- **Modes:** Standard (system audio, mic on/off) and Phone (mic only, for speakerphone calls).
- **Hotkey:** ⌥H shows or hides the overlay.
- **Privacy:** no backend and nothing saved to disk; audio and text go straight to OpenAI using your own key, stored in the macOS Keychain. This is a personal build — don't distribute it.

## Requirements

macOS 26.4 or later, Xcode with XcodeGen (`brew install xcodegen`), an OpenAI API key, and the English→Chinese language pack (System Settings > General > Language & Region > Translation Languages).

## Run

```bash
cd StealthApp
sudo ./setup-signing.sh   # once: stable signing certificate so permission grants survive rebuilds
./run.sh                  # build, sign, install to /Applications, launch
```

Grant Screen & System Audio Recording and Microphone when prompted, paste your API key in **Settings…**, then **Start Listening**. See [`CLAUDE.md`](CLAUDE.md) for details and [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the data flow.

## License

MIT — see [`LICENSE`](LICENSE).
