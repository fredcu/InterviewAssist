import SwiftUI
import AppKit

/// The actual process entry point. Gates `--keychain-preflight` here, before any SwiftUI/AppKit
/// machinery spins up, so that mode never creates the overlay, registers hotkeys, or starts
/// audio/Realtime/session state — and so it runs under this exact signed binary's code identity,
/// which is what makes it authoritative Keychain-ACL evidence (see `KeychainPreflightCLI`).
@main
enum AppMain {
    static func main() {
        // Checked first: this is the short-lived, uncontained probe that `--keychain-preflight`
        // spawns and kills on timeout — it must win over the other flags and never itself spawn
        // another child.
        if CommandLine.arguments.contains(KeychainPreflightCLI.childFlag) {
            KeychainPreflightCLI.runChildAndExit()
        }
        if CommandLine.arguments.contains(KeychainPreflightCLI.flag) {
            KeychainPreflightCLI.runAndExit()
        }
        if CommandLine.arguments.contains(KeychainPreflightCLI.authorizeFlag) {
            KeychainPreflightCLI.runAuthorizeAndExit()
        }
        StealthApp.main()
    }
}

struct StealthApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Menu-bar only — no dock icon (LSUIElement in Info.plist).
        MenuBarExtra("InterviewAssist", systemImage: appDelegate.coordinator.isRunning ? "waveform" : "waveform.slash") {
            MenuContent(coordinator: appDelegate.coordinator,
                        openSettings: appDelegate.openSettings,
                        openHistory: appDelegate.openHistory,
                        openKnowledgeManager: appDelegate.openKnowledgeManager,
                        openActiveInterview: appDelegate.openActiveInterview,
                        toggleOverlay: appDelegate.toggleOverlay)
        }
    }
}

/// The menu-bar dropdown.
private struct MenuContent: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var interviewPackStore: InterviewPackStore
    let openSettings: () -> Void
    let openHistory: () -> Void
    let openKnowledgeManager: () -> Void
    let openActiveInterview: () -> Void
    let toggleOverlay: () -> Void

    init(
        coordinator: AppCoordinator,
        openSettings: @escaping () -> Void,
        openHistory: @escaping () -> Void,
        openKnowledgeManager: @escaping () -> Void,
        openActiveInterview: @escaping () -> Void,
        toggleOverlay: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self.interviewPackStore = coordinator.interviewPackStore
        self.openSettings = openSettings
        self.openHistory = openHistory
        self.openKnowledgeManager = openKnowledgeManager
        self.openActiveInterview = openActiveInterview
        self.toggleOverlay = toggleOverlay
    }

    var body: some View {
        Text(coordinator.statusMessage)
            .font(.caption)

        Button(coordinator.isRunning ? "Stop Listening" : "Start Listening") {
            Task { await coordinator.toggle() }
        }
        .disabled(!coordinator.hasAPIKey)

        Button("Suggest Reply (\(coordinator.hotkeys.combo(for: .reply).display))") {
            coordinator.requestSuggestion(mode: .reply)
        }
        .disabled(!coordinator.isRunning)

        Button(coordinator.menuBarMicTitle) {
            coordinator.toggleMic()
        }
        .disabled(coordinator.isMenuBarMicDisabled)

        Button("Show / Hide Overlay (⌥H)") { toggleOverlay() }

        Divider()

        Text(ActiveInterviewSummary.menuTitle(for: interviewPackStore.activePack()))
        Button("Active Interview…") { openActiveInterview() }

        Divider()

        Button("History…") { openHistory() }
        Button("Knowledge Manager…") { openKnowledgeManager() }
        Button("Settings…") { openSettings() }
        Button("Quit InterviewAssist") { NSApp.terminate(nil) }

        Divider()

        Text(AppInfo.display)
            .font(.caption2)
    }
}

/// Owns the overlay window, hotkeys, and settings window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()
    private let hotkeys = HotkeyManager()
    private var overlay: OverlayWindow?
    private var settingsWindow: NSWindow?
    private var historyWindow: NSWindow?
    private var knowledgeManagerWindow: NSWindow?
    private var matrixStore: MatrixStore?
    private var activeInterviewWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // belt-and-braces: no dock icon

        let overlay = OverlayWindow(rootView: OverlayView(coordinator: coordinator))
        overlay.orderFrontRegardless()
        self.overlay = overlay

        hotkeys.register(
            store: coordinator.hotkeys,
            onSuggest: { [weak self] mode in self?.coordinator.requestSuggestion(mode: mode) },
            onToggleOverlay: { [weak self] in self?.toggleOverlay() }
        )
        // Rebind live whenever Settings records a new shortcut.
        coordinator.onHotkeysChanged = { [weak self] in self?.hotkeys.reload() }

        // Await the real (non-"checking") result before deciding whether to surface Settings.
        // Only `.missing` (genuine first-run/no-key) auto-opens Settings — see
        // `KeychainLaunchPolicy`. `.interactionRequired`/`.accessDenied`/`.otherError` mean a key
        // exists but couldn't be read non-interactively (e.g. a fresh rebuild under the current
        // self-signed identity), and must NOT auto-open Settings or steal focus during unattended
        // live tests.
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.coordinator.refreshKeyStateAsync()
            if KeychainLaunchPolicy.shouldAutoOpenSettings(for: self.coordinator.keychainAvailability) {
                self.openSettings()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeys.unregisterAll()
        Task { await coordinator.stop() }
    }

    func toggleOverlay() {
        overlay?.toggleVisibility()
    }

    func openSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: SettingsView(coordinator: coordinator))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    func openHistory() {
        if let historyWindow {
            historyWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: HistoryView(store: coordinator.sessions))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist — History"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 720, height: 460))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.historyWindow = window
    }

    func openKnowledgeManager() {
        if let knowledgeManagerWindow {
            knowledgeManagerWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let store = matrixStore ?? MatrixStore(persistence: MatrixPersistence(), knowledgeStore: coordinator.knowledgeStore)
        self.matrixStore = store

        let hosting = NSHostingController(rootView: KnowledgeManagerView(
            store: store,
            referenceStore: coordinator.referenceStore,
            knowledgeStore: coordinator.knowledgeStore,
            isLiveRunning: { [weak self] in self?.coordinator.isRunning ?? false }
        ))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist — Knowledge Manager"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 860, height: 600))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.knowledgeManagerWindow = window
    }

    func openActiveInterview() {
        if let activeInterviewWindow {
            activeInterviewWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: ActiveInterviewView(coordinator: coordinator))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist — Active Interview"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 620, height: 580))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.activeInterviewWindow = window
    }
}
