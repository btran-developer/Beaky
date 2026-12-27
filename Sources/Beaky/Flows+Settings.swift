import AppKit
import BeakyCore

/// The flows about what Settings says. `Flows` lists them.
extension Flows {
    static func needsYou() {
        let w = World(allowed: false), s = w.launch()
        s.historyOpened(with: nil)
        check("Settings says what is off", s.needs == [.allowPasting, .allowHistory], "\(s.needs)")
        s.allowPasting()
        check("Once you went to allow pasting, it offers to reopen", s.needs == [.reopen, .allowHistory], "\(s.needs)")
        w.allowed = true
        s.checkPaste()
        check("What is fixed goes", s.needs == [.allowHistory], "\(s.needs)")
        s.openHistory()
        check("While macOS asks about the key, it says so", s.needs == [.answerKeychain], "\(s.needs)")
        s.historyOpened(with: w.key)
        check("While all is well, it says nothing", s.needs.isEmpty, "\(s.needs)")
    }

    static func updatesOff() {
        let s = World().launch(), updater = Switch()
        s.updater = updater
        check("Settings says there is a weekly check", s.updateNote.contains("Once a week"))
        updater.isOn = false
        check("Switched off, it no longer does", !s.updateNote.contains("week") && s.updateNote.contains("Check now"), s.updateNote)
    }

    private final class Switch: Updating {
        var isOn = true
        func checkNow() {}
    }
}
