import AppKit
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
}
