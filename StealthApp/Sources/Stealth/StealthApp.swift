import SwiftUI
import AppKit

@main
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
                        openInterviewProfiles: appDelegate.openInterviewProfiles,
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
    let openInterviewProfiles: () -> Void
    let toggleOverlay: () -> Void

    init(
        coordinator: AppCoordinator,
        openSettings: @escaping () -> Void,
        openHistory: @escaping () -> Void,
        openKnowledgeManager: @escaping () -> Void,
        openActiveInterview: @escaping () -> Void,
        openInterviewProfiles: @escaping () -> Void,
        toggleOverlay: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self.interviewPackStore = coordinator.interviewPackStore
        self.openSettings = openSettings
        self.openHistory = openHistory
        self.openKnowledgeManager = openKnowledgeManager
        self.openActiveInterview = openActiveInterview
        self.openInterviewProfiles = openInterviewProfiles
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

        Menu("Legacy / Advanced") {
            Button("Interview Profiles…") { openInterviewProfiles() }
        }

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
    private var interviewProfileWindow: NSWindow?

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

        // If there's no key yet, surface settings so the user can paste one.
        if !coordinator.hasAPIKey { openSettings() }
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

    func openInterviewProfiles() {
        if let interviewProfileWindow {
            interviewProfileWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let store = matrixStore ?? MatrixStore(persistence: MatrixPersistence(), knowledgeStore: coordinator.knowledgeStore)
        self.matrixStore = store
        let hosting = NSHostingController(rootView: InterviewProfileManagerView(
            profileStore: coordinator.profileStore,
            matrixStore: store
        ))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist — Interview Profiles"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 900, height: 650))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.interviewProfileWindow = window
    }
}
