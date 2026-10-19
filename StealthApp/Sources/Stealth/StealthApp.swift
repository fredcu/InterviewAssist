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
                        toggleOverlay: appDelegate.toggleOverlay)
        }
    }
}

/// The menu-bar dropdown.
private struct MenuContent: View {
    @ObservedObject var coordinator: AppCoordinator
    let openSettings: () -> Void
    let toggleOverlay: () -> Void

    var body: some View {
        Text(coordinator.statusMessage)
            .font(.caption)

        Button(coordinator.isRunning ? "Stop Listening" : "Start Listening") {
            Task { await coordinator.toggle() }
        }
        .disabled(!coordinator.hasAPIKey)

        Button(coordinator.menuBarMicTitle) {
            coordinator.toggleMic()
        }
        .disabled(coordinator.isMenuBarMicDisabled)

        Button("Show / Hide Overlay (⌥H)") { toggleOverlay() }

        Divider()

        Button("Settings…") { openSettings() }
        Button("Quit InterviewAssist") { NSApp.terminate(nil) }

        Divider()

        Text(AppInfo.display)
            .font(.caption2)
    }
}

/// Owns the overlay window, the hotkey, and the settings window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()
    private let hotkeys = HotkeyManager()
    private var overlay: OverlayWindow?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // belt-and-braces: no dock icon

        let overlay = OverlayWindow(rootView: OverlayView(coordinator: coordinator))
        overlay.orderFrontRegardless()
        self.overlay = overlay

        hotkeys.register(onToggleOverlay: { [weak self] in self?.toggleOverlay() })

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
}
