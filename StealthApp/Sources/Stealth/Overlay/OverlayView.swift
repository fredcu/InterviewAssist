import SwiftUI

/// The translucent card shown in the stealth overlay. Left: a live transcript, newest line on top,
/// each line followed by its Chinese translation. Right: suggested spoken answers, newest on top.
struct OverlayView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var transcript: TranscriptStore
    @ObservedObject var replies: ReplyStore
    @AppStorage(AppDelegate.showIconKey) private var showMenuBarIcon = true
    @State private var pasted = ""
    @State private var isSendingPaste = false
    @State private var tab = Tab.live

    private enum Tab: String, CaseIterable { case live = "Live", paste = "Paste" }

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.transcript = coordinator.transcript
        self.replies = coordinator.replies
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider().overlay(Color.white.opacity(0.12))
            if tab == .paste {
                pasteBox
            } else {
                GeometryReader { geo in
                    HStack(alignment: .top, spacing: 0) {
                        transcriptList
                            .frame(width: geo.size.width * 0.42)
                        Divider().overlay(Color.white.opacity(0.12))
                        replyPane
                            .padding(.leading, 12)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(14)
        // Fill the whole (resizable) window instead of a fixed size.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        )
        .overlay { ResizeHandles() }
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }

    private var header: some View {
        HStack(spacing: 8) {
            // Tap to start / stop listening.
            Button {
                Task { await coordinator.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: coordinator.isRunning ? "stop.circle.fill" : "play.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(coordinator.isRunning ? Color.red : Color.green)
                    Text(coordinator.statusMessage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .disabled(!coordinator.hasAPIKey)
            .help(coordinator.isRunning ? "Stop listening" : "Start listening")

            // Mute / unmute your mic (stops the "You" side; use when speaker bleed
            // is being double-transcribed, or on speakerphone).
            Button {
                coordinator.toggleMic()
            } label: {
                Image(systemName: coordinator.audioMode == .phone || coordinator.micEnabled ? "mic.fill" : "mic.slash.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(coordinator.audioMode == .phone || coordinator.micEnabled ? Color.blue : Color.gray.opacity(0.6))
            }
            .buttonStyle(.plain)
            .disabled(coordinator.audioMode == .phone)
            .help(coordinator.audioMode == .phone
                  ? "Phone mode requires the microphone"
                  : (coordinator.micEnabled ? "Mute mic (You)" : "Unmute mic (You)"))

            Picker("Mode", selection: Binding(
                get: { coordinator.audioMode },
                set: { coordinator.setAudioMode($0) }
            )) {
                ForEach(InterviewAudioMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 150)
            .disabled(coordinator.isRunning)
            .help("Standard: system audio + optional mic. Phone: mic only, for an iPhone on speakerphone.")

            Picker("Tab", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 110)

            Spacer()
            Button {
                showMenuBarIcon.toggle()
            } label: {
                Image(systemName: "menubar.rectangle")
                    .font(.system(size: 10))
                    .opacity(showMenuBarIcon ? 1 : 0.4)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tertiary)
            .help(showMenuBarIcon ? "Hide menu bar icon (⌥⇧H)" : "Show menu bar icon (⌥⇧H)")
            Button {
                coordinator.clearTranscript()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tertiary)
            .help("Clear transcript and suggestions")
            Text("⌥H hide")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .background { WindowMoveHandle() }
    }

    private func sendPasted() {
        // One submission at a time: a second ⌘Return while the first is still preparing would send
        // the same text twice, so the action is guarded as well as Send being disabled. The editor
        // stays usable, so the next question can be typed while the first one is preparing.
        guard !isSendingPaste else { return }
        let text = pasted
        isSendingPaste = true
        Task {
            // `submitText` refuses blank text and a missing API key. On refusal the box keeps its
            // content, so nothing the user pasted is lost, and the header shows the real key state.
            let accepted = await coordinator.submitText(text)
            isSendingPaste = false
            guard accepted else { return }
            // Clear the box and leave Paste only for the text that was accepted: anything typed
            // while the send was pending is the next question and stays where it is.
            guard pasted == text else { return }
            pasted = ""
            tab = .live // the translation and suggested reply appear there
        }
    }

    /// Paste or type text, then Send (⌘Return): it is handled as a line from the other side.
    private var pasteBox: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextEditor(text: $pasted)
                .font(.system(size: 13))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            Button("Send", action: sendPasted)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(isSendingPaste
                          || pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Newest on top. In-progress speech (dim, English only) sits above the finished lines.
    private var transcriptList: some View {
        let pThem = transcript.partialThem
        let pYou = transcript.partialYou
        let lines = transcript.newestFirst
        let isEmpty = lines.isEmpty && pThem.isEmpty && pYou.isEmpty

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if isEmpty {
                    Text("Waiting for speech…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                if !pThem.isEmpty { partialRow(speaker: .them, text: pThem) }
                if !pYou.isEmpty { partialRow(speaker: .you, text: pYou) }
                ForEach(lines) { line in lineRow(line) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Suggested spoken answers, newest on top. The previous card stays visible while a new one is
    /// being written, so the pane never flickers empty.
    private var replyPane: some View {
        let cards = replies.cards
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("SUGGESTED REPLY")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                if replies.isThinking {
                    ProgressView().controlSize(.mini)
                }
                Spacer()
                // A second answer for the newest line, when the first one missed the point.
                Button {
                    coordinator.regenerateReply()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .disabled(!coordinator.canRegenerateReply)
                .help("Regenerate")
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if cards.isEmpty {
                        Text(coordinator.isRunning ? "Waiting for a question…" : "Start listening to get suggested replies.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                        replyCard(card, isLatest: index == 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func replyCard(_ card: ReplyCard, isLatest: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Q: \(card.question)")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .lineLimit(2)
            Text(card.english)
                .font(.system(size: isLatest ? 14 : 12, weight: isLatest ? .semibold : .regular))
                .foregroundStyle(isLatest ? .primary : .secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            switch card.chineseState {
            case .pending:
                Text("…").font(.system(size: 12)).foregroundStyle(.tertiary)
            case .failed:
                Text("翻译失败").font(.system(size: 11)).foregroundStyle(.red)
            case .final where card.chinese == nil:
                EmptyView() // a Chinese answer has no translation
            case .draft, .final:
                Text(card.chinese ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(isLatest ? .primary : .secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .opacity(isLatest ? 1 : 0.85)
    }

    private func speakerName(_ speaker: Speaker) -> String {
        coordinator.audioMode == .phone && speaker == .you ? "Phone" : speaker.rawValue
    }

    private func partialRow(speaker: Speaker, text: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(speakerName(speaker))
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(speaker == .you ? Color.blue : Color.green)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func lineRow(_ line: TranscriptLine) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Text(speakerName(line.speaker))
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(line.speaker == .you ? Color.blue : Color.green)
                Text(line.clock)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            Text(line.content)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            translationText(line)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func translationText(_ line: TranscriptLine) -> some View {
        switch line.translationState {
        case .pending:
            Text("…").font(.system(size: 13)).foregroundStyle(.tertiary)
        case .failed:
            Text("翻译失败").font(.system(size: 11)).foregroundStyle(.red)
        case .final where line.translation == nil:
            EmptyView() // a Chinese line has no translation
        case .draft, .final:
            Text(line.translation ?? "")
                .font(.system(size: 13, weight: .medium))
                // The draft is a quick rough version; the cloud result replaces it a moment later.
                .foregroundStyle(line.translationState == .draft ? .secondary : .primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
