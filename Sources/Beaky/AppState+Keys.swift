import Carbon.HIToolbox
import Foundation
import BeakyCore

/// A key pressed in Beaky's window.
struct KeyPress {
    var key: Int
    /// The letter that Command and this key stand for, whatever the keyboard's layout.
    var letter = ""
    var command = false, shift = false, control = false, option = false
    /// What is on the key itself, whatever is held with it.
    var cap = ""
    /// It is held down, and macOS sends it again and again.
    var held = false
    /// Control or Option is down too, which makes it another shortcut.
    var others: Bool { control || option }
}

/// What the keys do. `App` only passes them on, so that `Flows` can press them too.
extension AppState {
    /// False when the key is not Beaky's, so a text box gets it.
    func press(_ p: KeyPress) -> Bool {
        if recording { record(p); return true }
        if p.key == kVK_Escape { escape(); return true }
        if p.command, !p.shift, !p.others {
            if p.letter == "z" { return undoLast(held: p.held) }
            if p.letter == "w" { if !p.held { closeWindow() }; return true }
            if p.letter == "," { if !p.held { settingsKey() }; return true }
            if p.letter == "f", case .list = screen { finding += 1; return true }
        }
        guard case .list = screen else { return false }
        switch p.key {
        case kVK_UpArrow: move(-1)
        case kVK_DownArrow: move(1)
        case kVK_Return where picks.count > 1: pastePickedInOrder()
        case kVK_Return: p.shift ? clean() : paste()
        case kVK_ANSI_P where p.command: if !p.held { togglePin() }
        case kVK_ANSI_R where p.command: openName()
        case kVK_ANSI_E where p.command: openEdit()
        case kVK_Delete where p.command:
            switch KeyRules.commandDelete(search: query, held: p.held) {
            case .text: return false
            case .nobody: break
            case .beaky: if let c = current { forget(c) }
            }
        default:
            guard p.command, let n = Int(p.letter), (1...9).contains(n), n <= shown.count else { return false }
            paste(shown[n - 1])
        }
        return true
    }

    // MARK: Your own shortcut

    func startRecording() { recordingProblem = nil; recording = true }

    func stopRecording() {
        if recording { recording = false }
        if recordingProblem != nil { recordingProblem = nil }
    }

    /// Escape keeps the old one. Keys that won't do say why, and Beaky goes on waiting.
    private func record(_ p: KeyPress) {
        if p.held { return }
        if p.key == kVK_Escape, !p.command, !p.others { return stopRecording() }
        let new = Shortcut(key: p.key, cap: p.cap, control: p.control, option: p.option, shift: p.shift, command: p.command), old = shortcut
        if let problem = new.refusal { recordingProblem = problem; return }
        stopRecording()
        guard new != old else { return }
        shortcut = new
        offerUndo("\(new.words) opens Beaky now.") { [weak self] in
            self?.shortcut = old
            self?.reply(.perched, "Back to \(old.words).")
        }
    }

    /// A question that is on screen comes first, and so does a name you are typing.
    private func settingsKey() {
        switch screen {
        case .setup, .swap, .careful, .name, .settings: break
        default: openSettings()
        }
    }

    /// Next time it opens with the list, or with what you were still fixing or gathering. Setup and a warning wait as they are.
    func closeWindow() {
        hidePanel?()
        switch screen {
        case .list, .setup, .swap, .careful: break
        default: if gathering == nil { home() }
        }
    }

    private func escape() {
        if !picks.isEmpty { picks = []; return }
        switch screen {
        case .list, .setup, .swap, .careful: hidePanel?()
        case .edit: leaveEdit()
        case .gather: leaveGathering()
        default: home()
        }
    }

    /// The screens without a text box of their own. Elsewhere Command Z belongs to what you type.
    private func undoLast(held: Bool) -> Bool {
        switch screen {
        case .list, .settings, .tray, .gather: break
        default: return false
        }
        var typed = false
        if case .list = screen { typed = typedLast }
        switch KeyRules.commandZ(typedLast: typed, held: held) {
        case .text: return false
        case .nobody: return true
        case .beaky:
            guard let act = waysBack.takeLast() else { say(.perched, "Nothing left to undo."); return true }
            // Its message has nothing to offer any more.
            if replies.up?.stillTrue == false { nextReply() }
            act()
            return true
        }
    }

    func move(_ by: Int) {
        let list = shown
        guard !list.isEmpty else { return }
        let i = list.firstIndex { $0.id == current?.id } ?? 0
        selected = list[min(max(i + by, 0), list.count - 1)].id
    }

    /// These stay on screen when you go to another app. A warning wants an answer, setup sends you to System Settings,
    /// and Settings asks you to open an app that isn't listed.
    var staysOpen: Bool {
        switch screen {
        case .setup, .swap, .careful, .settings: true
        // Beaky's window may have closed just before, and what closes it then would close the reminder too.
        case .tidy: tidyCameByItself
        default: false
        }
    }
}
