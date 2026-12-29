import AppKit
import Combine
import BeakyCore

/// The flows about what a screen says and offers. `Flows` lists them.
extension Flows {
    static func tidyUndone() {
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        let png = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.representation(using: .png, properties: [:])!
        w.copy("Harbour Lane", from: "Notes"); w.copy(png: png, from: "Preview"); w.copy("lunch at noon", from: "Mail")
        let before = s.history.clips
        func tidy() {
            s.openTidy()
            for i in s.tidyRows.indices { s.tidyRows[i].keep = s.tidyRows[i].clip.text == "Harbour Lane" }
            s.finishTidy()
            s.saveNow()
        }
        tidy()
        check("What is ticked is pinned and the rest goes", s.history.clips.map(\.text) == ["Harbour Lane"] && s.history.clips[0].pinned)
        check("Pictures leave the disk", !w.files.contains { $0.hasSuffix(".picture") }, "\(w.files)")
        w.undo?()
        check("Undo brings everything back as it was", s.history.clips == before, "\(s.history.clips.map(\.title))")
        check("The picture can still be opened", s.history.clips.first { $0.kind == .image }?.imageFile.flatMap(s.vault.picture) == png)
        w.undo = nil
        s.openTidy(); s.leaveUntidied()
        check("Leaving it changes nothing", s.history.clips == before && w.undo == nil)
    }

    static func names() {
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        func naming() -> Bool { if case .name = s.screen { return true }; return false }
        w.copy("14 Harbour Lane, Unit 3", from: "Notes"); w.copy("home by six", from: "Mail")
        s.query = "the place we live"
        check("A description finds nothing yet", s.shown.isEmpty)
        s.openName(s.history.clips[1])
        check("Naming has a screen of its own", naming())
        w.window = .inUse
        s.saveName("  Home   address ", for: s.history.clips[1])
        check("Then you are back in the list, at that copy", !naming() && s.selected == s.history.clips[1].id)
        check("The answer is in the window", w.toasts.isEmpty && s.line.hasPrefix("Named"), s.line)
        check("A name keeps the copy", s.history.clips[1].name == "Home address" && s.history.clips[1].pinned)
        s.query = "home"
        check("Its name brings it up first", s.shown.map(\.text) == ["14 Harbour Lane, Unit 3", "home by six"], "\(s.shown.map(\.text))")
        s.query = "home address we live at"
        check("So does a description with words from it", s.shown.first?.text == "14 Harbour Lane, Unit 3")
        s.selected = nil; s.query = "address"; s.paste()
        check("Only the copy is pasted", w.pasted == ["14 Harbour Lane, Unit 3"], "\(w.pasted)")
        s.query = ""
        w.copy("14 Harbour Lane, Unit 3", from: "Safari")
        check("Copied again, it keeps its name", s.history.clips[0].name == "Home address")
        s.forget(s.history.clips[0]); w.undo?()
        check("Undo brings the name back too", s.history.clips.first?.name == "Home address")
        s.saveNow()
        let next = w.launch()
        next.historyOpened(with: w.key)
        check("It is there after reopening", next.history.clips.first?.name == "Home address")
        next.saveName(" ", for: next.history.clips[0])
        check("Without its name, the copy stays pinned", next.history.clips[0].name == nil && next.history.clips[0].pinned)
        w.copy(key, from: "Terminal")
        next.openName(next.history.clips.first { $0.kind == .secret })
        check("A secret can't have one", !naming() && { if case .list = next.screen { return true }; return false }())
    }

    static func linesThatFit() {
        let w = World(), s = w.launch()
        w.copy(key, from: "Terminal")
        check("On the list, Beaky guards", s.mood == .guarding)
        s.openSettings()
        check("In Settings it does not", s.mood == .perched && !s.line.contains("secret"), s.line)
        s.showTray()
        check("The tray has a line of its own", s.line.contains("agent"), s.line)
        s.openTray()
        check("And another once it is open", s.line.contains("only share"), s.line)
        s.home()
        check("Back on the list, Beaky guards again", s.mood == .guarding)
    }

