import AppKit
import BeakyCore

/// Shows every message on the real screen, alone and in a rush, and checks that each one can be seen, sits where it should and goes away.
/// It clicks nothing and uses neither your copies nor your clipboard. Use: Beaky --popuptest, for about a minute. Put another app in full
/// screen, or use another display, to check it there.
@MainActor
enum PopupTest {
    private static var failed = 0

    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let s = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-popup-test"), key: nil))
        let delegate = AppDelegate(state: s)
        app.delegate = delegate
        Task {
            try? await Task.sleep(for: .seconds(1.5)) // macOS places the icon a moment after launch
            let displays = Mac.displays(), typingIn = s.mac.typingIn(), mouse = NSEvent.mouseLocation
            print("displays: \(displays.map { "\($0.frame) area \($0.area) notch \(String(describing: $0.notch))" })")
            print("typing in: \(typingIn.map { "\($0)" } ?? "unknown"), pointer: \(mouse), icon: \(delegate.iconFrame.map { "\($0)" } ?? "none"), icon seen: \(delegate.iconOnScreen)")
            let here = Placement.display(typingIn: typingIn, pointer: mouse, of: displays)

            let put = Message.putBack([]), habit = Message.habit(Route(from: "Safari", to: "Notes", kind: .link))
            let secret = Message.secretTakenOff(s.shortcut.words), agent = Message.handedBack(by: "agent", ["Fix"])
            for (name, m) in [("secret", secret), ("answer", put), ("habit", habit), ("agent", agent)] {
                s.tell(m, act: m.button == nil ? nil : {})
                try? await Task.sleep(for: .seconds(0.9))
                let up = bubbles()
                check("\(name) shows, once", up.count == 1 && up[0].isOnActiveSpace && up[0].occlusionState.contains(.visible), "\(up.map(\.frame))")
                if let w = up.first {
                    check("\(name) is whole, at the top of the display in use", here.map { $0.area.contains(w.frame) && w.frame.maxY == $0.area.maxY } == true, "\(w.frame)")
                    check("\(name) lets clicks through unless it has a button", w.ignoresMouseEvents == (m.button == nil))
                    print("      at \(w.frame)")
                }
                delegate.closeBubble()
            }
            check("Closing works", bubbles().isEmpty)

            s.tell(put) {}
            s.tell(agent)
            s.tell(agent)
            try? await Task.sleep(for: .seconds(0.5))
            check("An agent does not push an Undo away", bubbles().first?.ignoresMouseEvents == false)
            delegate.closeBubble()
            try? await Task.sleep(for: .seconds(0.5))
            let words = (bubbles().first?.contentView as? FirstClickHost<SpeechBubble>)?.rootView.message.words ?? "nothing"
            check("Both that waited come right after, as one", words.contains("2 things"), words)
            delegate.closeBubble()

            s.quiet = true
            s.tell(put) {}
            s.tell(secret)
            s.tell(agent)
            try? await Task.sleep(for: .seconds(0.5))
            @MainActor func said() -> String { (notes().first?.contentView as? FirstClickHost<PointerNote>)?.rootView.text ?? "nothing" }
            check("In Quiet, the newest note is up", notes().count == 1 && said().contains(secret.title), said())
            try? await Task.sleep(for: .seconds(6))
            check("The one it covered comes back", said().contains(put.title), said())
            try? await Task.sleep(for: .seconds(10))
            check("Then what waited", said().contains(agent.title), said())
            try? await Task.sleep(for: .seconds(6))
            check("And then nothing", notes().isEmpty, said())
            s.quiet = false

            for i in 0..<60 {
                s.tell([secret, put, habit, agent][i % 4], act: i % 4 == 1 || i % 4 == 2 ? {} : nil)
                i % 2 == 0 ? s.showToast?("Note \(i)") : s.showUndo?("Note \(i)") {}
                try? await Task.sleep(for: .milliseconds(20))
            }
            s.tell(secret); s.showToast?("The last one")
            try? await Task.sleep(for: .seconds(0.9))
            check("After a rush of 60, one bubble and one note are up", bubbles().count == 1 && notes().count == 1, "\(bubbles().count) and \(notes().count)")
            check("The note is whole", notes().first.map { n in displays.contains { $0.area.contains(n.frame) } } == true)
            try? await Task.sleep(for: .seconds(2))
            check("The note goes by itself, and the Undo it covered comes back", said() == "Note 59", said())
            try? await Task.sleep(for: .seconds(2.6))
            check("The last bubble has its full time", bubbles().count == 1)
            // The agent's message that waited comes next.
            try? await Task.sleep(for: .seconds(9.5))
            check("In the end nothing is left", bubbles().isEmpty && notes().isEmpty, "\(bubbles().count) and \(notes().count)")
            print(failed == 0 ? "ALL MESSAGES SHOWN" : "\(failed) FAILED")
            exit(failed == 0 ? 0 : 1)
        }
        withExtendedLifetime(delegate) { app.run() }
        exit(0)
    }

    private static func bubbles() -> [NSWindow] { NSApp.windows.filter { $0.isVisible && $0.contentView is FirstClickHost<SpeechBubble> } }
    private static func notes() -> [NSWindow] { NSApp.windows.filter { $0.isVisible && $0.contentView is FirstClickHost<PointerNote> } }

    private static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        if !ok { failed += 1 }
        print("\(ok ? "PASS" : "FAIL")  \(name)\(ok || detail.isEmpty ? "" : ": \(detail)")")
    }
}
