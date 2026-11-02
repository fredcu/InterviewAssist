import AppKit
import Carbon.HIToolbox

/// Registers the global (system-wide) hotkeys using the Carbon Hot Key API: ⌥H shows / hides the
/// overlay, ⌥⇧H shows / hides the menu-bar icon. Carbon is the only reliable way to get a true
/// global hotkey without Accessibility permission, and it works even when our app is not focused
/// (it never is — the call is).
@MainActor
final class HotkeyManager {
    private var refs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?
    /// Keyed by `EventHotKeyID.id`.
    fileprivate var actions: [UInt32: () -> Void] = [:]

    private let signature: OSType = {
        // 'STLH'
        let chars: [UInt8] = [0x53, 0x54, 0x4C, 0x48]
        return chars.reduce(0) { ($0 << 8) + OSType($1) }
    }()

    func register(onToggleOverlay: @escaping () -> Void, onToggleMenuBarIcon: @escaping () -> Void) {
        unregisterAll()
        installDispatcher()
        add(id: 1, modifiers: optionKey, action: onToggleOverlay)
        add(id: 2, modifiers: optionKey | shiftKey, action: onToggleMenuBarIcon)
    }

    private func add(id: UInt32, modifiers: Int, action: @escaping () -> Void) {
        var newRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_H), UInt32(modifiers), EventHotKeyID(signature: signature, id: id),
            GetApplicationEventTarget(), 0, &newRef
        )
        if status == noErr, let newRef {
            refs.append(newRef)
            actions[id] = action
        }
    }

    func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs = []
        actions = [:]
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
            { _, event, userData -> OSStatus in
                guard let userData, let event else { return noErr }
                var hotKeyID = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                  nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { manager.actions[hotKeyID.id]?() }
                return noErr
            },
            1, &spec, selfPtr, &eventHandler
        )
    }
}
