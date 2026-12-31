import AppKit
import BeakyCore

/// Handing a copy over, and the habits learned from it.
extension AppState {
    /// Where a copy is about to go. Nil when either end is unknown.
    private func route(_ c: Clip) -> Route? {
        guard let from = c.source, let to = mac.frontApp()?.name else { return nil }
        return Route(from: from, to: to, kind: c.kind)
    }

    private func learn(_ c: Clip, cleaned: Bool) {
        guard let route = route(c) else { return }
        if let offer = habits.saw(route, cleaned: cleaned) {
            habitOffer = offer
            // The window closes to paste, so Beaky comes out to ask. The question also waits in the list.
            mac.after(0.6) { [weak self] in
                self?.tell(.habit(route), still: { self?.habitOffer == offer }) { self?.answerHabit(true) }
            }
        }
        vault.save(habits)
    }

    func answerHabit(_ yes: Bool) {
        guard let h = habitOffer else { return }
        yes ? habits.accept(h) : habits.decline(h)
        habitOffer = nil
        vault.save(habits)
        reply(yes ? .pebble : .perched, yes ? "I will do it from now on." : "Fine. I won’t ask again.")
    }

    func forgetHabit(_ h: Habit) {
        habits.forget(h)
        vault.save(habits)
        offerUndo("Habit stopped.") { [weak self] in
            guard let self else { return }
            habits.accept(h)
            vault.save(habits)
            reply(.pebble, "I will go on doing it.")
        }
    }

    /// `asCopied` skips a learned habit for this one paste. So does `asEdited`, which says nothing about the habit either.
    func paste(_ clip: Clip? = nil, asCopied: Bool = false, asEdited: Bool = false) {
        guard let c = clip ?? current else { return say(.curious, "Pick something first and I will fetch it.") }
        let habit = !asCopied && !asEdited && route(c).map(habits.does) == true
        var words = "Delivered."
        switch PastePlan(for: c, restored: restored(c.text), trusted: trusted, alwaysClean: habit) {
        case .secret:
            return pasteSecret(c)
        case .careful(let text, _):
            _ = asksFirst(text, from: c.source)
            return
        case .picture(let file):
            guard let png = file.flatMap(vault.picture) else { return reply(.curious, "I can't open that picture any more.") }
            clipboard.write(png: png)
        case .cleaned(let text):
            clipboard.write(text: text)
            words = "Cleaned first, as you like it."
        case .asCopied(let text, let rtf, let wasMessy):
            if wasMessy, !asEdited { learn(c, cleaned: false) }
            clipboard.write(text: text, rtf: rtf)
        }
        history.pasted(c.id)
        changed()
        deliver(words)
    }

    func paste(plain text: String, from clip: Clip? = nil, saying words: String = "Delivered.") {
        clipboard.write(text: text)
        // Only a clean paste comes with its clip.
        if let clip { history.pasted(clip.id); changed(); learn(clip, cleaned: true) }
        deliver(words)
    }

    /// The button's word. Without permission to press ⌘V, Beaky can only copy.
    var pasteWord: String { canPaste ? "Paste" : "Copy" }

    /// Which app you were in, so the window can say where a paste goes.
    func lookWhereItGoes() {
        let app = mac.frontApp()?.name
        if app != goesTo { goesTo = app }
    }

    /// The answer to a warning: the command without the line break that would run it.
    func pasteWithoutRunning(_ command: String) {
        let text = PasteGuard.withoutRunning(command), known = history.clips.first { $0.kind != .image && $0.text == command }
        // It may have been forgotten while the warning was up, and is a secret all the same.
        if let secret = known ?? SecretDetector.label(for: command).map({ Clip(kind: .secret, text: command, secretLabel: $0) }), secret.kind == .secret {
            return pasteSecret(secret, as: text)
        }
        // In a list this was the next one. Without moving on, Command V would ask about it again and again.
        if gathering?.current?.text == command { return handOverNext(as: text) }
        paste(plain: text)
    }

    private func pasteSecret(_ c: Clip, as text: String? = nil) {
        let change = clipboard.write(text: text ?? c.text, secret: true)
        history.pasted(c.id) // a secret is forgotten as soon as it leaves
        secretOnBoard = nil
        if canPasteNow() {
            deliver("Pasted, then forgotten.") { [weak self, clipboard] in
                clipboard.clear(ifStill: change)
                self?.showToast?("Pasted, then wiped from the clipboard.")
            }
        } else {
            deliver("", toast: "Copied. Press Command V within 10 seconds.")
            mac.after(10) { [clipboard] in clipboard.clear(ifStill: change) }
        }
    }

    /// Hands the clipboard over: presses ⌘V once your fingers are off the keys, or says plainly that it only copied.
    func deliver(_ words: String, toast: String = "Copied. Press Command V to paste.", then done: (() -> Void)? = nil) {
        if let t = clipboard.board.string(forType: .string) { intake.watcher.accept(t, inputCount: mac.inputCount()) }
        screen = .list
        hidePanel?()
        guard canPasteNow() else {
            say(.perched, "It is on your clipboard. Press Command V to paste.")
            showToast?(toast)
            return
        }
        say(.perched, words)
        mac.pressPaste(done)
    }

    func clean(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return say(.curious, "Pick something first and I will fetch it.") }
        guard c.kind != .secret, c.kind != .image else { return paste(c) }
        if PasteGuard.check(c.text) != nil, !trusted.contains(c.text) { return paste(c) }
        let text = restored(c.text) ?? c.text
        let result = CleanPaste.clean(text)
        if result.changes.isEmpty { return paste(plain: result.text, from: c, saying: "Delivered. Left the odd fonts behind.") }
        screen = .clean(c, result)
        say(.curious, "This had bits stuck to it.")
    }

    // MARK: One copy

    func togglePin(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return }
        guard history.setPinned(c.id, !c.pinned) else { return reply(.guarding, "Not that one. Secrets never go in the nest.") }
        say(c.pinned ? .perched : .pebble, c.pinned ? "Out of the nest." : c.name == nil ? "In the nest. Command R gives it a name." : "In the nest. It stays until you say so.")
        changed()
    }

    func forget(_ clip: Clip) {
        if clip.kind == .secret, secretOnBoard?.id == clip.id { clipboard.wipeSecret(); secretOnBoard = nil }
        let picture = clip.imageFile.flatMap(vault.picture)
        history.forget([clip.id])
        say(.perched, "Forgotten.")
        changed()
        guard clip.kind != .secret else { return }
        offerUndo("1 copy forgotten.") { [weak self] in
            // The picture's file goes with the copy, so it is written again.
            guard let self, clip.imageFile == nil || picture.flatMap(vault.savePicture) != nil else { return }
            history.restore(clip)
            changed()
            reply(.perched, "Back where it was.")
        }
    }

    func notSecret(_ clip: Clip) {
        history.notSecret(clip.id)
        if let s = secretOnBoard, s.id == clip.id {
            if clipboard.holdsSecret { clipboard.restore(s.was) }
            secretOnBoard = nil
        }
        say(.perched, "Fair enough. I will remember it.")
        changed()
    }
}
