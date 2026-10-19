import SwiftUI

/// The translucent card shown in the stealth overlay: a live transcript, newest line on top,
/// each line followed by its Chinese translation.
struct OverlayView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var transcript: TranscriptStore

    /// Window size captured at the start of a resize drag (cumulative-translation baseline).
    @State private var lastDragSize: CGSize?

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.transcript = coordinator.transcript
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            modeRow
            Divider().overlay(Color.white.opacity(0.12))
            transcriptList
        }
        .padding(14)
        // Fill the whole (resizable) window instead of a fixed size.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) { resizeHandle }
        .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }

    private var modeRow: some View {
        HStack(spacing: 8) {
            Text("Mode")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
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
            .frame(maxWidth: 190)
            .disabled(coordinator.isRunning)
            if coordinator.audioMode == .phone {
                Text("Mic only — iPhone speakerphone")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
    }

    /// Bottom-right drag handle that resizes the window (borderless panels hide
    /// the native grip). Dragging changes the window's frame live.
    private var resizeHandle: some View {
        Image(systemName: "arrow.down.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.tertiary)
            .padding(5)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in resizeWindow(translation: value.translation) }
                    .onEnded { _ in lastDragSize = nil }
            )
            .help("Drag to resize")
    }

    private func resizeWindow(translation: CGSize) {
        guard let window = NSApp.windows.first(where: { $0 is OverlayWindow }) else { return }
        // Capture the size once at drag start; translation is cumulative from there.
        if lastDragSize == nil { lastDragSize = window.frame.size }
        let start = lastDragSize!

        let minS = window.minSize, maxS = window.maxSize
        let newW = min(max(start.width + translation.width, minS.width), maxS.width)
        let newH = min(max(start.height - translation.height, minS.height), maxS.height)

        var frame = window.frame
        // Keep the top-left anchored while the bottom-right corner moves.
        frame.origin.y += frame.size.height - newH
        frame.size = NSSize(width: newW, height: newH)
        window.setFrame(frame, display: true)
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

            Spacer()
            Button {
                transcript.clear()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tertiary)
            .help("Clear transcript")
            Text("⌥H hide")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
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
            Text("…").font(.system(size: 14)).foregroundStyle(.tertiary)
        case .failed:
            Text("翻译失败").font(.system(size: 11)).foregroundStyle(.red)
        case .draft, .final:
            Text(line.translation ?? "")
                .font(.system(size: 14, weight: .medium))
                // The draft is a quick rough version; the cloud result replaces it a moment later.
                .foregroundStyle(line.translationState == .draft ? .secondary : .primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
