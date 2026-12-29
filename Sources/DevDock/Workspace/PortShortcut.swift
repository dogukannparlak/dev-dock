import Carbon
import Foundation
import Observation

@Observable @MainActor
final class PortShortcut {
    static let shared = PortShortcut()
    static let choices = ["—", "⌃⌥P", "⌃⌥D", "⌃⌥L", "⌃⌥K"]
    private static let codes = [0, kVK_ANSI_P, kVK_ANSI_D, kVK_ANSI_L, kVK_ANSI_K]
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var open: (() -> Void)?
    private(set) var selection = 0
    private(set) var unavailable = false

    private init() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
                  key.signature == 0x44444F43 else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated { PortShortcut.shared.open?() }
            return noErr
        }, 1, &event, nil, &handler)
        register(UserDefaults.standard.integer(forKey: "portShortcut"))
    }

    func register(_ index: Int) {
        guard Self.codes.indices.contains(index) else { return }
        if let key { UnregisterEventHotKey(key) }
        key = nil
        unavailable = false
        if index > 0 {
            let identifier = EventHotKeyID(signature: 0x44444F43, id: 1)
            unavailable = handler == nil || RegisterEventHotKey(
                UInt32(Self.codes[index]), UInt32(controlKey | optionKey), identifier,
                GetApplicationEventTarget(), 0, &key
            ) != noErr
        }
        selection = unavailable ? 0 : index
        UserDefaults.standard.set(selection, forKey: "portShortcut")
    }
}
