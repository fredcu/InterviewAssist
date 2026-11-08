import SwiftUI

/// Minimal settings: paste the OpenAI API key (→ Keychain).
struct SettingsView: View {
    @ObservedObject var coordinator: AppCoordinator
    @State private var apiKeyField: String = ""
    @State private var savedFlash = false
    @State private var saveError: String?
    @State private var authorizing = false

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("InterviewAssist Settings")
                    .font(.title3.bold())
                Spacer()
                Text(AppInfo.display)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("OpenAI API Key")
                    .font(.subheadline.weight(.semibold))
                SecureField("sk-…", text: $apiKeyField)
                    .textFieldStyle(.roundedBorder)
                Text(coordinator.keychainAvailability.userMessage)
                    .font(.caption)
                    .foregroundStyle(coordinator.hasAPIKey ? .green : .secondary)
                HStack {
                    Button("Save Key") {
                        let trimmed = apiKeyField.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        switch KeychainStore.save(trimmed) {
                        case .success:
                            apiKeyField = ""
                            saveError = nil
                            savedFlash = true
                            // The services cached the key they loaded; the next Paste must load this one.
                            coordinator.invalidatePreparedServices()
                        case .failure(let status):
                            // Preserve the entered key so Fred doesn't have to retype it. A failed
                            // write leaves the old key usable, so the prepared services stay as they are.
                            saveError = "Couldn't save the key (Keychain error \(status)). Try again."
                            savedFlash = false
                        }
                        coordinator.refreshKeyState()
                    }
                    .keyboardShortcut(.defaultAction)

                    if coordinator.hasAPIKey {
                        Button("Clear") {
                            KeychainStore.clear()
                            // `clear()` is best-effort and reports no status; re-preparing only
                            // re-reads the key, so invalidating unconditionally is safe.
                            coordinator.invalidatePreparedServices()
                            coordinator.refreshKeyState()
                        }
                    }
                    if savedFlash {
                        Text("Saved ✓").font(.caption).foregroundStyle(.green)
                    }
                }
                if let saveError {
                    Text(saveError).font(.caption).foregroundStyle(.red)
                }

                if coordinator.keychainAvailability == .interactionRequired
                    || coordinator.keychainAvailability == .accessDenied {
                    Button(authorizing ? "Authorizing…" : "Authorize Existing Key…") {
                        authorizing = true
                        Task {
                            await coordinator.authorizeExistingKeyAsync()
                            authorizing = false
                        }
                    }
                    .disabled(authorizing)
                    .help("Performs one interactive Keychain read to re-authorize the existing key for this build — never displays it.")
                }
            }

            Label("⌥H — show / hide overlay", systemImage: "eye.slash")
                .font(.caption).foregroundStyle(.tertiary)

            Text("InterviewAssist transcribes call audio and translates it to Chinese. It captures system audio via Screen Recording and uses the microphone in Phone mode or when unmuted. Grant the permissions when prompted, then start listening from the menu bar.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(20)
        .frame(width: 380)
    }
}
