import Foundation
import BeakyCore

/// What happens when something is copied, and the warnings that can follow.
extension AppState {
    func copied(_ copy: Copy) {
        guard !paused, !ignored.ignores(name: copy.source, bundle: copy.sourceID) else { return }
        if let png = copy.png { return addPicture(png, from: copy) }
        guard let text = copy.text,
              let arrival = intake.read(text, inputCount: copy.inputCount, fromOtherDevice: copy.fromOtherDevice) else { return }
        switch arrival {
        case .swapped(let alarm):
            screen = .swap(alarm)
            say(.alarm, "That is not what you copied.")
            showPanel?(true)
        case .answer(let real, let put):
            putBack(real, put, for: text, from: copy)
        case .secret(let label):
            let c = history.add(Clip(kind: .secret, text: text, source: copy.source, secretLabel: label))
            if c.kind == .secret { arrived(c) } else if case .list = screen { greet() }
            changed() // an ordinary copy with the same words leaves the disk now
            warnIfRisky(text, from: copy)
        case .ordinary(let kind):
            let clip = history.add(Clip(kind: kind, text: text, rtf: copy.rtf, source: copy.source))
            // You called it a secret a moment ago, and copied it again.
            if clip.kind == .secret { arrived(clip); changed(); return warnIfRisky(text, from: copy) }
            if gathering?.add(clip) == true { say(.carry, "Got it. \(gathering!.items.count) so far.") }
            changed()
            offerTip()
            warnIfRisky(text, from: copy)
        }
    }

    private func arrived(_ secret: Clip) {
        guardClipboard(for: secret, SecretCare(strict: strict))
        // Without this, Command V would do nothing and not say why.
        if strict { tell(.secretTakenOff(shortcut.words), still: { [weak self] in self?.secretOnBoard?.id == secret.id }) }
        if case .list = screen { say(.guarding, "Nobody gets past me.") }
    }

    func warnIfRisky(_ text: String, from copy: Copy) {
        guard !PasteGuard.writesCommands.contains(copy.sourceID ?? ""), asksFirst(text, from: copy.source, onCopy: true) else { return }
        showPanel?(true)
    }

    /// True when the text is risky and you have not said that you trust it. The warning is then on screen.
    /// `onCopy` is for a warning that comes when you copy. You are not in the place to paste it yet, so it offers no paste.
    /// `parts` are the copies that the text was put together from.
    func asksFirst(_ text: String, from source: String?, onCopy: Bool = false, parts: [Clip] = []) -> Bool {
        guard !trusted.contains(text), let risk = PasteGuard.check(text) else { return false }
        (askedOnCopy, askedParts) = (onCopy, parts)
        screen = .careful(text, risk, source: source)
        say(.alarm, "Wait. Read it again.")
        return true
    }

    private func addPicture(_ png: Data, from copy: Copy) { addPicture(png, source: copy.source) }

    private func addPicture(_ png: Data, source: String?) {
        // Before the Keychain answers, hold a few in memory.
        if safe == .locked || safe == .opening {
            return hold(png, source, Date())
        }
        keepPicture(png, source: source, at: Date())
    }

    private func hold(_ png: Data, _ source: String?, _ at: Date) { waitingPictures = Array((waitingPictures + [(png, source, at)]).suffix(10)) }

    /// Tries the pictures that wait. One that can't be written goes on waiting.
    func putAwayPictures() {
        let waiting = waitingPictures
        waitingPictures = []
        for p in waiting { keepPicture(p.png, source: p.source, at: p.at) }
    }

    func keepPicture(_ png: Data, source: String?, at: Date) {
        guard let file = vault.savePicture(png) else {
            hold(png, source, at)
            if !unsaved { unsaved = true }
            return
        }
        let clip = history.add(Clip(kind: .image, text: "", imageFile: file, source: source, copiedAt: at))
        changed()
        Task {
            let words = await mac.words(png)
            history.setWords(clip.id, words)
            changed()
        }
    }

    /// A picture dragged onto Beaky. You put it there on purpose, so it counts even while paused.
    func dropped(_ png: Data) {
        guard safe != .refused else { let no = "I can’t keep pictures without the Keychain."; return reply(.curious, no, outside: no) }
        addPicture(png, source: nil)
        reply(.carry, "Got it. I will read the words in it.", outside: "Beaky has your picture.")
    }

    // MARK: Warnings

    func clearRisky(_ text: String) {
        let onBoard = clipboard.board.string(forType: .string) == text
        if onBoard { clipboard.clear(ifStill: clipboard.changeCount) }
        // Of several copies that were pasted together, only the risky ones go.
        let risky = Set([text] + askedParts.map(\.text).filter { PasteGuard.check($0) != nil })
        let goes = history.clips.filter { risky.contains($0.text) }
        history.forget(Set(goes.map(\.id)))
        for c in gathering?.items ?? [] where risky.contains(c.text) { gathering?.remove(c.id) }
        picks = []
        changed()
        leaveWarning()
        let words = goes.isEmpty && !onBoard ? "Not pasted." : "Gone. Good call."
        reply(.perched, words, outside: words)
    }

    /// It stays in the list and on the clipboard. Pasting it from Beaky asks again.
    func keepRisky() {
        leaveWarning()
        reply(.perched, "Kept. I will ask again when you paste it.", outside: "Kept. Beaky asks again when you paste it from its window.")
    }

    /// A warning that came by itself goes away again. One that you got to by pasting leaves you in Beaky.
    private func leaveWarning() {
        let cameByItself = askedOnCopy
        (askedOnCopy, askedParts) = (false, [])
        home()
        if cameByItself { hidePanel?() }
    }

    /// Only the warning stops. Nothing is pasted.
    func stopWarning(about text: String) {
        trusted.insert(text)
        leaveWarning()
        reply(.perched, "Fine. Pasting it is up to you.")
    }

    func putMineBack(_ alarm: SwapAlarm) {
        clipboard.write(text: alarm.original)
        intake.watcher.accept(alarm.original, inputCount: mac.inputCount())
        home()
        reply(.guarding, "Yours is back. Check it once more when you paste.")
    }

    func keepNew(_ alarm: SwapAlarm) {
        intake.watcher.accept(alarm.replacement, inputCount: mac.inputCount())
        history.add(Clip(kind: .text, text: alarm.replacement))
        changed()
        home()
    }

    // MARK: Tips

    private func offerTip() {
        guard gathering == nil else { return }
        tip = Suggest.tip(for: history.clips, shown: Set(tipsShown.split(separator: ",").compactMap { Tip(rawValue: String($0)) }))
    }

    func useTip() {
        guard let t = tip else { return }
        dismissTip()
        switch t { case .compare: compareLastTwo() }
    }

    func dismissTip() {
        if let t = tip { tipsShown += t.rawValue + "," }
        tip = nil
    }
}
