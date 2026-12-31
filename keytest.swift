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
// Two apps: one owns the hot key and presses, the other is in front with a text box.
let out = "/tmp/keytest-text"
if CommandLine.arguments.contains("front") {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let main = NSMenu(), item = NSMenuItem(); main.addItem(item)
    let edit = NSMenu(title: "Edit"); edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"); item.submenu = edit
    app.mainMenu = main
    app.finishLaunching()
    let w = NSWindow(contentRect: .init(x: 200, y: 200, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
    let t = NSTextView(frame: .init(x: 0, y: 0, width: 400, height: 200)); w.contentView = t
    w.makeKeyAndOrderFront(nil); w.makeFirstResponder(t); app.activate(ignoringOtherApps: true)
    let end = Date() + 60
    while Date() < end { pump(0.05); try? t.string.write(toFile: out, atomically: true, encoding: .utf8) }
    exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory); app.finishLaunching()
func text() -> String { (try? String(contentsOfFile: out, encoding: .utf8)) ?? "?" }
let front = Process(); front.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); front.arguments = ["front"]; try! front.run()
var answer: (() -> Void)?
var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetEventDispatcherTarget(), { _, _, _ in hits += 1; answer?(); return noErr }, 1, &type, nil, nil)
pump(3)
print("may post:", CGPreflightPostEventAccess(), "in front:", NSWorkspace.shared.frontmostApplication?.processIdentifier == front.processIdentifier, "own:", app.isActive)
var n = 0
func put() { n += 1; NSPasteboard.general.clearContents(); NSPasteboard.general.setString("\(n) ", forType: .string) }
func check(_ name: String, _ body: () -> Void) {
    let before = text(); hits = 0; n = 0; on(); pump(0.2); body(); pump(0.8); off(); pump(0.2)
    print(name, "| hot key:", hits, "| pasted:", text().dropFirst(before.count))
}
put(); post(.cghidEventTap); pump(0.6); print("plain press, no hot key | pasted:", text())
for run in 1...3 { check("annotated, run \(run)") { put(); post(.cgAnnotatedSessionEventTap) } }
answer = { put(); post(.cgAnnotatedSessionEventTap) }
for run in 1...3 { check("three presses, each answered, run \(run)") { for _ in 0..<3 { post(.cghidEventTap); pump(0.15) } } }
check("one long press with 8 repeats") { post(.cghidEventTap, up: false); pump(0.3); for _ in 0..<8 { pump(0.05); post(.cghidEventTap, repeated: true, up: false) }; post(.cghidEventTap, down: false) }
check("two quick presses, 80 ms") { for _ in 0..<2 { post(.cghidEventTap); pump(0.08) } }
front.terminate()
