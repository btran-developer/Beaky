import AppKit
import Carbon.HIToolbox
// Does a Command V that an app presses itself set off its own hot key, and how long must the hot key be off?
var hits = 0, ref: EventHotKeyRef?
func on() { RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(cmdKey), EventHotKeyID(signature: 1, id: 1), GetEventDispatcherTarget(), 0, &ref) }
func off() { if let r = ref { UnregisterEventHotKey(r) }; ref = nil }
func post(_ tap: CGEventTapLocation, repeated: Bool = false, up: Bool = true, down: Bool = true) {
    let s = CGEventSource(stateID: .combinedSessionState)
    for d in [true, false] where d ? down : up {
        let e = CGEvent(keyboardEventSource: s, virtualKey: 9, keyDown: d)!
        e.flags = .maskCommand
        if repeated { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        e.post(tap: tap)
    }
}
func wait(_ t: Double) { RunLoop.main.run(until: Date() + t) }
func pump(_ t: Double) {
    let end = Date() + t
    while Date() < end { if let e = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) { NSApp.sendEvent(e) } }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let main = NSMenu(), item = NSMenuItem(); main.addItem(item)
let edit = NSMenu(title: "Edit"); edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"); item.submenu = edit
app.mainMenu = main
app.finishLaunching()
let w = NSWindow(contentRect: .init(x: 200, y: 200, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
let t = NSTextView(frame: .init(x: 0, y: 0, width: 400, height: 200)); w.contentView = t
w.makeKeyAndOrderFront(nil); w.makeFirstResponder(t); app.activate(ignoringOtherApps: true)
var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetEventDispatcherTarget(), { _, _, _ in hits += 1; return noErr }, 1, &type, nil, nil)
NSPasteboard.general.clearContents(); NSPasteboard.general.setString("x", forType: .string)
pump(2)
print("may post:", CGPreflightPostEventAccess(), "trusted:", AXIsProcessTrusted(), "active:", app.isActive, "key:", w.isKeyWindow)
func check(_ name: String, _ body: () -> Void) {
    hits = 0; t.string = ""; body(); pump(0.7); off()
    print(name, "| hot key:", hits, "| pasted:", t.string.count); pump(0.2)
}
check("no hot key, plain press") { post(.cghidEventTap) }
check("hot key on, own press") { on(); pump(0.2); post(.cghidEventTap) }
check("hot key on, annotated tap") { on(); pump(0.2); post(.cgAnnotatedSessionEventTap) }
check("hot key on, session tap") { on(); pump(0.2); post(.cgSessionEventTap) }
check("hot key on, post to pid") { on(); pump(0.2); let s = CGEventSource(stateID: .combinedSessionState); for d in [true,false] { let e = CGEvent(keyboardEventSource: s, virtualKey: 9, keyDown: d)!; e.flags = .maskCommand; e.postToPid(getpid()) } }
for ms in [0, 5, 20, 50, 100, 200] {
    for run in 1...3 { check("off, press, on after \(ms) ms, run \(run)") { on(); pump(0.2); off(); post(.cghidEventTap); if ms > 0 { pump(Double(ms) / 1000) }; on() } }
}
check("held down with 5 repeats") { on(); pump(0.2); post(.cghidEventTap, up: false); for _ in 0..<5 { pump(0.05); post(.cghidEventTap, repeated: true, up: false) }; post(.cghidEventTap, down: false) }
check("off and on again while held, then 5 repeats") { on(); pump(0.2); post(.cghidEventTap, up: false); pump(0.05); off(); pump(0.1); on(); pump(0.05); for _ in 0..<5 { pump(0.05); post(.cghidEventTap, repeated: true, up: false) }; post(.cghidEventTap, down: false) }
