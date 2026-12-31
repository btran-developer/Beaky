import Foundation
import BeakyCore

/// Telling you something, in Beaky's window or in the app you are using. `MessagePlace` decides which.
extension AppState {
    var silenced: Silenced {
        get { Silenced(saved: silencedSaved) }
        set { silencedSaved = newValue.saved }
    }

    /// News. Beaky comes out with a speech bubble. In Quiet it is a small note beside the pointer, without Beaky. While you are in Beaky's
    /// window, it shows there. `act` is what the message's button does. `still` says whether it is worth reading later, when something else came first.
    func tell(_ m: Message, still: @escaping () -> Bool = { true }, act: (() -> Void)? = nil) {
        guard !silenced[m.news] else { return }
        let note = Note(m, still: { [weak self] in self?.silenced[m.news] == false && still() }, act: act)
        switch MessagePlace.news(window(), quiet: quiet) {
        case .bubble: showBubble?(m, act)
        case .pointer: showNote?(note)
        // The list has its own question about a habit.
        case .window: if m.news != .habit { showInWindow(note) }
        }
    }

    /// The answer to something you did in Beaky. Beaky's line says it. In Quiet there is no line, so it shows at the bottom of the window.
    /// `outside` is for when the window is closed.
    func reply(_ mood: Mood, _ words: String, outside: String? = nil) {
        say(mood, words)
        switch MessagePlace.reply(window()) {
        case .window: if quiet { showInWindow(Note(words)) }
        default: if let out = outside ?? (quiet ? words : nil) { showToast?(out) }
        }
    }

    /// Says what you just did, with a way back. Command Z is the same way back, and works for longer than the message is there.
    func offerUndo(_ words: String, _ undo: @escaping () -> Void) {
        let way = waysBack.add(undo)
        typedLast = false
        let act: () -> Void = { [weak self] in self?.waysBack.take(way)?() }
        if MessagePlace.reply(window()) == .window {
            showInWindow(Note(words, button: "Undo", still: { [weak self] in self?.waysBack.has(way) == true }, act: act))
        } else { showUndo?(words, act) }
    }

    // MARK: At the bottom of the window

    private func showInWindow(_ note: Note) {
        if let now = replies.add(note) { giveTime(to: now) }
    }

    /// It has had its time, or its button was clicked.
    func nextReply() {
        if let next = replies.next() { giveTime(to: next) } else { replyCount += 1 }
    }

    /// The window closed and opens again. An Undo waits for you until its time is up.
    func windowReopened() {
        now = Date()
        canReshape = mac.canReshape()
        lookWhereItGoes()
        let before = replies.up?.words
        replies.reopened()
        if let now = replies.up, now.words != before { giveTime(to: now) }
    }

    private func giveTime(to note: Note) {
        replyCount += 1
        let mine = replyCount
        mac.after(note.staysInWindow) { [weak self] in if self?.replyCount == mine { self?.nextReply() } }
    }
}