    static func answersInWindow() {
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        func up() -> String { s.replies.up?.words ?? "nothing" }
        func popups() -> Int { w.toasts.count + w.bubbles.count + (w.undo == nil ? 0 : 1) }
        for t in ["one", "two", "three"] { w.copy(t, from: "Notes") }
        w.window = .inUse
        s.openTidy(); s.finishTidy()
        check("Tidying is answered in the window, with Undo", s.replies.up?.button == "Undo" && popups() == 0, up())
        s.nextReply()
        w.copy("four", from: "Notes"); s.forget(s.history.clips[0])
        check("So is forgetting", up() == "1 copy forgotten." && popups() == 0, up())
        w.window = .closed; w.window = .inUse; s.windowReopened()
        check("The Undo is still there when the window opens again", s.replies.up?.button == "Undo", up())
        s.replies.up?.act?()
        check("And it works", s.history.clips.first?.text == "four")
        s.forget(s.history.clips[0])
        check("An Undo is there for a few seconds", s.replies.up?.button == "Undo" && w.waits.last == Note.undoFor, "\(w.waits.last ?? 0)")
        w.runLater()
        check("After its time it is gone", s.replies.up == nil, up())

        s.ignore("Safari")
        check("Leaving an app alone is answered there too", s.replies.up?.button == "Undo" && popups() == 0, up())
        s.nextReply()
        s.connectAgents()
        check("With Beaky there, its line is enough for the rest", s.replies.up == nil && s.line.contains("Your agents know"))
        s.quiet = true
        s.connectAgents()
        check("In Quiet, that is in the window too", up().contains("Your agents know") && popups() == 0, up())
        w.window = .closed; s.windowReopened()
        check("Words about something earlier don't wait", s.replies.up == nil, up())
        s.quiet = false

        s.tell(.handedBack(by: "agent", ["Fix"]))
        check("News comes to the app you are in", w.bubbles.count == 1 && s.replies.up == nil)
        w.window = .open
        s.tell(.handedBack(by: "agent", ["Fix"]))
        check("Also when Beaky's window is only open", w.bubbles.count == 2 && s.replies.up == nil)
        w.window = .inUse
        s.tell(.handedBack(by: "agent", ["Fix"]))
        check("While you are in Beaky, it shows there", w.bubbles.count == 2 && up().contains("Fix"), up())
        w.copy("last", from: "Notes"); s.paste()
        w.allowed = false
        w.window = .inUse; s.paste()
        check("A paste closes the window, so its answer is where you paste", w.toasts.last?.contains("Press Command V") == true, w.toasts.last ?? "nothing")
        s.dropped(Data([1]))
        check("A picture dropped on the menu bar icon is answered beside it", w.toasts.last == "Beaky has your picture.")
        let before = w.toasts.count
        w.window = .open; s.dropped(Data([1]))
        check("One dropped on the window is answered in it", w.toasts.count == before && s.line.hasPrefix("Got it"))
    }

    /// Beaky is open all day, and its window is not. What happens each second must not draw anything while it is closed.
    static func closedWindowRests() {
        let w = World(), s = w.launch()
        w.copy("lunch at noon", from: "Mail")
        // Just after a full minute, since Beaky also cleans up once a minute.
        let start = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 60).rounded(.up) * 60)
        s.everySecond(at: start + 1)
        var changes = 0
        let watch = s.objectWillChange.sink { _ in changes += 1 }
        for second in 2...50 { s.everySecond(at: start + Double(second)) }
        check("With the window closed, nothing is drawn again", changes == 0, "\(changes) times")
        watch.cancel()

        w.window = .inUse; s.windowReopened()
        check("Opening it shows the right time", abs(s.now.timeIntervalSinceNow) < 5)
        s.everySecond(at: start + 51)
        check("While it is open, the time goes on", s.now == start + 51)

        let row = MenuReader(ClipRow(clip: s.history.clips[0], picked: true).environmentObject(s)) {}
        defer { row.close() }
        for _ in 0..<5 { s.now += 1; RunLoop.main.run(until: Date() + 0.1) }
        check("macOS is asked about its AI once, and not for each drawing", s.canReshape && w.askedForAI == 1, "\(w.askedForAI) times")
    }
}
