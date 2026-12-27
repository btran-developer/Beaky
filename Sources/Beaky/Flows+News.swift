import AppKit
import BeakyCore

/// The flows about what Beaky tells you while you work. `Flows` lists them.
extension Flows {
    static func sayingTakenOff() {
        let w = World(), s = w.launch()
        w.copy(key, from: "Terminal")
        check("Beaky says nothing while Command V still pastes it", w.bubbles.isEmpty && w.toasts.isEmpty)
        s.strict = true
        w.copy("lunch at noon", from: "Mail")
        check("Nor about an ordinary copy", w.bubbles.isEmpty && w.toasts.isEmpty)
        w.copy(key, from: "Terminal")
        check("Beaky comes out to say it took a secret off", w.bubbles.count == 1 && w.toasts.isEmpty)
        check("Without the secret in it", w.bubbles.last?.words.contains(key) == false)
        s.quiet = true
        w.copy(key, from: "Terminal")
        check("In Quiet it is a small note without Beaky", w.bubbles.count == 1 && w.toasts.last?.contains(s.shortcut.words) == true, "\(w.toasts)")
        s.quiet = false
        s.silenced[.secret] = true
        w.copy(key, from: "Terminal")
        check("Switched off, it says nothing and still guards", w.bubbles.count == 1 && w.toasts.count == 1 && w.onBoard == nil && s.mood == .guarding)
        check("The choice is there after reopening", w.launch().silenced[.secret])
    }

    static func tellingYou() {
        let w = World(), s = w.launch()
        let put = [Message.putBack([]), .habit(Route(from: "Safari", to: "Notes", kind: .link)), .handedBack(by: "agent", ["Fix"]), .secretTakenOff("keys")]
        for m in put { s.tell(m) {} }
        check("All news comes in the same bubble", w.bubbles == put && w.toasts.isEmpty)
        s.quiet = true
        w.offer = nil
        s.tell(put[1]) {}
        check("In Quiet, a question keeps its button", w.bubbles.count == 4 && w.toasts.count == 1 && w.offer != nil)
        s.quiet = false
        s.silenced[.habit] = true
        for m in put { s.tell(m) {} }
        check("Switching one off leaves the others", w.bubbles.suffix(3) == [put[0], put[2], put[3]] && w.bubbles.count == 7)
        w.copy("lunch at noon", from: "Mail")
        s.forget(s.history.clips[0])
        check("A reply to what you do in Beaky is not news", w.bubbles.count == 7)
    }

    static func choosingNews() {
        let w = World(), s = w.launch(), names = News.allCases.map(\.name)
        s.screen = .settings
        let settings = MenuReader(SettingsScreen().environmentObject(s)) { s.now += 1 }
        defer { settings.close() }
        func ticks(_ title: String) -> [Bool] { MenuReader.items(settings.open(title), named: names).map { $0.isEnabled && $0.state == .on } }
        check("All news can be chosen, and is on", ticks("Everything") == [true, true, true, true], "\(ticks("Everything"))")
        if let menu = settings.open("Everything"), let habit = menu.items.firstIndex(where: { $0.title == News.habit.name }) { menu.performActionForItem(at: habit) }
        check("A click switches off just that one", s.silenced.news == [.habit])
        check("Its tick goes", ticks("3 of 4") == [true, true, false, true], "\(ticks("3 of 4"))")
    }

    /// Sets off each message the way a person or an agent would, so none gets lost on its way to the screen.
    static func everyMessage() {
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        s.strict = true
        w.copy(key, from: "Terminal")
        check("A secret taken off", w.bubbles.last?.news == .secret)
        s.paste()
        check("A secret pasted and wiped", w.toasts.last == "Pasted, then wiped from the clipboard.")
        w.copy("Write to Dana Okafor.", from: "Mail")
        s.openStandIns(s.history.clips[0]); s.copyForAI()
        w.copy("Sure: " + (w.onBoard ?? ""), from: "Claude")
        check("Real details put back, with Undo", w.bubbles.last?.news == .answer && w.undo != nil)
        w.copy("https://a.example/plan?utm_source=news", from: "Safari")
        for _ in 0..<Habits.enough { s.clean(); if case .clean(let c, let r) = s.screen { s.paste(plain: r.text, from: c) } }
        w.runLater()
        check("A habit offered, with Yes", w.bubbles.last?.news == .habit && w.offer != nil)
        s.openTray()
        let back = ["One", "Two"].map { TrayEvent(at: Date(), agent: "agent", what: .gave(title: $0, text: $0)) }
        w.trayBack.clearContents()
        w.trayBack.setData(try! JSONEncoder().encode(back), forType: .init(Tray.type))
        s.watchTray()
        check("Two things from an agent, in one message", w.bubbles.last?.words.contains("2 things") == true && w.bubbles.filter { $0.news == .agent }.count == 1)
        w.undo = nil
        s.forget(s.history.clips[0])
        check("A copy forgotten, with Undo", w.undo != nil)
        w.undo = nil
        s.ignore("Safari")
        check("An app left alone, with Undo", w.undo != nil)
        s.dropped(Data([1]))
        check("A picture dropped", w.toasts.last == "Beaky has your picture.")
        s.safe = .refused
        s.dropped(Data([1]))
        check("A picture that can't be kept", w.toasts.last?.contains("Keychain") == true)
        w.copy("a", from: "Mail"); w.copy("b", from: "Mail")
        s.picks = s.history.clips.prefix(2).map(\.id); s.pastePickedInOrder(); s.pasteNextGathered()
        check("The last of several pasted", w.toasts.last == "That was the last one.")
        w.allowed = false
        s.paste(s.history.clips[0])
        check("Only copied", w.toasts.last == "Copied. Press Command V to paste.")
        w.copy(key, from: "Terminal"); s.paste()
        check("Only copied, for a secret", w.toasts.last?.contains("within 10 seconds") == true, w.toasts.last ?? "")
    }

    static func quietNotes() {
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        s.quiet = true; s.strict = true
        var line = NoteLine()
        func shown() -> [String] { var out: [String] = []; while let n = line.next() { out.append(n.message?.news.rawValue ?? n.words) }; return out }
        w.copy("Write to Dana Okafor.", from: "Mail")
        s.openStandIns(s.history.clips[0]); s.copyForAI()
        w.copy("Sure: " + (w.onBoard ?? ""), from: "Claude")
        w.copy(key, from: "Terminal")
        for n in w.notes { _ = line.add(n) }
        check("The secret is shown at once", line.up?.message?.news == .secret)
        check("The note it covered comes back", shown() == ["answer"])
        for n in w.notes { _ = line.add(n) }
        _ = line.add(Note("Forgotten."))
        s.paste()
        check("Once a secret is pasted, its note does not come back", shown() == ["answer"])
    }
}
