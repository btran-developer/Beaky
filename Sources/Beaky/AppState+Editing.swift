import Foundation
import BeakyCore

/// Fixing a copy before it is pasted. What you typed is kept in `draft` until you paste, save or leave, so a warning or a click
/// in another app doesn't lose it.
extension AppState {
    func openEdit(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return }
        switch Draft.refusal(for: c) {
        case .secret: return reply(.guarding, "Not that one. Secrets stay hidden.")
        case .picture: return reply(.curious, "I can only edit words, not pictures.")
        case .tooLong: return reply(.curious, "That one is too long for me to edit.")
        case nil: edit(Draft(c), saying: "What shall we fix?")
        }
    }

    private func edit(_ d: Draft, saying words: String) {
        selected = d.clip.id
        draft = d
        screen = .edit(d.clip)
        say(.curious, words)
    }

    /// Called on the way back to the list. Changes that were neither saved nor thrown away come up again first.
    func resumeEdit() {
        guard case .list = screen, let d = draft else { return }
        guard d.changed, history.clips.contains(where: { $0.id == d.clip.id && $0.kind != .secret }) else { return draft = nil }
        edit(d, saying: "You were still fixing this one.")
    }

    /// Goes back without saving. The changes can still be brought back.
    func leaveEdit() {
        let left = draft
        draft = nil
        home()
        guard let left, left.changed else { return }
        offerUndo("Changes not saved.") { [weak self] in
            guard let self else { return }
            draft = left
            home()
        }
    }

    /// The fixed text becomes a copy of its own, so it goes through the same checks as anything else you paste.
    func pasteEdited() {
        guard let d = draft, !d.isEmpty else { return }
        draft = nil
        guard d.changed else { return paste(d.clip, asEdited: true) }
        let fixed = history.add(d.asCopy())
        changed()
        paste(fixed, asEdited: true)
    }

    /// Changes the copy itself.
    func saveEdited() {
        guard let d = draft, !d.isEmpty else { return }
        guard d.changed else { draft = nil; return home() }
        if let label = d.secretLabel { return reply(.guarding, "That looks like a secret now (\(label)). I never save those, but I can paste it.") }
        guard let before = history.fix(d) else { return reply(.curious, "I can’t save that one, but I can paste it.") }
        draft = nil
        changed()
        publishTray()
        home()
        selected = d.clip.id
        say(.perched, "Fixed.")
        offerUndo("Copy changed.") { [weak self] in
            guard let self, history.unfix(before) else { return }
            changed()
            publishTray()
            reply(.perched, "Back the way it was.")
        }
    }
}
