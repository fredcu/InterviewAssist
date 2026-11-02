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
    /// Off hides the icon (it shows in a shared screen); ⌥⇧H or opening the app again brings it back.
    @AppStorage(AppDelegate.showIconKey) private var showIcon = true

    var body: some Scene {
        // Menu-bar only — no dock icon (LSUIElement in Info.plist).
        MenuBarExtra("InterviewAssist", systemImage: appDelegate.coordinator.isRunning ? "waveform" : "waveform.slash",
                     isInserted: $showIcon) {
            MenuContent(coordinator: appDelegate.coordinator,
                        openProfile: appDelegate.openProfile,
                        showHistory: appDelegate.showHistory,
                        saveSnapshot: appDelegate.saveSnapshot,
                        openSettings: appDelegate.openSettings,
                        toggleOverlay: appDelegate.toggleOverlay)
        }
    }
}

/// The menu-bar dropdown.
private struct MenuContent: View {
    @ObservedObject var coordinator: AppCoordinator
    let openProfile: () -> Void
    let showHistory: () -> Void
    let saveSnapshot: () -> Void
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
        Button("Hide Menu Bar Icon (⌥⇧H)") { UserDefaults.standard.set(false, forKey: AppDelegate.showIconKey) }

        Divider()

        Button("Edit Profile…") { openProfile() }
        Button("Show History in Finder") { showHistory() }
        Button("Save Overlay Snapshot") { saveSnapshot() }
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
    private var profileWindow: NSWindow?
    private var snapshotSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // belt-and-braces: no dock icon
        UserDefaults.standard.register(defaults: [Self.showIconKey: true])

        let overlay = OverlayWindow(rootView: OverlayView(coordinator: coordinator))
        overlay.orderFrontRegardless()
        self.overlay = overlay

        hotkeys.register(onToggleOverlay: { [weak self] in self?.toggleOverlay() },
                         onToggleMenuBarIcon: { Self.setIconShown(!UserDefaults.standard.bool(forKey: Self.showIconKey)) })

        // `kill -USR1 <pid>` saves a snapshot too, so a script can look at the overlay without clicking.
        signal(SIGUSR1, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
        source.setEventHandler { [weak self] in Task { @MainActor in self?.saveSnapshot() } }
        source.resume()
        snapshotSignal = source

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
        coordinator.profile.saveNow()
        Task { await coordinator.stop() }
    }

    static let showIconKey = "showMenuBarIcon"

    static func setIconShown(_ shown: Bool) {
        UserDefaults.standard.set(shown, forKey: showIconKey)
    }

    /// Opening the app again (Spotlight, Finder, `open -a`) brings a hidden menu-bar icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Self.setIconShown(true)
        return false
    }

    func toggleOverlay() {
        overlay?.toggleVisibility()
    }

    func showHistory() {
        let dir = AppFolder.root.appendingPathComponent("history")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }

    /// Draws the overlay's own view into a PNG. This is the app rendering itself, not a screen capture,
    /// so `sharingType = .none` does not hide it. Saved to snapshots/; the path goes to the debug log.
    func saveSnapshot() {
        guard let view = overlay?.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        let dir = AppFolder.root.appendingPathComponent("snapshots")
        let name = DateFormatter()
        name.dateFormat = "yyyyMMdd-HHmmss"
        let url = dir.appendingPathComponent("overlay-\(name.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try png.write(to: url)
            DebugLog.log("SNAPSHOT saved \(url.path)")
        } catch {
            DebugLog.log("SNAPSHOT failed: \(error.localizedDescription)")
        }
    }

    func openProfile() {
        if let profileWindow {
            profileWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: ProfileEditorView(store: coordinator.profile))
        let window = NSWindow(contentViewController: hosting)
        window.title = "InterviewAssist Profile"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.profileWindow = window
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
