import Foundation
import BeakyCore

/// Hiding private details before a copy goes to an AI, and putting them back in its answer.
extension AppState {
    func openStandIns(_ clip: Clip? = nil) {
        guard let c = clip ?? current, c.kind != .secret, c.kind != .image else { return reply(.guarding, "Not that one.") }
        alsoHide = []; leaveAlone = []
        screen = .standIns(c)
        redoStandIns(c)
    }

    func redoStandIns(_ c: Clip) {
        (aiText, aiTable) = StandInTable.hide(in: c.text, names: mac.names(c.text), others: alsoHide, except: leaveAlone)
        aiTable.swaps.isEmpty ? say(.curious, "Nothing to hide?") : say(.perched, "The AI gets the story, not the names.")
    }

    func copyForAI() {
        clipboard.write(text: aiText)
        intake.answers.sent(aiText, with: aiTable)
        home()
        reply(.perched, aiTable.swaps.isEmpty ? "Copied as it is. Nothing in it is hidden." : "Ready. Copy the answer and the real details come back.")
    }

    // MARK: Answers that come back

    /// Answers from an AI get the real details back.
    func restored(_ text: String) -> String? { intake.answers.restored(text) }

    /// When you copy an answer that uses stand-ins, the real details go straight onto the clipboard,
    /// so ⌘V in any app pastes them. Undo keeps the stand-ins instead.
    func putBack(_ real: String, _ put: [StandIn], for answer: String, from copy: Copy) {
        let label = SecretDetector.label(for: real)
        clipboard.write(text: real, secret: label != nil)
        intake.watcher.accept(real, inputCount: mac.inputCount())
        // A key put back into an answer is still a key: it stays in memory and forgets itself.
        let clip = history.add(Clip(kind: label == nil ? Classifier.kind(of: real) : .secret, text: real, source: copy.source, secretLabel: label))
        let takenOff = clip.kind == .secret && strict
        if clip.kind == .secret { guardClipboard(for: clip, SecretCare(strict: strict)) }
        let after = clipboard.changeCount
        changed()
        let message = Message.putBack(put, secretKeys: takenOff ? shortcut.words : nil)
        say(.perched, message.words)
        // Undo can still change the copy in the list, also when the clipboard has moved on.
        tell(message, still: { [weak self] in self?.history.clips.contains { $0.id == clip.id } == true }) { [weak self] in self?.keepStandIns(answer, instead: clip.id, change: after) }
        // An AI's answer can hold a risky command like any other copy.
        warnIfRisky(real, from: copy)
    }

    private func keepStandIns(_ answer: String, instead id: UUID, change: Int) {
        intake.answers.keepStandIns(in: answer)
        history.forget([id])
        history.add(Clip(kind: Classifier.kind(of: answer), text: answer))
        if clipboard.changeCount == change { clipboard.write(text: answer); intake.watcher.accept(answer, inputCount: mac.inputCount()) }
        if secretOnBoard?.id == id { secretOnBoard = nil }
        changed()
        reply(.perched, "Stand-ins kept.")
    }
}
