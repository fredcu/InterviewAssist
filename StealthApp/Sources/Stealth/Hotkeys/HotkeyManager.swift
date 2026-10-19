import AppKit
import Carbon.HIToolbox

/// Registers the one global (system-wide) hotkey, ⌥H (show / hide the overlay), using the Carbon
/// Hot Key API. Carbon is the only reliable way to get a true global hotkey without Accessibility
/// permission, and it works even when our app is not focused (it never is — the call is).
@MainActor
final class HotkeyManager {
    private var ref: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    fileprivate var action: (() -> Void)?

    private let signature: OSType = {
        // 'STLH'
        let chars: [UInt8] = [0x53, 0x54, 0x4C, 0x48]
        return chars.reduce(0) { ($0 << 8) + OSType($1) }
    }()

    func register(onToggleOverlay: @escaping () -> Void) {
        unregisterAll()
        action = onToggleOverlay
        installDispatcher()
        var newRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_H), UInt32(optionKey), EventHotKeyID(signature: signature, id: 1),
            GetApplicationEventTarget(), 0, &newRef
        )
        if status == noErr { ref = newRef }
    }

    func unregisterAll() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        action = nil
    }

    private func installDispatcher() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { manager.action?() }
                return noErr
            },
            1, &spec, selfPtr, &eventHandler
        )
    }
}
