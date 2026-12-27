import AppKit
import BeakyCore

/// Moves the real pointer over every control and checks that the control notices, and that the main window shows the pointing hand.
/// Quit Beaky, then open a copy with `--hovertest`. It moves the pointer for under a minute and clicks nothing.
@MainActor
enum HoverTest {
    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let state = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-hover-test"), key: nil))
        state.drawing = true
        for (i, t) in ["14 Harbour Lane, Unit 3", "https://harbour.example/plan?utm_source=news", "Dana Okafor at dana@harbour.example paid order PO 20418."].enumerated() {
            state.history.add(Clip(kind: Classifier.kind(of: t), text: t, source: "Notes", copiedAt: Date() - Double(60 - i)))
        }
        let delegate = AppDelegate(state: state)
        app.delegate = delegate
        Task {
            guard Paster.allowed else { print("macOS does not let this copy move the pointer"); exit(1) }
            try? await Task.sleep(for: .seconds(1))
            delegate.toggle()
            var failed = false
            let link = state.history.clips[1], person = state.history.clips[0]
            let screens: [(String, () -> Void)] = [("list", {}), ("clean", { state.clean(link) }), ("for AI", { state.openStandIns(person) }),
                                                   ("tray", { state.screen = .tray }), ("tidy", { state.openTidy() }), ("settings", { state.screen = .settings })]
            for (name, open) in screens {
                open()
                try? await Task.sleep(for: .seconds(0.6))
                let ok = await check(name, in: delegate.panel)
                failed = failed || !ok
            }
            state.openManual(.find)
            try? await Task.sleep(for: .seconds(0.6))
            if let manual = NSApp.windows.first(where: { $0.title.contains("manual") }) {
                let ok = await check("manual", in: manual)
                failed = failed || !ok
            } else { print("FAIL  manual: no window"); failed = true }
            // The pill that stands in for the window while copying several things, and a note with a button.
            NSApp.windows.first { $0.title.contains("manual") }?.orderOut(nil)
            state.gathering = Gathering(items: [link, person])
            state.hidePanel?()
            try? await Task.sleep(for: .seconds(0.6))
            var done: [NSWindow] = []
            for name in ["pill", "note", "bubble"] {
                if name == "note" {
                    state.gathering = nil
                    state.showUndo?("Forgotten.") {}
                    try? await Task.sleep(for: .seconds(0.6))
                }
                if name == "bubble" {
                    state.tell(.habit(Route(from: "Safari", to: "Notes", kind: .link))) {}
                    try? await Task.sleep(for: .seconds(1))
                }
                if let w = NSApp.windows.first(where: { $0.isVisible && $0 !== delegate.panel && !done.contains($0) && !sensors(in: $0.contentView).isEmpty }) {
                    done.append(w)
                    let ok = await check(name, in: w)
                    failed = failed || !ok
                } else { print("FAIL  \(name): no window"); failed = true }
            }
            exit(failed ? 1 : 0)
        }
        withExtendedLifetime(delegate) { app.run() }
        exit(0)
    }

    private static func check(_ name: String, in window: NSWindow) async -> Bool {
        var wrong: [String] = [], handChecked = true
        let all = sensors(in: window.contentView).filter { !$0.visibleRect.isEmpty }
        for v in all {
            let r = window.convertToScreen(v.convert(v.visibleRect, to: nil))
            // Two steps, since a pointer that jumps may not count as moving over it.
            move(NSPoint(x: r.midX - 2, y: r.midY)); try? await Task.sleep(for: .milliseconds(40))
            move(NSPoint(x: r.midX, y: r.midY)); try? await Task.sleep(for: .milliseconds(140))
            let hand = NSCursor.currentSystem.map { $0.hotSpot == NSCursor.pointingHand.hotSpot && $0.image.size == NSCursor.pointingHand.image.size } ?? false
            // macOS shows another app's cursor over a window that doesn't have the keyboard, so there only the tint can answer.
            handChecked = handChecked && window.isKeyWindow
            if !v.inside || (window.isKeyWindow && !hand) { wrong.append("\(Int(r.midX)),\(Int(r.midY)) \(Int(r.width))x\(Int(r.height)) over: \(v.inside), hand: \(hand), \(seen(r, in: window))") }
        }
        print("\(wrong.isEmpty && !all.isEmpty ? "PASS" : "FAIL")  \(name): \(all.count) controls, hand \(handChecked ? "checked" : "not checked")\(wrong.isEmpty ? "" : "\n  " + wrong.joined(separator: "\n  "))")
        // Off everything, the hand must go.
        move(NSPoint(x: window.frame.minX + 3, y: window.frame.minY + 3)); try? await Task.sleep(for: .milliseconds(200))
        let stuck = all.contains { $0.inside }
        if stuck { print("FAIL  \(name): a control still thinks the pointer is over it") }
        return wrong.isEmpty && !all.isEmpty && !stuck
    }

    /// What a failing control needs to be understood: where the pointer really is, and which cursor this app asked for and macOS shows.
    private static func seen(_ r: NSRect, in window: NSWindow) -> String {
        func name(_ c: NSCursor?) -> String {
            guard let c else { return "none" }
            for (n, known) in [("arrow", NSCursor.arrow), ("hand", .pointingHand), ("text", .iBeam)] where c.hotSpot == known.hotSpot && c.image.size == known.image.size { return n }
            return "other \(c.hotSpot) \(c.image.size)"
        }
        let p = NSEvent.mouseLocation, there = r.insetBy(dx: -2, dy: -2).contains(p)
        return "pointer \(there ? "there" : "at \(Int(p.x)),\(Int(p.y))"), asked: \(name(.current)), shown: \(name(.currentSystem)), key: \(window.isKeyWindow), active: \(NSApp.isActive)"
    }

    private static func sensors(in view: NSView?) -> [HoverSensor.Sensor] {
        guard let view else { return [] }
        return (view as? HoverSensor.Sensor).map { [$0] } ?? view.subviews.flatMap { sensors(in: $0) }
    }

    private static func move(_ p: NSPoint) {
        let flipped = CGPoint(x: p.x, y: NSScreen.screens[0].frame.height - p.y)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: flipped, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
}
