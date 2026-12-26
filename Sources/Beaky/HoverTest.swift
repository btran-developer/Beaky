import AppKit
import BeakyCore

/// Moves the real pointer over every control on the main screens and checks that it becomes the pointing hand.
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
            exit(failed ? 1 : 0)
        }
        withExtendedLifetime(delegate) { app.run() }
        exit(0)
    }

    private static func check(_ name: String, in window: NSWindow) async -> Bool {
        var wrong: [String] = []
        let all = sensors(in: window.contentView).filter { !$0.visibleRect.isEmpty }
        for v in all {
            let r = window.convertToScreen(v.convert(v.visibleRect, to: nil))
            // Two steps, since a pointer that jumps may not count as moving over it.
            move(NSPoint(x: r.midX - 2, y: r.midY)); try? await Task.sleep(for: .milliseconds(40))
            move(NSPoint(x: r.midX, y: r.midY)); try? await Task.sleep(for: .milliseconds(140))
            let hand = NSCursor.currentSystem.map { $0.hotSpot == NSCursor.pointingHand.hotSpot && $0.image.size == NSCursor.pointingHand.image.size } ?? false
            if !v.inside || !hand { wrong.append("\(Int(r.midX)),\(Int(r.midY)) over: \(v.inside), hand: \(hand)") }
        }
        print("\(wrong.isEmpty && !all.isEmpty ? "PASS" : "FAIL")  \(name): \(all.count) controls\(wrong.isEmpty ? "" : "\n  " + wrong.joined(separator: "\n  "))")
        // Off everything, the hand must go.
        move(NSPoint(x: window.frame.minX + 3, y: window.frame.minY + 3)); try? await Task.sleep(for: .milliseconds(200))
        let stuck = all.contains { $0.inside }
        if stuck { print("FAIL  \(name): a control still thinks the pointer is over it") }
        return wrong.isEmpty && !all.isEmpty && !stuck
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
