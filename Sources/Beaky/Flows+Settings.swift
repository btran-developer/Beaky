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

    static func notSaved() {
        func picture(_ side: Int) -> Data {
            NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                             colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.representation(using: .png, properties: [:])!
        }
        let w = World(), s = w.launch()
        s.historyOpened(with: w.key)
        w.copy("first", from: "Notes"); w.copy(png: picture(2), from: "Preview")
        s.saveNow()
        check("While saving works, nothing is said", !s.unsaved && s.needs.isEmpty)
        func pictures() -> Int { w.files.filter { $0.hasSuffix(".picture") }.count }

        // A folder that takes nothing new stands in for a full disk.
        func room(_ yes: Bool) { try! FileManager.default.setAttributes([.posixPermissions: yes ? 0o700 : 0o500], ofItemAtPath: w.folder.path) }
        room(false)
        defer { room(true) }
        w.copy("second", from: "Notes")
        s.saveNow()
        check("A save that fails shows in the list and in Settings", s.unsaved && s.needs == [.saveAgain], "\(s.needs)")
        check("An update doesn't restart Beaky now", { w.idle = 600; return !s.updateMoment(windowOpen: false).isQuiet }())
        w.copy(png: picture(3), from: "Preview")
        check("A picture that can't be written waits", s.waitingPictures.count == 1)
        s.trySaving()
        check("Trying again says when it doesn't help", s.unsaved && s.line.contains("still"), s.line)

        room(true)
        let minute = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 60).rounded(.up) * 60)
        s.everySecond(at: minute)
        check("Beaky tries again by itself, and the message goes", !s.unsaved && s.needs.isEmpty && s.waitingPictures.isEmpty)
        let next = w.launch()
        next.historyOpened(with: w.key)
        check("Nothing was lost", Set(next.history.clips.map(\.text)) == ["first", "second", ""] && next.history.clips.count == 4 && pictures() == 2, "\(next.history.clips.map(\.text)), \(pictures())")
    }

    /// The pictures of the history on disk went before the new one was written, so a failed save could lose them.
    static func picturesOutliveAFailedSave() {
        let w = World(), vault = Vault(folder: w.folder, key: w.key)
        let name = vault.savePicture(Data([1, 2, 3])) ?? ""
        vault.save(History(clips: [Clip(kind: .image, text: "", imageFile: name)]))
        // A folder in its place, so that the file can't be written while others can still be taken away.
        let file = w.folder.appendingPathComponent("history.beaky")
        try! FileManager.default.removeItem(at: file)
        try! FileManager.default.createDirectory(at: file.appendingPathComponent("in the way"), withIntermediateDirectories: true)
        check("A failed save says so", !vault.save(History()))
        check("It takes no picture away", vault.picture(name) == Data([1, 2, 3]))
        try! FileManager.default.removeItem(at: file)
        check("The next one that works does", vault.save(History()) && vault.picture(name) == nil)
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
