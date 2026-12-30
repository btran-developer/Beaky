import AppKit
import Carbon.HIToolbox
import BeakyCore

/// A shortcut the way macOS wants it.
extension Shortcut {
    /// The same modifier keys as AppKit sees them, to tell when they are let go.
    var flags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        if control { f.insert(.control) }
        if option { f.insert(.option) }
        if shift { f.insert(.shift) }
        if command { f.insert(.command) }
        return f
    }
    var modifiers: Int { (control ? controlKey : 0) | (option ? optionKey : 0) | (shift ? shiftKey : 0) | (command ? cmdKey : 0) }

    /// False when another running app has already claimed it.
    var isFree: Bool {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(key), UInt32(modifiers), EventHotKeyID(signature: 0x4245_414B, id: 0),
                                         GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &ref)
        if let ref { UnregisterEventHotKey(ref) }
        return status == noErr
    }
}

/// A shortcut that works in every app. This older system call needs no permission to watch the keyboard.
@MainActor
final class HotKey {
    private static var actions: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var installed = false

    private var ref: EventHotKeyRef?
    private let id: UInt32
    private(set) var works = false

    init(key: Int, modifiers: Int, action: @escaping () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        Self.actions[id] = action
        Self.install()
        let status = RegisterEventHotKey(UInt32(key), UInt32(modifiers), EventHotKeyID(signature: 0x4245_414B, id: id),
                                         GetEventDispatcherTarget(), 0, &ref)
        works = status == noErr
    }

    func remove() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        Self.actions[id] = nil
    }

    private static func install() {
        guard !installed else { return }
        installed = true
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // The dispatcher hears the shortcut whichever app is in front.
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let number = id.id
            MainActor.assumeIsolated { HotKey.actions[number]?() }
            return noErr
        }, 1, &type, nil, nil)
    }
}
