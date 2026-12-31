import Foundation
import BeakyCore

/// Things done with more than one copy: compare, gather and tidy.
extension AppState {
    func compareLastTwo() {
        let texts = history.clips.filter { $0.kind != .secret && $0.kind != .image }.prefix(2)
        guard texts.count == 2 else { screen = .list; return reply(.curious, "I need two copies to compare.") }
        let (new, old) = (texts[0], texts[1])
        let c = Comparison(old.text, new.text)
        screen = .compare(c, old, new)
        say(.curious, c.changeCount == 0 ? "No difference at all." : c.changeCount == 1 ? "One change." : "\(c.changeCount) changes.")
    }

    /// Goes on with the copies you already have, if there are any.
    func startGathering() {
        if gathering?.items.isEmpty == false { screen = .gather; return say(.carry, "Still carrying them.") }
        gathering = Gathering()
        stackLoaded = false
        screen = .gather
        say(.carry, "Copy away. I will carry them.")
    }

    /// The list stays, and new copies still land in it. Only Done ends it.
    func leaveGathering() {
        home()
        if gathering != nil { say(.carry, "I still have your list. Copy away.") }
    }

    /// While a list has a copy left, Command V pastes that one. Without permission to press keys, Beaky leaves Command V to the app you are in.
    static func takesCommandV(_ g: Gathering?, canPaste: Bool) -> Bool { canPaste && g?.current != nil }
    var takesCommandV: Bool { Self.takesCommandV(gathering, canPaste: canPaste) }

    func endGathering() {
        gathering = nil
        stackLoaded = false
        home()
    }

    var pickedClips: [Clip] { picks.compactMap { id in history.clips.first { $0.id == id } } }

    /// ⌘-click adds or removes a row. ⇧-click picks every row from the selected one to this one.
    func pick(_ clip: Clip, range: Bool) {
        picks = Picks.after(clicking: clip.id, range: range, in: shown.map(\.id), picks: picks, current: current?.id)
        selected = clip.id
    }

    /// The picked rows become a stack: the first pastes now, and Command V pastes each next one.
    func pastePickedInOrder() {
        gathering = Gathering(items: pickedClips)
        picks = []
        stackLoaded = true
        pasteNextGathered()
    }

    func pastePicked(asRow: Bool) {
        if pasteTogether(Gathering(items: pickedClips), asRow: asRow) { picks = [] }
    }

    func pasteGathered(asRow: Bool) {
        if let g = gathering { pasteTogether(g, asRow: asRow) }
    }

    /// False when it stopped to ask first.
    @discardableResult
    private func pasteTogether(_ g: Gathering, asRow: Bool) -> Bool {
        let text = asRow ? g.asRow : g.asList
        guard !asksFirst(text, from: nil, parts: g.items) else { return false }
        paste(plain: text)
        return true
    }

    func pasteNextGathered() {
        guard let c = gathering?.current else { return say(.carry, "That was the last one.") }
        // Command V can get here with the window closed.
        if asksFirst(c.text, from: c.source) { showPanel?(true); return }
        handOverNext(as: c.text)
    }

    /// Pastes the next one, maybe without the line break that would run it, and moves on.
    func handOverNext(as text: String) {
        guard var g = gathering, let c = g.advance() else { return }
        gathering = g
        stackLoaded = true
        clipboard.write(text: text)
        history.pasted(c.id)
        let left = g.items.count - g.next
        deliver(left == 0 ? "That was the last one." : "\(left) to go.")
        screen = .gather
        // Beside the pointer, since you look at what you are filling in and not at the corner.
        if left > 0, canPaste { showToast?("\(g.next) of \(g.items.count) pasted. Command V pastes the next one.") }
        // The stack ends by itself once everything is pasted.
        if left == 0 {
            if canPaste { showToast?("That was the last one.") }
            gathering = nil
            stackLoaded = false
            screen = .list
        }
    }

    /// The time of the reminder, for a clock on screen. Only its hour and minute count.
    var tidyTime: Date {
        get { Calendar.current.date(bySettingHour: tidyFrom / 60, minute: tidyFrom % 60, second: 0, of: Date()) ?? Date() }
        set {
            let time = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            tidyFrom = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        }
    }

    func openTidy() {
        tidyRows = history.tidyRows(since: Calendar.current.startOfDay(for: Date()))
        screen = .tidy
        say(.pebble, tidyRows.isEmpty ? "Nothing to tidy." : "Worth a pebble?")
    }

    func finishTidy() {
        let rows = tidyRows
        // A picture's file goes with its copy, so what is in it is kept for as long as the Undo.
        var pictures: [UUID: Data] = [:]
        for r in rows where !r.keep { pictures[r.id] = r.clip.imageFile.flatMap(vault.picture) }
        history.tidy(rows)
        changed()
        endTidy(.sleep, "All tidy.")
        guard !rows.isEmpty else { return }
        offerUndo(rows.done) { [weak self] in
            guard let self else { return }
            history.undoTidy(rows.filter { $0.keep || $0.clip.imageFile == nil || pictures[$0.id].flatMap(self.vault.savePicture) != nil })
            changed()
            reply(.perched, "Back the way it was.")
        }
    }

    func leaveUntidied() { endTidy(.perched, "As you left it.") }

    private func endTidy(_ mood: Mood, _ words: String) {
        lastTidy = Date().timeIntervalSince1970
        home()
        say(mood, words)
    }
}
